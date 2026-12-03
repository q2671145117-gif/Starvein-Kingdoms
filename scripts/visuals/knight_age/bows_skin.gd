extends RefCounted
## The already drawn bow is lowered, loaded, drawn against the cheek, and loosed.
## Only material from the current character's painting and separate illustrated
## effects is sampled. The caller owns the foot projection and team reflection.
const Rig = preload("res://scripts/visuals/knight_age/bows_rig.gd")
const CONTACT := 16
const END := 32
const GAIT := 32
const XS := 32
const YS := 34
const TORSO := 0
const LEGS := 1
const BOW := 2
static var _meshes := {}

class Pose:
	var weight := Vector2.ZERO
	var cheek := Vector2.ZERO
	var bow := Vector2.ZERO
	var bow_bend := 0.0
	var loose := 1.0
	var loaded := 0.0
	var bow_roll := 0.0
	var sweep := 0.0
	var stride := 0.0
	var lift := 0.0
	var crouch := 0.0
	var turn := 0.0
	var legs: Array[Transform2D] = []


static func sample(action: StringName, elapsed: float, progress: float, hit: float, end: float) -> Vector2i:
	match action:
		&"attack":
			if progress < hit:
				return Vector2i(2, mini(CONTACT - 1, floori(CONTACT * progress / maxf(hit, 0.001))))
			return Vector2i(2, CONTACT + roundi((END - CONTACT) * clampf((progress - hit) / maxf(end - hit, 0.001), 0, 1)))
		&"walk", &"charge":
			return Vector2i(1, floori(fposmod(elapsed, 1.0) * GAIT))
		&"hit":
			return Vector2i(3, roundi(clampf(elapsed / 0.28, 0, 1) * 10))
		&"die":
			return Vector2i(4, roundi(clampf(elapsed / 0.63, 0, 1) * 14))
		&"skill", &"cast":
			return Vector2i(5, roundi(clampf(elapsed / 0.55, 0, 1) * 18))
	return Vector2i(0, floori(fposmod(elapsed, 2.4) / 2.4 * 24))


