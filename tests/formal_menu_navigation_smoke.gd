extends "res://tests/smoke.gd"

const TEACHER := "res://scenes/ui/teacher_settings.tscn"


func _run() -> void:
	create_timer(20.0).timeout.connect(_timeout)
	root.size = Vector2i(1920, 1080)
	change_scene_to_file(MAIN_MENU)
	if not await _expect_scene(MAIN_MENU):
		_finish()
		return

	var primary := _button("%StartButton")
	var selected := primary.get_theme_stylebox("normal")
	_check(primary.get_theme_stylebox("hover") == selected, "focus paints the selected start frame")
	current_scene.get_node("%TeacherButton").grab_focus()
	_check(primary.get_theme_stylebox("normal") != selected, "moving focus restores the start frame")

	await _visit_teacher_from(MAIN_MENU)
	if _click_button("%StartButton") and await _expect_scene(MODE_SELECT):
		var solo := _button("%PlayButton")
		var duel := _button("%DuelButton")
		_check(solo.has_focus() and solo.accessibility_name == "单人对战"
			and duel.accessibility_name == "双人对战", "mode names and initial focus")
		_key(KEY_RIGHT)
		await process_frame
		_check(duel.has_focus(), "right arrow focuses local duel")
		await _visit_teacher_from(MODE_SELECT)
	_finish()


func _visit_teacher_from(origin_scene: String) -> void:
	if _click_button("%TeacherButton") and await _expect_scene(TEACHER):
		if _click_button("%Cancel"):
			await _expect_scene(origin_scene)
