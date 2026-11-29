extends "res://tests/smoke.gd"
## Regress the actual source masks, the independent pilot skin and the release pose.
const Rig := preload("res://scripts/visuals/pilots/wuji_motion.gd")
const View := preload("res://scripts/visuals/wuji_sword_view.gd")
const Appearance := preload("res://resources/visuals/units/wuji_sword_immortal.tres")


func _run() -> void:
	var ink := View.INK
	var sources: Array[Texture2D] = [ink.blade, ink.crest, ink.right_cloud, ink.left_cloud,
		ink.cloud_seal, ink.engraving, ink.charge_inlays]
	var paths := {}
	for tex in sources:
		_check(tex != null and not paths.has(tex.resource_path),
				"each independent sword-art stamp resolves to its own imported painting")
		if not tex:
			continue
		paths[tex.resource_path] = true
		var image := tex.get_image()
		_check(not image.is_empty() and image.get_used_rect().size.x > 0
				and image.get_pixel(0, 0).a < 0.04, "%s keeps transparency" % tex.resource_path)
	_check(ink.ordinary_width > ink.formation_width and ink.formation_width > 0,
			"ordinary and volley blades reference independently configurable sizes")
	var inlays: Image = ink.charge_inlays.get_image()
	_check(inlays.get_size() == Vector2i(Appearance.standee_for(0).get_size())
			and Appearance.standee_charge_blades.size() == 6, "six inlays register to the unaltered right-facing illustration")
	for mark in Appearance.standee_charge_blades:
		var root_uv := Vector2(mark.x, mark.y)
		var tip_uv := Vector2(mark.z, mark.w)
		var p := Vector2i(root_uv.lerp(tip_uv, 0.45) * Vector2(inlays.get_size()))
		_check(inlays.get_pixelv(p).a > 0.55, "the painted charge mask covers the existing blade enamel")
	_check(inlays.get_pixel(243, 188).a == 0 and inlays.get_pixel(220, 436).a == 0,
			"lighting all six cannot tint the hero's face or foot")
	var blade: Image = ink.blade.get_image()
	var tip := Vector2i(ink.blade_tip_uv * Vector2(blade.get_size()))
	_check(blade.get_used_rect().grow(-2).has_point(tip) and blade.get_pixelv(tip - Vector2i(4, 0)).a > 0.4,
			"the registered tip hits the painted blade, including on a mirrored flight")

	var stats = load("res://resources/units/wuji_sword_immortal.tres")
	var hit: float = stats.attack_timing.hit_ratio
	var end: float = stats.attack_timing.follow_through_end_ratio
	_check(Rig._frame(&"attack", 0, hit - 0.00001, hit, end) < 40 + Rig.ATTACK_FRAMES
			and Rig._frame(&"attack", 0, hit, hit, end) == 40 + Rig.ATTACK_FRAMES,
			"the wrist first reaches its released pose on the authored firing point")
	_check(is_equal_approx(Rig.attack_pose(hit, hit, end), 1) and is_zero_approx(Rig.attack_pose(end, hit, end)),
			"release and recovery sample the normalised model clock")
	Rig._prepare_grid()
	var locked := true
	var joined := true
	for y in Rig.ROWS + 1:
		for x in Rig.COLS + 1:
			var idx := y * (Rig.COLS + 1) + x
			var image_point: Vector2 = Rig._uv[idx] * Rig.SOURCE
			if Rect2(202, 147, 67, 65).has_point(image_point) or image_point.y < 124 or image_point.y > 458:
				locked = locked and Rig._weights[idx].is_zero_approx()
			if image_point.distance_to(Vector2(301, 286)) < 8:
				joined = joined and Rig._weights[idx].x > 0.80
	_check(locked, "face, upper blade and foot sigil stay registered in every motion mesh")
	_check(joined and Rig._weights[18 * (Rig.COLS + 1) + 19].x > 0.55, "the existing fingertips and sleeve follow the gesture")

	var hit_mesh := Rig._mesh(Rig._frame(&"attack", 0, hit, hit, end))
	var key := Rig._frame(&"attack", 0, hit, hit, end)
	_check(hit_mesh != null and Rig._mesh(key) == hit_mesh, "both kingdoms share immutable GPU poses")
	_check(Rig._frame(&"idle", 0.00, 0, hit, end) != Rig._frame(&"idle", 0.45, 0, hit, end),
			"the hanging silk has an animated idle cycle")
	_check(Rig._frame(&"die", 0.00, 0, hit, end) != Rig._frame(&"die", 0.50, 0, hit, end)
			and Rig._frame(&"hit", 0.00, 0, hit, end) != Rig._frame(&"hit", 0.20, 0, hit, end),
			"injury and departure are separate local poses")
	_finish()