static func posture(rig: Rig, state: Vector2i) -> Pose:
	var q := Pose.new()
	var hero := rig.hero
	var rest := rig.rest_draw
	var wind := 0.0
	q.cheek = Vector2(rest, 5)
	var carry := Vector2(-11, rig.bow_lowering)
	var carry_roll := 0.10 if hero else 0.14
	q.bow = carry
	q.bow_roll = carry_roll
	match state.x:
		0:
			wind = sin(TAU * state.y / 24.0)
			q.weight.y = -2.45 * wind if hero else -2.0 * wind
			q.sweep = wind * (4.0 if hero else 5.2)
			q.bow.y += wind * 1.8
		1:
			var phase := TAU * state.y / GAIT
			q.stride = sin(phase)
			q.lift = cos(phase)
			q.crouch = (13.0 if hero else 15.0) + pow(cos(phase), 2) * (1.7 if hero else 3.2)
			q.legs = _gait_joints(rig, q, state.y / float(GAIT))
			q.bow += Vector2(1.4 * q.stride, 2.4 * q.lift)
			q.sweep = -sin(phase - 0.4) * (7.8 if hero else 10.5)
			q.turn = 0.009 * sin(phase)
		2:
			var extend := Vector2(6 if hero else 3, -3)
			var cheek_anchor := Vector2(-3 if hero else 0, -4)
			if state.y < CONTACT:
				var t := state.y / float(CONTACT - 1)
				# Bring the bow back to meet the nocking hand, then open
				# both arms. The royal bow reaches a steady anchor earlier.
				var seat := smoothstep(0.0, 0.28 if hero else 0.35, t)
				var draw := smoothstep(0.25, 0.77, t) if hero else smoothstep(0.34, 0.94, t)
				var nocking_bow := Vector2(-62 if hero else -63, rig.bow_lowering * 0.68)
				var nocking_hand := Vector2(61 if hero else 58, 7)
				q.cheek = q.cheek.lerp(nocking_hand, seat).lerp(cheek_anchor, draw)
				q.bow = carry.lerp(nocking_bow, seat).lerp(extend, draw)
				q.bow_roll = lerpf(carry_roll, -0.027 if hero else -0.04, draw)
				q.bow_bend = lerpf(0, -15 if hero else -11, draw)
				q.loaded = smoothstep(0.06, 0.25, t)
				q.loose = 1.0 - smoothstep(0.22, 0.37, t)
				q.weight.x = lerpf(3.5 * seat, -4.0 if hero else -2.5, draw)
				q.sweep = 6.0 * draw
				q.turn = -0.026 * draw
			else:
				var u := (state.y - CONTACT) / float(END - CONTACT)
				var settle := smoothstep(0.14 if hero else 0.08, 0.94, u)
				var spring := exp(-u * 12.0) * sin(u * 25.0)
				q.cheek = (cheek_anchor + Vector2(-12 if hero else -9, -2)).lerp(Vector2(rest, 5), settle)
				q.bow = extend.lerp(carry, settle)
				q.bow_roll = lerpf(-0.027 if hero else -0.04, carry_roll, settle)
				q.bow_bend = 6.0 * (1 - settle) + 12.0 * spring
				q.weight.x = (-4.0 if hero else -2.5) * (1 - settle)
				q.turn = -0.026 * (1 - settle)
				q.sweep = lerpf(6.0, -5.0, smoothstep(0.0, 0.35, u)) * (1 - settle)
		3:
			var recoil := 1.0 - smoothstep(0, 1, state.y / 10.0)
			q.weight = Vector2(-5, 4) * recoil
			q.bow += Vector2(-8, 6) * recoil
			q.sweep = 12 * recoil
			q.turn = -0.035 * recoil
		4:
			var retire := smoothstep(0, 0.93, state.y / 14.0)
			q.weight = Vector2(-5, 8) * retire
			q.cheek += Vector2(4, 15) * retire
			q.crouch = 10 * retire
			q.bow += Vector2(-11, 13) * retire
			q.sweep = -11 * retire
			q.bow_roll += 0.10 * retire
		5:
			if not hero:
				var tail := 1.0 - smoothstep(0.12, 0.95, state.y / 18.0)
				q.cheek = q.cheek.lerp(Vector2(-22, -12), tail)
				q.bow = carry.lerp(Vector2(8, -5), tail)
				q.sweep = -11.0 * tail
				q.bow_bend = 5.0 * tail
				q.bow_roll = lerpf(carry_roll, -0.054, tail)
				q.turn = -0.025 * tail
				return q
			# At the instantaneous release the archer is braced beneath a high bow.
			# The string snaps away from the draw hand before the torso unwinds.
			var phase := state.y / 18.0
			var release := smoothstep(0.0, 0.13, phase)
			var recover := smoothstep(0.23, 0.95, phase)
			var brace := 1.0 - recover
			q.loose = release
			q.cheek = Vector2(-15, -15).lerp(Vector2(-32, -8), release).lerp(Vector2(rest, 5), recover)
			q.bow = Vector2(17, -32).lerp(carry, recover)
			q.weight = Vector2(-14 + 12 * release, 8) * brace
			q.sweep = lerpf(19.0, -22.0, release) * brace
			q.bow_bend = lerpf(-23.0, 6.0, release) * brace
			q.bow_roll = lerpf(-0.073, carry_roll, recover)
			q.turn = -0.061 * brace
	return q


# Both support feet move backwards linearly against the actor's forward travel.
# Hips/knees solve the pictured bone lengths; boots translate with the lifted ankle.
static func _gait_joints(r: Rig, q: Pose, phase: float) -> Array[Transform2D]:
	var joints: Array[Transform2D] = []
	for near in [false,true]:
		var h := r.near_hip if near else r.far_hip
		var k := r.near_knee if near else r.far_knee
		var a := r.near_ankle if near else r.far_ankle
		var p := fposmod(phase+(0.5 if near else 0.0),1.0)
		var t := 2.0*fposmod(p,0.5)
		var stride := lerpf(r.stride_half,-r.stride_half,t) if p<0.5 else lerpf(-r.stride_half,r.stride_half,smoothstep(0.0,1.0,t))
		var lift := 0.0 if p<0.5 else -(19.0 if r.hero else 22.0)*sin(t*PI)
		var h1 := h+Vector2(0,q.crouch)
		var destination := a+Vector2(stride+(-32 if near else 32),lift)
		var upper := k-h
		var lower := a-k
		var direction := h1.direction_to(destination)
		var d := clampf(h1.distance_to(destination),absf(upper.length()-lower.length())+0.001,upper.length()+lower.length()-0.001)
		var along := (upper.length_squared()-lower.length_squared()+d*d)/(2*d)
		var bend := sqrt(maxf(0,upper.length_squared()-along*along))
		var k1 := h1+along*direction+bend*Vector2(direction.y,-direction.x)
		var a1 := h1+direction*d
		for pair in [[h,h1,upper.angle_to(k1-h1)],[k,k1,lower.angle_to(a1-k1)],[a,a1,0.0]]:
			var tr := Transform2D(float(pair[2]),Vector2.ZERO)
			tr.origin = Vector2(pair[1])-tr.basis_xform(Vector2(pair[0]))
			joints.append(tr)
	return joints


