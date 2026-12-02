extends "res://tests/smoke.gd"

const Sim = preload("res://scripts/combat/simulation.gd")
const Kind = Sim.Stats.Kind
const ARENA := "res://scenes/combat/kingdom_battle.tscn"
const TICK := 1.0 / 60.0


func _run() -> void:
	_test_preset()
	_test_tempo()
	_test_recruitment()
	_test_saving_for_auto()
	_test_computer_and_end()
	_test_reminders()
	await _test_controls()
	_finish()


func _test_preset() -> void:
	var settings := root.get_node("GameSettings")
	var original: Sim.Rules = settings.battle_rules
	var preset := Sim.Rules.new()
	preset.math_level = 2
	preset.ai_level = 2
	preset.preparation_seconds = 15
	preset.question_forms = Sim.Bank.Form.ADD_SECOND
	preset.summon_cooldown_overrides[&"priest"] = 9.0
	settings.battle_rules = preset
	var match_rules: Sim.Rules = settings.make_match_rules()
	var match_model := Sim.new(match_rules, true)
	match_model.step(match_rules.collection_seconds)
	var question := match_model.begin_question(0)
	_check(match_model.population_limit(0) == 30 and match_model.population_limit(1) == 7,
		"default human cap and hard computer cap apply independently")
	_check(question.form == Sim.Bank.Form.ADD_SECOND and question.correct <= 10 and match_model.rules.ai_level == 2
		and is_equal_approx(match_model.preparation_left, 15.0 - match_rules.collection_seconds) and match_model.cooldown_duration(Kind.PRIEST) == 9,
		"one teacher preset reaches the bank, AI, preparation and unit cooldowns")
	match_rules.summon_cooldown_overrides[&"priest"] = 2.0
	_check(preset.summon_cooldown_overrides[&"priest"] == 9.0, "per-match overrides do not mutate the teacher resource")
	settings.battle_rules = original


func _test_tempo() -> void:
	var model := Sim.new()
	_check(model.castle_hp == [300, 300] and is_equal_approx(model.preparation_left, 30), "both castles start at 300 with thirty seconds of preparation")
	for side in 2:
		_check(model.summon(side, Kind.SWORDSMAN), "both sides can recruit during preparation")
	var positions := [model.units[0].position, model.units[1].position]
	var attacks := [0]
	model.attacked.connect(func(_side, _kind, _from, _to): attacks[0] += 1)
	model.step(1.99)
	_check(model.preparation_left > 0 and model.cooldown_left(0, Kind.SWORDSMAN) > 0
		and model.units[0].position == positions[0] and model.units[1].position == positions[1] and attacks[0] == 0,
		"preparation prevents marching and enemy attacks while summon cooldown advances")
	model.step(28.01)
	_check(model.preparation_left == 0 and model.units[0].position == positions[0] and attacks[0] == 0, "the exact preparation boundary produces no premature action")
	model.step(1.0)
	var effective_speed := model.unit_types[Kind.SWORDSMAN].speed * 0.8
	var blue := model.units[0]
	var red := model.units[1]
	_check(absf(blue.position.x - positions[0].x - effective_speed) < 0.02
		and absf(positions[1].x - red.position.x - effective_speed) < 0.02, "movement scale is applied once and equally")
	blue.position = Vector2(900, 600)
	red.position = Vector2(939, 600)
	model.step(TICK)
	_check(blue.hp == blue.stats.max_hp and red.hp == red.stats.max_hp and is_equal_approx(blue.cooldown, 1.0)
		and is_equal_approx(red.cooldown, 1.0) and model.unit_types[Kind.SWORDSMAN].interval == 0.8, "windup starts both original intervals scaled exactly once")
	model.step(18 * TICK)
	_check(blue.hp == blue.stats.max_hp - 8 and red.hp == red.stats.max_hp - 8, "both swords deal the original eight damage on impact")
	model.step(59 * TICK)
	_check(blue.hp == blue.stats.max_hp - 8 and red.hp == red.stats.max_hp - 8, "second strike waits for scaled interval")
	model.step(TICK)
	_check(blue.hp == blue.stats.max_hp - 16 and red.hp == red.stats.max_hp - 16, "scaled interval permits second strike")
	model.reset()
	_check(model.unit_types[Kind.SWORDSMAN].speed == 148 and model.preparation_left == 30 and model.castle_hp == [300, 300],
		"restart preserves baseline unit data and active rules")


