extends "res://tests/smoke.gd"
## Exercises the actual two-player question and summon Controls. An optional
## native run saves frames without altering the production scene.

const MATCH := "res://scenes/combat/kingdom_battle.tscn"
const DT := 1.0 / 60.0
const KIND := BattleModel.Stats.Kind
const RETURN_TICKS := roundi(BattleModel.OreCollection.RETURN_SECONDS / DT)
var _battle: Control
var _model: BattleModel
var _dock: Control
var _visuals: Node2D
var _capture_path := OS.get_environment("SV_COLLECTION_CAPTURE")


func _run() -> void:
	var settings := root.get_node("GameSettings")
	settings.solo = false
	settings.battle_rules.assist_preset = BattleModel.Rules.AssistPreset.STANDARD
	settings.battle_rules.guide_enabled = false
	settings.preparation_seconds = 30.0
	settings.battle_rules.collection_seconds = 5.0
	settings.battle_rules.first_error_lock_seconds = 1.0
	for resolution in _resolutions():
		root.size = resolution
		seed(2127)
		change_scene_to_file(MATCH)
		if not await _expect_scene(MATCH):
			continue
		_battle = current_scene
		_battle.set_physics_process(false)
		_battle._restart()
		_model = _battle.model
		_dock = _battle.get_node("SummonDock")
		_visuals = _battle.get_node("BattleView/CollectionVisuals")
		await _test_human_controls(resolution)
	settings.solo = true
	change_scene_to_file(MATCH)
	if await _expect_scene(MATCH):
		_battle = current_scene
		_battle.set_physics_process(false)
		_battle._restart()
		_model = _battle.model
		_step(300)
		_check(not _battle.panels[1].is_visible_in_tree() and not _model.active_questions[1].is_empty()
				and _model.begin_question(1).is_empty(), "solo keeps the CPU quiz internal while its collector supplies ore")
	_finish()


func _resolutions() -> Array[Vector2i]:
	if not _capture_path.is_empty():
		return [DisplayServer.window_get_size()]
	return [Vector2i(1280, 720), Vector2i(1920, 1080)]