static func _stepped_point(r: Rig, q: Pose, point: Vector2, near: bool) -> Vector2:
	var knee := r.near_knee if near else r.far_knee
	var ankle := r.near_ankle if near else r.far_ankle
	var i := 3 if near else 0
	var upper := q.legs[i]*point
	var shin := q.legs[i+1]*point
	var boot := q.legs[i+2]*point
	return upper.lerp(shin,smoothstep(knee.y-11,knee.y+11,point.y)).lerp(boot,smoothstep(ankle.y-12,ankle.y-2,point.y))


static func _shift(r: Rig, p: Vector2, q: Pose) -> Vector2:
	var hip := r.hips.y
	var upper := 1.0 - smoothstep(hip - 12, hip + 45, p.y)
	var offset := (q.weight + Vector2(0, q.crouch)) * upper
	var head := 1.0 - smoothstep(r.nock.y - 46, r.nock.y - 19, p.y)
	offset += ((p - r.crown).rotated(q.turn) - (p - r.crown)) * head
	# The tail/royal cape retain their individual outlines.
	var wind := 1.0 - smoothstep(45, 149, p.x)
	offset.x += wind * q.sweep * (0.65 + 0.35 * smoothstep(60, 145, p.y))
	# Close the sleeve onto the independently moving grip with a soft elbow.
	var cuff := r.bow_grip.x - (29 if r.hero else 24)
	var front_arm := smoothstep(r.bow_grip.x - 121, cuff - 12, p.x)
	front_arm *= 1.0 - smoothstep(26, 50, absf(p.y - r.bow_grip.y))
	offset += (_bow_point(r, p, q) - p - q.weight - Vector2(0, q.crouch)) * front_arm
	# Keep both the shoulder and the thumb end of the drawn bracer stable.
	var dx := smoothstep(r.near_shoulder.x - 14, r.nock.x - 16, p.x)
	dx *= 1.0 - smoothstep(r.nock.x + 9, r.nock.x + 118, p.x)
	var forearm := smoothstep(r.nock.y - 11, r.nock.y - 3, p.y)
	forearm *= 1.0 - smoothstep(r.nock.y + 13, r.nock.y + 29, p.y)
	var glove := dx * forearm
	offset += q.cheek * glove

	return p + offset


static func _bow_point(r: Rig, p: Vector2, q: Pose) -> Vector2:
	var local := p - r.bow_grip
	var tip := pow(smoothstep(42.0, 172.0, absf(local.y)), 1.4)
	local.x += q.bow_bend * tip
	return r.bow_grip + local.rotated(q.bow_roll) + q.bow + q.weight + Vector2(0, q.crouch)


static func _pose_mesh(r: Rig, state: Vector2i, q: Pose, legs := false, bow := false) -> ArrayMesh:
	var layer := BOW if bow else (LEGS if legs else TORSO)
	var key := 8192 * layer + (4096 if r.hero else 0) + state.x * 64 + state.y
	if _meshes.has(key):
		return _meshes[key]
	# Limiting the bow grid to the painted strip also keeps its bend to a
	# small fixed cache and reduces empty transparent triangle coverage.
	var columns := 10 if bow else XS
	var left := 320.0 / r.canvas.x if bow else 0.0
	var right := 467.0 / r.canvas.x if bow else 1.0
	var verts := PackedVector2Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for y in YS:
		for x in columns:
			var point := Vector2(lerpf(left, right, float(x) / (columns - 1)), float(y) / (YS - 1))
			var source := r.canvas * point
			var p := _bow_point(r, source, q) if bow else (_stepped_point(r,q,source,source.x>r.hips.x) if legs else _shift(r,source,q))
			verts.append(p)
			uv.append(point)
			if x > 0 and y > 0:
				var i := x + y * columns
				idx.append_array(PackedInt32Array([i-columns-1,i,i-1,i-columns-1,i-columns,i]))
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = verts
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	_meshes[key] = mesh
	return mesh


static func _stretched_ink(canvas: CanvasItem, ink: Texture2D, start: Vector2, end: Vector2,
		height: float, tint: Color, pivot := 0.5) -> void:
	var d := end-start
	if d.length_squared() < 0.0001 or not ink or tint.a <= 0.004:
		return
	var breadth := d.normalized().orthogonal() * height
	var a := start - breadth*pivot
	canvas.draw_primitive(PackedVector2Array([a,a+d,a+d+breadth,a+breadth]),
			PackedColorArray([tint]),PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]),ink)


