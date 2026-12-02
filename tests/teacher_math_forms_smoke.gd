extends "res://tests/smoke.gd"

const Settings := preload("res://scripts/settings/game_settings.gd")
const Bank := preload("res://scripts/math/question_bank.gd")
const Preset := Settings.Rules.AssistPreset
const PAGE := "res://scenes/ui/teacher_settings.tscn"


func _run() -> void:
	_test_saved_profiles()
	var settings := root.get_node("GameSettings") as Settings
	var file := FileAccess.create_temp(FileAccess.READ_WRITE)
	var path := file.get_path_absolute()
	settings.load_settings(path)
	change_scene_to_file(PAGE)
	if not await _expect_scene(PAGE):
		_finish()
		return
	for resolution in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = resolution
		for level in 3:
			_click_button("%LessonTab")
			_change_grade(level)
			_click_button("%FormsTab")
			await process_frame
			await process_frame
			_check_choices(level, resolution)
	_edit_profiles(path)
	await _expect_scene(MODE_SELECT)
	settings.load_settings(path)
	var match_rules := settings.make_match_rules()
	_check(match_rules.is_preschool() and match_rules.math_level == 2 and match_rules.question_forms == Bank.Form.EXTEND20,
		"the selected preschool draft persists the opt-in senior extension")
	_check(settings.profile_values(Preset.STANDARD).question_forms == Bank.Form.MATCH_SHAPE,
		"the standard draft keeps its independent younger-class selection")
	for profile in [Preset.PRESCHOOL, Preset.STANDARD]:
		settings.save_profiles(profile, {}, path)
		var rules := settings.make_match_rules()
		var form := Bank.Form.EXTEND20 if profile == Preset.PRESCHOOL else Bank.Form.MATCH_SHAPE
		var battle := BattleModel.new(rules)
		battle.step(rules.collection_seconds)
		_check(battle.active_questions[0].form == form and battle.active_questions[1].form == form,
			"both children's real battle questions use the active profile's saved options")
		var bank := Bank.new()
		var only_requested := true
		for sample in 20:
			only_requested = only_requested and bank.make_question(rules.math_level, rules.question_forms).form == form
		_check(only_requested, "the reloaded family restricts actual output to its selected form")
	_finish()


func _test_saved_profiles() -> void:
	var file := FileAccess.create_temp(FileAccess.READ_WRITE)
	var path := file.get_path_absolute()
	var config := ConfigFile.new()
	config.set_value("teacher", "math_level", 0)
	config.set_value("teacher", "ai_level", 2)
	config.set_value("teacher", "army_limit", 40)
	config.set_value("preschool", "math_level", 2)
	config.set_value("preschool", "question_forms", Bank.Form.ADD_FIRST)
	config.save(path)
	var settings := Settings.new()
	settings.load_settings(path)
	_check(settings.make_match_rules().question_forms == 0 and settings.profile_values(Preset.PRESCHOOL).question_forms == Bank.Form.ADD_FIRST,
		"files predating the selector use class defaults; valid partial equation masks remain intact")
	for invalid in [-1, "3", 1 << 27, Bank.Form.EXTEND20]:
		config.set_value("teacher", "question_forms", invalid)
		config.save(path)
		settings.load_settings(path)
		_check(settings.make_match_rules().question_forms == 0 and settings.make_match_rules().ai_level == 2,
			"invalid or non-age-appropriate settings safely select the current class defaults")
	config.set_value("teacher", "question_forms", Bank.Form.MATCH_SHAPE | Bank.Form.EXTEND20)
	config.save(path)
	settings.load_settings(path)
	_check(settings.make_match_rules().question_forms == Bank.Form.MATCH_SHAPE, "mixed input preserves only the age-appropriate bit")
	settings.save_settings({"math_level": 1}, path)
	_check(settings.make_match_rules().question_forms == 0 and settings.make_match_rules().army_limit == 40,
		"a grade-only settings change resets the form pool while retaining unrelated settings")
	settings.save_settings({"math_level": 2, "question_forms": Bank.Form.SUB_SECOND}, path)
	settings.load_settings(path)
	_check(settings.make_match_rules().question_forms == Bank.Form.SUB_SECOND,
		"an explicitly chosen older equation bit round-trips without enabling its siblings")
	# Former object and arithmetic comparison bits belonged to different teacher profiles.
	for previous_mask in [16384, 262144, 16384 | 262144 | Bank.Form.COMPARE]:
		config.set_value("preschool", "question_forms", previous_mask)
		config.set_value("teacher", "question_forms", previous_mask)
		config.save(path)
		settings.load_settings(path)
		for profile: int in [Preset.PRESCHOOL, Preset.STANDARD]:
			_check(settings.profile_values(profile).question_forms == (previous_mask & Bank.Form.COMPARE),
				"retired comparison templates stay unavailable when either teacher profile is restored")
	settings.free()


