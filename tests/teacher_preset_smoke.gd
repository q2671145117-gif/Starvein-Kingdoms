extends SceneTree

const Settings := preload("res://scripts/settings/game_settings.gd")
const Simulation := preload("res://scripts/combat/simulation.gd")
const Preset := Settings.Rules.AssistPreset
const TEACHER := "res://scenes/ui/teacher_settings.tscn"
const MENU := "res://scenes/ui/mode_select.tscn"
const MATCH := "res://scenes/combat/kingdom_battle.tscn"

var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_profiles()
	_test_legacy_assistance()
	_test_computer_recruitment()
	_test_collection_settings()
	await _test_teacher_page()
	print("Teacher presets: %d passed, %d failed" % [_passed, _failed])
	# The final fixture leaves a live battle. Remove it before draining the mixer
	# so a last physics tick cannot start another sound during teardown.
	unload_current_scene()
	await process_frame
	await root.get_node("AudioManager").drain()
	quit(int(_failed > 0))


func _test_profiles() -> void:
	var file := FileAccess.create_temp(FileAccess.READ_WRITE)
	var path := file.get_path_absolute()
	var legacy := ConfigFile.new()
	legacy.set_value("teacher", "math_level", 0)
	legacy.set_value("teacher", "ai_level", 2)
	legacy.set_value("teacher", "preparation_seconds", 45)
	legacy.set_value("teacher", "starting_crystals", 7)
	legacy.set_value("teacher", "correct_answer_reward", 5)
	legacy.set_value("preschool", "starting_crystals", 9)
	legacy.set_value("preschool", "correct_answer_reward", 3)
	legacy.set_value("teacher", "castle_defense_enabled", false)
	for section in ["teacher", "preschool"]:
		legacy.set_value(section, "voice_enabled", true)
		legacy.set_value(section, "auto_summon_default", true)
	legacy.set_value("audio", "voice_volume", 0.45)
	legacy.set_value("teacher", "unrelated_value", "keep")
	_check(legacy.save(path) == OK, "legacy fixture saved")
	var settings := Settings.new()
	settings.load_settings(path)
	var rules := settings.make_match_rules()
	_check(not rules.is_preschool() and not rules.guide_enabled
		and not rules.show_teaching_stats, "legacy config starts in standard mode")
	_check(rules.math_level == 0 and rules.ai_level == 2 and rules.preparation_seconds == 45.0
		and rules.army_limit == 30 and not rules.castle_defense_enabled, "legacy non-economic preferences load with the default population limit")
	var legacy_match := Simulation.new(rules)
	_check(legacy_match.auto_enabled == [false, false], "old enabled flags cannot start human recruitment")
	_check(is_equal_approx(settings.audio_preferences().volumes[&"Voice"], 0.45),
		"the independent voice audio bus retains its mix setting")
	legacy_match.step(rules.collection_seconds)
	var original_answer := legacy_match.begin_question(0)
	_check(not original_answer.is_empty() and legacy_match.crystals == [4, 4]
		and legacy_match.answer_question(0, original_answer.token, original_answer.correct) == &"correct"
		and legacy_match.crystals == [4, 4], "retired teacher starting stock does not override the opening wallet or prepay a transport")
	legacy_match.step(Simulation.OreCollection.RETURN_SECONDS)
	_check(legacy_match.crystals == [6, 4], "legacy teacher reward values cannot override the castle delivery")
	_check(is_equal_approx(rules.first_error_lock_seconds, 5.0)
		and is_equal_approx(rules.answer_reveal_seconds, 1.2), "legacy settings inherit safe timing defaults")
	var preschool := settings.profile_values(Preset.PRESCHOOL)
	_check(not preschool.has("voice_enabled") and not preschool.has("auto_summon_default")
		and preschool.guide_enabled and not preschool.show_teaching_stats, "preschool keeps its guidance settings only")
	_check(settings.save_profiles(Preset.PRESCHOOL, {
		Preset.PRESCHOOL: {"first_error_lock_seconds": 2.5, "answer_reveal_seconds": 3.0,
			"math_level": 2, "show_teaching_stats": true, "army_limit": 20},
	}, path) == OK, "custom preschool profile saves")
	var reloaded := Settings.new()
	reloaded.load_settings(path)
	rules = reloaded.make_match_rules()
	_check(rules.is_preschool() and rules.guide_enabled and rules.show_teaching_stats
		and rules.math_level == 2 and rules.army_limit == 20 and rules.first_error_lock_seconds == 2.5 and rules.answer_reveal_seconds == 3.0,
		"preschool selection and custom timing survive reload")
	_check(reloaded.save_profiles(Preset.STANDARD, {Preset.STANDARD: {"auto_summon_default": true, "voice_enabled": true, "army_limit": 36}}, path) == OK,
		"teacher can return to standard and edit its population limit even with legacy input")
	rules = reloaded.make_match_rules()
	_check(not rules.is_preschool() and rules.math_level == 0 and rules.ai_level == 2
		and rules.army_limit == 36 and rules.preparation_seconds == 45 and not rules.castle_defense_enabled,
		"returning to standard preserves its own preferences")
	_check(reloaded.profile_values(Preset.PRESCHOOL).answer_reveal_seconds == 3.0
		and reloaded.profile_values(Preset.PRESCHOOL).army_limit == 20,
		"editing standard leaves preschool customization intact")
	legacy = ConfigFile.new()
	legacy.load(path)
	_check(legacy.get_value("teacher", "unrelated_value") == "keep", "saving preserves unrelated configuration keys")
	for section in ["teacher", "preschool"]:
		_check(not legacy.has_section_key(section, "auto_summon_default") and not legacy.has_section_key(section, "voice_enabled"),
			"retired settings are discarded on save in " + section)
		_check(not legacy.has_section_key(section, "starting_crystals") and not legacy.has_section_key(section, "correct_answer_reward"),
			"retired V1 economy overrides are dropped when saving the " + section + " profile")
	legacy.set_value("teacher", "first_error_lock_seconds", NAN)
	legacy.set_value("teacher", "answer_reveal_seconds", INF)
	legacy.save(path)
	reloaded.load_settings(path)
	rules = reloaded.make_match_rules()
	_check(rules.first_error_lock_seconds == 5.0 and is_equal_approx(rules.answer_reveal_seconds, 1.2),
		"nonfinite settings fall back to defaults")
	rules.first_error_lock_seconds = -1.0
	rules.answer_reveal_seconds = 90.0
	_check(rules.first_error_lock_seconds == 0.0 and rules.answer_reveal_seconds == 5.0,
		"direct rule values clamp to playable timing ranges")
	rules.first_error_lock_seconds = INF
	rules.answer_reveal_seconds = NAN
	_check(rules.first_error_lock_seconds == 5.0 and is_equal_approx(rules.answer_reveal_seconds, 1.2),
		"direct rule values also reject nonfinite input")
	_check(Preset.BEGINNER == 0 and Preset.STANDARD == 1 and Preset.CHALLENGE == 2 and Preset.PRESCHOOL == 3,
		"persisted preset ids remain stable")
	settings.free()
	reloaded.free()


