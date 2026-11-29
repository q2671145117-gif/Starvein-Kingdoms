extends RefCounted
## All pivots are measured on the supplied paint. Shading and source texels are
## untouched; changing the battlefield detail affects only internal UV vertices.
const Rig := preload("res://scripts/visuals/legendary_age/titan_rig.gd")
const Canvas := preload("res://scripts/visuals/knight_age/machine_canvas.gd")
const Detail := preload("res://scripts/visuals/magic_age/crowd_detail.gd")
const Clock := preload("res://scripts/combat/attack_clip.gd")
const COUNTS := {&"attack":42,&"walk":48,&"idle":24,&"hit":14,&"die":22,&"barrier":20}
const SLOT := {&"attack":0,&"walk":1,&"idle":2,&"hit":3,&"die":4,&"barrier":5}
static var _clips := {}
static var _meshes := {}
static var _surfaces := {}
static var _bones := {}

static func _attack(rig: Rig,p: float,hit: float,end: float) -> float:
	if not _clips.has(rig):
		var times: Array[float] = []
		times.assign(rig.stroke)
		_clips[rig] = times
	return Clock.sample_frame(p,hit,end,_clips[rig],4)


static func frame_for(rig: Rig, action: StringName,t: float,p: float,hit: float,end: float) -> int:
	match action:
		&"attack": return floori(_attack(rig,p,hit,end))
		&"walk", &"charge": return floori(fposmod(t,1.0)*48.0)
		&"hit": return roundi(14*clampf(t/0.28,0,1))
		&"die": return roundi(22*clampf(t/0.63,0,1))
		&"barrier": return roundi(20*clampf(t/0.55,0,1))
	return floori(24*fposmod(t/(3.6 if rig.id==&"frost_giant" else 2.9),1))


static func _tick(rig: Rig, action: StringName,t: float,p: float,hit: float,end: float)->int:
	if action==&"attack":
		return floori(_attack(rig,p,hit,end)*6.0+0.000001)
	return frame_for(rig,action,t,p,hit,end)


static func _around(p: Vector2, degrees: float) -> Transform2D:
	return Canvas.around(p,deg_to_rad(degrees))


static func _blend(poses: Array[Vector4], p: float) -> Vector4:
	var key := mini(7,floori(7*p))
	return poses[key].lerp(poses[mini(7,key+1)],smoothstep(0,1,7*p-key))


## Half-cycle of planted travel in world distance, followed by a rolling lifted foot.
static func foot(rig: Rig,p: float) -> Vector3:
	var phase:=fposmod(p,1.0)
	if phase<0.5:
		return Vector3(rig.step_span*(1.0-4.0*phase),0,0)
	var swing:=2*phase-1
	return Vector3(lerpf(-rig.step_span,rig.step_span,smoothstep(0,1,swing)),
			-rig.step_height*sin(PI*swing),-5.0*sin(TAU*swing))


