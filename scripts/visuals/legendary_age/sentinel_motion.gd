extends Resource
## A grounded winged lancer. The same locked target that owns the real ordinary
## strike supplies the display bearing. No flight, projectiles, skills or hits
## are created by this painter.
const INK := preload("res://resources/visuals/legendary_age/sentinel_sky_warrior.tres")
const Brush := preload("res://scripts/visuals/magic_age/arcane_skin.gd")
const Detail := preload("res://scripts/visuals/magic_age/crowd_detail.gd")
const CONTACT := 18
const END := 35
const WALK := 32
const GRID := Vector2i(25,32)
const PREVIEW_BEARING := -0.29
enum Layer { BODY, FAR_WING, NEAR_WING, FRONT_LEG, REAR_LEG }
# Native-alpha bounds, including the original faint antialiased border, used
# solely for dense formations. Preview and ordinary fighting keep the fine mesh.
const INK_RECTS := [Rect2(20,11,456,506),Rect2(291,13,102,290),Rect2(3,5,200,421),
		Rect2(161,372,95,145),Rect2(259,448,138,69)]
static var meshes := {}

class Pose:
	var shoulders := Vector2.ZERO
	var grip := Vector2.ZERO
	var angle := 0.0
	var wing := 0.0
	var fold := 0.0
	var hem := Vector2.ZERO
	var relax_arm := Vector2.ZERO
	var crouch := 0.0
	var strides: Array[Transform2D] = []

static func sample(action: StringName,elapsed: float,progress: float,hit: float,end: float) -> Vector2i:
	match action:
		&"attack":
			if progress<hit:
				return Vector2i(2,clampi(floori(CONTACT*progress/maxf(0.001,hit)),0,CONTACT-1))
			return Vector2i(2,CONTACT+roundi((END-CONTACT)*clampf((progress-hit)/maxf(0.001,end-hit),0,1)))
		&"walk",&"charge": return Vector2i(1,floori(fposmod(elapsed,1.0)*WALK))
		&"hit": return Vector2i(3,roundi(12*clampf(elapsed/0.28,0,1)))
		&"die": return Vector2i(4,roundi(20*clampf(elapsed/0.63,0,1)))
	return Vector2i(0,floori(fposmod(elapsed,2.4)*10.0))

static func frame_for(action: StringName,elapsed: float,progress: float,hit: float,end: float,_stride: float) -> float:
	return sample(action,elapsed,progress,hit,end).y

static func bearing_for(profile: Resource,target: Vector2) -> float:
	if not target.is_finite(): return PREVIEW_BEARING
	var rect: Rect2=profile.standee_rect()
	var scale := rect.size/INK.canvas
	# The aim ray starts at the fist's actual release position. The graphic can
	# point upward or downward without changing range, damage or the target mask.
	var hand := rect.position+(INK.grip+Vector2(17,-5))*scale
	var ray := target-hand
	if ray.length_squared()<1.0: return PREVIEW_BEARING
	return clampf(atan2(ray.y,maxf(ray.x,1.0)), -1.38,0.49)

static func _legs(p: float,crouch: float) -> Array[Transform2D]:
	var bones: Array[Transform2D]=[]
	for front in [false,true]:
		var hip:=Vector2(236,407) if front else Vector2(276,409)
		var knee:=Vector2(220,453) if front else Vector2(270,456)
		var ankle:=Vector2(204,494) if front else Vector2(286,489)
		var phase:=fposmod(p+(0.5 if front else 0.0),1.0)
		var half:=fposmod(phase,0.5)*2
		var swing:=phase>=0.5
		var dx:=lerpf(-INK.stride_half,INK.stride_half,smoothstep(0,1,half)) if swing else lerpf(INK.stride_half,-INK.stride_half,half)
		var lift: float= -18.0*sin(PI*half) if swing else 0.0
		var goal:=ankle+Vector2(dx+(24 if front else -24),lift)
		var root:=hip+Vector2(0,crouch)
		var upper:=knee-hip
		var lower:=ankle-knee
		var direction:=root.direction_to(goal)
		var length:=clampf(root.distance_to(goal),absf(upper.length()-lower.length())+0.001,upper.length()+lower.length()-0.001)
		var along:=(upper.length_squared()-lower.length_squared()+length*length)/(2*length)
		var bend:=sqrt(maxf(0,upper.length_squared()-along*along))
		var joint:=root+direction*along+Vector2(-direction.y,direction.x)*(-bend)
		var end_foot:=root+direction*length
		for a in [[hip,root,upper.angle_to(joint-root)],[knee,joint,lower.angle_to(end_foot-joint)],[ankle,end_foot,0.0]]:
			var tr:=Transform2D(float(a[2]),Vector2.ZERO)
			tr.origin=Vector2(a[1])-tr.basis_xform(Vector2(a[0]))
			bones.append(tr)
	return bones

