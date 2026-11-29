extends RefCounted
## The shield, face, glove and entire sword have rigid transformations. The plated
## sleeve, cuirass, hips, boots and trailing cloth use a continuous painted skin.
## Ready poses / UV topology are shared by all characters of the same type.
const Rig = preload("res://scripts/visuals/knight_age/guard_rig.gd")
const Clip = preload("res://scripts/combat/attack_clip.gd")
const ATTACK_TIMES: Array[float] = [0.0, 4.0, 8.0, 11.0, 13.0, 16.0, 21.0, 25.0]
const CONTACT_KEY := 4
const COLUMNS := 36
const ROWS := 34
const WALK_SAMPLES := 48
const LOOP_SAMPLES := 30
const END_SAMPLES := 22
const KEYS := {&"idle": 0, &"walk": 1, &"attack": 2, &"hit": 3, &"die": 4}

static var _topologies: Dictionary = {}
static var _poses: Dictionary = {}

static func attack_key(progress: float, hit: float, finish: float) -> float:
	return Clip.sample_frame(progress, hit, finish, ATTACK_TIMES, CONTACT_KEY)


static func frame_for(action: StringName, elapsed: float, progress: float, hit: float, finish: float) -> int:
	match action:
		&"attack": return floori(attack_key(progress, hit, finish))
		&"walk", &"charge": return floori(fposmod(elapsed, 1.0) * WALK_SAMPLES)
		&"hit": return roundi(clampf(elapsed / 0.28, 0, 1) * END_SAMPLES)
		&"die": return roundi(clampf(elapsed / 0.63, 0, 1) * END_SAMPLES)
	return floori(fposmod(elapsed / 2.8, 1.0) * LOOP_SAMPLES)


static func _sample(keys: Array[Vector4], p: float) -> Vector4:
	var i := clampi(floori(p), 0, keys.size() - 1)
	return keys[i].lerp(keys[mini(i + 1, keys.size() - 1)], smoothstep(0, 1, p - i))


static func _at(at: Vector2, degrees: float) -> Transform2D:
	var transform := Transform2D(deg_to_rad(degrees), Vector2.ZERO)
	transform.origin = at - transform * at
	return transform


static func _move(offset: Vector2) -> Transform2D:
	return Transform2D(0.0, offset)


## Linear planted phase followed by a lifted, toe-led recovery arc.
static func _sole(rig: Rig, phase: float) -> Vector3:
	var p := fposmod(phase, 1.0)
	if p < 0.5:
		return Vector3(lerpf(rig.planted_span, -rig.planted_span, p * 2), 0, 0)
	var swing := (p - 0.5) * 2
	return Vector3(lerpf(-rig.planted_span, rig.planted_span, smoothstep(0, 1, swing)),
			-rig.boot_lift * sin(PI * swing), -5.0 * sin(TAU * swing))


