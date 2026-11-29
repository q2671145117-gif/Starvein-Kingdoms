extends "res://tests/smoke.gd"
## Evaluate UV skinning at the same physical scale as the live 1920×1080 field.
const Motion := preload("res://scripts/visuals/pilots/swordsman_motion.gd")
const Profile := preload("res://resources/visuals/units/swordsman.tres")
const ViewScale := preload("res://resources/visuals/battle_view_scale.tres")
const Animator := preload("res://scripts/visuals/unit_animation.gd")
const FRONT_SOLE := Vector2(309, 484)
const REAR_SOLE := Vector2(142, 484)


func _run() -> void:
	var blue := Profile.standee_for(0)
	var red := Profile.standee_for(1)
	_check(blue != red and blue.get_size() == Motion.AUTHORED_SIZE and red.get_size() == blue.get_size(),
			"registered blue and red paintings have the same UV layout")
	_check(blue.resource_path.ends_with("/swordsman/formal.png") and red.resource_path.ends_with("/swordsman/formal_red.png"),
			"both sides use the approved project-original identity")
	var contact := Motion._contact_texture().get_image()
	_check(contact.get_pixel(0,0).a == 0.0 and contact.detect_alpha() == Image.ALPHA_BLEND and contact.get_used_rect().has_area(),
			"original contact texture has transparent, feathered and painted pixels")
	for name in Motion.Rig.draw_order:
		_check(name == &"torso" or Motion.Rig.regions[name].size() >= 3, "%s has a traced source region" % name)
	for curve in [Motion.Rig.grip_degrees, Motion.Rig.body_degrees, Motion.Rig.free_arm_degrees, Motion.Rig.weight_x, Motion.Rig.scarf_degrees]:
		_check(curve.size() == Motion.KEYS.size(), "each authored movement curve provides eight matching poses")

	_check(Motion.frame_for(&"attack", 0, 17/60.0, 0.3, 0.65) == 3, "windup has not entered the contact pose")
	_check(Motion.frame_for(&"attack", 0, 18/60.0, 0.3, 0.65) == 4, "pose five first reaches the contact point")
	_check(Motion.frame_for(&"attack", 0, 39/60.0, 0.3, 0.65) == 7, "recovery completes at the original boundary")
	for frame in 8:
		var bones := Motion._bones(&"attack", frame)
		var tip := Vector2(509,118)
		var grip := Vector2(360,326)
		var blade := Motion._skin_vertex(&"blade_arm", tip, bones)
		var hand := Motion._skin_vertex(&"blade_arm", grip, bones)
		_check(absf(blade.distance_to(hand) - tip.distance_to(grip)) < 0.001,
				"blade and original gripping hand retain their separation at pose %d" % (frame + 1))
		var a := Animator.actor_transform(Profile, Vector2.ZERO, 1, 1, &"attack", 0)
		var b := Animator.actor_transform(Profile, Vector2.ZERO, -1, 1, &"attack", 0)
		_check(is_equal_approx((a*hand).x, -(b*hand).x) and is_equal_approx((a*blade).y, (b*blade).y),
				"facing mirrors hand and blade together at pose %d" % (frame + 1))
	_test_gait()
	var first := Motion._mesh(&"attack", 24)
	var next := Motion._mesh(&"attack", 25)
	_check(first == Motion._mesh(&"attack", 24) and first != next, "shared poses are cached independently")
	var arrays := first.surface_get_arrays(0)
	_check(arrays[Mesh.ARRAY_INDEX].size() >= 3 and arrays[Mesh.ARRAY_TEX_UV].size() == arrays[Mesh.ARRAY_VERTEX].size(),
			"all submitted body triangles carry the painting UVs")
	var valid := true
	for p: Vector2 in arrays[Mesh.ARRAY_TEX_UV]:
		valid = valid and p.is_finite() and p.x >= 0 and p.x <= 1 and p.y >= 0 and p.y <= 1
	_check(valid, "no texture coordinate samples an adjacent sprite or an invalid source region")
	_check(Animator.standee_tint(&"die", 0.63).a == 0, "the relaxed final pose fully fades at the existing lifetime")
	_finish()


func _test_gait() -> void:
	var ratio := ViewScale.infantry_scale * Profile.standee_rect().size.y / Motion.AUTHORED_SIZE.y
	for side in 2:
		var key := &"front_thigh" if side == 0 else &"back_thigh"
		var sole := FRONT_SOLE if side == 0 else REAR_SOLE
		var offset := side * 0.5
		var first := Motion._skin_vertex(key, sole, Motion._bones(&"walk", offset))
		var drift := 0.0
		var height_change := 0.0
		for i in 301:
			var phase := offset + 0.5 * i / 300.0
			var index := Motion.frame_for(&"walk", phase, 0, 0.3, 0.65)
			var sampled := float(index) / Motion.WALK_FRAMES
			var foot := Motion._skin_vertex(key, sole, Motion._bones(&"walk", sampled))
			var delta_x := (foot.x - first.x) * ratio + (phase - offset) * Profile.gait_cycle_distance
			drift = maxf(drift, absf(delta_x))
			height_change = maxf(height_change, absf(foot.y - first.y) * ratio)
		_check(drift < 1.0 and height_change < 0.01, "foot %d remains planted during support, maximum drift %.2f px" % [side, drift])
		var lifted := Motion._skin_vertex(key, sole, Motion._bones(&"walk", offset + 0.75))
		_check((first.y - lifted.y) * ratio > 3.5, "foot %d clears the turf on its opposite support" % side)
		var return_frame := Motion.frame_for(&"walk", offset + 1.0, 0, 0.3, 0.65)
		_check(return_frame == Motion.frame_for(&"walk", offset, 0, 0.3, 0.65) and Profile.gait_cycle_distance == 56,
				"the same foot touches down again after 56 world pixels")
	var crossed := Motion._bones(&"walk", 0.5)
	_check(Motion._skin_vertex(&"back_thigh", REAR_SOLE, crossed).x > Motion._skin_vertex(&"front_thigh", FRONT_SOLE, crossed).x + 25,
			"the rear foot passes the front instead of both boots shuffling in place")