static func bones(rig: Rig, action: StringName, tick: int) -> Array[Transform2D]:
	var key: int = SLOT[action]*64+tick
	if not _bones.has(rig):
		_bones[rig]={}
	var entries: Dictionary=_bones[rig]
	if entries.has(key):
		return entries[key]
	var p:float=float(tick)/COUNTS[action]
	var knight:=rig.id==&"templar"
	var ice:=rig.id==&"frost_giant"
	var arms:=Vector4.ZERO
	var mass:=Vector4.ZERO
	var head:=0.0
	var cloth:=0.0
	var n:=Vector3.ZERO
	var f:=Vector3.ZERO
	var loosen:=Vector2.ZERO
	match action:
		&"attack":
			arms=_blend(rig.arms,p)
			mass=_blend(rig.weight,p)
			head=-mass.z*(0.7 if knight else 0.45)
			cloth=-mass.z*0.75
		&"walk":
			n=foot(rig,p)
			f=foot(rig,p+0.5)
			var beat:=sin(TAU*p)
			var landing:=cos(2*TAU*p)
			if knight:
				mass=Vector4(2.0*beat,2.5+2.8*landing,0.9*beat,2.0*beat)
				arms=Vector4(5.4*beat,1.4*beat,-6.0*beat,-6.5*beat)
				cloth=-4.2*sin(TAU*p-0.48)
			elif ice:
				mass=Vector4(5.1*beat,5+6.2*landing,2.6*beat,3.8*beat)
				arms=Vector4(8.8*beat,2.8*beat,0,-8.2*beat)
			else:
				mass=Vector4(3.6*beat,3.6+4.3*landing,1.7*beat,-4.5*beat)
				arms=Vector4(4.6*beat,4.0*beat,-beat,-7.5*beat)
			head=-mass.z*0.78
		&"barrier":
			var hold:=1.0-smoothstep(0.16,1.0,p)
			arms=Vector4(-13,-10,-85,-17)*hold
			mass=Vector4(-3,4,-4,-12)*hold
			cloth=2.2*hold
		&"hit":
			var recoil:=sin(PI*pow(p,0.62))
			if knight:
				arms=Vector4(1,-12,-41,5)*recoil
				mass=Vector4(-7,8,-5,-3)*recoil
			elif ice:
				arms=Vector4(9,-4,0,-6)*recoil
				mass=Vector4(-7,10,-3,3)*recoil
			else:
				arms=Vector4(-6,-15,3,-8)*recoil
				mass=Vector4(-10,5,-7,6)*recoil
			head=-1.1*recoil
			cloth=3.0*recoil
		&"die":
			var release:=smoothstep(0,0.94,p)
			if knight:
				arms=Vector4(-6,9,-14,5)*release
				mass=Vector4(-3,19,7,-4)*release
				cloth=3*release
			elif ice:
				arms=Vector4(12,-9,0,12)*release
				mass=Vector4(-2,27,5,11)*release
				loosen=Vector2(3,9)*release
			else:
				arms=Vector4(13,1,-12,8)*release
				mass=Vector4(-5,23,-5,3)*release
				loosen=Vector2(3,-7)*release
			head=4*release
		_:
			var breath:=sin(TAU*p)
			if knight:
				arms=Vector4(0.7,-0.65,0.85,-0.7)*breath
				mass=Vector4(0,1.9,0.36,-0.36)*breath
				cloth=1.45*sin(TAU*p-0.4)
			elif ice:
				arms=Vector4(0.85,-0.45,0,-0.8)*breath
				mass=Vector4(0,2.8,0.5,0.33)*breath
			else:
				arms=Vector4(-1.35,1.65,0,-1.1)*breath
				mass=Vector4(0,2.4,0.39,-0.55)*breath
			head=-mass.z
	var torso:=Transform2D(0,Vector2(mass.x,mass.y))*_around(rig.hip,mass.z)
	var main:=torso*_around(rig.shoulder,arms.x)
	var fore:=main*_around(rig.elbow,arms.y)
	var grip:=fore*_around(rig.wrist,arms.z)
	var off:=torso*_around(rig.off_shoulder,arms.w)
	var other:=off*_around(rig.off_elbow,mass.w)
	var result:Array[Transform2D]=[torso,torso*_around(rig.neck,head),main,fore,
			Transform2D(0,loosen)*grip,off,Transform2D(0,-loosen)*other,
			torso*_around(rig.shoulder,cloth),
			Transform2D(0,Vector2(n.x,n.y))*_around(rig.near_sole,n.z),
			Transform2D(0,Vector2(f.x,f.y))*_around(rig.far_sole,f.z)]
	entries[key]=result
	return result


static func _diagonal(p: Vector2,a: Vector2,b: Vector2,band: float)->float:
	return 1.0-smoothstep(band*0.48,band,p.distance_to(Geometry2D.get_closest_point_to_segment(p,a,b)))


static func _part(mesh: Dictionary,rig: Rig,plane: int,rect: Rect2,grid: Vector2i)->void:
	var knight:=rig.id==&"templar"
	var offset:=Vector2.ZERO
	if plane==1: offset=Vector2(rig.size.x+16,0)
	if plane==2: offset=Vector2(0,rig.size.y+16)
	var atlas_size:=rig.atlas.get_size()
	for y in grid.y:
		for x in grid.x:
			var p:=rect.position+rect.size*Vector2(float(x)/(grid.x-1),float(y)/(grid.y-1))
			mesh.rest.append(p)
			mesh.uv.append((p+offset)/atlas_size)
			mesh.layer.append(plane)
			var group:=Vector4.ZERO
			var arm:=Vector4.ZERO
			if plane==0:
				group.x=1.0-smoothstep(rig.neck.y-22,rig.neck.y+26,p.y)
				group.y=smoothstep(rig.hip.y+(45 if knight else -3),rig.size.y-(34 if knight else 56),p.y)
				group.z=smoothstep(rig.hip.x-18,rig.hip.x+18,p.x)
				if knight:
					group.w=maxf(1-smoothstep(99,160,p.x),smoothstep(357,407,p.x))*smoothstep(248,367,p.y)
				var band:=47.0 if knight else 62.0
				arm.x=_diagonal(p,rig.shoulder,rig.wrist,band)*smoothstep(rig.shoulder.y-26,rig.shoulder.y+23,p.y)
				arm.y=smoothstep(rig.elbow.y-20,rig.elbow.y+30,p.y)
				arm.z=_diagonal(p,rig.off_shoulder,rig.off_wrist,band)*smoothstep(rig.off_shoulder.y-27,rig.off_shoulder.y+25,p.y)
				arm.w=smoothstep(rig.off_elbow.y-18,rig.off_elbow.y+36,p.y)
			elif not knight:
				var joint:=rig.off_elbow.y if plane==1 else rig.elbow.y
				arm.x=smoothstep(joint-35,joint+52,p.y)
				if rig.id==&"thunder_giant" and plane==2:
					# The distant fingers curl up toward the elbow but stay on the open palm.
					arm.x=maxf(arm.x,smoothstep(347,370,p.x))
			mesh.mass.append(group)
			mesh.arm.append(arm)
			if x and y:
				var i:int=mesh.rest.size()-1
				mesh.tris.append_array(PackedInt32Array([i-grid.x-1,i-grid.x,i,i-grid.x-1,i,i-1]))


