extends "res://tests/smoke.gd"

const Sim := preload("res://scripts/combat/simulation.gd")
const Settings := preload("res://scripts/settings/game_settings.gd")
const AGE := Sim.Rules.Age
const KIND := Sim.Stats.Kind
const MATCH := "res://scenes/combat/kingdom_battle.tscn"
const TEACHER := "res://scenes/ui/teacher_settings.tscn"
const TICK := 1.0 / 60.0


func _run() -> void:
	_test_math_and_ages()
	_test_defeats()
	_test_computer()
	_test_teacher_file()
	await _test_ui()
	_finish()


func _correct(model: Sim, side: int) -> void:
	model.step(model.rules.collection_seconds)
	var question := model.begin_question(side)
	model.answer_question(side, question.token, question.correct)
	model.step(Sim.OreCollection.RETURN_SECONDS)


func _wrong_answer(question: Dictionary) -> int:
	return question.answers[(question.answers.find(question.correct) + 1) % 3]


func _correct_after_retry(model: Sim, side: int) -> void:
	model.step(model.rules.collection_seconds)
	var question := model.begin_question(side)
	model.answer_question(side, question.token, _wrong_answer(question))
	model.step(5.0)
	model.answer_question(side, question.token, question.correct)
	model.step(Sim.OreCollection.RETURN_SECONDS)