func _test_legacy_assistance() -> void:
	for preset in [Preset.BEGINNER, Preset.CHALLENGE]:
		var file := FileAccess.create_temp(FileAccess.READ_WRITE)
		var path := file.get_path_absolute()
		var legacy := ConfigFile.new()
		legacy.set_value("teacher", "math_level", 0)
		legacy.set_value("teacher", "auto_summon_default", true)
		_check(legacy.save(path) == OK, "legacy teacher config has no preset marker")
		var settings := Settings.new()
		settings.battle_rules.assist_preset = preset
		settings.load_settings(path)
		_check(settings.battle_rules.assist_preset == preset and settings.math_level == 0
			and Simulation.new(settings.make_match_rules()).auto_enabled == [false, false],
			"legacy preset retains its math level and both players start manually")
		_check(settings.save_settings({"army_limit": 34}, path) == OK and settings.battle_rules.assist_preset == preset,
			"saving unrelated preferences keeps the existing legacy preset")
		_check(settings.save_profiles(Preset.PRESCHOOL, {}, path) == OK and settings.battle_rules.is_preschool()
			and Simulation.new(settings.make_match_rules()).auto_enabled == [false, false],
			"the preschool profile also starts both players manually")
		var reloaded := Settings.new()
		reloaded.load_settings(path)
		_check(reloaded.battle_rules.is_preschool() and reloaded.save_profiles(Preset.STANDARD, {}, path) == OK
			and reloaded.battle_rules.assist_preset == preset and reloaded.make_match_rules().army_limit == 34,
			"leaving preschool after reload restores the legacy preset and population limit")
		settings.free()
		reloaded.free()


