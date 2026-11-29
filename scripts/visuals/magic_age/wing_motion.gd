extends RefCounted
## Three registered paint planes. The attachment is continuous across the
## moving wing and body; the free wrist changes angle before the outer tips.
const CrowdDetail := preload("res://scripts/visuals/magic_age/crowd_detail.gd")
const Rig = preload("res://scripts/visuals/magic_age/wing_rig.gd")
const PINION := preload("res://assets/art/effects/magic_wings/pinion.png")
const EMBER := preload("res://assets/art/effects/magic_wings/ember.png")
const CONTACT := 12
const RECOVER := 29
const LOOP := 32
static var _meshes := {}
static var _surfaces: Array[Dictionary] = [{}, {}]

static func sample(rig: Rig, action: StringName, elapsed: float, p: float, hit: float, end: float) -> int:
	match action:
		&"attack":
			if p < hit - 0.0000001:
				return mini(CONTACT - 1, floori(CONTACT * clampf(p/maxf(0.0001,hit),0,1)))
			return CONTACT + clampi(floori((RECOVER-CONTACT)*(p-hit+0.0000001)/maxf(0.0001,end-hit)),0,RECOVER-CONTACT)
		&"die": return roundi(24 * clampf(elapsed / 0.63,0,1))
		&"hit": return roundi(16 * clampf(elapsed / 0.28,0,1))
		&"walk": return floori(fposmod(elapsed if rig.ground_dragon else elapsed/rig.flap_period,1)*LOOP)
		&"fly": return floori(fposmod(elapsed/rig.flap_period,1)*LOOP)
	return floori(fposmod(elapsed/(2.65 if rig.ground_dragon else 1.6),1)*LOOP)


static func _stroke(frame: int, values: PackedFloat32Array) -> float:
	const KEYS := [0,6,9,12,16,22,29]
	for i in KEYS.size()-1:
		if frame <= KEYS[i+1]:
			return lerpf(values[i],values[i+1], smoothstep(KEYS[i],KEYS[i+1],frame))
	return values[-1]


## attack stroke, inhale/recoil, wing fold, lift, leg stride, decorative phase.
static func _pose(rig: Rig, action: StringName, frame: int) -> Dictionary:
	var phase := TAU*frame/LOOP
	var stroke := 0.0
	var recoil := 0.0
	var fold := 0.0
	var lift := rig.skim_pixels*0.68
	var gait := 0.0
	var jaw := 0.0
	match action:
		&"attack":
			stroke = _stroke(frame, PackedFloat32Array([0,-0.25,-0.45,1.0,0.70,0.17,0]))
			jaw = _stroke(frame, PackedFloat32Array([0,0.18,0.43,1.0,0.72,0.12,0]))
			fold = _stroke(frame,PackedFloat32Array([0,-0.18,-0.24,0.75,0.98,0.5,0]))
			phase = TAU*frame/RECOVER
		&"fly",&"walk":
			# A quick power stroke and slower retraction, with lag in the tips.
			fold = 0.35 + 0.57*sin(phase) + 0.12*sin(2*phase-0.6)
			if rig.ground_dragon:
				fold *= 0.78
				lift = rig.skim_pixels + 4.2 * sin(phase-0.72)
				gait = 1.0
			else: lift = 3.1 * sin(phase-0.8)
		&"hit":
			recoil = sin(PI*pow(frame/16.0,0.63))
			fold = -0.28*recoil
		&"die":
			recoil = smoothstep(0,1,frame/24.0)
			fold = 0.89*recoil
			if rig.ground_dragon: lift *= 1.0-recoil
			else: lift = 7.0*recoil
		_:
			fold = (0.05 if rig.ground_dragon else 0.14)*sin(phase)
	return {"stroke":stroke,"recoil":recoil,"fold":fold,"lift":lift,"gait":gait,
			"phase":phase,"jaw":jaw}


static func _hinge(p: Vector2, joint: Vector2, rad: float) -> Vector2:
	return joint + (p-joint).rotated(rad)


