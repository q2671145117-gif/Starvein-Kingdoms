extends RefCounted

const Contact := preload("res://scripts/visuals/painted_contact.gd")
const DUST := preload("res://assets/art/vfx/knight_contact/stone.png")
const HEX := preload("res://assets/art/vfx/elemental_contact/hexblade.png")
## Source texel space; immutable sampled poses can be reused across both teams.
const CrowdDetail := preload("res://scripts/visuals/magic_age/crowd_detail.gd")
const Rig := preload("res://scripts/visuals/magic_age/terra_rig.gd")
const C := preload("res://scripts/visuals/knight_age/machine_canvas.gd")
const Clip := preload("res://scripts/combat/attack_clip.gd")
const TIMES: Array[float] = [0.0, 3.5, 8.0, 11.0, 14.0, 17.0, 24.0, 30.0]
const STEPS := {&"idle": 30, &"walk": 48, &"attack": 42, &"hit": 20, &"die": 22}
static var _topologies := {}
static var _poses := {}

static func frame_for(action: StringName, t: float, p: float, hit: float, end: float) -> int:
	if action == &"attack":
		return floori(Clip.sample_frame(p, hit, end, TIMES, 4))
	return _tick(action,t,p,hit,end)


static func _tick(action: StringName, t: float, p: float, hit: float, end: float) -> int:
	match action:
		&"attack": return floori(Clip.sample_frame(p,hit,end,TIMES,4)*6.0 + 0.000001)
		&"walk", &"charge": return floori(fposmod(t,1.0)*48.0)
		&"hit": return roundi(clampf(t/0.28,0,1)*20)
		&"die": return roundi(clampf(t/0.63,0,1)*22)
	return floori(fposmod(t/2.8,1.0)*30)


static func _deg(pivot: Vector2, angle: float) -> Transform2D:
	return C.around(pivot, deg_to_rad(angle))


static func _angles(keys: Array[Vector4], amount: float) -> Vector4:
	var key := mini(floori(amount), keys.size()-1)
	return keys[key].lerp(keys[mini(key+1,keys.size()-1)],smoothstep(0,1,amount-key))


static func sole(rig: Rig, phase: float) -> Vector3:
	var p := fposmod(phase, 1.0)
	if p < 0.5:
		return Vector3(rig.footprint*(1.0-4.0*p), 0, 0)
	var u := 2*p-1
	return Vector3(lerpf(-rig.footprint,rig.footprint,smoothstep(0,1,u)),
			-sin(PI*u)*rig.lift, -4.0*sin(TAU*u))


