extends RefCounted
## Flight choreography in the coordinates of the approved three-plane painting.
## The shoulder carries the wrist; the wrist leads the fingers on recovery.
const SkyMotion := preload("res://scripts/visuals/legendary_age/sky_motion.gd")
const DESIGN := preload("res://resources/visuals/legendary_age/sky_wyvern.tres")
const FLIGHT_PLANES := preload("res://assets/art/animation/legendary_sky/wyvern_flight_planes.png")
const CHEST := Vector2(303, 191)
const NECK := Vector2(331, 171)
const LIPS := Vector2(393, 132)
const JAW_PHASES := preload("res://assets/art/vfx/wyvern_wind/jaw_phases.png")
const JAW_CELL := Vector2(52, 48)
const JAW_ORIGIN := Vector2(350, 116)
const NEAR_WRIST := Vector2(198, 48)
const FAR_WRIST := Vector2(429, 88)
const TAIL_JOINTS := [Vector2(238,204), Vector2(165,246), Vector2(94,246)]
const ACTIONS := [&"idle",&"fly",&"charge",&"attack",&"hit",&"die"]

# Shoulder sweep, distal fold, shoulder extension and trailing membrane camber.
# The power stroke is quick; the curled wing has a longer, lighter recovery.
const BEAT_KEYS := [0, 4, 10, 14, 20, 26, 32]
const BEAT := [
	Vector4(-11,-5,0,0), Vector4(-12,-9,0,-2), Vector4(22,-8,1,3),
	Vector4(31,2,1,8), Vector4(20,27,.35,13),
	Vector4(-2,25,0,5), Vector4(-11,-5,0,0)]
const STRIKE_KEYS := [0, 5, 8, 12, 15, 21, 26, 30]
const STRIKE_WING := [
	Vector4(1,4,.3,1), Vector4(-7,4,.2,2), Vector4(-11,9,.4,4),
	Vector4(12,5,.9,6), Vector4(18,6,1,7), Vector4(19,5,1,7),
	Vector4(5,-3,.6,3), Vector4(1,4,.3,1)]
# Body pitch (degrees), forward/downward displacement and neck reach.
const STRIKE_BODY := [
	Vector4(0,0,0,0), Vector4(-4,-4,-3,-.2), Vector4(-11,-12,-6,-.68),
	Vector4(7,-2,3,.75), Vector4(8,-4,5,.70), Vector4(6,-5,4,.52),
	Vector4(1,-3,1,.16), Vector4(0,0,0,0)]
const DEPART_KEYS := [0, 6, 13, 20, 28]
const DEPART_WING := [
	Vector4(2,2,.4,1), Vector4(-9,-8,1,0), Vector4(-4,0,1,4),
	Vector4(13,24,0,12), Vector4(30,37,0,13)]
const DEPART_BODY := [
	Vector4(0,0,0,0), Vector4(-7,-3,-5,-.3), Vector4(-12,-6,2,-.25),
	Vector4(-5,-8,14,-.15), Vector4(4,-10,28,.1)]
static var _meshes := {}
static var _jaws: Array[ArrayMesh] = []


static func gape(frame: int) -> float:
	return smoothstep(3, 12, frame) * (1.0 - smoothstep(20, 29, frame))


static func _jaw_mesh(frame: int) -> ArrayMesh:
	if _jaws.is_empty():
		_jaws.resize(8)
	if _jaws[frame]:
		return _jaws[frame]
	var uv := float(frame) / 8.0
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector2Array([JAW_ORIGIN, JAW_ORIGIN + Vector2(JAW_CELL.x,0),
			JAW_ORIGIN + JAW_CELL, JAW_ORIGIN + Vector2(0,JAW_CELL.y)])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(uv,0),Vector2(uv+.125,0),
			Vector2(uv+.125,1),Vector2(uv,1)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0,1,2,0,2,3])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_jaws[frame] = mesh
	return mesh


## Shape-preserving Hermite tracks, with matching slopes on the loop seam.
static func _curve(keys: Array, values: Array, t: float, looped := false) -> Vector4:
	var last := keys.size() - 1
	t = fposmod(t, keys[last]) if looped else clampf(t, keys[0], keys[last])
	var i := 0
	while i + 1 < last and t > keys[i+1]:
		i += 1
	var prev := i-1 if i>0 else (last-1 if looped else i)
	var next := i+2 if i+2<=last else (1 if looped else last)
	var start: Vector4 = values[i]
	var finish: Vector4 = values[i+1]
	var before: Vector4 = values[prev]
	var after: Vector4 = values[next]
	var span: float = keys[i+1] - keys[i]
	var prev_span: float = keys[i+1] - keys[prev]
	var next_span: float = keys[next] - keys[i]
	if looped and prev > i: prev_span += keys[last]
	if looped and next <= i: next_span += keys[last]
	var a := (finish-before) * (span / prev_span)
	var b := (after-start) * (span / next_span)
	var u := (t - float(keys[i])) / span
	var uu := u*u
	return start*(2*uu*u-3*uu+1) + a*(uu*u-2*uu+u) + finish*(3*uu-2*uu*u) + b*(uu*u-uu)