func _test_recruitment() -> void:
	var rules := Sim.Rules.new()
	rules.collection_seconds = 1.0
	rules.army_limit = 7 # Shield (2), swordsman (1) and two archers (2 each).
	rules.locked_unit_ids.assign([&"golem"])
	rules.summon_cooldown_overrides[&"priest"] = 12.0
	var model := Sim.new(rules)
	_check(model.crystals == [4, 4], "four starting crystals for both kingdoms")
	for round_index in 3:
		model.step(rules.collection_seconds)
		for side in 2:
			var question := model.begin_question(side)
			_check(model.answer_question(side, question.token, question.correct) == &"correct",
				"three first answers fund the recruitment test through the normal economy")
		model.step(Sim.OreCollection.RETURN_SECONDS)
	var expected := [5.0, 4.0, 8.0, 2.0, 12.0, 15.0]
	for kind in expected.size():
		_check(model.cooldown_duration(kind) == expected[kind], "cooldown comes from profile or teacher override")
	model.set_auto_enabled(0, true)
	_check(model.summon(0, Kind.KNIGHT), "manual purchase can win before the auto tick")
	model.step(TICK)
	_check(model.crystals == [7, 10] and model.units.size() == 1 and model.cooldown_left(1, Kind.KNIGHT) == 0,
		"same-kind auto purchase cannot duplicate payment or cool the other side")
	_check(not model.summon(0, Kind.KNIGHT) and model.summon(0, Kind.SWORDSMAN) and model.summon(1, Kind.KNIGHT),
		"another kind and the other side can recruit in the same frame")
	model.set_auto_kind(0, Kind.GOLEM)
	_check(model.auto_kind[0] == Kind.KNIGHT and not model.summon(0, Kind.GOLEM)
		and model.cooldown_left(0, Kind.GOLEM) == 0, "locked roster entry rejects manual purchase and auto selection")
	model.set_auto_kind(0, Kind.ARCHER)
	model.step(TICK)
	_check(model.crystals == [2, 7] and model.cooldown_left(0, Kind.ARCHER) > 0,
		"new auto selection pays for exactly one soldier during preparation")
	var time := model.match_time
	var warmup := model.preparation_left
	var left := model.cooldown_left(0, Kind.ARCHER)
	model.paused = true
	model.step(20)
	_check(model.match_time == time and model.preparation_left == warmup and model.cooldown_left(0, Kind.ARCHER) == left
		and model.crystals == [2, 7] and not model.summon(0, Kind.MAGE), "pause freezes warmup, cooldown and paid auto spawning")
	model.paused = false
	model.step(rules.collection_seconds)
	var ore := model.begin_question(0)
	model.answer_question(0, ore.token, ore.correct)
	model.step(Sim.OreCollection.RETURN_SECONDS)
	model.step(4.0)
	_check(model.crystals[0] == 1 and model.units.size() == 5, "auto recruits again after its own cooldown")
	model.step(5.0)
	_check(model.crystals[0] == 1 and model.units.size() == 5 and model.population_used(0) == 7, "weighted army limit blocks auto without consuming stock")
	model.set_auto_enabled(0, false)
	var question := model.begin_question(0)
	model.answer_question(0, question.token, question.correct)
	model.step(Sim.OreCollection.RETURN_SECONDS)
	_check(model.crystals[0] == 3 and model.auto_kind[0] == Kind.ARCHER, "disabled auto preserves savings and selected kind")
	model.reset()
	_check(model.match_time == 0.0 and model.preparation_left == 30 and model.auto_enabled == [false, false]
		and model.auto_kind == [Kind.KNIGHT, Kind.KNIGHT] and model.units.is_empty()
		and model.cooldown_left(0, Kind.KNIGHT) == 0 and model.crystals == [4, 4],
		"restart restores authored defaults, clears runtime settings and timers")
	rules.assist_preset = Sim.Rules.AssistPreset.BEGINNER
	model.reset()
	model.step(TICK)
	_check(model.auto_enabled == [false, false] and model.crystals == [4, 4] and model.units.is_empty(),
		"beginner preset leaves both human players on manual recruitment")
	rules.assist_preset = Sim.Rules.AssistPreset.CHALLENGE
	model = Sim.new(rules, true)
	_check(model.auto_enabled == [false, false], "challenge starts its human side on manual recruitment")


