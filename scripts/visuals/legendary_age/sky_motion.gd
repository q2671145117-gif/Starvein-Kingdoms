extends RefCounted
## Each plane contains real painted pixels, once registered from the formal
## illustration. The mesh samples a shared read-only pose, never game state.
const Crowd := preload("res://scripts/visuals/magic_age/crowd_detail.gd")
const Rig = preload("res://scripts/visuals/legendary_age/sky_rig.gd")
const Stamp = preload("res://scripts/visuals/magic_age/wing_motion.gd")
const WIND = preload("res://assets/art/effects/legendary_sky/slipstream.png")
const CLAW = preload("res://assets/art/effects/legendary_sky/sky_claw.png")
const FEATHER = preload("res://assets/art/effects/legendary_sky/sun_feather.png")
const SUN = preload("res://assets/art/effects/legendary_sky/sun_wheel.png")
const EGG = preload("res://assets/art/effects/legendary_sky/feather_cocoon.png")
const BOLT = preload("res://assets/art/effects/legendary_sky/sun_bolt.png")
const BREATH = preload("res://assets/art/effects/legendary_sky/royal_breath.png")
const STAR = preload("res://assets/art/effects/legendary_sky/astral_contact.png")
const CONTACT := 12
const RECOVER := 30
const LOOP := 32
static var _topology := {}
static var _poses := {}


static func sample(rig: Rig, action: StringName, elapsed: float, p: float, hit: float, end: float) -> int:
	match action:
		&"attack":
			if p < hit-0.0000001: return mini(CONTACT-1,floori(CONTACT*clampf(p/maxf(0.00001,hit),0,1)))
			return CONTACT+clampi(floori((RECOVER-CONTACT)*(p-hit+0.0000001)/maxf(0.00001,end-hit)),0,RECOVER-CONTACT)
		&"hit": return roundi(16*clampf(elapsed/.28,0,1))
		&"die": return roundi(28*clampf(elapsed/.63,0,1))
		&"breath",&"rebirth",&"cast",&"skill": return mini(33,floori(elapsed*60.0+0.00001))
		&"idle": return floori(LOOP*fposmod(elapsed/(rig.period*2.3),1))
	return floori(LOOP*fposmod(elapsed/(rig.period*(0.85 if action==&"charge" else 1.0)),1))


static func _stroke(frame: int, a: Array) -> float:
	const TIMES := [0,5,9,12,16,24,30]
	for i in TIMES.size()-1:
		if frame<=TIMES[i+1]: return lerpf(a[i],a[i+1],smoothstep(TIMES[i],TIMES[i+1],frame))
	return a[-1]


static func life_stage(age: float) -> int:
	if age<0.10: return 0
	if age<0.25: return 1
	if age<0.405: return 2
	return 3


