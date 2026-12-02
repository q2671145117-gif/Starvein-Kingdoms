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
	var inscription := primary.get_node("Inscription") as Control
	var willow := primary.get_node("Inscription/Willow").get("material") as ShaderMaterial
	await create_timer(0.23).timeout
	_check(primary.has_focus() and is_equal_approx(willow.get_shader_parameter("emphasis"), 1.0),
		"initial focus lights the start ornament")
	current_scene.get_node("%TeacherButton").grab_focus()
	await create_timer(0.23).timeout
	_check(is_zero_approx(willow.get_shader_parameter("emphasis")), "moving focus releases the highlight")
	var hit_rect := primary.get_global_rect()
	var center := hit_rect.get_center()
	_mouse_button(center, true)
	await create_timer(0.12).timeout
	_check(inscription.scale.x < 0.99 and primary.get_global_rect() == hit_rect,
		"press depresses the inscription while its touch bounds stay stable")
	var outside := Vector2(12, 12)
	var cancel_drag := InputEventMouseMotion.new()
	cancel_drag.position = outside
	cancel_drag.global_position = outside
	cancel_drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(cancel_drag, true)
	_mouse_button(outside, false)
	await create_timer(0.19).timeout
	_check(inscription.scale.is_equal_approx(Vector2.ONE) and current_scene.scene_file_path == MAIN_MENU,
		"releasing outside restores the inscription without starting a match")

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
