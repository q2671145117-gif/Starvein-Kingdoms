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
static var _meshes := {}

class Pose:
	var weight := Vector2.ZERO
	var cheek := Vector2.ZERO
	var bow := Vector2.ZERO
	var fletch := Vector2.ZERO
	var bow_bend := 0.0
	var loose := 0.0
	var loaded := 1.0
	var pitch := 0.0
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
	q.bow = Vector2(-4, rig.bow_lowering)
	q.bow_bend = 5
	q.pitch = 0.06 if hero else 0.11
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
			var before := state.y < CONTACT
			if before:
				var t := state.y / float(CONTACT - 1)
				# A steady cheek anchor for the hero; the scout raises the bow
				# first, then draws more quickly with a short settling beat.
				var tension := smoothstep(0.08, 0.82, t) if hero else smoothstep(0.20, 0.94, t)
				var raise := smoothstep(0, 0.66 if hero else 0.45, t)
				q.cheek = Vector2(lerpf(rest, -3.0 if hero else 0.0, tension), 5.0 * (1 - raise))
				q.bow = Vector2(lerpf(-4, 6 if hero else 2, tension), rig.bow_lowering * (1 - raise))
				q.bow_bend = lerpf(5, -4 if hero else -1, tension)
				q.weight.x = (-4.0 if hero else -1.6) * tension
				q.pitch *= 1.0 - raise
				q.sweep = 5.0 * tension
				q.turn = -0.015 * tension
			else:
				var u := (state.y - CONTACT) / float(END - CONTACT)
				# The nock travels back to the bow immediately; the draw hand
				# follows the string only during the next nocking motion.
				var spring := exp(-u * 18.0) * sin(u * 27.0)
				q.loose = 1.0 - smoothstep(0.51, 0.94, u)
				q.cheek = Vector2(lerpf(-15 if hero else -10, rest, smoothstep(0.18, 0.88, u)),
						-9 * (1.0 - smoothstep(0.22, 0.81, u)) + 5.0 * u)
				q.bow = Vector2(lerpf(8, -4, u), rig.bow_lowering * smoothstep(0.24, 0.89, u))
				q.bow_bend = lerpf(4, 5, u) + 10 * spring
				q.loaded = smoothstep(0.47, 0.83, u)
				q.fletch = Vector2(-20, -15) * (1 - q.loaded)
				q.pitch = lerpf(-0.12, 0.06 if hero else 0.11, q.loaded)
				q.sweep = -7 * (1 - u)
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
			q.loaded = 1 - smoothstep(0.42, 1, retire)
			q.pitch += 0.10 * retire
		5:
			# The independent piercing event is instantaneous. The displayed body
			# follows through on the extended gilded longbow after the event.
			var tail := 1.0 - smoothstep(0.12, 0.95, state.y / 18.0)
			q.cheek += Vector2(-56, -17) * tail
			q.bow += Vector2(18, -24) * tail
			q.sweep = -11.0 * tail
			q.bow_bend += 5.0 * tail
			q.loose = tail
			q.loaded = 1 - tail
			q.turn = -0.025 * tail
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
	# The front hand and riser move together. Add flex only toward the limb tips.
	var limb_edge := lerpf(365, 323, clampf(absf(p.y - r.bow_grip.y) / 124.0, 0, 1))
	var limb := smoothstep(limb_edge - 22, limb_edge, p.x)
	var forward_arm := smoothstep(291, 390, p.x) * (1 - smoothstep(18, 46, absf(p.y - r.bow_grip.y)))
	offset += q.bow * maxf(limb, forward_arm)
	offset.x += q.bow_bend * limb * pow(clampf(absf(p.y - r.bow_grip.y) / 158.0, 0, 1), 1.5)
	# Weight the near elbow and wrist. Keep the grip and bracer relatively rigid.
	var dx := smoothstep(r.near_shoulder.x-12, r.nock.x-13, p.x) * (1-smoothstep(r.nock.x+3, r.nock.x+43, p.x))
	var glove := dx * (1-smoothstep(15, 32, absf(p.y-r.nock.y)))
	offset += q.cheek * glove

	return p + offset


static func _pose_mesh(r: Rig, state: Vector2i, q: Pose, legs := false) -> ArrayMesh:
	var key := (8192 if legs else 0) + (4096 if r.hero else 0) + state.x * 64 + state.y
	if _meshes.has(key):
		return _meshes[key]
	var verts := PackedVector2Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for y in YS:
		for x in XS:
			var point := Vector2(float(x)/(XS-1), float(y)/(YS-1))
			var source := r.canvas * point
			var p := _stepped_point(r,q,source,source.x>r.hips.x) if legs else _shift(r,source,q)
			verts.append(p)
			uv.append(point)
			if x > 0 and y > 0:
				var i := x + y*XS
				idx.append_array(PackedInt32Array([i-XS-1,i,i-1,i-XS-1,i-XS,i]))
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
	if not body or not r.arrow or not r.strand or body.get_size() != r.canvas:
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
	var top := _shift(r,r.upper_notch,q)
	var bottom := _shift(r,r.lower_notch,q)
	var hand := _shift(r,r.nock,q)
	var nock := hand.lerp(top.lerp(bottom,0.50), q.loose)
	# The dart and milk-white fibre travel on the same hand/nock registration.
	var opening := (6.0 if r.hero else 8.0) * (1-q.loose)
	for notch in [top,bottom]:
		var to: Vector2 = notch
		_stretched_ink(canvas,r.strand,fit*(nock+nock.direction_to(to)*opening),fit*to,14*scale.y,tint)
	if q.loaded > 0.005:
		var tail := nock + q.fletch + Vector2(3,-2)
		var facing := Vector2.from_angle(q.pitch + (-0.048 if r.hero else -0.025))
		var span := r.arrow.get_width() * scale.x
		_arrow_stamp(canvas,r.arrow,fit*tail+facing*span,facing,span,Color(tint,tint.a*q.loaded))
	return true


static func muzzle(r: Rig, profile: Resource, action: StringName,elapsed: float,progress: float,hit: float,end: float) -> Vector2:
	var q := posture(r,sample(action,elapsed,progress,hit,end))
	var p := _shift(r,r.bow_grip,q) + Vector2(29,-13)
	var rect: Rect2 = profile.standee_rect()
	return rect.position+p*rect.size/r.canvas


static func impact(r: Rig, canvas: CanvasItem,start: Vector2,end: Vector2,age: float,duration: float,quality: int) -> void:
	var t := clampf(age / maxf(duration,0.001),0,1)
	var axis := start.direction_to(end)
	if axis.is_zero_approx(): axis=Vector2.RIGHT
	var fade := 1.0 - smoothstep(0.24,0.98,t)
	var length := 39.0 if r.hero else 32.0
	_arrow_stamp(canvas,r.arrow,end+axis*2*t,axis,length,Color(1,1,1,fade))
	var contact := Color(1,1,1,fade*0.90)
	var width := lerpf(13 if r.hero else 10, 32 if r.hero else 25, smoothstep(0,0.75,t))
	_arrow_stamp(canvas,r.impact,end+axis*width*0.45,axis,width,contact)
	if quality > 0:
		_arrow_stamp(canvas,r.wake,end-axis*(length*0.64 + 8*t),axis,
				lerpf(35,16,t),Color(1,1,1,fade*0.57))