func _test_saving_for_auto() -> void:
	var rules := Sim.Rules.new()
	rules.collection_seconds = 1.0
	rules.preparation_seconds = 0
	var model := Sim.new(rules)
	model._gain_experience(0, rules.magic_experience, &"math")
	var priest_cost := model.unit_types[Kind.PRIEST].cost
	var mage_cost := model.unit_types[Kind.MAGE].cost
	model.crystals[0] = priest_cost + mage_cost - rules.FIRST_ANSWER_CRYSTALS
	_check(model.summon(0, Kind.MAGE), "manual purchase leaves the automatic target one delivery short")
	model.set_auto_kind(0, Kind.PRIEST)
	model.set_auto_enabled(0, true)
	model.step(rules.collection_seconds)
	_check(model.units.size() == 1 and model.crystals[0] == priest_cost - rules.FIRST_ANSWER_CRYSTALS
		and model.cooldown_left(0, Kind.PRIEST) == 0, "insufficient funds leave the priest cooldown untouched")
	var question := model.begin_question(0)
	model.answer_question(0, question.token, question.correct)
	model.step(Sim.OreCollection.RETURN_SECONDS)
	_check(model.units.size() == 2 and model.units[1].kind == Kind.PRIEST and model.crystals == [0, 4],
		"exact return-to-castle funding purchases one priest on the explicitly enabled side")
	model.step(10.0)
	_check(model.units.size() == 2 and model.crystals == [1, 5] and model.cooldown_left(0, Kind.PRIEST) == 0,
		"one passive crystal does not purchase another priest")
	question = model.begin_question(0)
	model.answer_question(0, question.token, question.correct)
	model.step(Sim.OreCollection.RETURN_SECONDS)
	_check(model.crystals[0] == 3 and model.summon(0, Kind.MAGE) and model.crystals[0] == 0,
		"a player may manually spend the full balance before an automatic target is affordable")
	model.reset()
	model.set_auto_enabled(0, true)
	model.set_auto_kind(0, Kind.CATAPULT)
	model.step(TICK)
	_check(model.units.is_empty() and model.crystals[0] == 4, "opening balance cannot fund a catapult")
	model.step(rules.collection_seconds)
	question = model.begin_question(0)
	model.answer_question(0, question.token, question.correct)
	model.step(Sim.OreCollection.RETURN_SECONDS)
	_check(model.units.size() == 1 and model.population_used(0) == 4 and model.crystals[0] == 0,
		"the auto target uses the same price and weight as a manual catapult")
	_check(not model.summon(0, Kind.CATAPULT) and model.units.size() == 1 and model.cooldown_left(0, Kind.CATAPULT) > 0,
		"manual repeat after automatic purchase cannot double-spend")



func _test_computer_and_end() -> void:
	var rules := Sim.Rules.new()
	rules.preparation_seconds = 15.0
	rules.ai_level = 2
	rules.summon_cooldown_overrides[&"knight"] = 30.0
	var model := Sim.new(rules, true)
	model.set_auto_enabled(0, true)
	model.step(5.6)
	_check(model.units.size() == 2 and model.cooldown_left(1, Kind.KNIGHT) > 29
		and model.preparation_left > 9, "computer and auto can recruit during a configured fifteen-second warmup")
	for unit in model.units:
		_check(unit.position.x < 405.1 if unit.side == 0 else unit.position.x > 1514.9, "preparation holds each army in its own open gate area")
	model.step(9.4)
	_check(model.preparation_left == 0 and model.castle_hp == [300, 300], "fifteen-second preset cannot damage either castle before release")
	var question := model.begin_question(0)
	model.castle_hp[1] = 1
	var ally := model.units[0]
	for unit in model.units.duplicate():
		if unit != ally:
			model.units.erase(unit)
	ally.position = Vector2(1675, 600)
	model.step(TICK)
	model.step(_windup_seconds(model, ally))
	var stock := model.crystals.duplicate()
	var time := model.match_time
	model.step(500)
	_check(model.winner == 0 and model.crystals == stock and model.match_time == time
		and model.answer_question(0, question.token, question.correct) == &"invalid" and not model.summon(0, Kind.SWORDSMAN),
		"actual siege victory stops rewards, cooldowns, AI and all purchases")
	for profile in model.unit_types:
		if profile.id != &"knight":
			rules.locked_unit_ids.append(profile.id)
	model = Sim.new(rules, true)
	model.step(24)
	_check(model.units.size() == 1 and model.units[0].kind == Kind.KNIGHT and model.cooldown_left(1, Kind.KNIGHT) > 11
		and model.crystals[1] == 6 - model.unit_types[Kind.KNIGHT].cost and model.hero_progress[1] == 1 and model.experience[1] == 11,
		"locked roster allows one paid shield and one ore delivery before the first ten post-preparation seconds")


