extends Resource
## Source-pixel cutout rig. One cached, UV-mapped triangle mesh per sampled pose.
## A second instance or the red kingdom reuses the mesh with its own formal PNG.
const Rig = preload("res://resources/visuals/pilots/swordsman_cutout.tres")
const Clip = preload("res://scripts/combat/attack_clip.gd")
const AUTHORED_SIZE := Vector2(520, 496)
const KEYS: Array[float] = [0.0, 6.0, 12.0, 16.0, 18.0, 24.0, 33.0, 39.0]
const HIT_KEY := 4
## The frontal artwork spans 56 logical pixels at 1.9575x view zoom.
## A 56-world-pixel cycle moves the planted sole 28 world pixels in body space.
const STEP_AMPLITUDE := 63.3464
const MESH_ROWS := {&"idle": 0, &"walk": 1, &"attack": 2, &"hit": 3, &"die": 4}
const WALK_FRAMES := 64
const IDLE_FRAMES := 36
const END_FRAMES := 24
static var _pieces: Dictionary = {}
static var _meshes: Dictionary = {}
static var _surface_uv := PackedVector2Array()
static var _surface_indices := PackedInt32Array()
static var _surface_parts: Dictionary = {}
static var _impact_mesh: ArrayMesh
static var _contact: Texture2D
static var _contact_path := ""


static func attack_pose(progress: float, hit: float, end: float) -> float:
	return Clip.sample_frame(progress, hit, end, KEYS, HIT_KEY)


static func frame_for(action: StringName, elapsed: float, progress: float, hit: float, end: float, _stride := 0.0) -> int:
	match action:
		&"attack": return floori(attack_pose(progress, hit, end))
		&"walk", &"charge": return floori(fposmod(elapsed, 1.0) * WALK_FRAMES)
		&"idle": return floori(fposmod(elapsed / 2.4, 1.0) * IDLE_FRAMES)
		&"hit": return roundi(clampf(elapsed / 0.28, 0.0, 1.0) * END_FRAMES)
		&"die": return roundi(clampf(elapsed / 0.63, 0.0, 1.0) * END_FRAMES)
	return 0


static func _joint(point: Vector2, degrees: float) -> Transform2D:
	var rotation := Transform2D(deg_to_rad(degrees), Vector2.ZERO)
	rotation.origin = point - rotation * point
	return rotation


static func _position(offset: Vector2) -> Transform2D:
	return Transform2D(0.0, offset)


static func _part_values(values: PackedFloat32Array, at: float) -> float:
	var first := clampi(int(at), 0, values.size() - 1)
	return lerpf(values[first], values[mini(first + 1, values.size() - 1)], smoothstep(0.0, 1.0, at - first))


## Analytical two-link IK in the plane of the original painting. The boot pivots
## at the ankle independently to keep its sole flat through the support phase.
static func _leg(bones: Dictionary, front: bool, root: Vector2, sole_offset: Vector2, roll: float) -> void:
	var key := "front_" if front else "back_"
	var hip := Vector2(274, 371) if front else Vector2(202, 370)
	var knee := Vector2(302, 408) if front else Vector2(183, 410)
	var ankle := Vector2(295, 460) if front else Vector2(142, 461)
	var sole := Vector2(309, 484) if front else Vector2(142, 484)
	var rest_upper := knee - hip
	var rest_lower := ankle - knee
	var destination := ankle + sole_offset
	var boot_rotation := _joint(sole + sole_offset, roll)
	destination = boot_rotation * destination
	var hip_now := hip + root
	var distance := clampf(hip_now.distance_to(destination), absf(rest_upper.length() - rest_lower.length()) + 0.01, rest_upper.length() + rest_lower.length() - 0.01)
	var direction := (destination - hip_now).normalized()
	# Both knees bend toward the facing direction.
	var axis := (rest_upper.length_squared() - rest_lower.length_squared() + distance * distance) / (2.0 * distance)
	var height := sqrt(maxf(0.0, rest_upper.length_squared() - axis * axis))
	var normal := Vector2(direction.y, -direction.x)
	var new_knee := hip_now + direction * axis + normal * height
	var new_ankle := hip_now + direction * distance
	var upper := _position(root) * _joint(hip, rad_to_deg(rest_upper.angle_to(new_knee - hip_now)))
	var lower := _position(new_knee - knee) * _joint(knee, rad_to_deg(rest_lower.angle_to(new_ankle - new_knee)))
	var boot := _position(new_ankle - ankle) * _joint(ankle, roll)
	bones[StringName(key + "thigh")] = upper
	bones[StringName(key + "shin")] = lower
	bones[StringName(key + "boot")] = boot


static func _step(phase: float) -> Vector3:
	# Cubic swing and linear stance. The planted boot travels backwards in body
	# space while the simulation advances the whole actor across the field.
	var p := fposmod(phase, 1.0)
	if p < 0.5:
		var time := p * 2.0
		return Vector3(lerpf(STEP_AMPLITUDE, -STEP_AMPLITUDE, time), 0, 0)
	var swing := (p - 0.5) * 2.0
	return Vector3(lerpf(-STEP_AMPLITUDE, STEP_AMPLITUDE, smoothstep(0.0, 1.0, swing)), -18.0 * sin(PI * swing), -7.0 * sin(TAU * swing))


