extends RefCounted
## Painted polearm rigs. Each shared surface carries the original UVs. The
## rigid foreground holds the shaft, metal tip and the gloves gripping the wood.
## Registered legs stay separate, including the horse's two partly hidden legs.
const Rig = preload("res://scripts/visuals/knight_age/pole_rig.gd")
const CONTACT := 12
const RECOVER := 26
const STRIDES := 32
const RUN_SUPPORT := [0.24, 0.23, 0.22, 0.24]
const RUN_LIFT := [31.0, 26.0, 32.0, 29.0]
static var _meshes := {}
static var _topology := {}


static func sample_frame(action: StringName, elapsed: float, p: float, hit: float, end: float, _stride := 0.0) -> int:
	match action:
		&"attack":
			if p < hit - 0.0000001:
				return mini(CONTACT - 1, floori(CONTACT * clampf(p / maxf(hit, 0.0001), 0, 1)))
			return CONTACT + clampi(floori((RECOVER - CONTACT) * (p - hit + 0.0000001) / maxf(0.0001, end - hit)), 0, RECOVER - CONTACT)
		&"walk", &"charge": return floori(fposmod(elapsed, 1.0) * STRIDES)
		&"hit": return roundi(16.0 * clampf(elapsed / 0.28, 0, 1))
		&"die": return roundi(20.0 * clampf(elapsed / 0.63, 0, 1))
	return floori(fposmod(elapsed / 2.2, 1.0) * 24)


static func _pivot(p: Vector2, deg: float, offset := Vector2.ZERO) -> Transform2D:
	var xf := Transform2D(deg_to_rad(deg), Vector2.ZERO)
	xf.origin = p + offset - xf.basis_xform(p)
	return xf


static func _key(rig: Rig, f: int) -> Vector3:
	const KEYS := [0, 3, 7, 9, 12, 14, 20, 26]
	for i in KEYS.size() - 1:
		if f <= KEYS[i+1]:
			var blend := smoothstep(float(KEYS[i]), float(KEYS[i+1]), float(f))
			return rig.stroke_poses[i].lerp(rig.stroke_poses[i+1], blend)
	return rig.stroke_poses[-1]


static func weapon_pose(rig: Rig, action: StringName, frame: int, aim_offset := 0.0) -> Transform2D:
	var values := Vector3.ZERO
	match action:
		&"attack":
			values = _key(rig, frame)
			var aim_weight := smoothstep(3.0, CONTACT, frame) * (1.0 - smoothstep(16.0, RECOVER, frame))
			values.z += aim_offset * aim_weight
		&"walk", &"charge":
			var phase := float(frame) / STRIDES
			var w := sin(TAU * phase)
			if rig.cavalry:
				values = Vector3(2.0 * w, _horse_lift(phase) * 0.63,
						(5.2 if action == &"charge" else 1.6) + 1.5 * w)
			else:
				values = Vector3(1.6 * w, -1.35 * cos(2.0 * TAU * phase), -1.05 * w)
		&"hit":
			var recoil := sin(PI * pow(frame / 16.0, 0.66))
			values = Vector3(-8, 1, -6 if rig.cavalry else -9) * recoil
		&"die":
			var settle := smoothstep(0, 1, frame / 20.0)
			values = Vector3(-1, 9, 10 if rig.cavalry else 16) * settle
		_:
			var breath := sin(TAU * frame / 24.0)
			values = Vector3(0, breath * 1.2, breath * (0.65 if rig.cavalry else 0.43))
	var center := rig.main_grip if rig.cavalry else rig.main_grip.lerp(rig.supporting_grip, 0.48)
	return _pivot(center, values.z, Vector2(values.x, values.y))


static func registered_tip(rig: Rig, profile: Resource, action: StringName, frame: int, aim_offset := 0.0) -> Vector2:
	var rect: Rect2 = profile.standee_rect()
	return rect.position + (weapon_pose(rig, action, frame, aim_offset) * rig.lance_tip) * rect.size / rig.canvas_size


