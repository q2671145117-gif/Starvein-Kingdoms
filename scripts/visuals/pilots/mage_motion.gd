extends Resource
## Texture skin for the single right-facing crescent mage painting (429×520).
## Paired joints use the painted shoulder, grip, hips and ankles. The atlas and
## its alpha are untouched; positions are only inputs to the canvas renderer.
const INK := preload("res://resources/visuals/pilots/crescent_mage_ink.tres")
const POINTS_X := 31
const POINTS_Y := 37
const CONTACT_FRAME := 16
const CAST_END := 30
const LOOP_FRAMES := 20
const DEPARTURE := 0.63

# Each static mesh is shared by all units displaying that pose on either side.
# No per-frame skeleton nodes, texture reads, generated animation frames or combat timers.
static var _poses: Dictionary[int, ArrayMesh] = {}
static var _staff_card: ArrayMesh
static var _rest := PackedVector2Array()
static var _uv := PackedVector2Array()
static var _triangles := PackedInt32Array()
static var _weights_one := PackedVector4Array()
static var _weights_two := PackedVector4Array()

static func _body_state(action: StringName, elapsed: float, progress: float, hit: float, end: float) -> Vector2i:
	match action:
		&"attack", &"cast":
			var sample := clampf(progress / maxf(hit, 0.001), 0.0, 1.0) * CONTACT_FRAME
			if progress > hit:
				sample = CONTACT_FRAME + clampf((progress - hit) / maxf(0.001, end - hit), 0.0, 1.0) * (CAST_END - CONTACT_FRAME)
			return Vector2i(1, roundi(sample))
		&"walk", &"charge":
			return Vector2i(2, floori(fposmod(elapsed, 1.0) * LOOP_FRAMES))
		&"hit":
			return Vector2i(3, roundi(clampf(elapsed / 0.28, 0, 1) * 10))
		&"die":
			return Vector2i(4, roundi(clampf(elapsed / DEPARTURE, 0, 1) * 15))
	return Vector2i(0, floori(fposmod(elapsed, 2.6) / 2.6 * LOOP_FRAMES))


# Components are staff arm rotation, wrist rotation, head tilt and open arm rotation.
# Positive staff rotation sweeps the crescent forwards from the same painted hand.
static func _joints(state: Vector2i) -> Vector4:
	var frame := state.y
	var wave := sin(TAU * float(frame) / LOOP_FRAMES)
	match state.x:
		1:
			if frame <= CONTACT_FRAME:
				var u := frame / float(CONTACT_FRAME)
				var gather := smoothstep(0.0, 0.54, u)
				var thrust := smoothstep(0.54, 0.88, u)
				return Vector4(-13, -7, -2.0, 14) * gather + Vector4(25, 24, 3.8, -23) * thrust
			var settle := 1.0 - smoothstep(CONTACT_FRAME, CAST_END, frame)
			return Vector4(12, 17, 1.8, -9) * settle
		2:
			return Vector4(2.4, -1.2, -0.6, -5) * wave
		3:
			var recoil := (1.0 - smoothstep(0.0, 1.0, frame / 10.0))
			return Vector4(-8, -5, -4, 10) * recoil
		4:
			var sink := smoothstep(0.0, 0.86, frame / 15.0)
			return Vector4(9, 3, 4, -7) * sink
	return Vector4(1.2, -0.7, -0.45, -2.6) * wave


static func _around(pivot: Vector2, degrees: float) -> Transform2D:
	var t := Transform2D(deg_to_rad(degrees), Vector2.ZERO)
	t.origin = pivot - t.basis_xform(pivot)
	return t


static func _staff_pose(joints: Vector4) -> Transform2D:
	return _around(INK.staff_shoulder, joints.x) * _around(INK.holding_hand, joints.y)