static func _bones(action: StringName, phase: float) -> Dictionary:
	var root := Vector2.ZERO
	var tilt := 0.0
	var head := 0.0
	var sword := 0.0
	var arm := 0.0
	var wrist := 0.0
	var cloth := 0.0
	var front := Vector3.ZERO
	var back := Vector3.ZERO
	match action:
		&"walk", &"charge":
			var wave := sin(TAU * phase)
			root = Vector2(1.7 * wave, 15.6 + 2.2 * cos(TAU * phase * 2.0))
			tilt = 1.2 + 0.6 * wave
			head = -0.7 - 0.6 * wave
			sword = 8.0 * wave
			arm = -11.0 * wave
			wrist = 3.0 * wave
			cloth = 1.5 + 2.8 * sin(TAU * phase - 0.7)
			front = _step(phase)
			back = _step(phase + 0.5)
			# Neutral stance in the source is deliberately wider than a walking stance.
			front.x -= 21.0
			back.x += 60.0
		&"attack":
			sword = _part_values(Rig.grip_degrees, phase)
			tilt = _part_values(Rig.body_degrees, phase)
			root = Vector2(_part_values(Rig.weight_x, phase), absf(tilt) * 0.8)
			head = -tilt * 0.6
			arm = _part_values(Rig.free_arm_degrees, phase)
			cloth = _part_values(Rig.scarf_degrees, phase)
		&"hit":
			var recoil := sin(PI * pow(phase, 0.58))
			root = Vector2(-3.0, 3.0) * recoil
			tilt = -3.8 * recoil
			head = -1.6 * recoil
			sword = -13.0 * recoil
			arm = -10.0 * recoil
			cloth = 4.0 * recoil
		&"die":
			var ease := smoothstep(0.0, 0.8, phase)
			root = Vector2(-3.0, 12.0) * ease
			tilt = 3.0 * ease
			head = 5.0 * ease
			sword = 18.0 * ease
			arm = -7.0 * ease
			cloth = -2.0 * ease
		_:
			var breath := sin(TAU * phase)
			root = Vector2(0.5 * breath, 1.5 + 1.4 * breath)
			tilt = 0.35 * breath
			head = -0.7 * breath
			sword = 1.35 * breath
			arm = -0.9 * breath
			cloth = 1.4 * sin(TAU * phase - 0.5)
	var torso := _position(root) * _joint(Vector2(241, 367), tilt)
	var left := torso * _joint(Vector2(182, 251), arm)
	var bones := {
		&"torso": torso,
		&"head": torso * _joint(Vector2(240, 234), head),
		&"blade_arm": torso * _joint(Vector2(286, 293), sword),
		&"left_arm": left,
		&"gauntlet": left * _joint(Vector2(148, 303), wrist),
		&"scarf": torso * _joint(Vector2(149, 254), cloth)
	}
	_leg(bones, false, root, Vector2(back.x, back.y), back.z)
	_leg(bones, true, root, Vector2(front.x, front.y), front.z)
	return bones


static func _split_painting() -> void:
	var bounds := PackedVector2Array([Vector2.ZERO, Vector2(AUTHORED_SIZE.x, 0), AUTHORED_SIZE, Vector2(0, AUTHORED_SIZE.y)])
	var uncut: Array[PackedVector2Array] = [bounds]
	for name in Rig.cut_order:
		var layer: Array[PackedVector2Array] = []
		var rest: Array[PackedVector2Array] = []
		for piece in uncut:
			layer.append_array(Geometry2D.intersect_polygons(piece, Rig.regions[name]))
			rest.append_array(Geometry2D.clip_polygons(piece, Rig.regions[name]))
		_pieces[name] = layer
		uncut = rest
	_pieces[&"torso"] = uncut
	_prepare_surfaces()


static func _append_face(name: StringName, part: PackedVector2Array) -> void:
	var tris := Geometry2D.triangulate_polygon(part)
	if tris.is_empty():
		return
	var first := _surface_uv.size()
	for index in tris:
		_surface_indices.append(first + index)
	for point in part:
		_surface_parts[name].append(point)
		_surface_uv.append(point / AUTHORED_SIZE)


static func _prepare_surfaces() -> void:
	# Immutable UV coordinates and triangulation are built once for both teams.
	# The legs form continuous skins across greaves and boot cuffs. Slice only
	# the moving joints; the face, blade and grip remain rigid painted islands.
	for name in Rig.draw_order:
		_surface_parts[name] = []
		for polygon: PackedVector2Array in _pieces[name]:
			if name not in [&"back_thigh", &"front_thigh", &"blade_arm"]:
				_append_face(name, polygon)
				continue
			var edges: Array = [0, 374, 387, 398, 406, 414, 424, 440, 447, 455, 464, 477, 496]
			if name == &"blade_arm":
				edges = [0, 273, 283, 291, 300, 310, 320, 333, 496]
			for band in range(edges.size() - 1):
				# Embedded joints need extra points along X too; otherwise one
				# wide triangle can pull a distant blade edge across the shoulder.
				var span: Array = [0, 520]
				if name == &"blade_arm":
					span = [0, 279, 286, 295, 304, 314, 323, 352, 520]
				for column in range(span.size() - 1):
					var band_rect := PackedVector2Array([Vector2(span[column], edges[band]), Vector2(span[column + 1], edges[band]), Vector2(span[column + 1], edges[band + 1]), Vector2(span[column], edges[band + 1])])
					for patch in Geometry2D.intersect_polygons(polygon, band_rect):
						_append_face(name, patch)