static func _bones(rig: Rig, action: StringName, p: float) -> Array[Transform2D]:
	var knight := rig.id == &"knight"
	var arms := Vector4.ZERO
	var weight := Vector4.ZERO
	var head := 0.0
	var cloth := 0.0
	var rear := Vector3.ZERO
	var fore := Vector3.ZERO
	match action:
		&"attack":
			arms = _sample(rig.guard_poses, p)
			weight = _sample(rig.weight_poses, p)
			head = -weight.z * 0.46
			cloth = -0.55 * weight.z + 1.2 * sin(PI * p / 7)
		&"walk":
			var wave := sin(TAU * p)
			rear = _sole(rig, p)
			fore = _sole(rig, p + 0.5)
			var step_pulse := cos(2 * TAU * p)
			if knight:
				weight = Vector4(1.8 * wave, 4 + 2 * step_pulse, 1.1 - 0.7 * wave, 2 + wave)
				arms = Vector4(2 * wave, 2 * wave, 3 * wave, -1.6 + 1.2 * wave)
				cloth = -2.0 * sin(TAU * p - 0.8)
			else:
				weight = Vector4(2 * wave, 2.0 + 2.4 * step_pulse, 0.8 * wave, -1.8 * wave)
				arms = Vector4(3 * wave, 2 * wave, -5 * wave, 1.8 * wave)
				cloth = -3.4 * sin(TAU * p - 0.35)
			head = -weight.z * 0.7
		&"hit":
			var recoil := sin(PI * pow(p, 0.6))
			weight = (Vector4(-8, 9, -4, 13) if knight else Vector4(-5, 7, -3, 10)) * recoil
			arms = (Vector4(4, 1, -9, -5) if knight else Vector4(1, 8, -16, -4)) * recoil
			head = -1.6 * recoil
			cloth = 2.5 * recoil
		&"die":
			var fade := smoothstep(0.0, 0.84, p)
			weight = (Vector4(-1, 16, 3, -4) if knight else Vector4(-4, 12, 6, -3)) * fade
			arms = (Vector4(-1, 3, 14, 5) if knight else Vector4(-2, 4, 18, 7)) * fade
			head = 4.0 * fade
			cloth = -1.8 * fade
		_:
			var breath := sin(TAU * p)
			weight = Vector4(0, breath * 1.6, breath * 0.4, breath * 1.1)
			arms = Vector4(0.7, -0.4, 0.85 if knight else -1.3, 0.7) * breath
			head = -0.45 * breath
			cloth = (1.05 if knight else 1.9) * sin(TAU * p - 0.38)
	var torso := _move(Vector2(weight.x, weight.y)) * _at(rig.hip, weight.z)
	var upper := torso * _at(rig.shoulder, arms.x)
	var lower := upper * _at(rig.elbow, arms.y)
	var hand := lower * _at(rig.wrist, arms.z)
	var shield := torso * _move(Vector2(weight.w, -0.35 * weight.w)) * _at(rig.shield_grip, arms.w)
	var back_sole := Vector2(147, 485) if knight else Vector2(185, 464)
	var front_sole := Vector2(352, 485) if knight else Vector2(333, 464)
	return [torso, torso * _at(rig.neck, head), upper, lower, hand, shield,
			torso * _at(rig.shoulder, cloth),
			_move(Vector2(rear.x, rear.y)) * _at(back_sole, rear.z),
			_move(Vector2(fore.x, fore.y)) * _at(front_sole, fore.z)]


static func _topology(rig: Rig) -> Dictionary:
	if _topologies.has(rig.id):
		return _topologies[rig.id]
	var rest := PackedVector2Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	var body_weights := PackedVector4Array()
	var kit_weights := PackedVector4Array()
	var size := Vector2(rig.image_size)
	var sheet := Vector2(size.x * 2 + 16, size.y)
	var knight := rig.id == &"knight"
	for row in ROWS:
		for col in COLUMNS:
			var p := Vector2(col / float(COLUMNS - 1), row / float(ROWS - 1)) * size
			rest.append(p)
			uv.append(p / sheet)
			if row and col:
				var i := rest.size() - 1
				indices.append_array(PackedInt32Array([i-COLUMNS-1,i-COLUMNS,i, i-COLUMNS-1,i,i-1]))
			var neck_weight := 1.0 - smoothstep(rig.neck.y - 16.0, rig.neck.y + 28.0, p.y)
			var leg := smoothstep(rig.hip.y + 29, size.y - 58, p.y)
			var right_leg := smoothstep(rig.hip.x - 36, rig.hip.x + 16, p.x)
			var distance := p.distance_to(Geometry2D.get_closest_point_to_segment(p, rig.shoulder, rig.wrist))
			var arm := (1.0 - smoothstep(25, 51, distance)) * smoothstep(rig.shoulder.y-26, rig.shoulder.y+16, p.y)
			var forearm := smoothstep(rig.elbow.y-13,rig.elbow.y+12,p.y)
			var shield_edge := (327.0 + maxf(0,p.y - 307) * 0.54) if knight else (326.0 + maxf(0,p.y-279) * 0.55)
			var shield_top := 139.0 if knight else 173.0
			var shield := smoothstep(shield_edge - 21, shield_edge+2, p.x) * smoothstep(shield_top - 8,shield_top+24,p.y)
			var cape := (1.0-smoothstep(94,156,p.x)) * smoothstep(rig.shoulder.y-12,rig.shoulder.y+85,p.y) * (1.0-smoothstep(425,458,p.y))
			body_weights.append(Vector4(neck_weight,leg,right_leg,cape))
			kit_weights.append(Vector4(arm,forearm,shield,0))
	var first := rest.size()
	for p: Vector2 in [Vector2.ZERO, Vector2(size.x,0),size, Vector2(0,size.y)]:
		rest.append(p)
		uv.append((p + Vector2(size.x + 16, 0)) / sheet)
	indices.append_array(PackedInt32Array([first,first+1,first+2,first,first+2,first+3]))
	var t := {"rest":rest,"uv":uv,"indices":indices,"body":body_weights,"gear":kit_weights,"blade":first}
	_topologies[rig.id] = t
	return t


