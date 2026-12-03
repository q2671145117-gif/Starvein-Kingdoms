extends Resource
## Hand-painted exposure sheet. The weapon keeps its own rigid transform around
## the fist registered on each drawing. Both teams share timing and registration.
const StrikeInk := preload("res://scripts/visuals/pilots/painted_strikes.gd")
const Clip := preload("res://scripts/combat/attack_clip.gd")
const ViewScale := preload("res://resources/visuals/battle_view_scale.tres")
const BODY := [
	preload("res://assets/art/units/swordsman/painted_motion/body_blue.png"),
	preload("res://assets/art/units/swordsman/painted_motion/body_red.png")
]
const STRIDE := [
	preload("res://assets/art/units/swordsman/painted_motion/stride_blue.png"),
	preload("res://assets/art/units/swordsman/painted_motion/stride_red.png")
]
const STRIDE_SAMPLES := 32
const BLADE := [
	preload("res://assets/art/units/swordsman/painted_motion/blade_blue.png"),
	preload("res://assets/art/units/swordsman/painted_motion/blade_red.png")
]
const KEYS: Array[float] = [0.0, 6.0, 12.0, 16.0, 18.0, 24.0, 33.0, 39.0]
const HIT_KEY := 4
const ATTACK_BODY := [0, 2, 3, 16, 17, 5, 6, 0]
# Crown landmarks in the approved strike artwork, using the same registration
# as idle. The 18 px forward reach at contact remains in the actor's silhouette.
const ATTACK_HEAD_X := {0:227.0, 2:229.1, 3:227.9, 16:200.3, 4:221.5, 17:261.4, 5:261.1, 6:201.4}
const ATTACK_LEAN := [0.0, -2.0, -6.0, -11.0, 18.0, 14.0, -2.0, 0.0]
const ATTACK_ANGLE := [0.0, -25.0, -54.0, -64.0, 43.0, 68.0, 20.0, 0.0]
const PAINT_TO_FORMAL := 1.13
const FORMAL_HEIGHT := 496.0
const CELL := 224
const DRAWING := 444.0
const GRIP_IN_BLADE := Vector2(46,221)
# Coordinates in the untrimmed drawings. The whole hilt, guard and tip retain
# the same mutual distances in every exposure, including reverse-facing attacks.
const GRIPS := [
	Vector2(326,273), Vector2(326,273), Vector2(333,236), Vector2(355,177),
	Vector2(359,193), Vector2(387,292), Vector2(332,219), Vector2(334,263),
	Vector2(320,264), Vector2(321,269), Vector2(324,258), Vector2(327,249),
	Vector2(326,251), Vector2(340,259), Vector2(333,245), Vector2(335,239),
	Vector2(327,132), Vector2(380,224), Vector2(308,214), Vector2(306,305),
	Vector2(326,271), Vector2(326,269), Vector2(326,271), Vector2(324,258), Vector2(333,245)
]
const GROUND_Y := [429,429,428,430,427,427,427,427,434,430,426,425,435,426,428,426,427,427,427,427,429,429,429,426,428]
static var _blade_mesh: ArrayMesh


static func attack_pose(progress: float, hit: float, end: float) -> float:
	return Clip.sample_frame(progress, hit, end, KEYS, HIT_KEY)


static func frame_for(action: StringName, elapsed: float, progress: float, hit: float, end: float, _stride := 0.0) -> int:
	if action == &"attack":
		return floori(attack_pose(progress, hit, end))
	return body_frame(action, elapsed, 0.0)


static func body_frame(action: StringName, elapsed: float, pose: float) -> int:
	match action:
		&"walk", &"charge":
			return stride_index(elapsed)
		&"attack":
			# One passing drawing between the held overhead pose and contact.
			if pose >= 3.48 and pose < HIT_KEY:
				return 4
			return ATTACK_BODY[clampi(floori(pose), 0, ATTACK_BODY.size() - 1)]
		&"hit":
			if elapsed < 0.095:
				return 18
			return 2 if elapsed < 0.21 else 0
		&"die":
			if elapsed < 0.09:
				return 18
			return 7 if elapsed < 0.25 else 19
		_:
			var breath := fposmod(elapsed, 2.8)
			if breath >= 2.61 and breath < 2.71:
				return 1
			if breath < 0.38 or breath >= 2.15:
				return 0
			if breath < 0.82:
				return 20
			return 21 if breath < 1.45 else 22


static func _angle_between(values: Array, phase: float) -> float:
	var i := clampi(floori(phase), 0, values.size() - 1)
	return lerpf(values[i], values[mini(i + 1, values.size() - 1)], smoothstep(0, 1, phase - i))


