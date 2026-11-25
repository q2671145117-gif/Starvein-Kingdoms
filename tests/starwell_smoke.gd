extends "res://tests/smoke.gd"

const Sim := preload("res://scripts/combat/simulation.gd")
const Settings := preload("res://scripts/settings/game_settings.gd")
const MATCH := "res://scenes/combat/kingdom_battle.tscn"
const TEACHER := "res://scenes/ui/teacher_settings.tscn"
const KIND := Sim.Stats.Kind
const CENTER := Sim.Starwell.CENTER
const BLUE_POINT := CENTER + Vector2(-100, 0)
const RED_POINT := CENTER + Vector2(100, 0)
const OUTSIDE := CENTER + Vector2(250, 0)
const NEUTRAL := Sim.Starwell.NEUTRAL


func _run() -> void:
	_test_first_capture()
	_test_contest_and_takeover()
	_test_death_and_match_state()
	_test_computer()
	_test_motion_and_balance()
	await _test_settings_and_layout()
	_finish()


func _rules() -> Sim.Rules:
	var rules := Sim.Rules.new()
	rules.preparation_seconds = 0.0
	return rules


func _stationary_unit(model: Sim, side: int, at: Vector2) -> Sim.Unit:
	var profile := model.unit_types[KIND.SWORDSMAN].duplicate() as Sim.Stats
	profile.speed = 0.0
	profile.damage = 0
	var unit := Sim.Unit.new(model.units.size(), side, KIND.SWORDSMAN, profile, at)
	model.units.append(unit)
	return unit


func _test_first_capture() -> void:
	for side in [Sim.BLUE, Sim.RED]:
		var model := Sim.new(_rules())
		var awards: Array[Array] = []
		model.spring_produced.connect(func(team, amount): awards.append([team, amount]))
		_check(model.well.owner == NEUTRAL and model.well.challenger == NEUTRAL and not model.well.contested,
			"starwell starts neutral")
		model.step(25.0)
		_check(model.crystals == [4, 4] and awards.is_empty(), "an empty neutral spring never pays")
		_stationary_unit(model, side, CENTER)
		_stationary_unit(model, side, BLUE_POINT)
		model.step(2.99)
		_check(model.well.owner == NEUTRAL and model.well.challenger == side and model.well.capture_elapsed > 2.9,
			"only one team advances capture up to the three-second boundary")
		model.step(0.01)
		_check(model.well.owner == side and model.well.challenger == NEUTRAL and awards.is_empty(),
			"either team can occupy the spring with no capture bonus")
		model.step(14.99)
		_check(model.crystals == [4, 4], "there is no partial payout")
		model.step(0.01)
		_check(model.crystals[side] == 5 and model.crystals[1 - side] == 4 and awards == [[side, 1]],
			"a full fifteen-second cycle pays one crystal even with two friendly soldiers")
		model.step(30.0)
		_check(model.crystals[side] == 7 and awards.size() == 3, "continuous service pays once per completed cycle")
		model.step(9.0)
		model.units.clear()
		model.step(10.0)
		_check(model.well.owner == side and model.well.income_elapsed == 0 and awards.size() == 3,
			"removing the last unit discards a partial cycle")


func _test_contest_and_takeover() -> void:
	var model := Sim.new(_rules())
	var blue := _stationary_unit(model, Sim.BLUE, BLUE_POINT)
	model.step(1.25)
	var red := _stationary_unit(model, Sim.RED, RED_POINT)
	model.step(8.0)
	_check(model.well.contested and is_equal_approx(model.well.capture_elapsed, 1.25) and model.well.owner == NEUTRAL,
		"a contest holds unfinished capture at its current progress")
	red.position = OUTSIDE
	model.step(1.74)
	_check(not model.well.contested and model.well.owner == NEUTRAL, "exclusive control resumes the saved capture")
	model.step(0.01)
	_check(model.well.owner == Sim.BLUE, "the original challenger can finish capture")

	model.step(14.0)
	red.position = RED_POINT
	model.step(21.0)
	_check(model.well.contested and model.crystals == [4, 4] and model.well.income_elapsed == 0.0,
		"contesting the owner discards the interrupted earning cycle")
	red.position = OUTSIDE
	model.step(14.99)
	_check(model.crystals == [4, 4], "leaving a contest starts a fresh income cycle")
	model.step(0.01)
	_check(model.crystals == [5, 4], "full uninterrupted income cycle pays the owner after a contest")

	model.step(9.0)
	blue.position = OUTSIDE
	model.step(20.0)
	_check(model.well.owner == Sim.BLUE and model.well.income_elapsed == 0.0 and model.crystals == [5, 4],
		"an empty spring keeps its flag and discards income progress")
	red.position = RED_POINT
	model.step(2.5)
	red.position = OUTSIDE
	model.step(1.0)
	_check(model.well.challenger == NEUTRAL and model.well.capture_elapsed == 0.0, "empty area clears an incomplete takeover")
	for attempt in 4:
		red.position = RED_POINT
		model.step(0.75)
		red.position = OUTSIDE
		model.step(0.25)
	_check(model.crystals == [5, 4] and model.well.owner == Sim.BLUE, "repeated entry cannot accumulate capture or earn a bonus")
	red.position = RED_POINT
	model.step(18.0)
	_check(model.well.owner == Sim.RED and model.crystals == [5, 5], "opponent takes the spring and earns its own full cycle")

	red.position = OUTSIDE
	blue.position = BLUE_POINT
	model.step(2.0)
	red.position = RED_POINT
	model.step(1.0)
	blue.position = OUTSIDE
	model.step(1.0)
	_check(model.well.owner == Sim.RED and model.well.challenger == NEUTRAL and model.well.capture_elapsed == 0.0,
		"when the owner clears the contest, the previous attacker's progress is discarded")


