extends "res://tests/smoke.gd"
## Regress the actual art defect found in review: the crescent, hand, shaft
## and tassel must remain one rigid, undistorted painted foreground island.
const Animator = preload("res://scripts/visuals/unit_animation.gd")
const Mage = preload("res://scripts/visuals/pilots/mage_motion.gd")
const MageProfile = preload("res://resources/visuals/units/mage.tres")


func _run() -> void:
	var original: Image = MageProfile.standee_for(0).get_image()
	var staff := Mage.INK.held_staff.get_image()
	var garment := Mage.INK.garment.get_image()
	_check(original.get_size() == staff.get_size() and original.get_size() == garment.get_size(), "both registered layers use the original canvas")
	for point: Vector2i in [Vector2i(358,26), Vector2i(357,88), Vector2i(312,242), Vector2i(290,290), Vector2i(267,367), Vector2i(247,464)]:
		var ink := original.get_pixelv(point)
		_check(ink.a > 0.96 and ink.is_equal_approx(staff.get_pixelv(point)) and garment.get_pixelv(point).a == 0.0, "registered staff/hand retains original pixel at %s" % point)
	for point: Vector2i in [Vector2i(184,223), Vector2i(134,493), Vector2i(197,495), Vector2i(223,320)]:
		_check(original.get_pixelv(point).is_equal_approx(garment.get_pixelv(point)) and staff.get_pixelv(point).a == 0.0, "facial/cloth/foot pixel keeps original color and plane at %s" % point)

	# Check the actual atlas texels at both ends of the weapon. The source gem
	# and tassel travel as one rigid painting through every authored cast key.
	var cast_image: Image = Mage.PLATES[Mage.Pose.CAST].get_image()
	var keys := {0: 2.0, 3: -7.0, 6: -9.0, 9: 54.0, 11: 61.0, 13: 45.0, 17: 2.0}
	var tassel_offset := Vector2(247, 464) - Mage.INK.crystal_center
	for frame: int in keys:
		var tip: Vector2 = Mage.CRYSTAL_TIPS[Mage.Pose.CAST][frame]
		var tassel := tip + tassel_offset.rotated(deg_to_rad(keys[frame]))
		var cell := Mage.region_for(frame)
		_check(_matches_source(cast_image, cell, tip, original.get_pixel(357, 88)), "painted crystal is at the VFX socket in cast frame %d" % frame)
		_check(_matches_source(cast_image, cell, tassel, original.get_pixel(247, 464)), "original tassel remains a rigid crest-to-tip distance in cast frame %d" % frame)

	var hit := 0.28
	var end := 0.58
	_check(Mage._pose(&"attack", 0, hit - 0.00001, hit, end).y < Mage.CONTACT_FRAME, "windup cannot display the contact frame early")
	_check(Mage._pose(&"attack", 0, hit, hit, end).y == Mage.CONTACT_FRAME, "actual damage releases the forward exposure")
	var rest := Mage.staff_anchor(MageProfile, &"attack", 0, 0, hit, end)
	var forward := Mage.staff_anchor(MageProfile, &"attack", 0, hit, hit, end)
	_check(forward.x > rest.x + 7.0 and Mage.staff_anchor(MageProfile, &"attack", 0, end, hit, end).is_equal_approx(rest), "crescent reaches forward on contact and returns to the resting socket")
	for pose in Mage.PLATES.size():
		var sheet: Texture2D = Mage.PLATES[pose]
		var last_frame: int = Mage.CRYSTAL_TIPS[pose].size() - 1
		var cell := Mage.region_for(last_frame)
		_check(Rect2i(Vector2i.ZERO, Vector2i(sheet.get_size())).encloses(cell), "clip %d includes the last registered exposure" % pose)
	_check(Mage._pose(&"walk", 0, 0, hit, end) == Mage._pose(&"walk", 1.0, 0, hit, end), "walk wraps on the travelled-distance cycle")
	_check(Mage._pose(&"die", 0, 0, hit, end).y == 0 and Mage._pose(&"die", Mage.DEPARTURE, 0, hit, end).y == 8, "kneeling exit uses the battle departure clock")

	var foot := Vector2(610, 320)
	var blue := Animator.actor_transform(MageProfile, foot, 1, 1.0, &"attack", 0)
	var red := Animator.actor_transform(MageProfile, foot, -1, 1.0, &"attack", 0)
	var blue_tip := blue * forward - foot
	var red_tip := red * forward - foot
	_check(is_equal_approx(blue_tip.x, -red_tip.x) and is_equal_approx(blue_tip.y, red_tip.y), "blue and red sockets mirror around the same registered footing")
	var walk_image: Image = Mage.PLATES[Mage.Pose.WALK].get_image()
	for frame in Mage.CRYSTAL_TIPS[Mage.Pose.WALK].size():
		var cell := Mage.region_for(frame)
		var lowest := -1
		# Cut the tassel out of the measurement; only the boot zone is selected.
		for y in range(227, 249):
			for x in range(49, 138):
				if walk_image.get_pixelv(cell.position + Vector2i(x, y)).a > 0.5:
					lowest = y
					break
		_check(lowest == 240, "shoe contact stays on the same floor in walk drawing %d" % frame)
	_finish()


func _matches_source(sheet: Image, cell: Rect2i, registered: Vector2, source: Color) -> bool:
	var local := Vector2i(((registered - Mage.SOURCE_ORIGIN) * Mage.PIXELS_PER_SOURCE_PIXEL).round())
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var pixel := cell.position + local + Vector2i(dx, dy)
			if cell.has_point(pixel):
				var ink := sheet.get_pixelv(pixel)
				if ink.a > 0.88 and Vector3(ink.r - source.r, ink.g - source.g, ink.b - source.b).length() < 0.16:
					return true
	return false