static func _wing_pose(action: StringName, frame: float, far: bool) -> Vector4:
	# The far shoulder follows the near one by just under one physical tick
	# at the working cadence. Avoid a mirrored cardboard silhouette.
	var lag := 0.84 if far else 0.0
	var beat := _curve(BEAT_KEYS, BEAT, frame-lag, true)
	match action:
		&"idle":
			return Vector4(beat.x*.61-2, beat.y*.6+3, beat.z*.6, beat.w*.63)
		&"charge":
			return Vector4(beat.x*.66+6, beat.y*.75+11, beat.z*.72, beat.w*.9)
		&"attack":
			return _curve(STRIKE_KEYS, STRIKE_WING, frame-lag)
		&"hit":
			var recoil := sin(PI*pow(frame/16.0, .69))
			return Vector4(-15, 19, .5, 12)*recoil
		&"die":
			return _curve(DEPART_KEYS, DEPART_WING, frame-lag)
	return beat


static func _body_pose(action: StringName, frame: int) -> Vector4:
	var phase := TAU * frame / SkyMotion.LOOP
	match action:
		&"attack":
			return _curve(STRIKE_KEYS, STRIKE_BODY, frame)
		&"hit":
			var recoil := sin(PI*pow(frame/16.0, .69))
			return Vector4(-12, -9, -4, -.62)*recoil
		&"die":
			return _curve(DEPART_KEYS, DEPART_BODY, frame)
		&"charge":
			return Vector4(7+1.1*sin(phase), 4, 1.6*cos(phase), .3)
		&"idle":
			return Vector4(1.0*sin(phase+.4), 0, 1.8*cos(phase-.4), 0)
	return Vector4(1.6*sin(phase+.4), 0, 3.2*cos(phase-.4), .1)


static func _turn(point: Vector2, joint: Vector2, radians: float) -> Vector2:
	return joint + (point-joint).rotated(radians)


static func _plane_point(point: Vector2, far: bool, pose: Vector4) -> Vector2:
	var shoulder: Vector2 = DESIGN.far_root if far else DESIGN.near_root
	var wrist := FAR_WRIST if far else NEAR_WRIST
	var tip: Vector2 = DESIGN.far_tip if far else DESIGN.near_tip
	var sign_x := 1.0 if far else -1.0
	var span := clampf((point.x-shoulder.x)*sign_x / absf(tip.x-shoulder.x), 0, 1)
	var finger := smoothstep(-8, absf(tip.x-wrist.x)*.67, (point.x-wrist.x)*sign_x)
	# Skin distal fingers about the actual wrist, then carry the entire plane
	# with the shoulder. Printed cloud markings stay on the membrane.
	var p := _turn(point, wrist, deg_to_rad(sign_x*pose.y*finger))
	var trailing := smoothstep(12, 96, point.y-wrist.y)*smoothstep(.08,.76,span)
	p.y += pose.w*trailing
	p.x += sign_x*pose.z*span*(7 if far else 12)
	return _turn(p, shoulder, deg_to_rad(sign_x*pose.x*(.86 if far else 1.0)))


static func _spine(point: Vector2, body: Vector4, phase: float, action: StringName) -> Vector2:
	var reach := body.w
	# A rigid head on a short articulated neck preserves the eyes, snout and horns.
	var neck_weight := smoothstep(240,317,point.x)*(1.0-smoothstep(142,189,point.y))
	var p := _turn(point, NECK, deg_to_rad(-5.0*reach)*neck_weight)
	p += Vector2(10,3)*reach*neck_weight
	# Flexion travels from the sacrum through the mid-tail to the painted tuft.
	var tail := smoothstep(195,220,point.y)
	var beat := .52 if action==&"idle" else 1.0
	var tail_phase := phase-1.3
	for i in 3:
		var joint: Vector2 = TAIL_JOINTS[i]
		var influence := tail*(1.0-smoothstep(joint.x-18, joint.x+6,point.x))
		var angle := (2.4+1.3*i)*sin(tail_phase-.74*i)*beat - (1.8-.42*i)*body.w
		p = _turn(p, joint, deg_to_rad(angle)*influence)
	# Digits of each foot lead at contact, then fold against the belly.
	var foot := smoothstep(221,276,point.y)*smoothstep(184,210,point.x)
	var forward := smoothstep(231,270,point.x)
	var joint := Vector2(229+46*forward,215)
	var kick := -5*sin(phase-.45-forward)*beat - (18+4*forward)*reach
	return _turn(p,joint,deg_to_rad(kick)*foot)