func _test_math_and_ages() -> void:
	var rules := Sim.Rules.new()
	rules.preparation_seconds = 120 # Corrections and first answers alone fund these threshold checks.
	var model := Sim.new(rules)
	var advancements: Array[Array] = []
	model.age_advanced.connect(func(side, from, to): advancements.append([side, from, to]))
	_check(model.experience == [0, 0] and model.ages == [AGE.KNIGHT, AGE.KNIGHT], "independent armies start with no XP in the knight age")
	for kind in [KIND.SWORDSMAN, KIND.KNIGHT, KIND.ARCHER]:
		_check(model.is_unlocked(0, kind) and model.is_unlocked(1, kind), "original knight-age units remain available")
	for kind in [KIND.MAGE, KIND.PRIEST, KIND.GOLEM]:
		_check(not model.summon(0, kind) and model.cooldown_left(0, kind) == 0.0 and model.crystals[0] == 4,
			"an age lock leaves the roster, wallet and cooldown untouched")
	model.set_auto_kind(0, KIND.MAGE)
	_check(model.auto_kind[0] == KIND.KNIGHT, "auto target selection rejects a locked age")
	model.step(rules.collection_seconds)
	var q := model.begin_question(0)
	_check(model.answer_question(0, q.token, q.correct) == &"correct"
		and model.answer_question(0, q.token, q.correct) == &"invalid"
		and model.crystals == [4, 4] and model.experience == [0, 0] and model.hero_progress == [0, 0],
		"answering closes the ore before any reward is credited")
	model.step(Sim.OreCollection.RETURN_SECONDS)
	_check(model.crystals == [6, 4] and model.experience == [10, 0] and model.hero_progress == [1, 0],
		"the first correct cargo grants its three rewards at the castle")
	_correct_after_retry(model, Sim.BLUE)
	_check(model.crystals == [7, 4] and model.experience == [15, 0] and model.hero_progress == [1, 0],
		"one corrected delivery grants exactly one crystal and five XP")
	for trial in 5:
		_correct(model, Sim.BLUE)
	_check(model.experience[0] == 65 and model.ages[0] == AGE.KNIGHT and model.crystals[0] == 10
		and model.hero_progress[0] == 6, "six first-correct deliveries unlock a hero before the magic-age threshold")
	var original_health := [210, 242]
	model.castle_hp.assign(original_health)
	_correct_after_retry(model, Sim.BLUE)
	_check(model.experience == [70, 0] and model.ages == [AGE.MAGIC, AGE.KNIGHT]
		and model.crystals == [10, 4] and model.castle_hp == original_health and model.units.is_empty(),
		"the threshold upgrades immediately without spending resources or healing, spawning or upgrading the opponent")
	_check(advancements == [[0, AGE.KNIGHT, AGE.MAGIC]], "magic age emits one transition")
	for kind in [KIND.MAGE, KIND.PRIEST, KIND.GOLEM]:
		_check(model.is_unlocked(0, kind) and not model.is_unlocked(1, kind), "magic-tier unlocks are local to the advancing army")
	model.set_auto_kind(0, KIND.MAGE)
	model.set_auto_enabled(0, true)
	model.step(TICK)
	_check(model.units.size() == 1 and model.units[0].kind == KIND.MAGE and model.crystals[0] == 7,
		"automatic recruitment uses a newly unlocked unit and pays three crystals")
	model.set_auto_enabled(0, false)
	_check(not model.is_unlocked(0, KIND.TEMPLAR), "legendary recruits wait for their gate")
	model._gain_experience(0, 78, &"math") # The successful mage summon contributed one XP.
	_check(model.experience[0] == 149 and model.ages[0] == AGE.MAGIC, "legendary age waits for its full threshold")
	model._gain_experience(0, 1, &"combat")
	_check(model.experience[0] == 150 and model.ages[0] == AGE.LEGENDARY
		and advancements.back() == [0, AGE.MAGIC, AGE.LEGENDARY] and model.units.size() == 1
		and model.castle_hp == original_health and model.crystals == [7, 4], "legendary age advances existing units without healing or free rewards")
	_check(model.is_unlocked(0, KIND.TEMPLAR) and not model.is_unlocked(0, KIND.GOLEM), "the third roster replaces the second at 150 XP")
	model._gain_experience(0, 1, &"combat")
	_check(advancements.size() == 2 and model.units.size() == 1, "further XP cannot replay upgrades or spawn units")
	model._gain_experience(1, 153, &"math")
	_check(model.ages[1] == AGE.LEGENDARY and advancements == [
		[0, AGE.KNIGHT, AGE.MAGIC], [0, AGE.MAGIC, AGE.LEGENDARY], [1, AGE.KNIGHT, AGE.MAGIC], [1, AGE.MAGIC, AGE.LEGENDARY]],
		"a multi-threshold grant emits each crossed era exactly once in order")

	model.reset()
	model.step(rules.collection_seconds)
	q = model.begin_question(0)
	var wrong := _wrong_answer(q)
	model.answer_question(0, q.token, wrong)
	model.step(5.0)
	_check(model.answer_question(0, q.token, wrong) == &"missed"
		and model.experience == [0, 0] and model.crystals == [4, 4] and model.ages == [AGE.KNIGHT, AGE.KNIGHT],
		"two misses award nothing and restart restores initial age and balance")
	model._gain_experience(0, 150, &"math")
	_check(advancements.size() == 6, "after restart an army can earn a fresh transition")
	model.winner = 0
	model._gain_experience(1, 10, &"study")
	_check(model.experience == [150, 0] and model.begin_question(1).is_empty(), "settlement stops experience and question rewards")

	rules.evolution_enabled = false
	model.reset()
	for kind in model.unit_types.size():
		var starting_kind := model.unit_types[kind].minimum_age == AGE.KNIGHT
		_check(model.is_unlocked(0, kind) == starting_kind and model.is_unlocked(1, kind) == starting_kind,
			"disabling evolution keeps only the starting kingdom roster available")
	model._gain_experience(0, 150, &"math")
	_check(model.experience == [150, 0] and model.ages == [AGE.KNIGHT, AGE.KNIGHT]
		and advancements.size() == 6, "classic mode has no transitions even when tracking XP")


func _place_unit(model: Sim, side: int, kind: int, at: Vector2) -> Sim.Unit:
	var profile := model.unit_types[kind].duplicate() as Sim.Stats
	profile.speed = 0.0
	var unit := Sim.Unit.new(model.units.size(), side, kind, profile, at)
	model.units.append(unit)
	return unit