func _test_computer_recruitment() -> void:
	for level in 3:
		var rules: Settings.Rules = Settings.DEFAULT_RULES.duplicate(true)
		rules.preparation_seconds = 0
		rules.assist_preset = Preset.PRESCHOOL
		var solo := Simulation.new(rules, true, level)
		for tick in 180:
			solo.step(0.25)
		_check(solo.teaching_summary(Simulation.RED).summoned > 0
			and solo.teaching_summary(Simulation.BLUE).summoned == 0 and solo.auto_enabled == [false, false],
			"computer difficulty %d recruits on its own while the human waits for input" % level)


func _test_collection_settings() -> void:
	var file := FileAccess.create_temp(FileAccess.READ_WRITE)
	var path := file.get_path_absolute()
	var settings := Settings.new()
	settings.load_settings(path)
	_check(settings.make_match_rules().collection_seconds == 5.0
		and settings.profile_values(Preset.PRESCHOOL).collection_seconds == 5.0,
		"both profiles and V2 files without the collection field inherit five seconds")
	_check(settings.save_profiles(Preset.PRESCHOOL, {
		Preset.PRESCHOOL: {"collection_seconds": 8.0}, Preset.STANDARD: {"collection_seconds": 7.5},
	}, path) == OK, "save distinct collection intervals")
	var loaded := Settings.new()
	loaded.load_settings(path)
	_check(loaded.make_match_rules().collection_seconds == 8.0
		and loaded.profile_values(Preset.STANDARD).collection_seconds == 7.5,
		"both the preset and custom interval survive loading")
	for pair in [[0.0, 1.0], [300.0, 120.0], [NAN, 5.0], [INF, 5.0], ["oops", 5.0]]:
		var config := ConfigFile.new()
		config.load(path)
		config.set_value("preschool", "collection_seconds", pair[0])
		config.save(path)
		loaded.load_settings(path)
		_check(loaded.make_match_rules().collection_seconds == pair[1]
			and loaded.profile_values(Preset.STANDARD).collection_seconds == 7.5,
			"out-of-range or invalid collection data is contained within its teacher profile")
	settings.free()
	loaded.free()