static func aim_correction(rig: Rig, profile: Resource, target: Vector2) -> float:
	var rect: Rect2 = profile.standee_rect()
	var local_target := (target - rect.position) * rig.canvas_size / rect.size
	var contact := weapon_pose(rig, &"attack", CONTACT)
	var hand := contact * rig.main_grip
	var direction := local_target - hand
	if direction.x < 5:
		return 0.0
	var lance := contact * rig.lance_tip - hand
	# Floor projection and very close opponents may put targets under the
	# reins. Keep an anatomically plausible stroke within the painted rig.
	return snappedf(clampf(rad_to_deg(lance.angle_to(direction)), -12.0, 12.0), 3.0)


static func _horse_lift(phase: float) -> float:
	# Double support compresses the front and back of the mount on alternating
	# beats. Its body is highest through the late suspended interval.
	return -5.3 * cos(TAU * (phase - 0.89)) - 1.5 * cos(2.0 * TAU * (phase - 0.38))


static func _upper_pose(rig: Rig, action: StringName, frame: int, aim_offset := 0.0) -> Dictionary:
	var shift := Vector2.ZERO
	var pitch := 0.0
	var cloth := 0.0
	var nod := 0.0
	var mount_lift := 0.0
	match action:
		&"attack":
			var k := _key(rig, frame)
			shift = Vector2(k.x * (0.36 if rig.cavalry else 0.57), k.y * 0.43)
			pitch = k.x * (0.25 if rig.cavalry else 0.29)
			nod = k.x * (0.07 if rig.cavalry else 0.047)
			cloth = -k.x * 0.2
		&"walk", &"charge":
			var phase := TAU * frame / STRIDES
			var w := sin(phase)
			if rig.cavalry:
				mount_lift = _horse_lift(float(frame) / STRIDES)
				shift = Vector2(1.7 * w, mount_lift)
				pitch = (5.3 if action == &"charge" else 1.5) + 2.2 * w
				nod = -1.3 * w
				cloth = 2.2 + 3.7*sin(phase - 0.7)
			else:
				shift = Vector2(2.8*w, 2.0 - 3.2*cos(2*phase))
				pitch = 1.2 + 1.9*w
				nod = -0.7*w
				cloth = -2.0*sin(phase-0.6)
		&"hit":
			var recoil := sin(PI * pow(frame / 16.0, 0.6))
			shift = Vector2(-5.0, 2.0) * recoil
			pitch = -4.5 * recoil
			nod = -2.7 * recoil
			cloth = -3.5 * recoil
		&"die":
			var fade := smoothstep(0, 0.86, frame / 20.0)
			shift = Vector2(-1, 7.0) * fade
			pitch = 4.0 * fade
			nod = 3.0 * fade
			cloth = 2.2 * fade
		_:
			var breath := sin(TAU * frame / 24.0)
			shift = Vector2(0.2*breath, -1.6*breath)
			pitch = 0.3 * breath
			nod = 0.6 * breath
			cloth = 1.7*sin(TAU * frame / 24.0 - 0.45)
	var waist := Vector2(206,228) if rig.cavalry else Vector2(190,261)
	var torso := _pivot(waist, pitch, shift)
	var head := torso * _pivot(Vector2(204,140) if rig.cavalry else Vector2(192,162), nod)
	var trim := torso * _pivot(Vector2(159,148) if rig.cavalry else Vector2(157,24), cloth)
	var horse := _pivot(Vector2(267,271), -0.44*pitch, Vector2(0, mount_lift))
	return {"torso": torso, "head": head, "trim": trim, "horse": horse,
			"mount_lift": Vector2(0, mount_lift),
			"tail": _pivot(Vector2(143,260), cloth * 1.8, Vector2(0, mount_lift)),
			"weapon": weapon_pose(rig, action, frame, aim_offset)}