static func bones(rig: Rig, action: StringName, p: float) -> Array[Transform2D]:
	var heavy := rig.id == &"golem"
	var a := Vector4.ZERO # primary shoulder/elbow/wrist and off-hand shoulder
	var m := Vector4.ZERO # horizontal weight, height, torso pitch, off-hand elbow
	var rear := Vector3.ZERO
	var fore := Vector3.ZERO
	var head := 0.0
	var cloth := 0.0
	match action:
		&"attack":
			a = _angles(rig.arms, p*7)
			m = _angles(rig.mass, p*7)
			head = -0.52*m.z
			cloth = -0.82*m.z
		&"walk":
			rear = sole(rig,p)
			fore = sole(rig,p+0.5)
			var wave := sin(TAU*p)
			var settle := cos(2*TAU*p)
			if heavy:
				m = Vector4(4.0*wave,4.2+6*settle,1.9*wave,3.4*wave)
				a = Vector4(7.0*wave,2.0*wave,0,-9*wave)
			else:
				m = Vector4(1.5*wave,1.7+3*settle,-0.6*wave,-2.4*wave)
				a = Vector4(4.0*wave,1.5*wave,-4.0*wave,-8.0*wave)
				cloth = -3.5*sin(TAU*p-0.3)
			head = -0.8*m.z
		&"hit":
			var bump := sin(PI*pow(p,0.6))
			m = (Vector4(-7,8,-3,5) if heavy else Vector4(-10,8,-7,-8))*bump
			a = (Vector4(6,5,0,-5) if heavy else Vector4(4,3,-21,8))*bump
			head = -1.1*bump
			cloth = 4.0*bump
		&"die":
			var sink := smoothstep(0,0.86,p)
			m = (Vector4(-2,31,6,9) if heavy else Vector4(-9,20,9,-7))*sink
			a = (Vector4(14,-6,0,16) if heavy else Vector4(5,8,24,7))*sink
			head = (8 if heavy else 5)*sink
			cloth = -4.0*sink
		_:
			var b := sin(TAU*p)
			m = Vector4(0,2.6*b if heavy else 1.5*b,0.34*b,0.41*b)
			a = (Vector4(0.60,-0.2,0,-0.55) if heavy else Vector4(0.8,-0.4,0.6,-0.78))*b
			cloth = 1.5*sin(TAU*p-0.35)
			head = -m.z
	var torso := Transform2D(0,Vector2(m.x,m.y)) * _deg(rig.hip,m.z)
	var upper := torso * _deg(rig.shoulder,a.x)
	var lower := upper * _deg(rig.elbow,a.y)
	var guard := torso * _deg(rig.free_shoulder,a.w)
	var guard_fore := guard * _deg(rig.free_elbow,m.w)
	# For the golem the shoulder and elbow enter the hidden underarm independently.
	return [torso,torso*_deg(rig.neck,head),upper,lower,lower*_deg(rig.wrist,a.z),guard,guard_fore,
			torso*_deg(rig.shoulder,cloth),
			Transform2D(0,Vector2(rear.x,rear.y))*_deg(rig.rear_sole,rear.z),
			Transform2D(0,Vector2(fore.x,fore.y))*_deg(rig.lead_sole,fore.z)]


static func _panel(data: Dictionary, rig: Rig, layer: int, bounds: Rect2, cols: int, rows: int) -> void:
	var left := layer==1 and rig.id == &"golem"
	var heavy := rig.id == &"golem"
	var sheet := Vector2(rig.atlas.get_size())
	var offset := Vector2(rig.size.x+16,0) if layer==1 else Vector2(0,rig.size.y+16)
	if layer==0:
		offset=Vector2.ZERO
	for row in rows:
		for col in cols:
			var v := bounds.position + bounds.size * Vector2(float(col)/(cols-1),float(row)/(rows-1))
			data.rest.append(v)
			data.uv.append((v+offset)/sheet)
			if col > 0 and row > 0:
				var ix: int=data.rest.size()-1
				data.tris.append_array(PackedInt32Array([ix-cols-1,ix-cols,ix,ix-cols-1,ix,ix-1]))
			var weights := Vector4.ZERO
			var arms := Vector4.ZERO
			if layer==0:
				weights.x=1.0-smoothstep(rig.neck.y-24,rig.neck.y+36,v.y)
				weights.y=smoothstep(rig.hip.y+5,rig.size.y-(44 if heavy else 49),v.y)
				weights.z=smoothstep(rig.hip.x-24,rig.hip.x+18,v.x)
				if not heavy:
					weights.w=(1.0-smoothstep(83,141,v.x))*smoothstep(190,274,v.y)
				var shoulder := rig.shoulder
				var elbow := rig.elbow
				var wrist := rig.wrist
				var free_wrist := Vector2(328,327) if not heavy else Vector2(91,250)
				var ds := v.distance_to(Geometry2D.get_closest_point_to_segment(v,shoulder,wrist))
				var df := v.distance_to(Geometry2D.get_closest_point_to_segment(v,rig.free_shoulder,free_wrist))
				var band := 55.0 if heavy else 36.0
				arms.x=(1.0-smoothstep(band*0.52,band,ds))*smoothstep(shoulder.y-26,shoulder.y+24,v.y)
				arms.y=smoothstep(elbow.y-15,elbow.y+20,v.y)
				arms.z=(1.0-smoothstep(band*0.52,band,df))*smoothstep(rig.free_shoulder.y-32,rig.free_shoulder.y+25,v.y)
				arms.w=smoothstep(rig.free_elbow.y-12,rig.free_elbow.y+24,v.y)
			elif heavy:
				var y := rig.free_elbow.y if left else rig.elbow.y
				arms.x=smoothstep(y-31,y+20,v.y)
			data.kit.append(arms)
			data.ink.append(weights)
			data.layer.append(layer)