static func _arrow_stamp(canvas: CanvasItem, ink: Texture2D, tip: Vector2, axis: Vector2,
		length: float, tint: Color) -> void:
	if not ink or axis.is_zero_approx():
		return
	var start := tip - axis.normalized() * length
	_stretched_ink(canvas, ink, start, tip, length * ink.get_height() / ink.get_width(), tint)


static func draw_body(r: Rig, canvas: CanvasItem, profile: Resource, side: int, action: StringName,
		elapsed: float, progress: float, hit: float, end: float, tint: Color) -> bool:
	var body := r.body if side==0 else r.red_body
	var bow := r.bow if side == 0 else r.red_bow
	if not body or not bow or not r.arrow or not r.strand or body.get_size() != r.canvas:
		return false
	var state := sample(action,elapsed,progress,hit,end)
	var q := posture(r,state)
	var rect: Rect2 = profile.standee_rect()
	var scale := rect.size / r.canvas
	var fit := Transform2D(Vector2(scale.x,0),Vector2(0,scale.y),rect.position)
	if state.x == 1:
		var cloak := r.walking_body if side == 0 else r.walking_red
		if not cloak or not r.walking_legs:
			return false
		canvas.draw_mesh(_pose_mesh(r,state,q,true),r.walking_legs,fit,tint)
		body = cloak
	canvas.draw_mesh(_pose_mesh(r,state,q),body,fit,tint)
	canvas.draw_mesh(_pose_mesh(r, state, q, false, true), bow, fit, tint)
	var top := _bow_point(r, r.upper_notch, q)
	var bottom := _bow_point(r, r.lower_notch, q)
	var hand := _shift(r,r.nock,q)
	var nock := hand.lerp(top.lerp(bottom,0.50), q.loose)
	# The draw thumb occludes the fibre locally. The paint ends on the
	# actual horn/tip registrations even as the limbs bend under load.
	var opening := 5.0 * (1.0 - q.loose)
	for notch in [top,bottom]:
		var to: Vector2 = notch
		_stretched_ink(canvas,r.strand,fit*(nock+nock.direction_to(to)*opening),fit*to,14*scale.y,tint)
	if q.loaded > 0.005:
		var tail := hand
		var facing := (fit * tail).direction_to(fit * _bow_shelf(r, q))
		var span := r.arrow.get_width() * scale.x
		_arrow_stamp(canvas,r.arrow,fit*tail+facing*span,facing,span,Color(tint,tint.a*q.loaded))
	return true


static func _bow_shelf(r: Rig, q: Pose) -> Vector2:
	return _bow_point(r, r.bow_grip + Vector2(-2, -13), q)


static func muzzle(r: Rig, profile: Resource, action: StringName,elapsed: float,progress: float,hit: float,end: float) -> Vector2:
	var state := sample(action, elapsed, progress, hit, end)
	# At the event boundary the projectile replaces the very same loaded
	# arrow tip, before the glove pulls away and the string springs back.
	if state.x == 2:
		state.y = mini(state.y, CONTACT - 1)
	var q := posture(r, state)
	var tail := _shift(r, r.nock, q)
	var shelf := _bow_shelf(r, q)
	var rect: Rect2 = profile.standee_rect()
	var scale := rect.size / r.canvas
	return rect.position + tail * scale + (tail * scale).direction_to(shelf * scale) * r.arrow.get_width() * scale.x


static func impact(r: Rig, canvas: CanvasItem,start: Vector2,end: Vector2,age: float,duration: float,quality: int) -> void:
	var t := clampf(age / maxf(duration,0.001),0,1)
	var axis := start.direction_to(end)
	if axis.is_zero_approx(): axis=Vector2.RIGHT
	var fade := 1.0 - smoothstep(0.24,0.98,t)
	var length := 39.0 if r.hero else 32.0
	# Ordinary arrows resolve in the model at release. The first contact
	# paint is shown immediately; the brief streak is purely presentation.
	var distance := start.distance_to(end)
	var sweep := clampf(age / clampf(distance / 2400.0, 0.026, 0.088), 0.0, 1.0)
	var arrowhead := start.lerp(end, sweep)
	_arrow_stamp(canvas,r.arrow,arrowhead,axis,length,Color(1,1,1,fade))
	var contact := Color(1,1,1,fade*0.90)
	var width := lerpf(13 if r.hero else 10, 32 if r.hero else 25, smoothstep(0,0.75,t))
	_arrow_stamp(canvas,r.impact,end+axis*width*0.45,axis,width,contact)
	if quality > 0:
		_arrow_stamp(canvas,r.wake,arrowhead-axis*(length*0.64 + 8*t),axis,
				lerpf(35,16,t),Color(1,1,1,fade*0.57))