static func _upper_vertex(rig: Rig, p: Vector2, b: Dictionary) -> Vector2:
	var torso: Transform2D = b.torso
	var head: Transform2D = b.head
	var trim: Transform2D = b.trim
	var grip: Transform2D = b.weapon
	var v: Vector2
	if rig.cavalry:
		var horse: Transform2D = b.horse
		var tail: Transform2D = b.tail
		var rider := 1.0 - smoothstep(210.0, 267.0, p.y)
		rider *= 1.0 - smoothstep(252.0, 283.0, p.x) * smoothstep(140.0,175.0,p.y)
		v = (p + Vector2(b.mount_lift)).lerp(torso * p, rider)
		v = v.lerp(head * p, 1.0-smoothstep(129.0,154.0,p.y))
		v = v.lerp(trim * p, (1.0-smoothstep(90,152,p.x))*(1.0-smoothstep(210,238,p.y)))
		v = v.lerp(horse * p, smoothstep(262.0,322.0,p.x)*(1.0-smoothstep(253.0,305.0,p.y)))
		v = v.lerp(tail*p, (1.0-smoothstep(83,138,p.x))*smoothstep(232,259,p.y))
		# The rear hand is on the reins and stays with its own forearm.
		var hand := smoothstep(166,186,p.y)*(1.0-smoothstep(207,224,p.y))*(1.0-smoothstep(168,186,p.x))*smoothstep(130,146,p.x)
		return v.lerp(grip*p, hand)
	v = p.lerp(torso*p, 1.0-smoothstep(245,293,p.y))
	v = v.lerp(head*p, 1.0-smoothstep(153,174,p.y))
	v = v.lerp(trim*p, (1.0-smoothstep(111,150,p.x))*(1.0-smoothstep(109,128,p.y)))
	var rear := smoothstep(191,221,p.y)*(1.0-smoothstep(250,265,p.y))*(1.0-smoothstep(145,166,p.x))
	var front := smoothstep(229,264,p.x)*smoothstep(175,197,p.y)*(1.0-smoothstep(226,244,p.y))
	return v.lerp(grip*p, maxf(front,rear))


static func support_length(rig: Rig, index: int) -> float:
	return RUN_SUPPORT[index] if rig.cavalry else 0.55


## Far hind, near hind, far fore, near fore. During each support interval
## the sole cancels actual world displacement. Compressed runs have a free,
## tucking hoof stroke; infantry supports one side through the crossing.
static func sole_offset(rig: Rig, index: int, gait: float) -> Vector2:
	var local := fposmod(gait + rig.stride_offsets[index], 1.0)
	var support := support_length(rig, index)
	var travel := rig.travel_per_cycle
	var span := travel * support * 0.5
	var position := rig.sole_tracks[index]
	if local < support:
		position.x += span - travel * local
	else:
		var swing := (local - support) / (1.0 - support)
		# A small ease past the endpoints carries the same speed through first
		# contact and toe-off. During the airborne phase the knee takes over.
		position.x += lerpf(-span, span, smoothstep(0.0, 1.0, swing))
		position.x -= (8.0 if rig.cavalry else 5.0) * sin(TAU * swing)
		position.y -= (RUN_LIFT[index] if rig.cavalry else 19.0) * sin(PI * swing)
	return position - rig.legs[index][3]


static func _segment(rest_a: Vector2, rest_b: Vector2, placed_a: Vector2, placed_b: Vector2) -> Transform2D:
	var source := rest_b - rest_a
	var target := placed_b - placed_a
	var align := Transform2D(source.angle_to(target), Vector2.ZERO)
	# A little longitudinal extension covers the subpixel joint spacing
	# difference between the foreshortened source pose and the contact pose.
	var along := target.normalized()
	var stretch := target.length() / source.length()
	align.x += along * (align.x.dot(along) * (stretch - 1.0))
	align.y += along * (align.y.dot(along) * (stretch - 1.0))
	align.origin = placed_a - align.basis_xform(rest_a)
	return align