func _test_teacher_page() -> void:
	var file := FileAccess.create_temp(FileAccess.READ_WRITE)
	var path := file.get_path_absolute()
	var settings := root.get_node("GameSettings") as Settings
	settings.load_settings(path)
	if not await _open(TEACHER):
		return
	var math := current_scene.get_node("%Math") as OptionButton
	_check(math.item_count == 3 and math.get_item_text(0) == "小班"
		and math.get_item_text(1) == "中班" and math.get_item_text(2) == "大班", "class labels use the existing difficulty slots")
	var economy := current_scene.get_node("%Economy") as Label
	_check(economy.text == "开局 4 · 首答正确 +2" and current_scene.get_node_or_null("%Stock") == null
		and current_scene.get_node_or_null("%Income") == null, "fixed economy is visible and has no obsolete editable control")
	var population := current_scene.get_node("%Population") as OptionButton
	var custom := current_scene.get_node("%CustomPopulation") as SpinBox
	var options: Array[int] = []
	for index in population.item_count:
		options.append(population.get_item_id(index))
	_check(options == [20, 30, 40, 121] and population.get_item_text(3) == "自定义"
		and population.get_selected_id() == 30 and not custom.visible, "teacher starts at thirty and offers three presets plus a custom limit")
	population.select(3)
	population.item_selected.emit(3)
	custom.value = 36
	_check(custom.visible and custom.min_value == 1 and custom.max_value == 120, "custom population reveals the bounded input")
	var collection := current_scene.get_node("%Collection") as OptionButton
	var custom_collection := current_scene.get_node("%CustomCollection") as SpinBox
	var collection_options: Array[int] = []
	for index in collection.item_count:
		collection_options.append(collection.get_item_id(index))
	_check(collection_options == [5, 8, 10, 121] and collection.get_selected_id() == 5 and not custom_collection.visible,
		"teacher collection choices default to five seconds")
	collection.select(collection.get_item_index(121))
	collection.item_selected.emit(collection.selected)
	custom_collection.value = 6.5
	_check(custom_collection.visible and custom_collection.min_value == 1 and custom_collection.max_value == 120
		and current_scene._form_values().collection_seconds == 6.5, "a custom fractional collection period is accepted")
	for resolution in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = resolution
		await process_frame
		var canvas := (current_scene as Control).get_global_rect()
		var tabs := {
			"LessonTab": ["Math", "Hints", "Preschool", "WrongLock", "Reveal", "Guide", "TeachingStats"],
			"MatchTab": ["AI", "Population", "CustomPopulation", "Collection", "CustomCollection", "Economy",
				"Evolution", "Preparation", "Defense", "CombatTextMode"],
		}
		for tab: String in tabs:
			var button := current_scene.get_node("%" + tab) as Button
			button.button_pressed = true
			button.pressed.emit()
			await process_frame
			var controls: Array[Rect2] = []
			for id: String in tabs[tab] + ["LessonTab", "FormsTab", "MatchTab", "Save", "Cancel", "Defaults"]:
				var control := current_scene.get_node("%" + id) as Control
				var bounds := control.get_global_rect()
				var touchable := control is BaseButton or control is SpinBox
				_check(control.is_visible_in_tree() and canvas.encloses(bounds) and (not touchable or bounds.size.y >= 60)
					and not controls.any(func(rect: Rect2): return rect.intersects(bounds)),
					"%s is visible and fits without overlap at %s" % [id, resolution])
				controls.append(bounds)
	current_scene.get_node("%LessonTab").button_pressed = true
	current_scene.get_node("%LessonTab").pressed.emit()
	_check(current_scene.get_node_or_null("%Voice") == null and current_scene.get_node_or_null("%AutoDefault") == null,
		"neither retired option exists on the teacher page")
	var preschool := current_scene.get_node("%Preschool") as CheckButton
	var guide := current_scene.get_node("%Guide") as CheckButton
	var stats := current_scene.get_node("%TeachingStats") as CheckButton
	var lock := current_scene.get_node("%WrongLock") as SpinBox
	var reveal := current_scene.get_node("%Reveal") as SpinBox
	math.select(0)
	lock.value = 7.0
	preschool.button_pressed = true
	_check(guide.button_pressed and is_equal_approx(reveal.value, 1.2)
		and population.get_selected_id() == 30 and not custom.visible,
		"switching presets fills pediatric controls with their own defaults")
	_check(collection.get_selected_id() == 5 and not custom_collection.visible, "standard custom interval does not spill into preschool")
	collection.select(collection.get_item_index(8))
	collection.item_selected.emit(collection.selected)
	lock.value = 2.5
	reveal.value = 3.5
	stats.button_pressed = true
	preschool.button_pressed = false
	_check(not stats.button_pressed and lock.value == 7.0 and math.selected == 0
		and population.get_selected_id() == 121 and custom.value == 36,
		"switching back preserves edits in the standard draft")
	_check(custom_collection.visible and custom_collection.value == 6.5, "standard custom collection draft restored")
	current_scene.get_node("%Defaults").pressed.emit()
	_check(collection.get_selected_id() == 5 and not custom_collection.visible, "restore defaults returns collection to five seconds")
	_check(lock.value == 5.0 and math.selected == 1 and not guide.button_pressed
		and population.get_selected_id() == 30 and not custom.visible, "restore applies to the current profile")
	preschool.button_pressed = true
	_check(stats.button_pressed and lock.value == 2.5 and reveal.value == 3.5 and collection.get_selected_id() == 8,
		"restoring standard leaves edits in the preschool draft intact")
	current_scene.get_node("%Cancel").pressed.emit()
	await process_frame
	_check(not settings.make_match_rules().is_preschool(), "cancelling discards draft preset selection")
	if not await _open(TEACHER):
		return
	current_scene.get_node("%Preschool").button_pressed = true
	current_scene.get_node("%WrongLock").value = 2.5
	current_scene.get_node("%Reveal").value = 3.5
	current_scene.get_node("%TeachingStats").button_pressed = true
	population = current_scene.get_node("%Population")
	population.select(population.get_item_index(40))
	population.item_selected.emit(population.selected)
	collection = current_scene.get_node("%Collection")
	collection.select(collection.get_item_index(10))
	collection.item_selected.emit(collection.selected)
	current_scene._save(path)
	if not await _expect_scene(MENU):
		return
	current_scene.get_node("%DuelButton").pressed.emit()
	if not await _expect_scene(MATCH):
		return
	current_scene.set_physics_process(false)
	var model: Simulation = current_scene.model
	_check(model.rules.is_preschool() and model.rules.guide_enabled and model.rules.show_teaching_stats
		and model.auto_enabled == [false, false] and model.population_limit(0) == 40 and model.population_limit(1) == 40,
		"teacher's saved preset applies on entering real local match")
	_check(model.rules.collection_seconds == 10.0, "selected collection period reaches the real battle scene")
	model.set_auto_enabled(Simulation.BLUE, true)
	_check(model.auto_enabled == [true, false], "explicit runtime automation remains available to existing callers")
	current_scene.get_node("%RestartButton").pressed.emit()
	_check(model.rules.is_preschool() and model.auto_enabled == [false, false]
		and is_equal_approx(model.rules.first_error_lock_seconds, 2.5)
		and is_equal_approx(model.rules.answer_reveal_seconds, 3.5)
		and model.rules.collection_seconds == 10.0 and model.crystals == [4, 4] and model.population_limit(0) == 40 and model.population_limit(1) == 40, "restarting restores the saved preset and selected durations")
	model.step(10.0 - 1.0 / 60.0)
	_check(model.active_questions[0].is_empty() and model.active_questions[1].is_empty(),
		"neither kingdom receives a question before the teacher's saved interval")
	model.step(1.0 / 60.0)
	_check(not model.active_questions[0].is_empty() and not model.active_questions[1].is_empty(),
		"both kingdoms can answer when the teacher's ten seconds have elapsed")


func _open(path: String) -> bool:
	if not _check(change_scene_to_file(path) == OK, "load " + path):
		return false
	return await _expect_scene(path)


func _expect_scene(path: String) -> bool:
	var deadline := Time.get_ticks_msec() + 1500
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if current_scene and current_scene.scene_file_path == path:
			return true
	return _check(false, "open " + path)


func _check(condition: bool, message: String) -> bool:
	if condition:
		_passed += 1
	else:
		_failed += 1
		push_error(message)
	return condition