static func _chest_transform(pose: Vector4) -> Transform2D:
	var xf := Transform2D(deg_to_rad(pose.x), Vector2.ZERO)
	xf.origin = CHEST + Vector2(pose.y,pose.z) - xf*CHEST
	return xf


static func pose_mesh(action: StringName, frame: int, crowd: bool) -> ArrayMesh:
	if action==&"walk": action=&"fly"
	var key := Vector3i(ACTIONS.find(action),frame,int(crowd))
	if _meshes.has(key): return _meshes[key]
	var topo := SkyMotion._base(DESIGN,crowd)
	var body := _body_pose(action,frame)
	var xf := _chest_transform(body)
	var near := _wing_pose(action,frame,false)
	var far := _wing_pose(action,frame,true)
	var phase := TAU*frame/SkyMotion.LOOP
	var src: PackedVector2Array=topo.pts
	var points := PackedVector2Array()
	points.resize(src.size())
	for i in src.size():
		var point := src[i]
		match topo.group[i]:
			0: point = _plane_point(point,true,far)
			1: point = _plane_point(point,false,near)
			2: point = _spine(point,body,phase,action)
		points[i] = xf*point
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = topo.uv
	arrays[Mesh.ARRAY_INDEX] = topo.triangles
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	_meshes[key]=result
	return result



static func _placement(profile: Resource, action: StringName, frame: int, target: Vector2) -> Transform2D:
	var rect: Rect2 = profile.standee_rect()
	var scale := rect.size/Vector2(DESIGN.canvas_size)
	var base := Transform2D(0,scale,0,rect.position)
	if action != &"attack" or not target.is_finite(): return base
	# Aim a bounded bank into the real local target; the same matrix positions
	# the actual muzzle socket on both sides without inventing a new range.
	var aim := target-base*CHEST
	var bank := clampf(atan2(aim.y,maxf(1,aim.x))-.32,-.16,.20)
	var impulse := maxf(0,_body_pose(action,frame).w)
	var steer := Transform2D(bank*impulse,Vector2.ZERO)
	steer.origin = CHEST - steer*CHEST
	return base*steer


static func socket(profile: Resource, action: StringName, frame: int, target := Vector2.INF) -> Vector2:
	var pose := _body_pose(action,frame)
	var open := gape(frame) if action == &"attack" else 0.0
	var lip_center := LIPS + Vector2(-2.0, 6.5)*open
	var point := _spine(lip_center,pose,TAU*frame/SkyMotion.LOOP,action)
	return _placement(profile,action,frame,target) * (_chest_transform(pose)*point)


static func paint(canvas: CanvasItem, profile: Resource, action: StringName, frame: int, tint: Color,
		target := Vector2.INF) -> bool:
	if action not in [&"idle",&"walk",&"fly",&"charge",&"attack",&"hit",&"die"]: return false
	var xf := _placement(profile,action,frame,target)
	var ink := tint
	if action == &"charge":
		# The faint wake belongs behind the tail; it never marks a simulated hit.
		var wake := xf * Vector2(121, 234)
		SkyMotion.Stamp.stamp(canvas,SkyMotion.WIND,wake,Vector2.RIGHT,44,Color(1,1,1,.28*tint.a),11)
	elif action == &"die":
		# Unload the weight into the air before the folded silhouette fades.
		var t := frame/28.0
		ink.a = minf(1.0,tint.a/maxf(.01,1.0-t)) * (1.0-smoothstep(.15,.98,t))
		var drift := xf * Vector2(210-80*t, 229-63*t)
		SkyMotion.Stamp.stamp(canvas,SkyMotion.WIND,drift,Vector2(1,-.16),
				26+35*t,Color(1,1,1,.68*sin(PI*t)),9+9*t)
	canvas.draw_mesh(pose_mesh(action,frame,SkyMotion.Crowd.is_active(canvas)),FLIGHT_PLANES,xf,ink)
	if action == &"attack":
		var index := roundi(gape(frame)*7.0)
		if index > 0:
			var body := _body_pose(action,frame)
			# Every vertex of the bill lies in the rigid head region used by _spine.
			var head := Transform2D(deg_to_rad(-5.0*body.w),Vector2.ZERO)
			head.origin = NECK - head*NECK + Vector2(10,3)*body.w
			canvas.draw_mesh(_jaw_mesh(index),JAW_PHASES,xf*_chest_transform(body)*head,ink)
	return true