static func topology(rig: Rig,crowd := false) -> Dictionary:
	var key := String(rig.id)+("/crowd" if crowd else "")
	if _topologies.has(key):
		return _topologies[key]
	var data := {"rest":PackedVector2Array(),"uv":PackedVector2Array(),"tris":PackedInt32Array(),
			"layer":PackedByteArray(),"ink":PackedVector4Array(),"kit":PackedVector4Array()}
	var grid := 17 if crowd else 28
	_panel(data,rig,0,Rect2(Vector2.ZERO,rig.size),grid,grid)
	if rig.id==&"golem":
		_panel(data,rig,1,Rect2(0,160,180,250),8,10)
		_panel(data,rig,2,Rect2(348,204,172,206),9,12)
	else:
		_panel(data,rig,1,Rect2(118,238,400,83),2,2)
	_topologies[key]=data
	return data


static func mesh_for(rig: Rig, action: StringName, tick: int,crowd := false) -> ArrayMesh:
	var key := String(rig.id)+"/"+String(action)+"/"+str(tick)+("/crowd" if crowd else "")
	if _poses.has(key):
		return _poses[key]
	var data := topology(rig,crowd)
	var b := bones(rig,action,float(tick)/STEPS[action])
	var vertices := PackedVector2Array()
	var rest: PackedVector2Array = data.rest
	vertices.resize(rest.size())
	for i in rest.size():
		var p := rest[i]
		var w: Vector4 = data.ink[i]
		var a: Vector4 = data.kit[i]
		if data.layer[i]==0:
			var v := (b[0]*p).lerp(b[1]*p,w.x)
			v=v.lerp((b[8]*p).lerp(b[9]*p,w.z),w.y)
			v=v.lerp(b[7]*p,w.w)
			v=v.lerp((b[2]*p).lerp(b[3]*p,a.y),a.x)
			vertices[i]=v.lerp((b[5]*p).lerp(b[6]*p,a.w),a.z)
		elif rig.id!=&"golem":
			vertices[i]=b[4]*p
		elif data.layer[i]==1:
			vertices[i]=(b[5]*p).lerp(b[6]*p,a.x)
		else:
			vertices[i]=(b[2]*p).lerp(b[3]*p,a.x)
	var surface := []
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX]=vertices
	surface[Mesh.ARRAY_TEX_UV]=data.uv
	surface[Mesh.ARRAY_INDEX]=data.tris
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surface)
	_poses[key]=mesh
	return mesh


static func weapon_point(rig: Rig, profile: Resource, action: StringName, t: float,p: float,h: float,end: float) -> Vector2:
	var tick := _tick(action,t,p,h,end)
	return C.fit(profile,rig.size)* (bones(rig,action,float(tick)/STEPS[action])[4]*rig.tip)


static func _stamp(canvas: CanvasItem, ink: Texture2D, parent: Transform2D, at: Vector2,
		width: float, rotation: float, tint: Color) -> void:
	var dims := ink.get_size()*(width/ink.get_width())
	C.plate(canvas,ink,parent*Transform2D(rotation,at).translated_local(-0.5*dims),dims,tint)


