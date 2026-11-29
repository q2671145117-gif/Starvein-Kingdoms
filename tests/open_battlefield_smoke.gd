extends "res://tests/smoke.gd"

const Settings := preload("res://scripts/settings/game_settings.gd")
const RULES := preload("res://resources/combat/battle_rules.tres")
const Sim := BattleModel
const Kind := Sim.Stats.Kind
const BATTLE := "res://scenes/combat/kingdom_battle.tscn"
const TEACHER := "res://scenes/ui/teacher_settings.tscn"
const FORMER_CENTER := Vector2(960, 590)
const TICK := 1.0 / 60.0


func _run() -> void:
	_check(not FileAccess.file_exists("res://scripts/combat/starwell.gd")
		and not FileAccess.file_exists("res://scripts/combat/starwell_view.gd"),
		"the retired model and view scripts are absent from the project")
	_test_center_rewards()
	_test_center_combat()
	_test_computer_income()
	_test_legacy_settings()
	await _test_scenes()
	_finish()


func _open_rules() -> Sim.Rules:
	var rules := RULES.duplicate() as Sim.Rules
	rules.preparation_seconds = 0
	rules.castle_defense_enabled = false
	return rules


func _property_names(object: Object) -> Array[String]:
	var names: Array[String] = []
	for property in object.get_property_list():
		names.append(String(property.name))
	return names


func _test_center_rewards() -> void:
	var model := Sim.new(_open_rules())
	var model_fields := _property_names(model)
	_check(not model_fields.any(func(field: String): return field == "well" or "spring" in field or "recapture" in field)
		and not model.has_signal(&"spring_produced"), "the battle model has no former objective state or award signal")
	_check(not _property_names(model.rules).any(func(field: String): return field.begins_with("spring_")),
		"battle rules no longer expose the retired parameters")

	var statue := model.unit_types[Kind.SWORDSMAN].duplicate() as Sim.Stats
	statue.speed = 0.0
	var blue := Sim.Unit.new(1, Sim.BLUE, Kind.SWORDSMAN, statue, FORMER_CENTER)
	var red := Sim.Unit.new(2, Sim.RED, Kind.SWORDSMAN, statue, FORMER_CENTER)
	var sources: Array[StringName] = []
	model.experience_gained.connect(func(_side, _amount, source): sources.append(source))
	model.units.append(blue)
	model.step(25.0) # More than two former payout periods with only one side in the center.
	_check(model.crystals == [4, 4] and model.experience == [4, 4],
		"standing in the former region gives neither capture points nor extra income")
	model.units.assign([red])
	model.step(25.0)
	_check(model.crystals == [4, 4] and model.experience == [10, 10],
		"changing the occupying side leaves only scheduled bilateral development experience")
	model.units.clear()
	model.step(15.0)
	_check(model.crystals == [4, 4] and model.experience == [12, 12] and sources.size() == 12
		and sources.all(func(source: StringName): return source == &"growth"),
		"an empty field has the same development clock and no delayed objective rewards")
	for side in 2:
		var question := model.begin_question(side)
		_check(model.answer_question(side, question.token, question.correct) == &"correct"
			and model.crystals[side] == 5 and model.experience[side] == 15,
			"one correct answer retains the authored reward and study experience on side %d" % side)


func _test_center_combat() -> void:
	for side in 2:
		var model := Sim.new(_open_rules())
		if not _check(model.summon(side, Kind.SWORDSMAN), "side %d can buy a normal center-crossing unit" % side):
			continue
		var unit := model.units[0]
		for tick in 850:
			model.step(TICK)
			if (unit.position.x - FORMER_CENTER.x) * (1 - 2 * side) > 110.0:
				break
		_check((unit.position.x - FORMER_CENTER.x) * (1 - 2 * side) > 110.0 and unit.moving,
			"side %d moves freely through the former central region" % side)

	var duel := Sim.new(_open_rules())
	# The production gates have the same initial y. Let the opposing swordsmen meet naturally.
	if not _check(duel.summon(Sim.BLUE, Kind.SWORDSMAN) and duel.summon(Sim.RED, Kind.SWORDSMAN),
		"the central duel starts with two paid recruits"):
		return
	var exchanges := [0, 0]
	duel.attack_impact.connect(func(unit: Sim.Unit, _sequence, hit):
		if hit and absf(unit.position.x - FORMER_CENTER.x) < 90.0:
			exchanges[unit.side] += 1)
	for tick in 850:
		duel.step(TICK)
		if exchanges == [1, 1]:
			break
	_check(exchanges == [1, 1] and duel.units.all(func(unit: Sim.Unit): return unit.hp < unit.stats.max_hp)
		and duel.castle_hp == [300, 300], "both sides acquire and damage each other in open midfield")