func _test_human_controls(resolution: Vector2i) -> void:
	_check(_model.crystals == [4, 4] and _model.units.is_empty(), "the two startup collectors add neither combat units nor currency")
	_check(_choice(0, 0).disabled and _choice(1, 0).disabled, "both permanent panels start in a noninteractive collection state")
	var gate_feet: Array[Vector2] = [_visuals.worker_foot(0), _visuals.worker_foot(1)]
	_tap(0, _choice(0, 0))
	_check(_model.active_questions == [{}, {}] and _model.experience == [0, 0], "waiting controls cannot create or settle an ore question")
	_step(36)
	_check(_phase_is(&"outbound") and _battle.panels[0].collection_state() == &"outbound" and _battle.panels[1].collection_state() == &"outbound",
			"both panels identify the trip to the mine")
	_check(_visuals.worker_foot(0).distance_to(_visuals.deposit_anchor(0)) < gate_feet[0].distance_to(_visuals.deposit_anchor(0))
			and _visuals.worker_foot(1).distance_to(_visuals.deposit_anchor(1)) < gate_feet[1].distance_to(_visuals.deposit_anchor(1))
			and not _visuals.worker_has_ore(0) and not _visuals.worker_has_ore(1),
			"both workers visibly walk from their own gate toward the mine without ore")
	await _snapshot("outbound", resolution)
	_step(84)
	_check(_phase_is(&"mining") and _battle.panels[0].collection_state() == &"mining" and _battle.panels[1].collection_state() == &"mining",
			"both panels follow mining instead of enabling answers on the way")
	var mine_feet: Array[Vector2] = [_visuals.worker_foot(0), _visuals.worker_foot(1)]
	await _snapshot("mining", resolution)
	_step(179)
	_check(_model.active_questions == [{}, {}] and _choice(0, 0).disabled and _choice(1, 0).disabled,
			"the first ore question is still unavailable in the last pre-collection step")
	_step(1)
	var blue := _model.active_questions[0].duplicate()
	var red := _model.active_questions[1].duplicate()
	_check(not blue.is_empty() and not red.is_empty() and blue.token != red.token
			and not _choice(0, 0).disabled and not _choice(1, 0).disabled,
			"the first ore completion enables each side's actual answer controls")
	if blue.is_empty() or red.is_empty():
		return
	_check(_visuals.worker_has_ore(0) and _visuals.worker_has_ore(1)
			and _visuals.worker_foot(0) == mine_feet[0] and _visuals.worker_foot(1) == mine_feet[1],
			"neither miner leaves their mine before its ore question is answered")
	_check_layout(resolution)
	await _snapshot("holding-ore", resolution)

	var blue_button := _choice(0, blue.answers.find(blue.correct))
	var red_button := _choice(1, red.answers.find(red.correct))
	_touch(4, _center(blue_button), true)
	_touch(7, _center(red_button), true)
	_touch(7, _center(red_button), false)
	_check(_model.collection_phase(1) == &"returning" and _model.crystals == [4, 4]
			and not _model.active_questions[0].is_empty(), "red can send an ore back while blue holds its own answer contact")
	_touch(4, _center(blue_button), false)
	_touch(4, _center(blue_button), false)
	_check(_phase_is(&"returning") and _battle.panels[0].collection_state() == &"returning" and _battle.panels[1].collection_state() == &"returning"
			and _choice(0, 0).disabled and _choice(1, 0).disabled,
			"each submitted ore disables only its own question and begins return transport")
	_check(_model.crystals == [4, 4] and _model.hero_progress == [0, 0] and _model.experience == [0, 0]
			and _stock(0) == "4/10" and _stock(1) == "4/10" and _battle.panels[0].feedback_state() == &"none" and _battle.panels[1].feedback_state() == &"none",
			"answering correctly sends the ore home without showing or crediting rewards early")
	var halfway := int(RETURN_TICKS / 2.0)
	_step(halfway)
	var progress := _model.collection_phase_progress(0)
	_battle._toggle_pause()
	_step(20)
	_check(_phase_is(&"returning") and is_equal_approx(_model.collection_phase_progress(0), progress)
			and _model.crystals == [4, 4], "pause freezes transport and leaves the resource bars unchanged")
	_battle._toggle_pause()
	for side in 2:
		var loaded_foot: Vector2 = _visuals.worker_foot(side)
		_check(_visuals.worker_has_ore(side) and loaded_foot.distance_to(gate_feet[side]) < mine_feet[side].distance_to(gate_feet[side])
				and loaded_foot.distance_to(gate_feet[side]) > 0.0, "loaded miner is visibly partway back to its own gate")
	await _snapshot("return-with-ore", resolution)
	_step(RETURN_TICKS - halfway - 1)
	_check(_phase_is(&"returning") and _stock(0) == "4/10" and _stock(1) == "4/10"
			and _battle.panels[0].feedback_state() == &"none" and _battle.panels[1].feedback_state() == &"none", "even the final step before arrival shows no gain")
	_step(1)
	_check(_model.crystals == [6, 6] and _model.hero_progress == [1, 1] and _model.experience == [10, 10]
			and _stock(0) == "6/10" and _stock(1) == "6/10"
			and _battle.panels[0].feedback_state() == &"perfect" and _battle.panels[1].feedback_state() == &"perfect"
			and _battle.panels[0].feedback_rewards() == Vector3i(2, 1, 10) and _battle.panels[1].feedback_rewards() == Vector3i(2, 1, 10)
			and _choice(0, 0).disabled and _choice(1, 0).disabled,
			"both castle arrivals settle once and display only the actual grants")
	_check(not _visuals.worker_has_ore(0) and not _visuals.worker_has_ore(1)
			and _visuals.worker_foot(0).is_equal_approx(gate_feet[0]) and _visuals.worker_foot(1).is_equal_approx(gate_feet[1]),
			"the ore disappears only when both loaded miners reach their gates")
	_step(14)
	await _snapshot("castle-deposited", resolution)

	_step(286)
	var blue_wrong := _wrong_slot(0)
	var red_wrong := _wrong_slot(1)
	_tap(1, _choice(0, blue_wrong))
	_tap(2, _choice(1, red_wrong))
	_check(_choice(0, blue_wrong).disabled and _choice(1, red_wrong).disabled, "the existing per-player error lock applies to ore questions")
	_step(60)
	_tap(1, _choice(0, _correct_slot(0)))
	_tap(2, _choice(1, red_wrong))
	_check(_model.collection_phase(0) == &"returning" and _model.collection_phase(1) == &"reveal"
			and _model.crystals == [6, 6] and _model.experience == [10, 10] and _model.hero_progress == [1, 1]
			and _battle.panels[0].feedback_rewards() == Vector3i.ZERO, "correction still carries ore home, while two misses only reveal the answer")
	_check(_model.answer_reveal_left(1) > 0 and _choice(1, 0).disabled, "the failed ore retains a locked answer reveal")
	_step(12)
	await _snapshot("partial-in-transit-and-reveal", resolution)
	_step(RETURN_TICKS - 12)
	_check(_model.crystals == [7, 6] and _model.experience == [15, 10] and _model.hero_progress == [1, 1],
			"a corrected delivery pays one crystal and five XP, while two misses never deliver rewards")
	_check(_battle.panels[0].feedback_state() == &"partial" and _battle.panels[0].feedback_rewards() == Vector3i(1, 0, 5)
			and _battle.panels[1].feedback_rewards() == Vector3i.ZERO,
			"the UI reflects the distinct settlement on each side")
	_check(_model.collection_phase(1) == &"mining" and _visuals.worker_foot(1) == mine_feet[1],
			"a twice-missed miner begins digging again at the same mine")
	_step(300)
	var blue_before := _model.active_questions[0].duplicate()
	var red_before := _model.active_questions[1].duplicate()
	_check(not blue_before.is_empty() and not red_before.is_empty(), "the two miners independently deliver their next new questions")
	if blue_before.is_empty() or red_before.is_empty():
		return
	_step(300)
	_check(_phase_is(&"question") and _model.active_questions == [blue_before, red_before]
			and _model.crystals == [7, 6], "holding an unanswered ore never accumulates a new ore or pays a reward")

	var age := BattleModel.Rules.Age
	_model._gain_experience(0, _model.rules.experience_for_age(age.MAGIC) - _model.experience[0], &"math")
	_model._gain_experience(1, _model.rules.experience_for_age(age.LEGENDARY) - _model.experience[1], &"math")
	_check(_model.ages == [age.MAGIC, age.LEGENDARY], "the mixed view shows magic and legendary miners together")
	_step(30)
	await _snapshot("mixed-eras", resolution)
	_check_layout(resolution)
	_tap(3, _choice(0, blue_before.answers.find(blue_before.correct)))
	_check(_model.collection_phase(0) == &"returning" and _model.active_questions[1] == red_before,
			"a new blue transport preserves red's independently held question")
	_battle._restart()
	_check(_phase_is(&"outbound") and _model.active_questions == [{}, {}] and _model.crystals == [4, 4]
			and _choice(0, 0).disabled, "restart returns both miners to the outbound trip and disables stale controls")
	_step(RETURN_TICKS)
	_check(_stock(0) == "4/10" and _stock(1) == "4/10" and _model.hero_progress == [0, 0]
			and _model.experience == [0, 0] and _battle.panels[0].feedback_state() == &"none", "a reset transport cannot later credit an old ore")


