extends "res://tests/smoke.gd"
## Exercises the actual two-player question and summon Controls. An optional
## native run saves frames without altering the production scene.

const MATCH := "res://scenes/combat/kingdom_battle.tscn"
const DT := 1.0 / 60.0
const KIND := BattleModel.Stats.Kind
var _battle: Control
var _model: BattleModel
var _dock: Control
var _capture_path := OS.get_environment("SV_COLLECTION_CAPTURE")


func _run() -> void:
	var settings := root.get_node("GameSettings")
	settings.solo = false
	settings.voice_enabled = false
	settings.battle_rules.assist_preset = BattleModel.Rules.AssistPreset.STANDARD
	settings.battle_rules.standard_auto_default = false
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
	_tap(0, _choice(0, 0))
	_check(_model.active_questions == [{}, {}] and _model.experience == [0, 0], "waiting controls cannot create or settle an ore question")
	_step(120)
	await _snapshot("collecting", resolution)
	_step(180)
	var blue := _model.active_questions[0].duplicate()
	var red := _model.active_questions[1].duplicate()
	_check(not blue.is_empty() and not red.is_empty() and blue.token != red.token
			and not _choice(0, 0).disabled and not _choice(1, 0).disabled,
			"the first ore completion enables each side's actual answer controls")
	if blue.is_empty() or red.is_empty():
		return
	_check_layout(resolution)
	await _snapshot("questions", resolution)

	var blue_button := _choice(0, blue.answers.find(blue.correct))
	var red_button := _choice(1, red.answers.find(red.correct))
	_touch(4, _center(blue_button), true)
	_touch(7, _center(red_button), true)
	_touch(7, _center(red_button), false)
	_check(_model.crystals == [4, 6] and not _model.active_questions[0].is_empty(), "red can refine while blue holds an independent answer contact")
	_touch(4, _center(blue_button), false)
	_touch(4, _center(blue_button), false)
	_check(_model.crystals == [6, 6] and _model.hero_progress == [1, 1] and _model.experience == [10, 10]
			and _choice(0, 0).disabled and _choice(1, 0).disabled,
			"both inputs settle once, and both panels wait for the next ore")
	_step(14)
	await _snapshot("perfect-refinement", resolution)

	_step(286)
	var blue_wrong := _wrong_slot(0)
	var red_wrong := _wrong_slot(1)
	_tap(1, _choice(0, blue_wrong))
	_tap(2, _choice(1, red_wrong))
	_check(_choice(0, blue_wrong).disabled and _choice(1, red_wrong).disabled, "the existing per-player error lock applies to ore questions")
	_step(60)
	_tap(1, _choice(0, _correct_slot(0)))
	_tap(2, _choice(1, red_wrong))
	_check(_model.crystals == [7, 6] and _model.experience == [15, 10] and _model.hero_progress == [1, 1],
			"correction pays one crystal and five XP, while two misses provide no rewards")
	_check(_model.answer_reveal_left(1) > 0 and _choice(1, 0).disabled, "the failed ore retains a locked answer reveal")
	_step(12)
	await _snapshot("partial-and-reveal", resolution)
	_step(528)
	_check(_model.has_prepared_ore(0) and _model.has_prepared_ore(1), "a pending ore can coexist with each player's question")
	var blue_before := _model.active_questions[0].duplicate()
	_check(not blue_before.is_empty(), "the unanswered ore remains active alongside the prepared ore")
	if blue_before.is_empty():
		return
	_tap(3, _choice(0, blue_before.answers.find(blue_before.correct)))
	_check(not _model.active_questions[0].is_empty() and _model.active_questions[0].token != blue_before.token
			and not _model.has_prepared_ore(0) and not _choice(0, 0).disabled and _model.has_prepared_ore(1),
			"blue can work its newly activated ore immediately while red's is unchanged")

	_model._gain_experience(0, 50, &"math")
	_model._gain_experience(1, 150, &"math")
	_step(30)
	await _snapshot("mixed-eras", resolution)
	_check_layout(resolution)
	_battle._restart()
	_check(_model.active_questions == [{}, {}] and _model.crystals == [4, 4] and _choice(0, 0).disabled,
			"restart discards both ore queues and returns to the waiting controls")


func _check_layout(resolution: Vector2i) -> void:
	var quiz := _battle.get_node("Questions") as Control
	var board := _battle.get_global_rect()
	for side in 2:
		var prefix: String = ["Blue", "Red"][side]
		var meter := _dock.find_child(prefix + "CrystalSlots", true, false) as Control
		var card: Button = _dock.card_for(side, KIND.SWORDSMAN if _model.ages[side] == 0 else (
				KIND.MAGIC_SWORDSMAN if _model.ages[side] == 1 else KIND.TEMPLAR))
		var option := _choice(side, 0)
		_check(meter.get("capacity") == 10 and meter.size == Vector2(376, 34)
				and meter.get_global_rect().encloses(meter.get_node(prefix + "Stock").get_global_rect())
				and not meter.get_global_rect().intersects(quiz.get_global_rect()), "ten-segment bar stays above math at %s" % resolution)
		_check(option.size == Vector2(136, 106) and board.encloses(option.get_global_rect())
				and card.is_visible_in_tree() and card.get_global_rect().position.y >= 860
				and not quiz.get_global_rect().intersects(card.get_global_rect()), "answers and the current era's summon row retain their layout")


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
