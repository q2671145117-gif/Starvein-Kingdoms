extends RefCounted

const Contact := preload("res://scripts/visuals/painted_contact.gd")
const STEEL := preload("res://assets/art/vfx/knight_contact/steel.png")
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


## Shape-preserving Hermite tangents carry the sweep through the intermediate
## poses. A reversal (or a held lift) really does come to rest at its apex.
static func _slope(before: Vector4, after: Vector4) -> Vector4:
	var result := Vector4.ZERO
	for axis in 4:
		if before[axis] * after[axis] > 0:
			result[axis] = 2.0 * before[axis] * after[axis] / (before[axis] + after[axis])
	return result


static func _sample(keys: Array[Vector4], p: float) -> Vector4:
	var i := clampi(floori(p), 0, keys.size() - 1)
	if i + 1 >= keys.size():
		return keys[i]
	var t := p - i
	var delta := keys[i + 1] - keys[i]
	var entry := Vector4.ZERO if i == 0 else _slope(keys[i] - keys[i-1], delta)
	var exit := Vector4.ZERO if i + 2 >= keys.size() else _slope(delta, keys[i+2] - keys[i+1])
	return keys[i].lerp(keys[i + 1], t*t*(3.0-2.0*t)) + entry*t*(1.0-t)*(1.0-t) + exit*t*t*(t-1.0)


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


## Align a rigid painted limb about its upper joint. The footwear remains at the
## planted location; the two leg joints fold toward the toe as the pelvis loads.
static func _align(start: Vector2, end: Vector2, target: Vector2, direction: Vector2) -> Transform2D:
	var turn := Transform2D((end - start).angle_to(direction), Vector2.ZERO)
	turn.origin = target - turn * start
	return turn


static func _knee_chain(joints: PackedVector2Array, body: Transform2D, boot: Transform2D,
		engage: float) -> Array[Transform2D]:
	var hip := body * joints[0]
	var ankle := boot * joints[2]
	var line := hip.direction_to(ankle)
	var distance := maxf(hip.distance_to(ankle), 0.001)
	var thigh := joints[0].distance_to(joints[1])
	var shin := joints[1].distance_to(joints[2])
	var reach := clampf(distance, absf(thigh-shin)+0.01, thigh+shin-0.01)
	var along := (thigh*thigh - shin*shin + reach*reach)/(2.0*reach)
	var lift := sqrt(maxf(0, thigh*thigh-along*along))
	var knee := hip + line*along + Vector2(line.y,-line.x)*lift
	# At rest the joints use the exact original drawing, including its stylised stance.
	knee = (body*joints[1]).lerp(knee,engage)
	return [_align(joints[0],joints[1],hip,knee-hip), _align(joints[1],joints[2],knee,ankle-knee)]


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
			# Both soles stay down while the rear heel pivots on the finish.
			rear.z = (-5.5 if knight else -7.5) * smoothstep(2.8,4.0,p) * (1.0-smoothstep(5.0,6.8,p))
		&"walk":
			var wave := sin(TAU * p)
			rear = _sole(rig, p)
			fore = _sole(rig, p + 0.5)
			var step_pulse := cos(2 * TAU * p - 0.75)
			var roll := sin(2 * TAU * p - 0.28)
			if knight:
				weight = Vector4(6 * wave, 8 + 6 * step_pulse, 2.6 - 2.3 * wave + 0.8 * roll, 8 + 3 * wave)
				arms = Vector4(6.3 * wave, 3 * wave, -4.8 * wave, -3.0 + 3.2 * wave)
				cloth = -2.0 * sin(TAU * p - 0.8)
			else:
				weight = Vector4(5.5 * wave, 5.8 + 4.3 * step_pulse, 1.7 * wave - 0.9 * roll, -3.8 * wave)
				arms = Vector4(6.2 * wave, 3.4 * wave, -5.2 * wave, 2.2 * wave)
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
	var rear_boot := _move(Vector2(rear.x, rear.y)) * _at(back_sole, rear.z)
	var front_boot := _move(Vector2(fore.x, fore.y)) * _at(front_sole, fore.z)
	var engage := 1.0 if action == &"walk" else clampf(absf(weight.y)/10.0,0.0,1.0)
	var rear_joints := _knee_chain(rig.rear_leg,torso,rear_boot,engage)
	var front_joints := _knee_chain(rig.front_leg,torso,front_boot,engage)
	return [torso, torso * _at(rig.neck, head), upper, lower, hand, shield,
			torso * _at(rig.shoulder, cloth),
			rear_boot, front_boot, rear_joints[0], rear_joints[1], front_joints[0], front_joints[1]]


## One atlas and one draw. Faction shields occupy an unused area of the weapon
## panel; a clockwise packed shield is counter-rotated only by its UV coordinates.
static func _equipment_quad(rest: PackedVector2Array, uv: PackedVector2Array, indices: PackedInt32Array,
		bounds: Rect2, packed: Vector2, sheet: Vector2, turned: bool) -> void:
	var first := rest.size()
	for corner in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
		var at: Vector2 = corner * bounds.size
		rest.append(bounds.position + at)
		var texel := Vector2(bounds.size.y-at.y,at.x) if turned else at
		uv.append((packed + texel)/sheet)
	indices.append_array(PackedInt32Array([first,first+1,first+2,first,first+2,first+3]))


