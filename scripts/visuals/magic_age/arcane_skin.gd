extends RefCounted
## Skin only painted cloth. The full staff, crystals and grip travel rigidly
## together. The two painted boot plates step underneath the hem.
const CrowdDetail := preload("res://scripts/visuals/magic_age/crowd_detail.gd")
const Rig := preload("res://scripts/visuals/magic_age/arcane_ink.gd")
const CONTACT := 16
const END := 34
const GAIT := 32
const GRID := Vector2i(25,35)
static var poses := {}
static var quads := {}

class Pose:
	var torso := Vector2.ZERO
	var cloth := Vector2.ZERO
	var pole := Vector2.ZERO
	var free_hand := Vector2.ZERO
	var angle := 0.0
	var far_foot := Vector2.ZERO
	var near_foot := Vector2.ZERO

static func sample(action: StringName, elapsed: float, progress: float, hit: float, end: float) -> Vector2i:
	match action:
		&"attack":
			if progress < hit:
				return Vector2i(2,clampi(floori(CONTACT*progress/maxf(0.001,hit)),0,CONTACT-1))
			return Vector2i(2,CONTACT+roundi((END-CONTACT)*clampf((progress-hit)/maxf(0.001,end-hit),0,1)))
		&"walk", &"charge": return Vector2i(1,floori(fposmod(elapsed,1.0)*GAIT))
		&"hit": return Vector2i(3,roundi(12*clampf(elapsed/0.28,0,1)))
		&"die": return Vector2i(4,roundi(18*clampf(elapsed/0.63,0,1)))
		&"storm", &"skill", &"cast": return Vector2i(5,roundi(24*clampf(elapsed/0.62,0,1)))
		&"barrier": return Vector2i(6,roundi(24*clampf(elapsed/0.62,0,1)))
	return Vector2i(0,floori(fposmod(elapsed,2.4)*10.0))

static func foot(r: Rig, p: float, near: bool) -> Vector2:
	var phase := fposmod(p+(0.5 if near else 0.0),1.0)
	var swing := phase>=0.5
	var t := fposmod(phase,0.5)*2
	var span := r.stride_half
	var x := lerpf(-span,span,smoothstep(0,1,t)) if swing else lerpf(span,-span,t)
	return Vector2(x + (-21 if near else 21), -(14 if r.hero else 19)*sin(t*PI) if swing else 0.0)

static func pose(r: Rig, state: Vector2i) -> Pose:
	var q := Pose.new()
	var k := state.y
	match state.x:
		0:
			var s := sin(k * TAU / 24.0)
			q.torso = Vector2(0,-2.4*s)
			q.cloth = Vector2(-3.6*s,1.1*s)
			q.angle = (0.009 if r.hero else 0.013)*s
			q.pole = Vector2(0, -1.7*s)
			q.free_hand = Vector2(1.4*s,-1.9*s)
		1:
			var p := k/float(GAIT)
			q.near_foot = foot(r,p,true)
			q.far_foot = foot(r,p,false)
			var s := sin(TAU*p)
			q.torso = Vector2(-2.2*s, 1.4+2.7*cos(2*TAU*p))
			q.cloth = Vector2(s*(11 if r.hero else 13), -3.4*absf(s))
			q.angle = (0.016 if r.hero else 0.026)*s
			q.pole = Vector2(-2.3*s, q.torso.y*0.8)
			q.free_hand = Vector2(4*s,-2*s)
		2:
			var phase := k/float(CONTACT)
			# Start the forward stroke in the last quarter of the windup.
			# Its endpoint still belongs exclusively to the model's contact step.
			var stroke := smoothstep(0.70,1.0,phase)
			var wind := smoothstep(0,0.66,phase)*(1.0-stroke) if k<CONTACT else 0.0
			var release := (1.0-smoothstep(0.06,0.98,(k-CONTACT)/float(END-CONTACT))) if k>=CONTACT else 0.92*stroke
			if r.hero:
				# Lift the gilded astrolabe, then present the open left palm.
				q.angle = -0.115*wind + 0.138*release
				q.pole = Vector2(-7,-24)*wind + Vector2(13,-7)*release
				q.free_hand = Vector2(-9,-21)*wind + Vector2(13,-25)*release
				q.torso = Vector2(-3,2)*wind + Vector2(4,-2)*release
				q.cloth = Vector2(7,-3)*wind+Vector2(-10,1)*release
			else:
				# Ice caster cradles the pole against her shoulder before driving
				# forward from both wrists. Both hands belong to the rigid plate.
				q.angle = -0.19*wind + 0.23*release
				q.pole = Vector2(-10,-7)*wind + Vector2(10,3)*release
				q.torso = Vector2(-4,3)*wind + Vector2(5,0)*release
				q.cloth = Vector2(9,-4)*wind + Vector2(-14,1)*release
		3:
			var recoil := 1.0-smoothstep(0.04,1,k/12.0)
			q.torso = Vector2(-7,6)*recoil
			q.pole = Vector2(-6,7)*recoil
			q.angle = -0.08*recoil
			q.cloth = Vector2(9,-3)*recoil
			q.free_hand = Vector2(-3,-6)*recoil
		4:
			var fade := smoothstep(0,1,k/18.0)
			q.torso = Vector2(-4,11 if r.hero else 8)*fade
			q.pole = Vector2(-7,15)*fade
			q.angle = (0.10 if r.hero else -0.115)*fade
			q.free_hand = Vector2(5,8)*fade
			q.cloth = Vector2(9,-7)*fade
		5, 6:
			var finish := 1.0-smoothstep(0.11,1,k/24.0)
			if r.hero and state.x==6:
				# Close the left hand toward the sternum and draw the staff in.
				q.free_hand = Vector2(17,-33)*finish
				q.pole = Vector2(-13,-14)*finish
				q.angle = -0.125*finish
				q.torso = Vector2(-3,3)*finish
			elif r.hero:
				q.free_hand = Vector2(-13,-24)*finish
				q.pole = Vector2(11,-31)*finish
				q.angle = 0.16*finish
				q.torso = Vector2(3,-3)*finish
			else:
				q.angle = 0.15*finish
				q.pole = Vector2(7,-12)*finish
			q.cloth = Vector2(-13,-4)*finish
	return q