## Fold is signed, with a slower feather return. A negative initial anticipation
## and an explicit contact key belong to each normal attack even if it misses.
static func posture(rig: Rig, action: StringName, frame: int) -> Dictionary:
	var phase := TAU*frame/LOOP
	var bird := rig.unit_id==&"phoenix"
	var king := rig.unit_id==&"dragon_king"
	var fold := 0.0
	var thrust := 0.0
	var recoil := 0.0
	var lift := 0.0
	var tail := 0.0
	var jaw := 0.0
	match action:
		&"attack":
			thrust = _stroke(frame, [0.0,-0.20,-0.50,1.0,0.82,0.18,0.0])
			fold = _stroke(frame,[0.17,0.09,-0.22,0.55,0.82,0.45,0.17]) if bird else _stroke(frame,[0.16,-0.10,-0.23,0.87,0.94,0.32,0.16])
			jaw = _stroke(frame,[0.0,0.1,0.39,1.0,0.8,0.17,0.0])
			lift = (2.1 if bird else (4.0 if king else 10.0))*thrust
			phase = TAU*(frame/float(RECOVER))
		&"fly",&"walk",&"charge":
			var drag := 0.36 if bird else 0.22
			fold = drag + (0.60 if king else 0.66)*sin(phase)+0.10*sin(phase*2.0-.5)
			lift = (2.9 if king else 4.1)*sin(phase-.83)
			if action==&"charge" and not king and not bird:
				fold = 0.56+0.23*sin(phase)
				thrust = 0.62
				lift += 4.7
		&"hit":
			recoil = sin(PI*pow(frame/16.0,.66))
			fold = -.22*recoil
		&"die":
			recoil = smoothstep(0,1,frame/28.0)
			fold = (0.74 if bird else 0.94)*recoil
			lift = (10.0 if king else 8.0)*recoil
		&"rebirth":
			var time := frame/60.0
			fold = 0.20 + 0.77*smoothstep(0,.11,time) - 1.18*smoothstep(.25,.417,time)+.35*smoothstep(.42,.55,time)
			thrust = -.66*smoothstep(0,.12,time)+.94*smoothstep(.25,.43,time)-.25*smoothstep(.43,.55,time)
			lift = 4.0*smoothstep(0,.14,time) - 11.0*smoothstep(.25,.44,time)+5.0*smoothstep(.44,.55,time)
			phase = TAU*time/.55
		&"breath":
			var time := frame/60.0
			thrust = 0.81*(1.0-smoothstep(.13,.52,time))
			jaw = 1.0-smoothstep(.14,.47,time)
			fold = -.14+.75*smoothstep(.03,.19,time)-.4*smoothstep(.22,.50,time)
			phase = time*TAU
		_:
			fold = 0.11 + 0.17*sin(phase)
			lift = 1.3*sin(phase-.46)
	tail = sin(phase-1.15) * (0.53 if action==&"idle" else 1.0)
	return {"phase":phase,"fold":fold,"thrust":thrust,"recoil":recoil,"lift":lift,"tail":tail,"jaw":jaw}


static func _rotate(p: Vector2, joint: Vector2, radians: float) -> Vector2:
	return joint+(p-joint).rotated(radians)


static func body(rig: Rig, p: Vector2, k: Dictionary) -> Vector2:
	var bird := rig.unit_id==&"phoenix"
	var king := rig.unit_id==&"dragon_king"
	var w: float=k.thrust
	var r: float=k.recoil
	var s := p + Vector2(w*(2.0 if king else 3.0)-3.5*r,k.lift)
	# Neck above its base is rigid; plumage, throat and chest bridge the motion.
	var neck_blend := smoothstep(rig.neck.x-77,rig.neck.x-17,p.x)*(1.0-smoothstep(rig.neck.y-25,rig.neck.y+30,p.y))
	var neck_angle := deg_to_rad((6.0 if bird else (5.7 if king else 10.6))*w-6.2*r)
	var new_head := _rotate(s,rig.neck,neck_angle) + Vector2((12.0 if king else (6.4 if bird else 15.0))*w,0)
	s = s.lerp(new_head,neck_blend)
	var jaw := smoothstep(rig.mouth.x-36,rig.mouth.x-7,p.x)*smoothstep(rig.mouth.y-13,rig.mouth.y+2,p.y)*(1.0-smoothstep(rig.mouth.y+11,rig.mouth.y+26,p.y))
	s.y += (1.8 if bird else 4.5)*float(k.jaw)*jaw
	var tail_blend := smoothstep(0.03,.94,(rig.tail_root.x-p.x)/(rig.tail_root.x-rig.tail_tip.x))*smoothstep(rig.tail_root.y-35,rig.tail_root.y+2,p.y)
	if not bird:
		s = s.lerp(_rotate(s,rig.tail_root,deg_to_rad((4.4 if king else 7.4)*float(k.tail)-3.0*w)),tail_blend)
	# Hips stay seated; separate hanging feet on either side sweep after the chest.
	var upper := rig.tail_root.y+9.0
	var feet := smoothstep(upper,rig.canvas_size.y-22,p.y)*smoothstep(rig.tail_root.x-59,rig.tail_root.x-10,p.x)
	var bias := smoothstep(rig.neck.x-44,rig.neck.x,p.x)
	s += Vector2(-3.3*sin(float(k.phase)-.72+bias)+ (3.0+6*bias)*w,-5.0*w+2.3*cos(float(k.phase)-bias))*feet
	return s