static func _skin_vertex(name: StringName, p: Vector2, bones: Dictionary) -> Vector2:
	var bone: Transform2D = bones[name]
	if name == &"blade_arm":
		var weight := smoothstep(285.0, 319.0, p.x)
		return (bones[&"torso"] * p).lerp(bone * p, weight)
	if name != &"back_thigh" and name != &"front_thigh":
		return bone * p
	var front := name == &"front_thigh"
	var shin: Transform2D = bones[&"front_shin" if front else &"back_shin"]
	var boot: Transform2D = bones[&"front_boot" if front else &"back_boot"]
	var torso: Transform2D = bones[&"torso"]
	var skinned := (torso * p).lerp(bone * p, smoothstep(376.0, 400.0, p.y))
	skinned = skinned.lerp(shin * p, smoothstep(402.0, 423.0, p.y))
	return skinned.lerp(boot * p, smoothstep(442.0, 462.0, p.y))



static func _mesh(action: StringName, frame: int) -> ArrayMesh:
	var key := Vector2i(MESH_ROWS[action], frame)
	if _meshes.has(key):
		return _meshes[key]
	if _pieces.is_empty():
		_split_painting()
	var phase := float(frame) / END_FRAMES
	match action:
		&"idle": phase = float(frame) / IDLE_FRAMES
		&"walk": phase = float(frame) / WALK_FRAMES
		&"attack": phase = float(frame) / 6.0
	var bones := _bones(action, phase)
	var vertices := PackedVector2Array()
	for name in Rig.draw_order:
		for p: Vector2 in _surface_parts[name]:
			vertices.append(_skin_vertex(name, p, bones))
	var surface := []
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX] = vertices
	surface[Mesh.ARRAY_TEX_UV] = _surface_uv
	surface[Mesh.ARRAY_INDEX] = _surface_indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface)
	_meshes[key] = mesh
	return mesh


static func draw_actor(canvas: CanvasItem, profile: Resource, side: int, action: StringName,
		elapsed: float, progress: float, hit_ratio: float, end_ratio: float, stride: float, tint: Color) -> bool:
	var texture: Texture2D = profile.standee_for(side)
	if not texture or texture.get_size() != AUTHORED_SIZE:
		return false
	if action not in [&"idle", &"walk", &"attack", &"hit", &"die", &"charge"]:
		return false
	var frame := frame_for(action, elapsed, progress, hit_ratio, end_ratio, stride)
	if action == &"attack":
		frame = floori(attack_pose(progress, hit_ratio, end_ratio) * 6.0 + 0.000001)
	var rect: Rect2 = profile.standee_rect()
	var ratio := rect.size.y / AUTHORED_SIZE.y
	var layout := Transform2D(0.0, Vector2.ONE * ratio, 0.0, rect.position)
	canvas.draw_mesh(_mesh(&"walk" if action == &"charge" else action, frame), texture, layout, tint)
	return true


## This hand-painted glint is emitted only for a confirmed hit. Direction comes
## from the model's event; it has no collision, callbacks or second damage clock.
static func draw_impact(canvas: CanvasItem, start: Vector2, end: Vector2, age: float,
		duration: float, _radius: float, depth_scale := 1.0, quality := 1) -> void:
	if duration <= 0 or age < 0 or age >= duration:
		return
	var glint := _contact_texture()
	if not glint:
		return
	var t := clampf(age / duration, 0, 1)
	var scale := lerpf(0.17, 0.27, ease(t, 0.4)) * depth_scale
	if quality == 0:
		scale *= 0.84
	var local := Vector2(-0.22, -0.74) * glint.get_size()
	if _impact_mesh == null:
		_impact_mesh = _quad(glint.get_size(), local)
	var facing := -1.0 if end.x < start.x else 1.0
	var transform := Transform2D(0, Vector2(facing * scale, scale), 0.0, end)
	canvas.draw_mesh(_impact_mesh, glint, transform, Color(1, 1, 1, 1.0 - smoothstep(0.18, 1.0, t)))


static func _contact_texture() -> Texture2D:
	if _contact_path != Rig.contact_texture_path:
		_contact_path = Rig.contact_texture_path
		_contact = load(_contact_path) as Texture2D if ResourceLoader.exists(_contact_path) else null
		_impact_mesh = null
	return _contact


static func _quad(size: Vector2, offset: Vector2) -> ArrayMesh:
	var surface := []
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX] = PackedVector2Array([offset, offset + Vector2(size.x, 0), offset + size, offset + Vector2(0, size.y)])
	surface[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
	surface[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface)
	return mesh