static func _topology(rig: Rig) -> Dictionary:
	if _topologies.has(rig.id):
		return _topologies[rig.id]
	var rest := PackedVector2Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	var body_weights := PackedVector4Array()
	var joint_weights := PackedVector4Array()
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
			var leg := smoothstep(rig.hip.y + 4, rig.hip.y + 56, p.y)
			var right_leg := smoothstep(rig.hip.x - 36, rig.hip.x + 16, p.x)
			var distance := p.distance_to(Geometry2D.get_closest_point_to_segment(p, rig.shoulder, rig.wrist))
			var arm := (1.0 - smoothstep(25, 51, distance)) * smoothstep(rig.shoulder.y-26, rig.shoulder.y+16, p.y)
			var forearm := smoothstep(rig.elbow.y-13,rig.elbow.y+12,p.y)
			var cape := (1.0-smoothstep(94,156,p.x)) * smoothstep(rig.shoulder.y-12,rig.shoulder.y+85,p.y) * (1.0-smoothstep(425,458,p.y))
			body_weights.append(Vector4(neck_weight,leg,right_leg,cape))
			kit_weights.append(Vector4(arm,forearm,0,0))
			joint_weights.append(Vector4(
					smoothstep(rig.rear_leg[1].y-17,rig.rear_leg[1].y+12,p.y),
					smoothstep(rig.rear_leg[2].y-15,rig.rear_leg[2].y+5,p.y),
					smoothstep(rig.front_leg[1].y-16,rig.front_leg[1].y+13,p.y),
					smoothstep(rig.front_leg[2].y-17,rig.front_leg[2].y+4,p.y)))
	var shield_begin := rest.size()
	var panel := Vector2(size.x + 16,0)
	_equipment_quad(rest,uv,indices,rig.shield_rect,panel+rig.shield_slot,sheet,rig.shield_turned)
	var blade_begin := rest.size()
	_equipment_quad(rest,uv,indices,rig.sword_rect,panel+rig.sword_rect.position,sheet,false)
	var t := {"rest":rest,"uv":uv,"indices":indices,"body":body_weights,"gear":kit_weights,
			"joints":joint_weights,"shield":shield_begin,"blade":blade_begin}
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
	var joints: PackedVector4Array = data.joints
	for i in int(data.shield):
		var p := rest[i]
		var w := body[i]
		var k := kit[i]
		var v := (bones[0] * p).lerp(bones[1] * p, w.x)
		if w.y > 0:
			var j := joints[i]
			var rear := (bones[9]*p).lerp(bones[10]*p,j.x).lerp(bones[7]*p,j.y)
			var fore := (bones[11]*p).lerp(bones[12]*p,j.z).lerp(bones[8]*p,j.w)
			var legs := rear.lerp(fore,w.z)
			v = v.lerp(legs,w.y)
		if w.w > 0:
			v = v.lerp(bones[6] * p,w.w)
		if k.x > 0:
			v = v.lerp((bones[2] * p).lerp(bones[3] * p,k.y),k.x)
		dst[i] = v
	for i in range(int(data.shield),int(data.blade)):
		dst[i] = bones[5] * rest[i]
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


static func weapon_point(rig: Rig, profile: Resource, progress: float, hit: float, finish: float) -> Vector2:
	var tick := floori(attack_key(progress,hit,finish)*6.0 + 0.000001)
	var hand := _bones(rig,&"attack",tick/6.0)[4]
	var rect: Rect2 = profile.standee_rect()
	return rect.position + (hand*rig.blade_tip)*(rect.size.y/rig.image_size.y)


## Both endpoints use the exact rigid hand transform sampled by the painted pose.
static func weapon_segment(rig: Rig, profile: Resource, progress: float, hit: float, finish: float) -> PackedVector2Array:
	var tick := floori(attack_key(progress, hit, finish) * 6.0 + 0.000001)
	var hand := _bones(rig, &"attack", tick / 6.0)[4]
	var rect: Rect2 = profile.standee_rect()
	var scale_ := rect.size.y / rig.image_size.y
	return PackedVector2Array([rect.position + (hand * rig.wrist) * scale_,
			rect.position + (hand * rig.blade_tip) * scale_])


static func shield_impact(rig: Rig, canvas: CanvasItem, end: Vector2, age: float,
		span: float, facing: float) -> void:
	if age < 0 or age >= span or not rig.contact:
		return
	var progress := age / span
	var forward := -1.0 if facing < 0.0 else 1.0
	if rig.id == &"knight":
		Contact.draw(canvas, STEEL, end, Vector2(forward, -0.18), 57.0, progress)
		return
	var length := 25.0 * (0.75 + 0.25 * sin(PI * progress))
	var size := rig.contact.get_size() * (length/rig.contact.get_width())
	var ink := Color("#b8e5ff")
	ink.a = 1.0-smoothstep(0.20,1.0,progress)
	canvas.draw_set_transform(end, -0.45*forward, Vector2(forward,1.0))
	canvas.draw_texture_rect(rig.contact,Rect2(-size*Vector2(0.25,0.72),size),false,ink)
	canvas.draw_set_transform(Vector2.ZERO)