## Region weights protect the face, contour and painted gear: most of the face
## moves as one rigid piece, while soft transition bands follow the neck/pelt.
static func body_point(rig: Rig, p: Vector2, k: Dictionary) -> Vector2:
	var stroke: float = k.stroke
	var recoil: float = k.recoil
	var phase: float = k.phase
	var s := p
	if rig.ground_dragon:
		var head := (1.0-smoothstep(237,287,p.y))*smoothstep(213,273,p.x)
		var chest := smoothstep(193,283,p.x)*(1.0-smoothstep(332,454,p.y))
		var breath := 1.9*sin(phase)*(1.0-absf(stroke))
		s += Vector2(stroke*8.5-recoil*6, breath-stroke*3.2)*chest
		var tilt := deg_to_rad(6.5*stroke-5.0*recoil+1.15*sin(phase)*float(k.gait))
		s = s.lerp(_hinge(s,Vector2(354,269),tilt),head)
		# Lower lip, suspended from the hinge; horns, eyes and nose don't shear.
		var lip := smoothstep(197,225,p.y)*(1.0-smoothstep(237,254,p.y))*smoothstep(395,439,p.x)
		s = s.lerp(_hinge(s,Vector2(397,197),deg_to_rad(9.2*float(k.jaw))),lip)
		var tail := (1.0-smoothstep(115,256,p.x))*smoothstep(339,401,p.y)
		s = s.lerp(_hinge(s,Vector2(252,397),deg_to_rad(5.4*sin(phase-0.4)-6.1*stroke)),tail)
		var foot := smoothstep(404,460,p.y)
		var near := 1.0-smoothstep(295,320,p.x)
		# This is a ground *target* carried just above its shadow by little
		# wings. Feet dangle together with slight lag, never alternating a walk.
		var pendulum := phase - 0.72 - near*0.21
		var hanging := Vector2(-4.6+2.2*sin(pendulum),1.4+1.5*cos(pendulum))
		s += hanging*foot*float(k.gait)
		var paw := smoothstep(303,327,p.y)*(1.0-smoothstep(349,381,p.y))*smoothstep(279,318,p.x)
		s += Vector2(-1.7+2.3*sin(phase-.52),-2.1+2.3*cos(phase-.56))*paw*float(k.gait)
		s.y -= float(k.lift)
	else:
		s += Vector2(2.2*stroke-3.5*recoil,float(k.lift))
		var beak := smoothstep(213,289,p.x)*(1.0-smoothstep(201,261,p.y))
		s = s.lerp(_hinge(s,Vector2(291,226),deg_to_rad(6.5*stroke-4.8*recoil)),beak)
		s += Vector2(8.5*stroke, -1.3*recoil)*beak
		var talon := smoothstep(250,313,p.y)*smoothstep(245,273,p.x)
		var fore := smoothstep(322,360,p.x)
		s = s.lerp(_hinge(s,Vector2(289+61*fore,261),deg_to_rad(-13*stroke+6.2*recoil)),talon)
		s += Vector2(12+8*fore, -3.0+6.1*fore)*stroke*talon
		var tucked := smoothstep(287,365,p.y)*(1.0-smoothstep(207,257,p.x))
		s += Vector2(-6.0*stroke+2.1*sin(phase),-9.0*stroke+2.3*cos(phase))*tucked
		var tail := (1.0-smoothstep(83,146,p.x))*smoothstep(216,270,p.y)
		s = s.lerp(_hinge(s,Vector2(143,295),deg_to_rad(7.0*sin(phase-.6)+3.6*stroke)),tail)
	return s


static func wing_point(rig: Rig, p: Vector2, far: bool, k: Dictionary) -> Vector2:
	var root := rig.far_root if far else rig.near_root
	var tip := rig.far_tip if far else rig.near_tip
	var axis := tip-root
	# Shoulder collar stays with the neck. Beyond the wrist the quills / membrane
	# compress in perspective, without scaling the head, torso or entire texture.
	var span := clampf((p-root).dot(axis)/axis.length_squared(),0,1.15)
	var shaft := smoothstep(0.09,0.91,span)
	var pin := smoothstep(17,85,p.distance_to(root))
	# Feathers hidden under the cheek/collar do not open a cut seam on reversal.
	if rig.ground_dragon:
		pin *= smoothstep(17,81,absf(p.x-root.x))
	else:
		pin *= smoothstep(18,86,(p.x-root.x)*(1.0 if far else -1.0)+maxf(0,root.y-p.y)*0.4)
	var fold: float = k.fold
	var bend := (rig.far_throw if far else rig.near_throw)*fold*shaft
	var fan := (p.y-root.y)*-0.095*fold*span
	bend.x += (-1.0 if far else 1.0)*fan
	bend.y += sin(float(k.phase)-(1.10 if far else 0.78))*shaft*span*9.5
	return body_point(rig,p,k) + bend*pin


static func contact(rig: Rig, profile: Resource, action: StringName, frame: int) -> Vector2:
	var rect: Rect2 = profile.standee_rect()
	return rect.position + body_point(rig,rig.contact_point,_pose(rig,action,frame))*rect.size/rig.canvas_size