static func pose(s: Vector2i,bearing: float) -> Pose:
	var q:=Pose.new()
	match s.x:
		0:
			var wave:=sin(TAU*s.y/24.0)
			q.wing=0.061*wave
			q.hem=Vector2(4,0)*sin(TAU*s.y/24.0-0.21)
			q.shoulders=Vector2(0,-2.2*wave)
			q.grip=Vector2(0,-1.7*wave)
			q.angle=0.012*wave
		1:
			var p:=s.y/float(WALK)
			var step:=sin(TAU*p)
			q.crouch=9.0+2.9*absf(cos(TAU*p))
			q.strides=_legs(p,q.crouch)
			q.wing=0.125*cos(TAU*p-0.27)
			q.fold=0.010+0.021*step
			q.shoulders=Vector2(1.4*step,2.1*cos(TAU*2*p))
			q.hem=Vector2(10.3*step,-1.3*absf(step))
			q.grip=Vector2(2.3*step,1.8*cos(TAU*2*p))
			q.angle=-0.045+0.055*step
			q.relax_arm=Vector2(-4.5*step,2*step)
		2:
			var u:=minf(1,s.y/float(CONTACT))
			var thrust:=smoothstep(0.42,1,u)
			var load:=smoothstep(0,0.36,u)*(1-thrust)
			if s.y>=CONTACT:
				thrust=1.0-smoothstep(0.04,0.96,(s.y-CONTACT)/float(END-CONTACT))
			var rest_bearing: float=(INK.tip-INK.grip).angle()
			q.angle= -0.117*load + (bearing-rest_bearing)*thrust
			q.grip=Vector2(-7,-11)*load+Vector2(17,-5)*thrust
			q.shoulders=Vector2(-3,3)*load+Vector2(6,-1)*thrust
			q.wing=-0.097*load+0.201*thrust
			q.fold=0.043*thrust
			q.hem=Vector2(7,0)*load+Vector2(-12,-2)*thrust
			q.relax_arm=Vector2(2,-5)*load+Vector2(-7,-12)*thrust
		3:
			var recoil:=1.0-smoothstep(0.06,1,s.y/12.0)
			q.grip=Vector2(-7,3)*recoil
			q.angle=-0.15*recoil
			q.shoulders=Vector2(-6,6)*recoil
			q.wing=-0.16*recoil
			q.hem=Vector2(7,-2)*recoil
		4:
			var t:=smoothstep(0,1,s.y/20.0)
			q.wing=0.16*t-0.29*t*t
			q.fold=0.10*t
			q.grip=Vector2(-5,12)*t
			q.angle=-0.103*t
			q.shoulders=Vector2(-5,12)*t
			q.hem=Vector2(12,-8)*t
			q.relax_arm=Vector2(3,10)*t
	return q

static func _pole(q: Pose) -> Transform2D:
	var tr:=Transform2D(q.angle,Vector2.ZERO)
	tr.origin=INK.grip+q.grip-tr.basis_xform(INK.grip)
	return tr

static func _weight(p: Vector2,center: Vector2,r: Vector2) -> float:
	return 1.0-smoothstep(0.15,1.0,((p-center)/r).length())