static func vertex(rig: Rig, p: Vector2, layer: String, k: Dictionary) -> Vector2:
	if layer=="body": return body(rig,p,k)
	if layer=="halo":
		# The ornate arc is behind the real crown, never rotating through the face.
		var hub := Vector2(341,89) if rig.unit_id==&"dragon_king" else Vector2(330,92)
		var anchor := body(rig,hub,k)-hub
		return _rotate(p,hub,deg_to_rad(.68*sin(float(k.phase)-0.53))) + anchor + Vector2(0,.88*float(k.tail))
	if layer.begins_with("tail"):
		var n := int(layer.right(1))
		var root := rig.tail_root
		var dist := clampf((root.x-p.x + maxf(0,p.y-root.y)*.52)/(207.0+2*n),0,1.25)
		var weight := smoothstep(.04,.90,dist)
		var wave := sin(float(k.phase)-dist*2.1-n*.57)
		var shift := Vector2(1.0+1.1*n,11.0+n*1.25)*wave+Vector2(3.0,-7.0+n)*float(k.thrust)
		return body(rig,p,k)+shift*weight
	var far := layer=="far"
	var root := rig.far_root if far else rig.near_root
	var tip := rig.far_tip if far else rig.near_tip
	var ray := tip-root
	var span := clampf((p-root).dot(ray)/ray.length_squared(),0,1.15)
	var free := smoothstep(.035,.94,span)*smoothstep(17,89,p.distance_to(root))
	var across := (p.x-root.x)*(1.0 if far else -1.0)
	free *= smoothstep(10.0,61.0,across+maxf(0,root.y-p.y)*.36)
	var throw := rig.far_throw if far else rig.near_throw
	var flex := throw*float(k.fold)
	var wrist_lag := sin(float(k.phase)-(1.22 if far else .87)-span*.34)
	flex.y += wrist_lag*(8.6 if rig.unit_id==&"phoenix" else 6.8)*span
	flex.x += (p.y-root.y)*-0.086*float(k.fold)*span*(-1.0 if far else 1.0)
	# Near the tips only the wings move; head motion must not drag a distal
	# membrane simply because its UV happens to lie above the open beak.
	return body(rig,p,k).lerp(p+Vector2(0,k.lift),free) + free*flex


static func anchor(rig: Rig, profile: Resource, action: StringName, frame: int) -> Vector2:
	var rect: Rect2 = profile.standee_rect()
	return rect.position + body(rig,rig.mouth,posture(rig,action,frame))*rect.size/rig.canvas_size


static func _base(rig: Rig, crowd := false) -> Dictionary:
	if not _topology.has(rig): _topology[rig]={}
	if _topology[rig].has(crowd): return _topology[rig][crowd]
	var pts := PackedVector2Array()
	var uv := PackedVector2Array()
	var group := PackedInt32Array()
	var triangles := PackedInt32Array()
	for plane in rig.parts.size():
		var box := rig.source_box(plane)
		var spacing := 15.0 if rig.parts[plane] in ["near","far","body"] else 23.0
		var nx := maxi(1,ceili(box.size.x/spacing))
		var ny := maxi(1,ceili(box.size.y/spacing))
		var stamps:=PackedByteArray()
		if crowd and rig.has_crowd_plane(plane):
			nx=roundi(rig.crowd_grids[plane].x)
			ny=roundi(rig.crowd_grids[plane].y)
			stamps=rig.crowd_triangle_masks[plane]
		var start := pts.size()
		for j in ny+1:
			for i in nx+1:
				var local := Vector2(float(i)/nx,float(j)/ny)*box.size
				pts.append(box.position+local)
				uv.append((rig.uv_origins[plane]+local)/rig.atlas.get_size())
				group.append(plane)
				if i==0 or j==0: continue
				var n := start+j*(nx+1)+i
				var occupied:=3 if stamps.is_empty() else stamps[(j-1)*nx+i-1]
				if occupied & 1: triangles.append_array(PackedInt32Array([n-nx-2,n,n-1]))
				if occupied & 2: triangles.append_array(PackedInt32Array([n-nx-2,n-nx-1,n]))
	if crowd:
		# Compact once, before baking the shared pose cache. Culled vertices
		# never need a CPU bone evaluation or an uploaded vertex on later frames.
		var old_to_new:=PackedInt32Array()
		old_to_new.resize(pts.size())
		old_to_new.fill(-1)
		var used_points:=PackedVector2Array()
		var used_uv:=PackedVector2Array()
		var used_groups:=PackedInt32Array()
		for i in triangles.size():
			var old:=triangles[i]
			if old_to_new[old]<0:
				old_to_new[old]=used_points.size()
				used_points.append(pts[old])
				used_uv.append(uv[old])
				used_groups.append(group[old])
			triangles[i]=old_to_new[old]
		pts=used_points
		uv=used_uv
		group=used_groups
	var topology:={"pts":pts,"uv":uv,"group":group,"triangles":triangles}
	_topology[rig][crowd]=topology
	return topology