func _test_death_and_match_state() -> void:
	var rules := Sim.Rules.new()
	var model := Sim.new(rules)
	var blue := _stationary_unit(model, Sim.BLUE, BLUE_POINT)
	model.step(15.0)
	_check(model.preparation_left == 0 and model.well.owner == NEUTRAL and model.well.capture_elapsed == 0.0,
		"no capture or production runs during preparation")
	blue.position = BLUE_POINT
	model.step(2.0)
	model.paused = true
	model.step(20.0)
	_check(is_equal_approx(model.well.capture_elapsed, 2.0), "pause freezes an incomplete capture")
	model.paused = false
	model.step(1.0)
	model.step(5.0)
	model.paused = true
	model.step(20.0)
	_check(is_equal_approx(model.well.income_elapsed, 5.0) and model.crystals == [4, 4], "pause freezes the owner's income cycle")
	model.paused = false
	model.step(10.0)
	_check(model.crystals == [5, 4], "continuing resumes the frozen cycle")

	var red := _stationary_unit(model, Sim.RED, BLUE_POINT + Vector2(45, 0))
	red.stats.damage = 100
	model.step(1.0 / 60.0)
	_check(not model.units.has(blue) and model.well.challenger == Sim.RED and not model.well.contested,
		"the tick that kills the last blue occupant immediately ends the contest")
	var invalid := Sim.Starwell.new(rules)
	var occupants: Array[Sim.Unit] = [blue, null]
	invalid.advance(1.0, occupants)
	_check(invalid.challenger == NEUTRAL and invalid.capture_elapsed == 0.0, "dead and missing units do not participate")
	model.step(3.0)
	_check(model.well.owner == Sim.RED, "only the surviving side takes control")

	model.well.income_elapsed = 14.99
	model.castle_hp[Sim.BLUE] = 1
	var raider := _stationary_unit(model, Sim.RED, Vector2(250, 590))
	raider.stats.damage = 10
	model.step(1.0 / 60.0)
	_check(model.winner == Sim.RED and model.crystals == [5, 4], "a victory tick cannot award a pending payout")
	model.step(100.0)
	_check(model.crystals == [5, 4], "a finished match awards no further production")
	model.reset()
	_check(model.well.owner == NEUTRAL and model.well.capture_elapsed == 0.0 and model.well.income_elapsed == 0.0
		and model.crystals == [4, 4] and model.preparation_left == 15.0, "restart restores neutral ownership and both clocks")

	rules.spring_enabled = false
	model.reset()
	_stationary_unit(model, Sim.BLUE, CENTER)
	model.step(45.0)
	_check(model.well == null and model.crystals == [4, 4], "switching off the objective restores the original economy")


func _test_computer() -> void:
	var rules := _rules()
	rules.ai_level = 0
	var solo := Sim.new(rules, true)
	solo.step(20.1)
	if not _check(solo.units.size() == 1 and solo.units[0].side == Sim.RED, "solo opponent sends a real soldier"):
		return
	var raider := solo.units[0]
	raider.stats = raider.stats.duplicate() as Sim.Stats
	raider.stats.speed = 0.0
	raider.position = CENTER
	for profile in solo.unit_types:
		rules.locked_unit_ids.append(profile.id)
	solo.crystals[Sim.RED] = rules.crystal_limit
	solo.step(17.99)
	_check(solo.well.owner == Sim.RED and solo.crystals == [4, 10], "computer uses the same capture and first payout timing")
	solo.step(0.01)
	_check(solo.crystals == [4, 11], "the computer collects the same one crystal from the objective")
	solo.step(12.0)
	_check(solo.crystals == [4, 11], "regular capped CPU income preserves already earned strategic crystals")