static func _fragments(canvas: CanvasItem, rig: Rig, matrix: Transform2D, p: float, opacity: float) -> void:
	var lift := sin(PI*p)
	for i in 6:
		var start := Vector2(89+i*68.0,210+(i%3)*30)
		var drift := Vector2((i-2.5)*16.0*p, (65+i*3)*p*p - (24+i%3*13)*lift)
		var chip := rig.crystal if i in [2,4] else rig.stone
		var fade := opacity*smoothstep(0,0.18,p)*(1.0-smoothstep(0.5,1,p))
		_stamp(canvas,chip,matrix,start+drift,18.0+i%3*5.0,(i-3)*p,Color(1,1,1,fade))


static func render(canvas: CanvasItem, rig: Rig, profile: Resource, side: int, action: StringName,
		t: float, p: float, hit: float, end: float, tint: Color) -> bool:
	if action==&"charge":
		action=&"walk"
	if action not in STEPS or not rig.atlas or not profile.standee_for(side):
		return false
	var tick := _tick(action,t,p,hit,end)
	var phase: float = float(tick)/STEPS[action]
	var matrix := C.fit(profile,rig.size)
	canvas.draw_mesh(mesh_for(rig,action,tick,CrowdDetail.is_active(canvas)),rig.atlas,matrix,tint)
	if rig.id==&"golem" and action==&"die":
		_fragments(canvas,rig,matrix,phase,tint.a)
	if action in [&"attack",&"idle"]:
		var light := sin(PI*minf(phase*1.45,1))*0.85 if action==&"attack" else (0.1+0.07*sin(TAU*phase))
		if light>0.01:
			var limb := 0 if rig.id==&"golem" else 4
			var mount := bones(rig,action,phase)[limb]
			C.plate(canvas,rig.mark,matrix*mount.translated_local(rig.mark_rect.position),rig.mark_rect.size,
					Color(1.44,1.35,1.62,light*tint.a))
	return true


static func impact(rig: Rig, canvas: CanvasItem, start: Vector2, end: Vector2,
		age: float, duration: float, quality: int) -> void:
	if duration<=0 or age < 0 or age>=duration:
		return
	var t := age/duration
	var sign_x := 1.0 if end.x >= start.x else -1.0
	var tint := Color(1,1,1,1.0-smoothstep(0.18,1.0,t))
	var dust := rig.id == &"golem"
	var anchor := end+Vector2(0,-2-t*4) if dust else end
	var facing := Transform2D(0,anchor).scaled_local(Vector2(sign_x,1))
	if dust:
		Contact.draw(canvas, DUST, end, Vector2(sign_x, 0), 72.0, t, Vector2(0.4375, 0.708333))
	else:
		Contact.draw(canvas, HEX, end, start.direction_to(end), 58.0, t)
	if dust and quality>0:
		for i in 3:
			var drift := Vector2(-1.0+i,-1.0+i*0.09)*(4+14*t)+Vector2(0,10*t*t)
			var chip := rig.glint if i==1 else rig.stone
			_stamp(canvas,chip,facing,drift,4.3+i,t*(i-1),tint)


static func cleave(canvas: CanvasItem, rig: Rig, start: Vector2, end: Vector2,radius: float,
		age: float, duration: float, side: int, quality: int)->void:
	if duration<=0 or age<0 or age>=duration or radius<=0:
		return
	var t:=age/duration
	var u:=smoothstep(0,0.72,t)
	var base:=Transform2D(0,end).scaled_local(Vector2(1 if side==0 else -1,1))
	var fade:=1.0-smoothstep(0.35,1,t)
	var facing := Vector2.RIGHT if side == 0 else Vector2.LEFT
	Contact.draw(canvas, HEX, end, facing, radius * 2.20, t)
	if quality > 0 and t < 0.38:
		_stamp(canvas,rig.sweep,base,Vector2.ZERO,radius*(1.1+0.50*u),lerpf(-0.34,0.19,u),Color(1,1,1,0.50*(1.0-smoothstep(0.12,0.38,t))))
	if quality>0:
		var offset:=Vector2(minf(9,start.distance_to(end)*0.09),-2.0)
		_stamp(canvas,rig.contact,base,offset,radius*0.38,0.2,Color(1,1,1,0.72*fade))