static func vertex(layer: Layer,p: Vector2,q: Pose) -> Vector2:
	if layer==Layer.BODY:
		var w:=1-smoothstep(349,488,p.y)
		var off:=q.shoulders*w+Vector2(0,q.crouch)*smoothstep(287,448,p.y)
		var sleeve:=_weight(p,INK.sleeve,Vector2(41,40))
		var hem:=smoothstep(335,459,p.y)*(1-smoothstep(475,492,p.y))
		off+=q.hem*hem
		off+=q.relax_arm*_weight(p,Vector2(169,365),Vector2(39,65))
		return p+off.lerp(_pole(q)*p-p,sleeve)
	if layer==Layer.FAR_WING or layer==Layer.NEAR_WING:
		var far:=layer==Layer.FAR_WING
		var root: Vector2=INK.right_root if far else INK.left_root
		var spread: float=smoothstep(10,206 if far else 239,p.distance_to(root))
		var turn:=q.wing*(0.69 if far else -0.93)*(0.26+0.74*spread)
		var secondary:=smoothstep(root.y-72,root.y+106,p.y)
		turn+=q.fold*(0.60 if far else -1.0)*secondary
		return root+(p-root).rotated(turn)+q.shoulders*0.74
	var i:=3 if layer==Layer.FRONT_LEG else 0
	var knee:=453 if i else 456
	var ankle:=494 if i else 489
	var a:=q.strides[i]*p
	var b:=q.strides[i+1]*p
	var c:=q.strides[i+2]*p
	return a.lerp(b,smoothstep(knee-9,knee+9,p.y)).lerp(c,smoothstep(ankle-11,ankle-2,p.y))

static func _mesh(layer: Layer,state: Vector2i,display_bearing: float,q: Pose,crowd:=false) -> ArrayMesh:
	# Only the presenting sleeve depends on bearing. The pole itself is drawn
	# at the full, unquantised angle. Other troops share the same feather mesh.
	var aim:=roundi(display_bearing*10.0) if state.x==2 and layer==Layer.BODY else 0
	var key:=Vector4i(int(layer)+(8 if crowd else 0),state.x,state.y,aim)
	if meshes.has(key): return meshes[key]
	if state.x==2 and layer==Layer.BODY: q=pose(state,aim*0.1)
	var pts:=PackedVector2Array()
	var uv:=PackedVector2Array()
	var idx:=PackedInt32Array()
	var bounds: Rect2=INK_RECTS[layer] if crowd else Rect2(Vector2.ZERO,INK.canvas)
	var grid:=GRID
	if crowd:
		grid=Vector2i(16,20) if layer==Layer.BODY else Vector2i(10,17)
		if layer in [Layer.FRONT_LEG,Layer.REAR_LEG]: grid=Vector2i(9,13)
	for y in grid.y:
		for x in grid.x:
			var position:=bounds.position+Vector2(x,y)/Vector2(grid-Vector2i.ONE)*bounds.size
			uv.append(position/INK.canvas)
			pts.append(vertex(layer,position,q))
			if x>0 and y>0:
				var k:=x+y*grid.x
				idx.append_array(PackedInt32Array([k-grid.x-1,k,k-1,k-grid.x-1,k-grid.x,k]))
	var table:=[]
	table.resize(Mesh.ARRAY_MAX)
	table[Mesh.ARRAY_VERTEX]=pts
	table[Mesh.ARRAY_TEX_UV]=uv
	table[Mesh.ARRAY_INDEX]=idx
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,table)
	meshes[key]=mesh
	return mesh

static func _spear_plate() -> ArrayMesh:
	const KEY:=Vector4i(-1,0,0,0)
	if meshes.has(KEY): return meshes[KEY]
	var uv:=PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN])
	var pos:=PackedVector2Array()
	for p in uv: pos.append(INK.canvas*p)
	var buffers:=[]
	buffers.resize(Mesh.ARRAY_MAX)
	buffers[Mesh.ARRAY_VERTEX]=pos
	buffers[Mesh.ARRAY_TEX_UV]=uv
	buffers[Mesh.ARRAY_INDEX]=PackedInt32Array([0,1,2,0,2,3])
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,buffers)
	meshes[KEY]=mesh
	return mesh