static func mesh(rig: Rig, action: StringName, frame: int, crowd := false) -> ArrayMesh:
	if action==&"walk": action=&"fly"
	if not _poses.has(rig): _poses[rig]={}
	var key := "%s:%d:%d" % [action,frame,int(crowd)]
	if _poses[rig].has(key): return _poses[rig][key]
	var topo := _base(rig,crowd)
	var k := posture(rig,action,frame)
	var pts: PackedVector2Array=topo.pts
	var vtx := PackedVector2Array()
	vtx.resize(pts.size())
	for i in pts.size(): vtx[i]=vertex(rig,pts[i],rig.parts[topo.group[i]],k)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=vtx
	a[Mesh.ARRAY_TEX_UV]=topo.uv
	a[Mesh.ARRAY_INDEX]=topo.triangles
	var ret := ArrayMesh.new()
	ret.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	_poses[rig][key]=ret
	return ret


static func paint(rig: Rig, canvas: CanvasItem, profile: Resource, side: int, action: StringName,
		elapsed: float, p: float, hit: float, end: float, tint: Color) -> bool:
	if action not in [&"idle",&"walk",&"fly",&"charge",&"attack",&"hit",&"die",&"rebirth",&"breath"]: return false
	if not profile.standee_for(side) or not rig.atlas: return false
	var f := sample(rig,action,elapsed,p,hit,end)
	var rect: Rect2=profile.standee_rect()
	var xf:=Transform2D(0,rect.size/rig.canvas_size,0,rect.position)
	var body_ink:=tint
	if action==&"rebirth":
		# The new life already exists; only the old silhouette dissolves into
		# the covering cocoon. Remain faintly readable through the golden shell.
		body_ink.a*=1.0-.84*smoothstep(.03,.12,elapsed)+.84*smoothstep(.25,.43,elapsed)
	if action==&"charge" and rig.unit_id==&"wyvern":
		var center := rect.position+rect.size*Vector2(.34,.59)
		Stamp.stamp(canvas,WIND,center-Vector2(14,1),Vector2.RIGHT,rect.size.x*.75,
				Color(1,1,1,.41*tint.a),rect.size.y*.29)
	canvas.draw_mesh(mesh(rig,action,f,Crowd.is_active(canvas)),rig.atlas,xf,body_ink)
	if action==&"attack" and f>=5 and f<CONTACT and rig.unit_id!=&"wyvern":
		var t:=smoothstep(5,CONTACT,f)
		var point:=anchor(rig,profile,action,f)
		Stamp.stamp(canvas,BOLT if rig.unit_id==&"phoenix" else STAR,point,Vector2.RIGHT,3.5+7*t,Color(1,1,1,.86*t*tint.a))
	elif action==&"die":
		var t:=clampf(elapsed/.63,0,1)
		var mark: Texture2D=FEATHER if rig.unit_id==&"phoenix" else (STAR if rig.unit_id==&"dragon_king" else CLAW)
		for i in 3:
			var side_bias:=float(i-1)
			var off:=Vector2(side_bias*(5+18*t),-11*t+6*sin(side_bias*2+t*2))
			Stamp.stamp(canvas,mark,rect.get_center()+off,Vector2.RIGHT.rotated(.53*side_bias-.25*t),9.8+9*t,Color(1,1,1,sin(PI*t)*tint.a*.85))
	return true