func _test_defeats() -> void:
	var rules := Sim.Rules.new()
	rules.preparation_seconds = 0.0
	var model := Sim.new(rules)
	var events: Array[Array] = []
	model.experience_gained.connect(func(side, amount, source): events.append([side, amount, source]))
	var archer := _place_unit(model, Sim.BLUE, KIND.ARCHER, Vector2(790, 550))
	_place_unit(model, Sim.BLUE, KIND.ARCHER, Vector2(790, 645))
	var ordinary := _place_unit(model, Sim.RED, KIND.SWORDSMAN, Vector2(895, 590))
	ordinary.hp = 15.0
	model.step(TICK)
	_check(ordinary.hp == 15 and events.is_empty(), "two bows starting together grant no defeat XP during their windup")
	model.step(_windup_seconds(model, archer))
	_check(not model.units.has(ordinary) and model.experience == [1, 0] and events == [[0, 1, &"combat"]],
		"two simultaneous attackers share one victim reward for their kingdom")
	var heavy := _place_unit(model, Sim.RED, KIND.GOLEM, Vector2(895, 590))
	heavy.hp = 13.0
	model.step(2.0)
	_check(not model.units.has(heavy) and model.experience == [3, 0] and events.back() == [0, 2, &"combat"],
		"the rock troll's heavy class awards two XP")
	var overridden := _place_unit(model, Sim.RED, KIND.GOLEM, Vector2(895, 590))
	overridden.stats.defeat_experience = 4
	overridden.hp = 13.0
	model.step(2.0)
	_check(model.experience == [7, 0] and model.crystals == [4, 4], "per-unit XP override applies without awarding crystals")
	var healer := _place_unit(model, Sim.BLUE, KIND.PRIEST, Vector2(830, 570))
	healer.cooldown = 0
	model.units[0].hp = 3.0
	model.step(2.0)
	_check(model.units[0].hp > 3.0 and model.experience == [7, 0] and events.size() == 3, "healing and later ticks grant no extra defeat rewards")
	model.reset()
	_check(model.experience == [0, 0] and events.size() == 3, "clearing units during a restart never grants XP")


func _test_computer() -> void:
	var rules := Sim.Rules.new()
	rules.ai_level = 2
	rules.ai_study_seconds.z = 1.0
	rules.preparation_seconds = 120.0
	var model := Sim.new(rules, true)
	for profile in model.unit_types:
		if profile.id != &"mage":
			rules.locked_unit_ids.append(profile.id)
	var cycle := rules.collection_seconds + rules.ai_study_seconds.z + Sim.OreCollection.RETURN_SECONDS
	model.step(7.0 * cycle - TICK)
	_check(model.experience == [0, 60] and model.ages[1] == AGE.KNIGHT
		and model.units.is_empty() and model.cooldown_left(1, KIND.MAGE) == 0,
		"computer waits for its seventh delivery to unlock the magic roster")
	model.paused = true
	model.step(20.0)
	_check(model.experience == [0, 60], "pause freezes the pending delivery")
	model.paused = false
	model.step(TICK)
	_check(model.experience == [0, 70] and model.ages[1] == AGE.MAGIC, "the seventh deposit levels the CPU independently")
	var stock := model.crystals[1]
	# The next hard AI decision falls before the next ore can reach the castle.
	model.step(2.6)
	_check(model.units.size() == 1 and model.units[0].kind == KIND.MAGE
		and model.cooldown_left(1, KIND.MAGE) > 0.0 and model.crystals[1] == stock - model.unit_types[KIND.MAGE].cost,
		"CPU pays for the magic unit and starts its original cooldown on unlock")
	model.winner = 0
	model.step(20.0)
	_check(model.experience[1] == 71 and model.units.size() == 1, "settlement freezes CPU studies and recruitment")
	model.reset()
	model.step(0.99)
	_check(model.experience == [0, 0] and model.ages == [AGE.KNIGHT, AGE.KNIGHT], "reset clears the computer study timer")