static func _draw_body(canvas: CanvasItem,profile: Resource,action: StringName,elapsed: float,progress: float,hit: float,end: float,tint: Color,bearing: float) -> bool:
	var state:=sample(action,elapsed,progress,hit,end)
	var q:=pose(state,bearing)
	var rect: Rect2=profile.standee_rect()
	var scale:=rect.size/INK.canvas
	var fit:=Transform2D(Vector2(scale.x,0),Vector2(0,scale.y),rect.position)
	var crowd:=Detail.is_active(canvas)
	canvas.draw_mesh(_mesh(Layer.FAR_WING,state,bearing,q,crowd),INK.leading_wing,fit,tint)
	canvas.draw_mesh(_mesh(Layer.NEAR_WING,state,bearing,q,crowd),INK.trailing_wing,fit,tint)
	if state.x==1:
		canvas.draw_mesh(_mesh(Layer.REAR_LEG,state,bearing,q,crowd),INK.rear_greave,fit,tint)
		canvas.draw_mesh(_mesh(Layer.FRONT_LEG,state,bearing,q,crowd),INK.front_greave,fit,tint)
	canvas.draw_mesh(_mesh(Layer.BODY,state,bearing,q,crowd),INK.march_cuirass if state.x==1 else INK.cuirass,fit,tint)
	var hold:=fit*_pole(q)
	canvas.draw_mesh(_spear_plate(),INK.spear,hold,tint)
	if action==&"attack" and progress<hit:
		var u:=progress/maxf(hit,0.001)
		var power:=smoothstep(0.16,0.67,u)*(1-smoothstep(0.74,1,u))
		Brush.stamp(canvas,INK.corona,hold*(INK.tip+Vector2(-19,33)),4+13*power,q.angle*0.28,Color(tint,tint.a*0.81*power))
	elif action==&"die":
		var t:=state.y/20.0
		var fade:=smoothstep(0,0.3,t)*(1-smoothstep(0.60,1,t))*tint.a
		for i in 3:
			var p:=Vector2(0.33+0.17*i,0.61-0.075*i)+Vector2(-0.05+0.06*i,-0.17-0.04*i)*t
			Brush.stamp(canvas,INK.feather,rect.position+p*rect.size,(7.0+i*1.8)*(1-0.24*t),-0.69+0.76*i+0.35*t,Color(1,1,1,fade))
	return true

static func draw_actor(canvas: CanvasItem,profile: Resource,_side: int,action: StringName,elapsed: float,progress: float,hit: float,end: float,_stride: float,tint: Color) -> bool:
	return _draw_body(canvas,profile,action,elapsed,progress,hit,end,tint,PREVIEW_BEARING)

static func draw_aimed_actor(canvas: CanvasItem,profile: Resource,_side: int,elapsed: float,progress: float,hit: float,end: float,tint: Color,local_target: Vector2) -> bool:
	return _draw_body(canvas,profile,&"attack",elapsed,progress,hit,end,tint,bearing_for(profile,local_target))

static func _tip(profile: Resource,state: Vector2i,bearing: float) -> Vector2:
	var rect: Rect2=profile.standee_rect()
	return rect.position+(_pole(pose(state,bearing))*INK.tip)*rect.size/INK.canvas

static func weapon_point(profile: Resource,action: StringName,elapsed: float,progress: float,hit: float,end: float) -> Vector2:
	return _tip(profile,sample(action,elapsed,progress,hit,end),PREVIEW_BEARING)

static func weapon_point_aimed(profile: Resource,progress: float,hit: float,end: float,local_target: Vector2) -> Vector2:
	return _tip(profile,sample(&"attack",0,progress,hit,end),bearing_for(profile,local_target))

static func draw_approach(canvas: CanvasItem,start: Vector2,end: Vector2,windup_fraction: float,quality: int) -> void:
	var t:=clampf((windup_fraction-0.69)/0.31,0,1)
	var ray:=end-start
	if t<=0 or ray.length_squared()<1.0: return
	var dir:=ray.normalized()
	var tip:=start.lerp(end,t)
	var width:=minf(58,start.distance_to(tip)+3.0)
	Brush.stamp(canvas,INK.flight,tip-dir*width*0.455,width,dir.angle(),Color(1,1,1,0.99))
	if quality>=2 and t>0.3:
		Brush.stamp(canvas,INK.wake,tip-dir*width*0.69,0.42*width,dir.angle(),Color(1,1,1,0.6))

static func draw_impact(canvas: CanvasItem,start: Vector2,end: Vector2,age: float,duration: float,_radius: float,_depth: float,quality: int) -> void:
	var t:=clampf(age/maxf(0.001,duration),0,1)
	var fade:=1.0-smoothstep(0.09,1,t)
	var width:=lerpf(27,58,ease(t,0.42))
	var ray:=(end-start).normalized()
	var roll:=ray.angle() if ray.x>=0 else PI-ray.angle()
	Brush.stamp(canvas,INK.corona,end,width,clampf(roll,-0.65,0.65)*0.56,Color(1,1,1,fade))
	if quality>0:
		Brush.stamp(canvas,INK.feather,end+Vector2(-7-9*t,-5-12*t),width*0.24,-0.21+0.6*t,Color(1,1,1,fade*0.8))
	if quality>=2:
		Brush.stamp(canvas,INK.wake,end-ray*(8+11*t),width*0.59,-0.06,Color(1,1,1,fade*0.72))