## Solve the knee in the original bend direction. The painted foot is a
## separate rigid joint with its own toe-off rotation and ground contact.
static func _leg_transforms(rig: Rig, idx: int, action: StringName, frame: int) -> Array[Transform2D]:
	var marks: PackedVector2Array = rig.legs[idx]
	var off := Vector2.ZERO
	var hip := marks[0]
	var toe_angle := 0.0
	if action in [&"walk", &"charge", &"ride_attack"]:
		var phase := float(frame) / STRIDES
		off = sole_offset(rig, idx, phase)
		var local := fposmod(phase + rig.stride_offsets[idx], 1.0)
		var support := support_length(rig, idx)
		if rig.cavalry:
			if action != &"ride_attack":
				hip.y += _horse_lift(phase)
			# The original tucked far forehoof has a different unweighted angle.
			toe_angle = [-15.0, -13.0, 13.0, 33.0][idx]
		if local > support:
			var swing := (local - support) / (1.0 - support)
			toe_angle += (-28.0 if rig.cavalry else -14.0) * sin(TAU * swing)
	elif action == &"attack" and not rig.cavalry:
		var k := _key(rig, frame)
		# The rear foot bears the drawback. Through contact the forward foot
		# remains planted while its upper leg bears the advancing shoulder.
		hip += Vector2(k.x * (0.16 if idx == 0 else 0.38), k.y * 0.36)
	else:
		return [Transform2D.IDENTITY, Transform2D.IDENTITY, Transform2D.IDENTITY]
	var foot := _pivot(marks[3], toe_angle, off)
	var ankle := foot * marks[2]
	var axis := hip.direction_to(ankle)
	var gap := maxf(hip.distance_to(ankle), 0.001)
	var upper := marks[0].distance_to(marks[1])
	var lower := marks[1].distance_to(marks[2])
	var reachable_gap := clampf(gap, absf(upper - lower) + 0.1, (upper + lower) * 0.999)
	var knee_along := (upper * upper - lower * lower + reachable_gap * reachable_gap) / (2.0 * reachable_gap)
	var knee_across := sqrt(maxf(0.0, upper * upper - knee_along * knee_along))
	var bend_sign := signf((marks[2] - marks[0]).cross(marks[1] - marks[0]))
	if rig.cavalry:
		bend_sign = -1.0
	var normal := Vector2(-axis.y, axis.x)
	var knee := hip + axis * (knee_along * gap / reachable_gap) + normal * knee_across * bend_sign
	return [_segment(marks[0], marks[1], hip, knee), _segment(marks[1], marks[2], knee, ankle), foot]


static func _leg_vertex(p: Vector2, marks: PackedVector2Array, bones: Array[Transform2D], mounted: bool) -> Vector2:
	var hip_blend := smoothstep(marks[0].y - 2, marks[0].y + (24.0 if mounted else 16.0), p.y)
	var upper := (p + (bones[0] * marks[0] - marks[0])).lerp(bones[0] * p, hip_blend)
	var lower := upper.lerp(bones[1] * p, smoothstep(marks[1].y - 8, marks[1].y + 8, p.y))
	return lower.lerp(bones[2] * p, smoothstep(marks[2].y - 7, marks[2].y + 3, p.y))


static func _topo(rig: Rig, legs_only: bool) -> Dictionary:
	var key := Vector2i(int(rig.cavalry), int(legs_only))
	if _topology.has(key): return _topology[key]
	var rest := PackedVector2Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	var layers := PackedInt32Array()
	var count := rig.legs.size()
	var first_layer := 2 if legs_only else 0
	var limit := count+2 if legs_only else 2
	var atlas_size := Vector2(2,1+count/2) * rig.canvas_size
	for plane in range(first_layer, limit):
		var lo := Vector2.ZERO
		var hi := rig.canvas_size
		var nx := 39 if plane == 0 else 1
		var ny := 34 if plane == 0 else 1
		if plane >= 2:
			var marks: PackedVector2Array = rig.legs[plane-2]
			lo.x = minf(marks[0].x,marks[3].x)-55
			hi.x = maxf(marks[0].x,marks[3].x)+55
			lo.y = marks[0].y-30
			hi.y = rig.canvas_size.y
			nx = 8
			ny = 14
		var first := rest.size()
		var offset := Vector2(plane%2,plane/2)*rig.canvas_size
		for j in ny+1:
			for i in nx+1:
				var point := Vector2(lerpf(lo.x,hi.x,float(i)/nx),lerpf(lo.y,hi.y,float(j)/ny))
				rest.append(point)
				uv.append((offset+point)/atlas_size)
				layers.append(plane)
				if i==0 or j==0: continue
				var last := first+j*(nx+1)+i
				indices.append_array(PackedInt32Array([last-nx-2,last,last-1,last-nx-2,last-nx-1,last]))
	_topology[key] = {"rest": rest, "uv": uv, "indices": indices, "layers": layers}
	return _topology[key]