func _test_teacher_file() -> void:
	var file := FileAccess.create_temp(FileAccess.READ_WRITE)
	var path := file.get_path_absolute()
	var config := ConfigFile.new()
	config.set_value("teacher", "starting_crystals", 6)
	config.set_value("teacher", "preparation_seconds", 45)
	config.save(path)
	var settings := Settings.new()
	settings.load_settings(path)
	_check(settings.evolution_enabled and settings.preparation_seconds == 45
		and Sim.new(settings.make_match_rules()).crystals == [4, 4],
		"legacy files enable evolution by default, keep warmup and ignore retired starting-stock overrides")
	_check(settings.save_settings({"evolution_enabled": false}, path) == OK, "teacher can save classic mode")
	settings.evolution_enabled = true
	settings.load_settings(path)
	_check(not settings.make_match_rules().evolution_enabled and settings.preparation_seconds == 45
		and Sim.new(settings.make_match_rules()).crystals == [4, 4], "classic mode and teacher warmup persist independently of the economy")
	settings.free()


func _test_ui() -> void:
	var settings := root.get_node("GameSettings")
	settings.evolution_enabled = true
	settings.solo = false
	change_scene_to_file(TEACHER)
	if not await _expect_scene(TEACHER):
		return
	_check(_click_button("%MatchTab"), "match rules open on the match settings tab")
	_check(_click_button("%Evolution") and not current_scene.get_node("%Evolution").button_pressed, "the teacher can toggle age progression")
	change_scene_to_file(MATCH)
	if not await _expect_scene(MATCH):
		return
	var model: Sim = current_scene.model
	var card := current_scene.find_child("BlueMage", true, false) as Button
	var readout := current_scene.get_node("%BlueExperience") as Control
	var red_readout := current_scene.get_node("%RedExperience") as Control
	var quiz := current_scene.get_node("Questions") as Control
	for resolution in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = resolution
		await process_frame
		_check(readout.is_visible_in_tree() and red_readout.is_visible_in_tree()
			and current_scene.get_global_rect().encloses(readout.get_global_rect())
			and not readout.get_global_rect().intersects(quiz.get_global_rect())
			and not red_readout.get_global_rect().intersects(quiz.get_global_rect()), "progress readouts fit at %s" % str(resolution))
	current_scene.set_physics_process(false)
	model.step(model.rules.collection_seconds)
	current_scene._refresh(0.0)
	var magic_tab := current_scene.find_child("BlueEra1", true, false) as Button
	_check(not card.is_visible_in_tree() and magic_tab == null and "70" in readout.text, "locked era is explained by the read-only XP meter")
	var points: Array[Vector2] = []
	for side in 2:
		var question := model.active_questions[side]
		var slot: int = question.answers.find(question.correct)
		var button: Button = current_scene.panels[side].get_node("Choice%d" % slot)
		points.append(button.get_global_transform_with_canvas() * (button.size * 0.5))
	for pressed: bool in [true, false]:
		for side in 2:
			_touch(side, points[side], pressed)
	_check(model.hero_progress == [0, 0] and model.experience == [0, 0], "simultaneous answers leave both cargos in transit")
	current_scene._physics_process(Sim.OreCollection.RETURN_SECONDS)
	_check(model.experience == [10, 10] and model.crystals == [6, 6] and model.hero_progress == [1, 1], "simultaneous touches grant XP and crystals once for each player")
	model._gain_experience(0, 60, &"combat")
	current_scene._refresh(0.0)
	await process_frame
	await physics_frame
	await process_frame
	_check(not current_scene.find_child("BlueKnight", true, false).is_visible_in_tree() and current_scene.find_child("RedKnight", true, false).is_visible_in_tree(), "each kingdom shows its own age roster")
	_check(card.is_visible_in_tree() and not card.disabled and model.ages == [AGE.MAGIC, AGE.KNIGHT], "the newly unlocked page shows a recruitable mage")
	change_scene_to_file(TEACHER)
	await _expect_scene(TEACHER)