static func staff_pose(r: Rig,q: Pose) -> Transform2D:
	var matrix := Transform2D(q.angle,Vector2.ZERO)
	matrix.origin = r.grip+q.pole-matrix.basis_xform(r.grip)
	return matrix

static func _weight(p: Vector2, center: Vector2, extent: Vector2) -> float:
	return 1.0-smoothstep(0.18,1.0,((p-center)/extent).length())

static func _drape(r: Rig,q: Pose,p: Vector2) -> Vector2:
	var upper := 1.0-smoothstep(351,481,p.y)
	var delta := q.torso*upper
	var hem := smoothstep(281,455,p.y)*(1-smoothstep(477,495,p.y))
	var hair := _weight(p,Vector2(53,250),Vector2(47,104))
	delta += q.cloth*(hem*(0.48+0.5*(1-smoothstep(98,292,p.x)))+hair*0.64)
	var matrix := staff_pose(r,q)
	var wrist := _weight(p,r.grip,Vector2(58,55))
	if not r.hero:
		wrist = maxf(wrist,_weight(p,r.second_hand,Vector2(66,54)))
	delta = delta.lerp(matrix*p-p,wrist)
	if r.hero:
		delta += q.free_hand*_weight(p,r.second_hand,Vector2(63,77))
	return p+delta

static func _mesh(r: Rig,state: Vector2i,q: Pose, crowd := false) -> ArrayMesh:
	var key := state.x*64+state.y+(1024 if r.hero else 0)+(2048 if crowd else 0)
	if poses.has(key): return poses[key]
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var grid := Vector2i(15,20) if crowd else GRID
	for y in grid.y:
		for x in grid.x:
			var uv := Vector2(x,y)/Vector2(grid-Vector2i.ONE)
			uvs.append(uv)
			pts.append(_drape(r,q,r.canvas*uv))
			if x>0 and y>0:
				var i := x+y*grid.x
				indices.append_array(PackedInt32Array([i-grid.x-1,i,i-1,i-grid.x-1,i-grid.x,i]))
	var buffers := []
	buffers.resize(Mesh.ARRAY_MAX)
	buffers[Mesh.ARRAY_VERTEX] = pts
	buffers[Mesh.ARRAY_TEX_UV] = uvs
	buffers[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,buffers)
	poses[key] = mesh
	return mesh

static func _plate(r: Rig) -> ArrayMesh:
	if quads.has(r): return quads[r]
	var uv := PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN])
	var points := PackedVector2Array()
	for point in uv: points.append(point*r.canvas)
	var buffers := []
	buffers.resize(Mesh.ARRAY_MAX)
	buffers[Mesh.ARRAY_VERTEX] = points
	buffers[Mesh.ARRAY_TEX_UV] = uv
	buffers[Mesh.ARRAY_INDEX] = PackedInt32Array([0,1,2,0,2,3])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,buffers)
	quads[r] = mesh
	return mesh