static func mesh(rig: Rig, action: StringName, frame: int, legs_only: bool, aim_offset := 0.0) -> ArrayMesh:
	if action == &"attack" and (frame <= 3 or frame >= RECOVER):
		aim_offset = 0.0
	var key := "%s:%s:%s:%d:%d" % [rig.cavalry, legs_only, action, frame, int(aim_offset)]
	if _meshes.has(key): return _meshes[key]
	var buffers := _topo(rig,legs_only)
	var points: PackedVector2Array = buffers.rest
	var layers: PackedInt32Array = buffers.layers
	var vertices := PackedVector2Array()
	var poses: Array = []
	var b := _upper_pose(rig,action,frame,aim_offset)
	if legs_only:
		for k in rig.legs.size(): poses.append(_leg_transforms(rig,k,action,frame))
	for i in points.size():
		var p := points[i]
		var plane := layers[i]
		if plane==0: vertices.append(_upper_vertex(rig,p,b))
		elif plane==1: vertices.append(b.weapon*p)
		else: vertices.append(_leg_vertex(p,rig.legs[plane-2],poses[plane-2],rig.cavalry))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = buffers.uv
	arrays[Mesh.ARRAY_INDEX] = buffers.indices
	var baked := ArrayMesh.new()
	baked.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	_meshes[key]=baked
	return baked


static func paint(rig: Rig, canvas: CanvasItem, profile: Resource, side: int, action: StringName,
		elapsed: float, p: float, hit: float, end: float, stride: float, tint: Color, aim_offset := 0.0) -> bool:
	var atlas := rig.blue_atlas if side == 0 else rig.red_atlas
	if atlas == null or not profile.standee_for(side): return false
	if action not in [&"walk",&"charge",&"attack",&"hit",&"idle",&"die"]: return false
	var frame := sample_frame(action,elapsed,p,hit,end)
	var rect: Rect2 = profile.standee_rect()
	var scale := rect.size.y / rig.canvas_size.y
	var reg := Transform2D(0.0,Vector2.ONE*scale,0.0,rect.position)
	var legs_action := action
	var legs_frame := frame
	if rig.cavalry and action == &"attack":
		legs_action = &"ride_attack"
		legs_frame = sample_frame(&"walk",stride,0,hit,end)
	elif action in [&"die",&"hit",&"idle"]:
		legs_action = &"idle"
		legs_frame = 0
	canvas.draw_mesh(mesh(rig,legs_action,legs_frame,true),atlas,reg,tint)
	canvas.draw_mesh(mesh(rig,action,frame,false,aim_offset),atlas,reg,tint)
	return true


static func impact(rig: Rig, canvas: CanvasItem, start: Vector2, end: Vector2, age: float, duration: float, _radius: float, _depth_scale: float, quality: int, charged := false) -> void:
	if not rig.strike_light or duration <= 0 or age < 0 or age >= duration: return
	var t := age / duration
	var towards := (end-start).normalized()
	var stamp := rig.strike_light
	var span := (46.0 if charged else (31.0 if rig.cavalry else 23.0)) * (1.0-0.26*t)
	var ink := Color("ffda9f") if rig.cavalry else Color("dbebff")
	ink.a = 1.0-smoothstep(0.05,0.88,t)
	# A short glancing light for a pike; a forward, brass-coloured flare for a lance.
	var accent_angle := (-0.28 if rig.cavalry else 0.32) * signf(towards.x)
	var x := towards.rotated(accent_angle)*span
	var y := x.orthogonal()*stamp.get_height()/float(stamp.get_width())
	var at := end-x*0.28-y*0.60
	var uv := PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN])
	canvas.draw_primitive(PackedVector2Array([at,at+x,at+x+y,at+y]),PackedColorArray([ink]),uv,stamp)
	if charged and quality > 0:
		var offset := towards*(4.0+5.0*t)
		ink.a *= 0.37
		canvas.draw_primitive(PackedVector2Array([at+offset,at+offset+x*0.62,at+offset+(x+y)*0.62,at+offset+y*0.62]),PackedColorArray([ink]),uv,stamp)
