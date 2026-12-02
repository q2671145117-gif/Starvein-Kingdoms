extends "res://tests/smoke.gd"


func _run() -> void:
	create_timer(15.0).timeout.connect(_timeout)
	root.size = Vector2i(1920, 1080)
	change_scene_to_file(MAIN_MENU)
	if not await _expect_scene(MAIN_MENU):
		_finish()
		return

	var backdrop: Control = current_scene.get_node("Backdrop")
	var logo: TextureRect = current_scene.get_node("Logo")
	var start := _button("%StartButton")
	var scene_controls := backdrop.find_children("*", "Control", true, false)
	scene_controls.append(backdrop)
	for control: Control in scene_controls:
		_check(control.mouse_filter == Control.MOUSE_FILTER_IGNORE
			and control.focus_mode == Control.FOCUS_NONE, "%s leaves input to the menu" % control.name)
	_check(logo.is_visible_in_tree() and logo.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"the visible title emblem lets input through")
	_check(backdrop.get_index() < logo.get_index() and backdrop.get_index() < start.get_index(),
		"the moving scenery is behind the emblem and primary action")
	_check(start.has_focus(), "the primary action keeps keyboard focus")

	var player: AnimationPlayer = backdrop.get_node("Atmosphere")
	var animation := player.get_animation(player.current_animation)
	if not _check(player.is_playing() and animation != null and animation.loop_mode == Animation.LOOP_LINEAR,
			"the atmosphere runs its looping timeline"):
		_finish()
		return
	player.pause()
	var painting: Sprite2D = backdrop.get_node("World/Painting")
	var distant: Sprite2D = backdrop.get_node("World/FarMist")
	var near: Sprite2D = backdrop.get_node("World/NearMist")
	_check(painting.texture != distant.texture and distant.texture != near.texture,
		"the fixed scenery and both moving veils have independent art")
	player.seek(0.0, true)
	var base_transform := painting.global_transform
	var far_origin := distant.global_position
	var near_origin := near.global_position
	var lights := painting.material as ShaderMaterial
	var dawn_origin: float = lights.get_shader_parameter(&"daylight")
	player.seek(animation.length * 0.1, true)
	var far_travel := distant.global_position - far_origin
	var near_travel := near.global_position - near_origin
	_check(painting.global_transform == base_transform, "the landscape is fixed while wind passes")
	_check(far_travel.length() > 1.0 and near_travel.length() > 1.0, "both depths of mist move")
	_check((near_travel - far_travel).length() > 1.0, "the nearer mist moves relative to the far veil")
	_check(not is_equal_approx(dawn_origin, lights.get_shader_parameter(&"daylight")),
		"the painted horizon has its own changing light")

	# Compare the two poses straddling the loop boundary by one frame at 60 Hz.
	# This detects a reset teleport even when the first and last key have the same value.
	var details := backdrop.find_children("*", "Sprite2D", true, false)
	var transforms: Array[Transform2D] = []
	var alphas: Array[float] = []
	player.seek(animation.length - 1.0 / 120.0, true)
	for sprite: Sprite2D in details:
		transforms.append(sprite.global_transform)
		alphas.append(sprite.self_modulate.a)
	var before_light: float = lights.get_shader_parameter(&"daylight")
	player.seek(1.0 / 120.0, true)
	for i in details.size():
		var sprite := details[i] as Sprite2D
		var after := sprite.global_transform
		_check(after.origin.distance_to(transforms[i].origin) < 2.0
			and absf(angle_difference(after.get_rotation(), transforms[i].get_rotation())) < 0.02
			and absf(sprite.self_modulate.a - alphas[i]) < 0.02,
			"%s crosses the loop seam without a visible step" % sprite.name)
	var after_light: float = lights.get_shader_parameter(&"daylight")
	_check(absf(after_light - before_light) < 0.02, "the dawn light crosses the seam smoothly")
	player.play()

	if _click_button("%StartButton"):
		await _expect_scene(MODE_SELECT)
	_finish()