func _check_layout(resolution: Vector2i) -> void:
	var quiz := _battle.get_node("Questions") as Control
	var board := _battle.get_global_rect()
	for side in 2:
		var prefix: String = ["Blue", "Red"][side]
		var meter := _dock.find_child(prefix + "CrystalSlots", true, false) as Control
		var card: Button = _dock.card_for(side, KIND.SWORDSMAN if _model.ages[side] == 0 else (
				KIND.MAGIC_SWORDSMAN if _model.ages[side] == 1 else KIND.TEMPLAR))
		var option := _choice(side, 0)
		_check(meter.get("capacity") == 10 and meter.size == Vector2(560, 34)
				and meter.get_global_rect().encloses(meter.get_node(prefix + "Stock").get_global_rect())
				and not meter.get_global_rect().intersects(quiz.get_global_rect()), "ten-segment bar stays above math at %s" % resolution)
		_check(option.size == Vector2(136, 106) and board.encloses(option.get_global_rect())
				and card.is_visible_in_tree() and card.get_global_rect().position.y >= 860
				and not quiz.get_global_rect().intersects(card.get_global_rect()), "answers and the current era's summon row retain their layout")


func _phase_is(expected: StringName) -> bool:
	return _model.collection_phase(0) == expected and _model.collection_phase(1) == expected


func _stock(side: int) -> String:
	var prefix := "Blue" if side == 0 else "Red"
	return (_dock.find_child(prefix + "Stock", true, false) as Label).text


func _choice(side: int, slot: int) -> Button:
	return _battle.panels[side].get_node("Choice%d" % slot)


func _correct_slot(side: int) -> int:
	var question := _model.active_questions[side]
	return question.answers.find(question.correct)


func _wrong_slot(side: int) -> int:
	return (_correct_slot(side) + 1) % 3


func _center(button: Button) -> Vector2:
	return button.get_global_transform_with_canvas() * (button.size * 0.5)


func _tap(index: int, button: Button) -> void:
	_touch(index, _center(button), true)
	_touch(index, _center(button), false)


func _step(ticks: int) -> void:
	for tick in ticks:
		_battle._physics_process(DT)


func _snapshot(tag: String, size: Vector2i) -> void:
	if _capture_path.is_empty():
		return
	for wait in 3:
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image.get_size() == size and image.save_png(_capture_path.path_join(
			"%s-%dx%d.png" % [tag, size.x, size.y])) == OK, "captured the actual viewport for " + tag)