func _test_computer_income() -> void:
	for difficulty in 3:
		var rules := _open_rules()
		rules.ai_level = difficulty
		var model := Sim.new(rules, true)
		var purchases: Array[int] = []
		var record_purchase := func(side):
			if side == Sim.RED:
				purchases.append(model.units.back().stats.cost)
		model.recruited.connect(record_purchase)
		model.step(37.0)
		model.recruited.disconnect(record_purchase)
		var amount_spent := 0
		for cost in purchases:
			amount_spent += cost
		_check(model.population_limit(Sim.BLUE) == 60 and model.population_limit(Sim.RED) == [3, 5, 7][difficulty]
			and model.population_used(Sim.RED) <= model.population_limit(Sim.RED),
			"computer difficulty %d preserves the existing population limits" % difficulty)
		_check(not purchases.is_empty() and model.crystals[Sim.BLUE] == 4
			and model.crystals[Sim.RED] + amount_spent == 4 + [2, 4, 6][difficulty],
			"computer difficulty %d recruits with the existing base income and no residual central payout" % difficulty)


func _test_legacy_settings() -> void:
	var file := FileAccess.create_temp(FileAccess.READ_WRITE)
	var path := file.get_path_absolute()
	var config := ConfigFile.new()
	config.set_value("teacher", "assist_preset", Sim.Rules.AssistPreset.PRESCHOOL)
	config.set_value("teacher", "spring_enabled", true)
	config.set_value("teacher", "future_key", 7)
	config.set_value("teacher", "starting_crystals", 6)
	config.set_value("preschool", "spring_enabled", false)
	config.set_value("preschool", "math_level", 0)
	config.set_value("preschool", "starting_crystals", 2)
	if not _check(config.save(path) == OK, "write a teacher config from before removal"):
		return
	var settings := Settings.new()
	settings.load_settings(path)
	_check(settings.battle_rules.is_preschool() and settings.math_level == 0 and settings.starting_crystals == 2
		and settings.profile_values(Sim.Rules.AssistPreset.STANDARD).starting_crystals == 6,
		"legacy config loads both independent profiles and retains supported values")
	_check(not _property_names(settings).has("spring_enabled")
		and not settings.default_profile_values(Sim.Rules.AssistPreset.PRESCHOOL).has("spring_enabled"),
		"neither loaded settings nor defaults expose the retired option")
	_check(settings.save_settings({"math_level": 2}, path) == OK, "new settings can save over the legacy format")
	config = ConfigFile.new()
	_check(config.load(path) == OK and not config.has_section_key("teacher", "spring_enabled")
		and not config.has_section_key("preschool", "spring_enabled")
		and config.get_value("teacher", "future_key") == 7,
		"saving prunes only the retired key from both sections")
	settings.load_settings(path)
	_check(settings.math_level == 2 and settings.starting_crystals == 2
		and settings.profile_values(Sim.Rules.AssistPreset.STANDARD).starting_crystals == 6,
		"round-trip preserves the edited profile and the other profile")
	settings.free()


func _test_scenes() -> void:
	var settings := root.get_node("GameSettings") as Settings
	settings.solo = false
	if _check(change_scene_to_file(BATTLE) == OK, "load the two-player battle") and await _expect_scene(BATTLE):
		var field := current_scene.get_node("BattleView")
		_check(field.find_children("*Starwell*", "", true, false).is_empty()
			and field.find_children("*", "CollisionObject2D", true, false).is_empty(),
			"the active battlefield has no former objective visuals or collision bodies")
		_check(field.has_node("Landscape") and field.has_node("CastleDefense") and field.has_node("Figures"),
			"the normal ground, defenders and army rendering are still present")
	if _check(change_scene_to_file(TEACHER) == OK, "load the teacher page") and await _expect_scene(TEACHER):
		_check(current_scene.get_node_or_null("%Starwell") == null
			and current_scene.get_node_or_null("%Evolution") != null and current_scene.get_node_or_null("%Defense") != null,
			"the teacher page has no former objective toggle and retains evolution and defense controls")
