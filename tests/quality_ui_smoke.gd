extends "res://tests/smoke.gd"

const ARENA := "res://scenes/combat/kingdom_battle.tscn"
const TEACHER := "res://scenes/ui/teacher_settings.tscn"


func _run() -> void:
	var settings := root.get_node("GameSettings")
	settings.solo = false
	for resolution: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		root.size = resolution
		change_scene_to_file(TEACHER)
		if await _expect_scene(TEACHER):
			await _teacher_layout()
		change_scene_to_file(ARENA)
		if await _expect_scene(ARENA):
			_answer_skins()
	_finish()


func _teacher_layout() -> void:
	var panel := current_scene.get_node("%FormsPanel") as Control
	var reset := current_scene.get_node("%ClassDefaults") as Button
	var math := current_scene.get_node("%Math") as OptionButton
	for grade in 3:
		_click_button("%LessonTab")
		math.select(grade)
		math.item_selected.emit(grade)
		_click_button("%FormsTab")
		await process_frame
		await process_frame
		var box := panel.get_global_rect()
		_check(current_scene.get_global_rect().encloses(box) and box.end.y < current_scene.get_node("%Save").global_position.y
				and box.encloses(reset.get_global_rect()), "all controls fit above the footer in grade %d" % grade)
		var extras := current_scene.get_node("%ExtendedForms")
		var form := extras.get_child(0) as CheckBox
		form.button_pressed = true
		_click_button("%ClassDefaults")
		_check(not (extras.get_child(0) as CheckBox).button_pressed, "touch can restore the default class options")
		_click_button("%MatchTab")
		var field := current_scene.get_node("%CombatTextMode") as OptionButton
		_check(field.is_visible_in_tree() and not panel.is_visible_in_tree()
				and current_scene.get_global_rect().encloses(field.get_global_rect()),
				"match settings have a dedicated touch area on their own page")


func _answer_skins() -> void:
	var scene = current_scene
	scene.set_physics_process(false)
	scene._physics_process(scene.model.rules.collection_seconds)
	var panel = scene.panels[0]
	var q: Dictionary = scene.model.active_questions[0]
	var correct: int = q.answers.find(q.correct)
	var wrong: int = (correct + 1) % 3
	var chosen := panel.get_node("Choice%d" % wrong) as Button
	var key := panel.get_node("Choice%d" % correct) as Button
	for state in [&"normal", &"pressed", &"disabled", &"correct", &"retry"]:
		var skin := key.get_theme_stylebox(state, &"QuizAnswer") as StyleBoxTexture
		_check(skin != null and skin.texture != null and skin.texture_margin_left >= 16
				and skin.texture_margin_top >= 16, "answer %s has protected nine-slice corners" % state)
	chosen.pressed.emit()
	_check(chosen.disabled and chosen.get_theme_stylebox("disabled") == chosen.get_theme_stylebox("retry", &"QuizAnswer")
			and chosen.get_node("CorrectMark").state == &"retry_ready", "a real first mistake gets the retry skin and symbol")
	scene._physics_process(scene.model.question_lock_left(0) + 0.01)
	_check(not chosen.disabled and not chosen.has_theme_stylebox_override("disabled"), "retry unlock clears the old answer highlight")
	key.pressed.emit()
	_check(key.disabled and panel.collection_state() == &"returning" and scene.model.crystals[0] == 4
			and key.get_node("CorrectMark").state == &"correct_choice"
			and key.get_theme_stylebox("disabled") == key.get_theme_stylebox("correct", &"QuizAnswer"),
			"a correct retry highlights its exact card while its resource is still in transit")
	for which in ["BlueHealth", "RedHealth", "BlueXPBar", "RedXPBar"]:
		var meter := scene.get_node("%" + which) as ProgressBar
		var kind := ["BlueHealth", "RedHealth", "BlueXPBar", "RedXPBar"].find(which)
		_check(meter.get_script() == preload("res://scripts/ui/components/kingdom_gauge.gd")
				and meter.get("meter_kind") == mini(kind, 2),
				which + " uses its matching formal track, fill and frame")