static func _surface(rig: Rig, crowd := false) -> Dictionary:
	var surfaces := _surfaces[int(crowd)]
	if surfaces.has(rig): return surfaces[rig]
	var pts := PackedVector2Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	var planes := PackedInt32Array()
	for plane in 3:
		var low := Vector2.ZERO
		var hi := rig.canvas_size
		if plane==0:
			low = Vector2(383,228) if rig.ground_dragon else Vector2(325,0)
			hi.y = 365 if rig.ground_dragon else 252
		elif plane==1:
			low.y = 142 if rig.ground_dragon else 0
			hi = Vector2(300,345) if rig.ground_dragon else Vector2(253,262)
		var pitch := 26 if crowd else 15
		var nx := ceili((hi.x-low.x)/pitch)
		var ny := ceili((hi.y-low.y)/pitch)
		var start := pts.size()
		for y in ny+1:
			for x in nx+1:
				var p := Vector2(lerpf(low.x,hi.x,float(x)/nx),lerpf(low.y,hi.y,float(y)/ny))
				pts.append(p)
				uv.append((p/rig.canvas_size+Vector2(plane,0))/Vector2(3,1))
				planes.append(plane)
				if x == 0 or y == 0: continue
				var i := start+y*(nx+1)+x
				indices.append_array(PackedInt32Array([i-nx-2,i,i-1,i-nx-2,i-nx-1,i]))
	surfaces[rig] = {"points":pts,"uv":uv,"indices":indices,"planes":planes}
	return surfaces[rig]


static func pose_mesh(rig: Rig, action: StringName, frame: int,crowd := false) -> ArrayMesh:
	var key := "%d:%s:%d" % [int(rig.ground_dragon)+2*int(crowd),action,frame]
	if _meshes.has(key): return _meshes[key]
	var topology := _surface(rig,crowd)
	var k := _pose(rig,action,frame)
	var pts: PackedVector2Array = topology.points
	var vertices := PackedVector2Array()
	vertices.resize(pts.size())
	for i in pts.size():
		var plane: int = topology.planes[i]
		vertices[i] = body_point(rig,pts[i],k) if plane == 2 else wing_point(rig,pts[i],plane == 0,k)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = vertices
	a[Mesh.ARRAY_INDEX] = topology.indices
	a[Mesh.ARRAY_TEX_UV] = topology.uv
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	_meshes[key] = result
	return result


static func paint(rig: Rig, canvas: CanvasItem, profile: Resource, side: int, action: StringName,
		elapsed: float, p: float, hit: float, end: float, tint: Color) -> bool:
	if action not in [&"idle",&"walk",&"fly",&"attack",&"hit",&"die"]: return false
	var tex := rig.red_atlas if side else rig.blue_atlas
	if not tex or not profile.standee_for(side): return false
	var rect: Rect2 = profile.standee_rect()
	var f := sample(rig,action,elapsed,p,hit,end)
	canvas.draw_mesh(pose_mesh(rig,action,f,CrowdDetail.is_active(canvas)),tex,Transform2D(0,rect.size/rig.canvas_size,0,rect.position),tint)
	if rig.ground_dragon and action == &"attack" and f >= 5 and f < CONTACT:
		var charge := smoothstep(5,CONTACT,f)
		var mouth := contact(rig,profile,action,f)
		stamp(canvas,EMBER,mouth,Vector2.RIGHT,5+7*charge,Color(1,1,1,charge*0.87*tint.a))
	elif action == &"die":
		var t := clampf(elapsed/0.63,0,1)
		var fade := sin(PI*t)*tint.a
		for i in 3:
			var seed := float(i-1)
			var center := rect.get_center() + Vector2(seed*(5+15*t),-11*t+6*sin(seed*2+t*2))
			stamp(canvas,EMBER if rig.ground_dragon else PINION,center,Vector2.RIGHT.rotated(seed*0.48-t*.3), (8+4*(1-t)) if rig.ground_dragon else (11-2*t),Color(1,1,1,0.78*fade))
	return true


## A textured quad keeps the existing canvas transform (including mirroring).
static func stamp(canvas: CanvasItem, texture: Texture2D, center: Vector2, axis: Vector2,
		width: float, ink: Color, height_override := -1.0) -> void:
	if ink.a <= 0.001 or width <= 0: return
	var x := axis.normalized()*width
	var h := width*texture.get_height()/float(texture.get_width()) if height_override < 0 else height_override
	# Preserve an upward flame and the pinion's crown when firing to the
	# left in world space. The actor-local stamps are mirrored by the canvas.
	var y := x.normalized().orthogonal()*h
	if x.x < 0: y = -y
	var corner := center-(x+y)*0.5
	canvas.draw_primitive(PackedVector2Array([corner,corner+x,corner+x+y,corner+y]),
			PackedColorArray([ink]),PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]),texture)