func _test_motion_and_balance() -> void:
	var rules := _rules()
	rules.spring_radius = 50.0
	rules.spring_capture_seconds = 0.5
	rules.spring_income_seconds = 1.0
	rules.spring_income = 2
	var configured := Sim.new(rules)
	var scout := _stationary_unit(configured, Sim.BLUE, CENTER + Vector2(51, 0))
	configured.step(4.0)
	_check(configured.well.owner == NEUTRAL and configured.crystals == [4, 4], "capture respects the configured circular distance")
	scout.position.x -= 1.0
	configured.step(1.5)
	_check(configured.well.owner == Sim.BLUE and configured.crystals == [6, 4], "custom radius, capture, production interval and reward apply")

	var enabled := Sim.new(_rules())
	var disabled_rules := _rules()
	disabled_rules.spring_enabled = false
	var disabled := Sim.new(disabled_rules)
	for model in [enabled, disabled]:
		model.summon(Sim.BLUE, KIND.KNIGHT)
		model.summon(Sim.RED, KIND.SWORDSMAN)
		model.step(13.0)
	_check(enabled.units.size() == disabled.units.size() and enabled.castle_hp == disabled.castle_hp,
		"both sides fight normally regardless of the objective")
	for index in enabled.units.size():
		var fighter := enabled.units[index]
		_check(fighter.position == disabled.units[index].position and fighter.hp == disabled.units[index].hp,
			"spring enabled and disabled produce identical movement and direct combat")

	var held := Sim.new(_rules())
	_stationary_unit(held, Sim.BLUE, BLUE_POINT)
	for sample in 15:
		held.step(8.0)
		for side in 2:
			var question := held.begin_question(side)
			held.answer_question(side, question.token, question.correct)
	_check(held.crystals == [56, 49], "two-minute continuous occupancy adds seven versus 45 math crystals per side")
	print("Starwell economy, 120 seconds: math 45 each, continuous control +7 (15.6% of math income)")
	for enabled_flag in [false, true]:
		_test_staggered_duel(enabled_flag)


func _test_staggered_duel(enabled_flag: bool) -> void:
	var rules := Sim.Rules.new()
	rules.spring_enabled = enabled_flag
	var model := Sim.new(rules)
	var earned := [0, 0]
	var paid := [0, 0]
	var roster := [KIND.KNIGHT, KIND.ARCHER, KIND.SWORDSMAN, KIND.MAGE]
	model.spring_produced.connect(func(side, amount): earned[side] += amount)
	for second in range(120):
		for side in 2:
			if second % 8 == 0:
				var question := model.begin_question(side)
				model.answer_question(side, question.token, question.correct)
			if second >= 15 + side * 8 and second % 4 == 3:
				if model.summon(side, roster[paid[side] % roster.size()]):
					paid[side] += 1
		model.step(1.0)
		if model.winner != -1:
			break
	_check(earned[0] + earned[1] <= (6 if enabled_flag else 0), "a staggered two-minute real battle stays within the production limit")
	print("Starwell duel enabled=%s time=%.1f winner=%d crystals=%s troops purchased=%s castle HP=%s" %
		[enabled_flag, model.match_time, model.winner, earned, paid, model.castle_hp])


func _test_settings_and_layout() -> void:
	var settings := Settings.new()
	var file := FileAccess.create_temp(FileAccess.READ_WRITE)
	var path := file.get_path_absolute()
	var legacy := ConfigFile.new()
	legacy.set_value("teacher", "starting_crystals", 6)
	legacy.save(path)
	settings.load_settings(path)
	_check(settings.spring_enabled and settings.starting_crystals == 6, "legacy teacher settings default to enabled")
	_check(settings.save_settings({"spring_enabled": false}, path) == OK, "teacher can save the switch")
	settings.spring_enabled = true
	settings.load_settings(path)
	_check(not settings.spring_enabled and not settings.make_match_rules().spring_enabled, "saved switch loads into match rules")
	settings.free()

	var live_settings := root.get_node("GameSettings")
	live_settings.spring_enabled = true
	live_settings.solo = false
	change_scene_to_file(TEACHER)
	if not await _expect_scene(TEACHER):
		return
	var toggle := current_scene.get_node("%Starwell") as CheckButton
	_check(toggle.button_pressed and _click_button("%Starwell") and not toggle.button_pressed, "teacher switch is clickable and defaults on")
	for resolution in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = resolution
		await process_frame
		var save_button := current_scene.get_node("%Save") as Button
		_check(current_scene.get_global_rect().encloses(toggle.get_global_rect())
			and not toggle.get_global_rect().intersects(save_button.get_global_rect()), "teacher switch fits at %s" % str(resolution))

	change_scene_to_file(MATCH)
	if not await _expect_scene(MATCH):
		return
	var view := current_scene.get_node("BattleView/Starwell") as Node2D
	var battlefield := current_scene.get_node("BattleView") as Control
	var figures := current_scene.get_node("BattleView/Figures") as Node2D
	var questions := current_scene.get_node("Questions") as Control
	for resolution in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = resolution
		await process_frame
		_check(view.visible and view.get_index() < figures.get_index()
			and battlefield.get_global_rect().has_point(CENTER)
			and not battlefield.get_global_rect().intersects(questions.get_global_rect()), "objective is below the soldiers and outside the quiz at %s" % str(resolution))
	live_settings.spring_enabled = false
	live_settings.solo = true
	change_scene_to_file(MATCH)
	if not await _expect_scene(MATCH):
		return
	_check(current_scene.model.solo and current_scene.model.well == null
		and not current_scene.get_node("BattleView/Starwell").visible, "disabled solo match has no objective view or state")