## Textured quad in current caller coordinates. This also works when the caller
## has already installed a depth-scaled or team-reflected body transform.
static func stamp(canvas: CanvasItem, ink: Texture2D, center: Vector2, width: float, angle: float, tint: Color) -> void:
	if tint.a<=0.003 or width<=0.05: return
	var ux := Vector2.from_angle(angle)*width
	var vy := Vector2(-ux.y,ux.x)*ink.get_height()/ink.get_width()
	var corner := center-(ux+vy)*0.5
	canvas.draw_primitive(PackedVector2Array([corner,corner+ux,corner+ux+vy,corner+vy]),PackedColorArray([tint]),
		PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]),ink)

static func draw(r: Rig,canvas: CanvasItem,profile: Resource,action: StringName,elapsed: float,progress: float,hit: float,end: float,tint: Color) -> bool:
	var state := sample(action,elapsed,progress,hit,end)
	var q := pose(r,state)
	var rect: Rect2 = profile.standee_rect()
	var s := rect.size/r.canvas
	var fit := Transform2D(Vector2(s.x,0),Vector2(0,s.y),rect.position)
	if state.x==1:
		for item in [[r.far_boot,q.far_foot],[r.near_boot,q.near_foot]]:
			canvas.draw_mesh(_plate(r),item[0],fit*Transform2D(0,Vector2(item[1])),tint)
	canvas.draw_mesh(_mesh(r,state,q,CrowdDetail.is_active(canvas)),r.walking_robe if state.x==1 else r.robe,fit,tint)
	var staff := fit*staff_pose(r,q)
	canvas.draw_mesh(_plate(r),r.staff,staff,tint)
	if action==&"attack" and progress<hit:
		var wind := progress/maxf(0.001,hit)
		var bright := smoothstep(0.10,0.63,wind)*(1-smoothstep(0.69,0.97,wind))
		stamp(canvas,r.burst if r.hero else r.glyph,staff*r.crown,8+13*bright,
			-0.12+0.40*wind, Color(tint,tint.a*bright*0.92))
	elif action==&"die":
		var t := state.y/18.0
		var alpha := smoothstep(0.02,0.25,t)*(1.0-smoothstep(0.65,1,t))
		var spot := rect.position+rect.size*Vector2(0.46,0.65-0.21*t)
		stamp(canvas,r.burst,spot,13+19*t,0.15*t,Color(tint,tint.a*alpha))
		if r.hero:
			stamp(canvas,r.veil,spot+Vector2(1,-5*t),19+10*t,-0.20*t,Color(tint,tint.a*alpha*0.67))
		else:
			stamp(canvas,r.glyph,spot+Vector2(-8*t,-8),8+4*t,-0.32*t,Color(tint,tint.a*alpha*0.82))
	return true

static func muzzle(r: Rig,profile: Resource,action: StringName,elapsed: float,progress: float,hit: float,end: float) -> Vector2:
	var rect: Rect2 = profile.standee_rect()
	return rect.position+(staff_pose(r,pose(r,sample(action,elapsed,progress,hit,end)))*r.crown)*rect.size/r.canvas

static func approach(r: Rig, canvas: CanvasItem, start: Vector2, end: Vector2, windup: float, quality: int) -> void:
	var cut := 0.58 if r.hero else 0.65
	if windup<=cut: return
	var t := clampf((windup-cut)/(1.0-cut),0,1)
	var ray := end-start
	if ray.length_squared()<1.0: return
	var tip := start.lerp(end,t)
	var width := minf(43.0 if r.hero else 38.0, start.distance_to(tip)+3)
	var axis := ray.normalized()
	stamp(canvas,r.projectile,tip-axis*(width*0.42),width,axis.angle(),Color(1,1,1,0.97))
	if quality>=2 and r.hero and t>0.4:
		stamp(canvas,r.burst,tip-axis*(0.67*width),width*0.21,0.8*t,Color(1,1,1,0.6))

static func impact(r: Rig,canvas: CanvasItem,start: Vector2,end: Vector2,age: float,duration: float,quality: int) -> void:
	var t := clampf(age/maxf(0.001,duration),0,1)
	var fade := 1.0-smoothstep(0.13,1,t)
	var dir := start.direction_to(end)
	var width := lerpf(28 if r.hero else 24,60 if r.hero else 52,ease(t,0.42))
	stamp(canvas,r.burst,end,width,0.17*t if r.hero else dir.angle()+0.35,Color(1,1,1,fade))
	if quality:
		var tex := r.burst if r.hero else r.veil
		var offset := Vector2(-11*t,-5-12*t)
		stamp(canvas,tex,end+offset,width*(0.28 if r.hero else 0.53),-0.4+0.22*t,Color(1,1,1,fade*0.74))