func _test_reminders() -> void:
	var rules := Sim.Rules.new()
	rules.preparation_seconds = 0
	var model := Sim.new(rules)
	var messages: Array[String] = []
	model.reminder_requested.connect(func(side, words):
		if side == Sim.BLUE:
			messages.append(words))
	model.step(12.1)
	_check(messages == [Sim.RECRUIT_REMINDER] and model.reminder_left[0] > 0 and model.crystals[0] == 5, "reminder leaves the four opening crystals and first passive crystal unspent")
	model.step(5.0)
	_check(messages.size() == 1 and model.reminder_left[0] == 0, "notice throttles during sustained inactivity")
	model.summon(1, Kind.ARCHER)
	var archer := model.units[0]
	archer.position = Vector2(435, 600)
	model.step(TICK)
	model.step(_windup_seconds(model, archer))
	model.step(TICK)
	_check(messages.back() == Sim.DANGER_REMINDER and model.danger_left[0] > 0 and model.castle_hp[0] < 300, "nearby enemy and castle hit trigger a danger notice")
	var danger := model.danger_left.duplicate()
	model.paused = true
	model.step(3)
	_check(model.danger_left == danger, "danger notice clock pauses")
	model.reset()
	model.castle_hp[0] = 89
	model.step(TICK)
	_check(model.danger_left[0] > 0 and model.castle_hp[0] == 89, "low castle health triggers without an attacker")
	model.reset()
	rules.reminders_enabled = false
	model.castle_hp[0] = 89
	model.step(15)
	_check(model.danger_left[0] == 0 and model.reminder_left[0] == 0, "teacher can turn reminders off")


func _test_controls() -> void:
	var settings := root.get_node("GameSettings")
	settings.solo = false
	settings.battle_rules.assist_preset = Sim.Rules.AssistPreset.STANDARD
	settings.battle_rules.collection_seconds = 1.0
	for resolution: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		root.size = resolution
		for preset in [Sim.Rules.AssistPreset.STANDARD, Sim.Rules.AssistPreset.PRESCHOOL]:
			settings.battle_rules.assist_preset = preset
			change_scene_to_file(ARENA)
			if not await _expect_scene(ARENA):
				return
			current_scene.set_physics_process(false)
			var model: Sim = current_scene.model
			# Discard ticks during scene loading so the first paid purchase is observable.
			current_scene._restart()
			_check(current_scene.get_node("%MatchStatus").text.begins_with("备战"), "visible game shows preparation countdown")
			_check(model.auto_enabled == [false, false] and model.crystals == [4, 4]
				and model.units.is_empty(), "every teacher preset restarts with manual recruitment and intact wallets")
			for side in ["Blue", "Red"]:
				for suffix in ["AutoToggle", "AutoTarget"]:
					_check(current_scene.find_child(side + suffix, true, false) == null,
						"%s%s is absent from the actual battlefield" % [side, suffix])
			current_scene._physics_process(TICK)
			_check(model.units.is_empty() and model.crystals == [4, 4]
				and model.auto_kind == [Kind.KNIGHT, Kind.KNIGHT], "neither human buys a unit before a tap")
			current_scene._physics_process(model.rules.collection_seconds)
			var question := model.begin_question(0)
			current_scene._answer(0, question.token, question.correct)
			current_scene._physics_process(Sim.OreCollection.RETURN_SECONDS)
			_check(_click_control("BlueArcher") and _click_control("BlueSwordsman") and _click_control("RedSwordsman"),
				"each human can still make an immediate manual purchase")
			_check(model.crystals == [6 - model.unit_types[Kind.ARCHER].cost - model.unit_types[Kind.SWORDSMAN].cost,
				4 - model.unit_types[Kind.SWORDSMAN].cost] and model.units.size() == 3
				and model.auto_enabled == [false, false] and model.auto_kind == [Kind.KNIGHT, Kind.KNIGHT],
				"manual cards spend the exact cost without changing the stored target")
			for id in ["BlueArcher", "BlueSwordsman", "RedSwordsman"]:
				var card := current_scene.find_child(id, true, false) as Button
				_check(card.get_node("CardStatus").is_visible_in_tree() and card.get_node("CardStatus").text.to_int() > 0 and card.disabled, "several cards show simultaneous non-interactive cooldowns")
			var red_card := current_scene.find_child("RedKnight", true, false) as Button
			var dock: Control = current_scene.get_node("SummonDock")
			var questions: Control = current_scene.get_node("Questions")
			_check(dock.get_global_rect().encloses(red_card.get_global_rect()) and not questions.get_global_rect().intersects(red_card.get_global_rect()),
				"recruit controls remain below math area at both resolutions")
			_check(_click_control("RestartButton") and model.units.is_empty() and model.crystals == [4, 4]
				and model.auto_enabled == [false, false], "visible restart restores manual recruitment and clears purchases")


func _click_control(id: String) -> bool:
	var button := current_scene.find_child(id, true, false) as Button
	return button != null and _click_button(current_scene.get_path_to(button))