# Rigid islands are authored in original portrait coordinates. The gold-studded
# crescent, orbit and all staff ornaments turn together, with a flexible sleeve
# at the elbow. Warm points in transparent gaps keep the edges anti-aliased.
static func _build_topology() -> void:
	if not _rest.is_empty():
		return
	for y_index in POINTS_Y:
		for x_index in POINTS_X:
			var uv := Vector2(float(x_index) / (POINTS_X - 1), float(y_index) / (POINTS_Y - 1))
			var p := uv * INK.canvas_size
			# Sleeve weight blends out at its shoulder seam. The whole painted
			# staff and its gripping hand are a separate rigid front layer.
			var elbow := smoothstep(221, 273, p.x) * smoothstep(276, 294, p.y) * (1.0 - smoothstep(349, 365, p.y))
			var head := 1.0 - smoothstep(246, 294, p.y)
			var open_arm := smoothstep(289, 334, p.y) * (1.0 - smoothstep(376, 410, p.y)) * (1.0 - smoothstep(111, 157, p.x))
			var leg := smoothstep(416, 437, p.y)
			var far_leg := leg * (1.0 - smoothstep(158, 175, p.x))
			var near_leg := leg * smoothstep(158, 175, p.x)
			var knee := smoothstep(447, 488, p.y)
			var loose_hair := smoothstep(230, 370, p.y) * (1.0 - smoothstep(68, 141, p.x))
			_rest.append(p)
			_uv.append(uv)
			_weights_one.append(Vector4(elbow, head, open_arm, loose_hair))
			_weights_two.append(Vector4(far_leg, near_leg, knee, 1.0 - smoothstep(340, 427, p.y)))
			if y_index > 0 and x_index > 0:
				var i := y_index * POINTS_X + x_index
				_triangles.append_array(PackedInt32Array([i - POINTS_X - 1, i, i - 1, i - POINTS_X - 1, i - POINTS_X, i]))


static func _mesh(state: Vector2i) -> ArrayMesh:
	var key := state.x * 64 + state.y
	if _poses.has(key):
		return _poses[key]
	_build_topology()
	var joints := _joints(state)
	var elbow := _around(INK.staff_shoulder, joints.x)
	var head := _around(INK.neck, joints.z)
	var open_arm := _around(INK.free_shoulder, joints.w)
	var phase := TAU * state.y / LOOP_FRAMES
	var walk := state.x == 2
	var idle := state.x == 0
	var breath := -2.1 * sin(phase) if idle else 0.0
	var hair_shift := sin(phase - 0.65) * 3.0 if walk or idle else joints.x * 0.19
	var vertices := PackedVector2Array()
	vertices.resize(_rest.size())
	for i in _rest.size():
		var p := _rest[i]
		var a := _weights_one[i]
		var b := _weights_two[i]
		var shift := (elbow * p - p) * a.x + (head * p - p) * a.y + (open_arm * p - p) * a.z
		shift.x += a.w * hair_shift
		# Footfall uses opposite hip phases with a raised sole on the swing
		# half. The locked shoes keep their shape; knees flex under the hem.
		if walk and (b.x + b.y) > 0.0:
			var stride := sin(phase)
			var follow := sin(phase - 0.52)
			var swing := cos(phase)
			shift.x += lerpf(7.0 * follow, 15.0 * stride, b.z) * (b.x - b.y)
			shift.y -= 6.5 * b.z * (b.x * maxf(0, swing) + b.y * maxf(0, -swing))
		shift.y += breath * b.w * (1.0 - a.x)
		vertices[i] = p + shift
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_INDEX] = _triangles
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_poses[key] = mesh
	return mesh


