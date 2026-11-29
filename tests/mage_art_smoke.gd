extends "res://tests/smoke.gd"
## Regress the actual art defect found in review: the crescent, hand, shaft
## and tassel must remain one rigid, undistorted painted foreground island.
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

	var straight := true
	var socket := true
	var grip_offset := Vector2(247,464) - Mage.INK.crystal_center
	var rect: Rect2 = MageProfile.standee_rect()
	for frame in Mage.CAST_END + 1:
		var pose := Vector2i(1, frame)
		var transform := Mage._staff_pose(Mage._joints(pose))
		straight = straight and is_equal_approx((transform * Vector2(247,464)).distance_to(transform * Mage.INK.crystal_center), grip_offset.length()) and is_equal_approx(transform.determinant(), 1.0)
		var progress := 0.28 * frame / Mage.CONTACT_FRAME if frame <= Mage.CONTACT_FRAME else 0.28 + 0.30 * (frame - Mage.CONTACT_FRAME) / (Mage.CAST_END - Mage.CONTACT_FRAME)
		var expected := rect.position + (transform * Mage.INK.crystal_center) * rect.size / Mage.INK.canvas_size
		socket = socket and Mage.staff_anchor(MageProfile, &"attack", 0, progress, 0.28, 0.58).is_equal_approx(expected)
	_check(straight, "every cast pose keeps the unscaled crest-to-tassel length")
	_check(socket, "charge and projectile socket stay on the painted crystal throughout the cast")
	var rest := Mage.staff_anchor(MageProfile, &"attack", 0, 0, 0.28, 0.58)
	var forward := Mage.staff_anchor(MageProfile, &"attack", 0, 0.28, 0.28, 0.58)
	_check(forward.x > rest.x + 7.0 and Mage.staff_anchor(MageProfile, &"attack", 0, 0.58, 0.28, 0.58).is_equal_approx(rest), "crescent tips forward into contact and returns to its original rest anchor")
	var leftstep := Mage._mesh(Vector2i(2,5))
	var rightstep := Mage._mesh(Vector2i(2,15))
	_check(leftstep == Mage._mesh(Vector2i(2,5)) and leftstep != rightstep, "both teams share the same cached immutable poses; opposite strides are distinct")
	var first = leftstep.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var second = rightstep.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var rear_foot := 34 * Mage.POINTS_X + 9
	var near_foot := 34 * Mage.POINTS_X + 14
	_check(first[rear_foot].x > second[rear_foot].x + 20 and first[near_foot].x < second[near_foot].x - 20, "the two painted boots actually pass in opposite directions")
	_finish()
