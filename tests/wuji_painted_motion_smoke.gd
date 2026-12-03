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
	_check(Rig.frame_for(&"attack", 0, hit - 0.00001, hit, end) == 5
			and Rig.frame_for(&"attack", 0, hit, hit, end) == 6,
			"the sword command extends on the actual release tick")
	_check(Rig.frame_for(&"attack", 0, end, hit, end) == 0, "the hand returns to the neutral key by recovery")
	var sheet := Rig.GESTURES.get_image()
	var direction := Rig.region_for(6)
	var gather := Rig.region_for(5)
	_check(sheet.get_region(Rect2i(direction)).get_data() != sheet.get_region(Rect2i(gather)).get_data(),
			"anticipation and release are distinct full body drawings on the same canvas")
	var seen := {}
	for index in 12:
		var ink_cell := sheet.get_region(Rect2i(Rig.region_for(index)))
		_check(not ink_cell.get_used_rect().has_point(Vector2i.ZERO)
				and Rect2i(Vector2i.ONE, ink_cell.get_size() - Vector2i(2,2)).encloses(ink_cell.get_used_rect())
				and ink_cell.get_used_rect().has_area(),
				"key %d retains a complete clear-edged figure" % index)
		seen[ink_cell.get_data().hex_encode().sha256_text()] = true
	_check(seen.size()==12, "all twelve whole poses have independently painted pixels")
	_check(Rig.frame_for(&"idle", 0.0, 0, hit, end) != Rig.frame_for(&"idle", 0.55, 0, hit, end),
			"hair and sleeves have distinct floating exposures")
	_check(Rig.frame_for(&"die", 0.0, 0, hit, end) != Rig.frame_for(&"die", 0.50, 0, hit, end)
			and Rig.frame_for(&"hit", 0.0, 0, hit, end) != Rig.frame_for(&"hit", 0.20, 0, hit, end),
			"injury and departure have distinct local drawings")
	_finish()