static func weapon_angle(action: StringName, elapsed: float, pose: float) -> float:
	match action:
		&"walk", &"charge":
			# The blade reaches forward just after the far hand (phase 0.04).
			# A small second harmonic softens the reversal on the backswing.
			var swing := TAU * (fposmod(elapsed, 1.0) - 0.10)
			return -1.0 + 2.45 * cos(swing) + 0.25 * cos(2.0 * swing)
		&"attack": return _angle_between(ATTACK_ANGLE, pose)
		&"hit": return lerpf(12.0, 0.0, smoothstep(0.06, 0.28, elapsed))
		&"die": return lerpf(7.0, 52.0, smoothstep(0.075, 0.38, elapsed))
	return 2.3 * sin(TAU * elapsed / 2.8)


static func drawing_origin(_profile: Resource, frame: int, action: StringName, _elapsed: float, scale: float, pose := 0.0) -> Vector2:
	if action in [&"walk", &"charge"]:
		# The walk atlas is registered to the same torso as neutral. Sole
		# corrections live inside its painted leg region, never on the actor.
		return -Vector2(211, 429) * scale
	if action == &"attack":
		# Keep the head on a continuous lean, including the return from the
		# fully extended cel to the rear-weighted recovery drawing.
		var head_x: float = ATTACK_HEAD_X.get(frame, 227.0)
		var lean := _angle_between(ATTACK_LEAN, pose)
		return Vector2(-211.0 + 227.0 - head_x + lean, -GROUND_Y[frame]) * scale
	return -Vector2(211.0, GROUND_Y[frame]) * scale


static func stride_index(phase: float) -> int:
	return floori(fposmod(phase, 1.0) * STRIDE_SAMPLES)


static func stride_socket(index: int) -> Vector2:
	var arm_phase := TAU * (float(index) / STRIDE_SAMPLES - 0.04)
	return Vector2(326.0 + 2.9 * cos(arm_phase), 258.0 + 2.2 * sin(arm_phase))


static func blade_transform(origin: Vector2, grip: Vector2, scale: float, degrees: float) -> Transform2D:
	var tx := Transform2D(deg_to_rad(degrees), Vector2.ONE * scale / PAINT_TO_FORMAL, 0.0, origin + grip * scale)
	tx.origin -= tx.basis_xform(GRIP_IN_BLADE)
	return tx


static func draw_actor(canvas: CanvasItem, profile: Resource, side: int, action: StringName,
		elapsed: float, progress: float, hit_ratio: float, end_ratio: float, _stride: float, tint: Color) -> bool:
	if action not in [&"idle", &"walk", &"charge", &"attack", &"hit", &"die"]:
		return false
	var pose := attack_pose(progress, hit_ratio, end_ratio) if action == &"attack" else 0.0
	var frame := body_frame(action, elapsed, pose)
	var scale: float = profile.standee_rect().size.y / FORMAL_HEIGHT * PAINT_TO_FORMAL
	var origin := drawing_origin(profile, frame, action, elapsed, scale, pose)
	var walking := action in [&"walk", &"charge"]
	var index := frame
	var region := Rect2(Vector2((index % 8) * CELL + 1, floori(index / 8.0) * CELL + 1), Vector2(222,222))
	var texture: Texture2D = STRIDE[side] if walking else BODY[side]
	canvas.draw_texture_rect_region(texture, Rect2(origin, Vector2.ONE * DRAWING * scale), region, tint)
	if _blade_mesh == null:
		_blade_mesh = _quad(BLADE[0].get_size(), Vector2.ZERO)
	var hand: Vector2 = stride_socket(index) if walking else GRIPS[frame]
	var tx := blade_transform(origin, hand, scale, weapon_angle(action, elapsed, pose))
	canvas.draw_mesh(_blade_mesh, BLADE[side], tx, tint)
	# The fingers sit in front of the hilt even on the overhead stroke. Using
	# the very same registered pixels avoids a second, drifting hand or wrist.
	var fingers := Rect2(hand - Vector2(29,23), Vector2(52,44))
	canvas.draw_texture_rect_region(texture, Rect2(origin + fingers.position * scale, fingers.size * scale),
			Rect2(region.position + fingers.position * 0.5, fingers.size * 0.5), tint)
	return true


## This hand-painted glint is emitted only for a confirmed hit. Direction comes
## from the model's event; it has no collision, callbacks or second damage clock.
static func draw_impact(canvas: CanvasItem, start: Vector2, end: Vector2, age: float,
		duration: float, _radius: float, depth_scale := 1.0, quality := 1) -> void:
	if age >= 0.0 and age < duration:
		StrikeInk.steel(canvas, start, end, age / duration, depth_scale, quality)


static func _quad(size: Vector2, offset: Vector2) -> ArrayMesh:
	var surface := []
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX] = PackedVector2Array([offset, offset + Vector2(size.x, 0), offset + size, offset + Vector2(0, size.y)])
	surface[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
	surface[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface)
	return mesh