static func _mesh(rig: Rig, action: StringName, f: int) -> ArrayMesh:
	if not _poses.has(rig.id):
		_poses[rig.id] = {}
	var cache: Dictionary = _poses[rig.id]
	var key := Vector2i(KEYS[action], f)
	if cache.has(key):
		return cache[key]
	var data := _topology(rig)
	var phase := float(f) / END_SAMPLES
	match action:
		&"attack": phase = float(f) / 6.0
		&"idle": phase = float(f) / LOOP_SAMPLES
		&"walk": phase = float(f) / WALK_SAMPLES
	var bones := _bones(rig, action, phase)
	var rest: PackedVector2Array = data.rest
	var dst := PackedVector2Array()
	dst.resize(rest.size())
	var body: PackedVector4Array = data.body
	var kit: PackedVector4Array = data.gear
	for i in int(data.blade):
		var p := rest[i]
		var w := body[i]
		var k := kit[i]
		var v := (bones[0] * p).lerp(bones[1] * p, w.x)
		if w.y > 0:
			var legs := (bones[7] * p).lerp(bones[8] * p, w.z)
			v = v.lerp(legs,w.y)
		if w.w > 0:
			v = v.lerp(bones[6] * p,w.w)
		if k.x > 0:
			v = v.lerp((bones[2] * p).lerp(bones[3] * p,k.y),k.x)
		dst[i] = v.lerp(bones[5] * p,k.z)
	for i in range(int(data.blade), rest.size()):
		dst[i] = bones[4] * rest[i]
	var surface := []
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX]=dst
	surface[Mesh.ARRAY_TEX_UV]=data.uv
	surface[Mesh.ARRAY_INDEX]=data.indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surface)
	cache[key]=mesh
	return mesh


static func render(canvas: CanvasItem, rig: Rig, profile: Resource, side: int, action: StringName,
		elapsed: float, progress: float, hit: float, finish: float, tint: Color) -> bool:
	if action == &"charge":
		action = &"walk"
	var sheet := rig.red_atlas if side == 1 else rig.blue_atlas
	if not sheet or action not in KEYS or profile.standee_for(side).get_size() != Vector2(rig.image_size):
		return false
	var f := frame_for(action,elapsed,progress,hit,finish)
	if action == &"attack":
		f = floori(attack_key(progress,hit,finish)*6.0 + 0.000001)
	var rect: Rect2 = profile.standee_rect()
	var scale_ := rect.size.y / float(rig.image_size.y)
	canvas.draw_mesh(_mesh(rig,action,f),sheet,Transform2D(0,Vector2.ONE*scale_,0,rect.position),tint)
	return true


static func impact(rig: Rig, canvas: CanvasItem, start: Vector2, end: Vector2, age: float,
		span: float, quality: int) -> void:
	if age < 0 or age >= span or not rig.contact:
		return
	var t := age / span
	var knight := rig.id == &"knight"
	var sign_x := 1.0 if end.x >= start.x else -1.0
	var length := (25.0 if knight else 36.0) * (0.75 + 0.25 * sin(PI * t))
	var glint_size := rig.contact.get_size() * (length/rig.contact.get_width())
	var ink := Color("#b8e5ff") if knight else Color("#ffe8a7")
	ink.a = 1.0 - smoothstep(0.20,1.0,t)
	canvas.draw_set_transform(end, (-0.45 if knight else 0.66) * sign_x, Vector2(sign_x,1.0))
	canvas.draw_texture_rect(rig.contact, Rect2(-glint_size * Vector2(0.25,0.72),glint_size), false, ink)
	if not knight and quality > 0:
		var reflected := glint_size * 0.56
		canvas.draw_texture_rect(rig.contact, Rect2(Vector2(5,-3)-reflected * Vector2(0.27,0.68),reflected),false,Color(1,0.9,0.72,ink.a*0.62))
	canvas.draw_set_transform(Vector2.ZERO)