func _change_grade(level: int) -> void:
	var grades := current_scene.get_node("%Math") as OptionButton
	grades.select(level)
	grades.item_selected.emit(level)


func _choice(key: String) -> CheckBox:
	return current_scene.find_child("Form_" + key, true, false) as CheckBox


func _check_choices(level: int, resolution: Vector2i) -> void:
	var controls: Array[Rect2] = []
	var panel := current_scene.get_node("%FormsPanel") as Control
	var page := current_scene as Control
	var menu := Bank.menu(level)
	_check(menu.size() == [6, 7, 9][level] and current_scene._form_values().question_forms == 0
		and String(current_scene.get_node("%FormTitle").text).begins_with(["小班", "中班", "大班"][level]),
		"grade %d initially displays its own default selection at %s" % [level, resolution])
	_check(page.get_global_rect().encloses(panel.get_global_rect()) and panel.is_visible_in_tree()
		and not current_scene.get_node("%MatchPage").is_visible_in_tree(), "only the family selector is interactive on its tab")
	for option in menu:
		var box := _choice(option.key)
		if not _check(box != null and box.is_visible_in_tree() and box.button_pressed == (option.weight > 0)
			and box.text == option.label, "the class shows the correct enabled or opt-in family: " + option.key):
			continue
		var rect := box.get_global_rect()
		var displayed := root.get_final_transform() * rect
		_check(panel.get_global_rect().encloses(rect) and displayed.size.y >= 40.0 and
			not controls.any(func(other: Rect2): return rect.intersects(other)), "the full family label and touch area fit: " + option.key)
		controls.append(rect)
	_check(current_scene.get_node("%ExtensionLabel").is_visible_in_tree() == menu.any(func(entry): return entry.weight == 0),
		"the extension heading only appears for grades offering opt-in forms")


func _edit_profiles(path: String) -> void:
	_change_grade(0)
	for option in Bank.menu(0):
		if option.weight > 0 and option.key != "shape_match":
			_choice(option.key).button_pressed = false
	_choice("shape_match").button_pressed = false
	_check(_choice("shape_match").button_pressed and current_scene._form_values().question_forms == Bank.Form.MATCH_SHAPE,
		"the last allowed family cannot be disabled, so both sides always have a question")
	_choice("compare").button_pressed = true
	_check(current_scene._form_values().question_forms == (Bank.Form.COMPARE | Bank.Form.MATCH_SHAPE),
		"a teacher can add the optional junior comparison")
	_choice("compare").button_pressed = false
	current_scene.get_node("%Preschool").button_pressed = true
	_change_grade(2)
	_choice("extend20").button_pressed = true
	for option in Bank.menu(2):
		if option.weight > 0:
			_choice(option.key).button_pressed = false
	_check(current_scene._form_values().question_forms == Bank.Form.EXTEND20, "the senior extension may be explicitly used alone")
	current_scene.get_node("%Preschool").button_pressed = false
	_check(current_scene._form_values().math_level == 0 and current_scene._form_values().question_forms == Bank.Form.MATCH_SHAPE,
		"switching assistance profiles restores the first class and its draft masks")
	current_scene.get_node("%ClassDefaults").pressed.emit()
	_check(current_scene._form_values().question_forms == 0 and not _choice("compare").button_pressed,
		"resetting this class restores only its defaults and excludes optional forms")
	for option in Bank.menu(0):
		if option.weight > 0 and option.key != "shape_match":
			_choice(option.key).button_pressed = false
	current_scene.get_node("%Preschool").button_pressed = true
	_check(current_scene._form_values().question_forms == Bank.Form.EXTEND20, "one profile's reset leaves the other draft intact")
	current_scene._save(path)