static func _rigid_staff() -> ArrayMesh:
	if not _staff_card:
		var surface := []
		surface.resize(Mesh.ARRAY_MAX)
		surface[Mesh.ARRAY_VERTEX] = PackedVector2Array([Vector2.ZERO, Vector2(INK.canvas_size.x, 0), INK.canvas_size, Vector2(0, INK.canvas_size.y)])
		surface[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
		surface[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
		_staff_card = ArrayMesh.new()
		_staff_card.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface)
	return _staff_card


static func staff_anchor(profile: Resource, action: StringName, elapsed: float,
		progress: float, hit_ratio: float, end_ratio: float) -> Vector2:
	if INK.canvas_size.x <= 0 or INK.canvas_size.y <= 0:
		return profile.weapon_anchor
	var state := _body_state(action, elapsed, progress, hit_ratio, end_ratio)
	var rect: Rect2 = profile.standee_rect()
	return rect.position + (_staff_pose(_joints(state)) * INK.crystal_center) * rect.size / INK.canvas_size


static func _stamp(canvas: CanvasItem, tex: Texture2D, center: Vector2,
		width: float, opacity: float, height_factor := 1.0) -> void:
	if not tex or opacity <= 0.0 or width <= 0.0:
		return
	var size := Vector2(width, width * tex.get_height() / tex.get_width() * height_factor)
	canvas.draw_texture_rect(tex, Rect2(center - size * 0.5, size), false, Color(1, 1, 1, clampf(opacity, 0, 1)))


static func draw_actor(canvas: CanvasItem, profile: Resource, side: int, action: StringName,
		elapsed: float, progress: float, hit_ratio: float, end_ratio: float, _stride: float,
		tint: Color) -> bool:
	var tex: Texture2D = profile.standee_for(side)
	if not tex or not INK.garment or not INK.held_staff:
		return false
	if tex.get_size() != INK.canvas_size or INK.garment.get_size() != INK.canvas_size or INK.held_staff.get_size() != INK.canvas_size:
		return false
	var rect: Rect2 = profile.standee_rect()
	var size := rect.size / INK.canvas_size
	var fit := Transform2D(Vector2(size.x, 0), Vector2(0, size.y), rect.position)
	var state := _body_state(action, elapsed, progress, hit_ratio, end_ratio)
	canvas.draw_mesh(_mesh(state), INK.garment, fit, tint)
	canvas.draw_mesh(_rigid_staff(), INK.held_staff, fit * _staff_pose(_joints(state)), tint)
	if action == &"attack" and progress < hit_ratio:
		var windup := clampf(progress / hit_ratio, 0, 1)
		var spark := smoothstep(0.12, 0.61, windup) * (1.0 - smoothstep(0.62, 0.87, windup))
		var core := rect.position + (_staff_pose(_joints(state)) * INK.crystal_center) * size
		if spark > 0.0:
			_stamp(canvas, INK.crescent, core, 4.0 + 12.0 * spark, 0.87 * spark)
			_stamp(canvas, INK.prism, core, 4.0 + 5.0 * spark, spark)
	elif action == &"die":
		var fade := clampf(elapsed / DEPARTURE, 0, 1)
		var opacity := smoothstep(0.04, 0.28, fade) * (1.0 - smoothstep(0.58, 1.0, fade))
		_stamp(canvas, INK.crescent, Vector2(0, -26.0 - 6.0 * fade), 23.0 + 14.0 * fade, opacity * 0.78)
		_stamp(canvas, INK.prism, Vector2(2, -32.0 - 12.0 * fade), 7.0, opacity)
	return true


## Only the final part of windup carries a visible projectile. The simulation's
## release event is instantaneous: by that step the painted dart has arrived.
static func draw_approach(canvas: CanvasItem, start: Vector2, end: Vector2,
		windup_fraction: float, quality := 1) -> void:
	var t := clampf((windup_fraction - 0.63) / 0.37, 0, 1)
	if t <= 0.0 or not INK.comet:
		return
	var path := end - start
	if path.length_squared() < 1.0:
		return
	var tip := start.lerp(end, t)
	var width := minf(34.0 + quality * 5.0, maxf(7.0, start.distance_to(tip) + 4.0))
	var sprite_size := Vector2(width, width * INK.comet.get_height() / INK.comet.get_width())
	# The tip of the painted prism lies at UV (0.94, 0.52).
	canvas.draw_set_transform(tip, path.angle())
	canvas.draw_texture_rect(INK.comet, Rect2(-sprite_size * INK.comet_tip_uv, sprite_size), false)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)


## Blossoms appear immediately on the actual successful hit, then dissipate.
## There is no second outbound projectile or delayed damage claim.
static func draw_impact(canvas: CanvasItem, _start: Vector2, end: Vector2, age: float,
		duration: float, _radius: float, _depth_scale := 1.0, quality := 1) -> void:
	var t := clampf(age / maxf(duration, 0.001), 0.0, 1.0)
	var alpha := 1.0 - smoothstep(0.20, 1.0, t)
	_stamp(canvas, INK.bloom, end, lerpf(29, 66, ease(t, 0.40)), alpha)
	if quality >= 1:
		var center := end + Vector2(2.0 + 7.0 * t, -8.0 - 14.0 * t)
		_stamp(canvas, INK.prism, center, lerpf(15, 5, t), alpha)
	if quality >= 2:
		_stamp(canvas, INK.prism, end + Vector2(-17.0, 9.0) * (0.3 + t), 7.0, alpha * 0.81)


static func draw_ground(canvas: CanvasItem, center: Vector2, radius: float, progress: float,
		depth_scale: float, quality := 1) -> void:
	if quality == 0 or radius <= 0.0:
		return
	var t := clampf(progress, 0, 1)
	var alpha := (1.0 - smoothstep(0.22, 1.0, t)) * 0.66
	var reach := radius * lerpf(0.2, 0.80, ease(t, 0.45))
	var width := reach * 1.17
	_stamp(canvas, INK.crescent, center + Vector2(-reach * 0.28, 0), width, alpha, depth_scale * 0.52)
	if quality >= 2:
		_stamp(canvas, INK.crescent, center + Vector2(reach * 0.29, -reach * 0.10), width * 0.71, alpha * 0.65, depth_scale * 0.47)