static func _topology(rig: Rig,crowd: bool)->Dictionary:
	if not _surfaces.has(rig):
		_surfaces[rig]={}
	var slots:Dictionary=_surfaces[rig]
	if slots.has(crowd):return slots[crowd]
	var mesh:Dictionary={"rest":PackedVector2Array(),"uv":PackedVector2Array(),"tris":PackedInt32Array(),
			"layer":PackedByteArray(),"mass":PackedVector4Array(),"arm":PackedVector4Array()}
	_part(mesh,rig,0,Rect2(Vector2.ZERO,rig.size),Vector2i(18,21) if crowd else Vector2i(28,33))
	for i in rig.plates.size():
		var grid:=Vector2i(2,2) if rig.plates.size()==1 else (Vector2i(7,12) if crowd else Vector2i(10,17))
		_part(mesh,rig,i+1,rig.plates[i],grid)
	slots[crowd]=mesh
	return mesh


static func mesh_for(rig: Rig,action: StringName,tick: int,crowd: bool)->ArrayMesh:
	if not _meshes.has(rig):
		_meshes[rig]={}
	var frames:Dictionary=_meshes[rig]
	var key:int=SLOT[action]*64+tick+(1024 if crowd else 0)
	if frames.has(key):return frames[key]
	var d:=_topology(rig,crowd)
	var pose:=bones(rig,action,tick)
	var points:=PackedVector2Array()
	var src:PackedVector2Array=d.rest
	points.resize(src.size())
	for i in src.size():
		var p:=src[i]
		var w:Vector4=d.mass[i]
		var a:Vector4=d.arm[i]
		if d.layer[i]==0:
			var v:Vector2=(pose[0]*p).lerp(pose[1]*p,w.x)
			v=v.lerp((pose[8]*p).lerp(pose[9]*p,w.z),w.y)
			v=v.lerp(pose[7]*p,w.w)
			v=v.lerp((pose[2]*p).lerp(pose[3]*p,a.y),a.x)
			points[i]=v.lerp((pose[5]*p).lerp(pose[6]*p,a.w),a.z)
		elif rig.id==&"templar":
			points[i]=pose[4]*p
		elif d.layer[i]==1:
			points[i]=(pose[5]*p).lerp(pose[6]*p,a.x)
		else:
			points[i]=(pose[2]*p).lerp(pose[4]*p,a.x)
	var surface:=[]
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX]=points
	surface[Mesh.ARRAY_TEX_UV]=d.uv
	surface[Mesh.ARRAY_INDEX]=d.tris
	var cached:=ArrayMesh.new()
	cached.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surface)
	frames[key]=cached
	return cached


static func weapon_point(rig: Rig,profile: Resource,action: StringName,t: float,p: float,hit: float,end: float)->Vector2:
	if not COUNTS.has(action): action=&"idle"
	var tick:=_tick(rig,action,t,p,hit,end)
	return Canvas.fit(profile,rig.size)*(bones(rig,action,tick)[4]*rig.tip)


static func draw_body(canvas: CanvasItem, rig: Rig, profile: Resource,side: int,action: StringName,
		t: float,p: float,hit: float,end: float,tint: Color)->bool:
	if action==&"charge":action=&"walk"
	if not COUNTS.has(action) or not profile.standee_for(side) or profile.standee_for(side).get_size()!=rig.size:
		return false
	var tick:=_tick(rig,action,t,p,hit,end)
	var matrix:=Canvas.fit(profile,rig.size)
	canvas.draw_mesh(mesh_for(rig,action,tick,Detail.is_active(canvas)),rig.atlas,matrix,tint)
	var phase:float=float(tick)/COUNTS[action]
	var radiance:=0.0
	if action==&"attack":
		radiance=smoothstep(0,0.48,phase)*(1.0-smoothstep(0.60,1.0,phase))
	elif action==&"barrier":
		radiance=1.0-smoothstep(0.2,1.0,phase)
	elif action==&"idle" and rig.id!=&"templar":
		radiance=0.12+0.10*sin(TAU*phase)
	if radiance>0.001:
		var bone:=4 if rig.id==&"templar" else 0
		var mount:=bones(rig,action,tick)[bone].translated_local(rig.core_rect.position)
		Canvas.plate(canvas,rig.core,matrix*mount,rig.core_rect.size,Color(1.55,1.5,1.44,tint.a*radiance))
	return true
