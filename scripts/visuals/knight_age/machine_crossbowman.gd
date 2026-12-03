extends RefCounted
## The thick stock is held level by two arms; the lacquered cord and broadhead are sampled
## from the dwarf's actual painting. Only cloth/limbs flex. The rail never bends.
const Art := preload("res://resources/visuals/knight_age/machine_crossbowman.tres")
const C := preload("res://scripts/visuals/knight_age/machine_canvas.gd")
const GLINT := preload("res://assets/art/vfx/swordsman/sword_contact.png")
const LAUNCH := 0.68
const CONTACT := 18
const END := 38
const STRIDE_FRAMES := 48
# In the painted coordinate system, the 43-world-pixel full stride
# at this unit's battle scale is 192 px. Each leg plants for half.
const HALF_STEP := 48.0
static var _meshes: Dictionary[int, ArrayMesh] = {}
static var _rest := PackedVector2Array()
static var _uv := PackedVector2Array()
static var _indices := PackedInt32Array()
static var _blend := PackedVector4Array()

static func frame_for(action: StringName, elapsed: float, p: float, hit: float, end: float, _stride:=0.0) -> int:
	return _state(action,elapsed,p,hit,end).y


static func _state(action: StringName,t: float,p: float,hit: float,end: float) -> Vector2i:
	match action:
		&"attack": return Vector2i(1,C.attack_frame(p,hit,end,CONTACT,END))
		&"walk",&"charge": return Vector2i(2,floori(fposmod(t,1.0)*STRIDE_FRAMES))
		&"hit": return Vector2i(3,roundi(clampf(t/0.26,0,1)*12.0))
		&"die": return Vector2i(4,roundi(clampf(t/0.63,0,1)*15.0))
	return Vector2i(0,floori(fposmod(t,2.8)/2.8*20.0))


# x = stock pitch, y = stock recoil, z = head pitch, w = head/shoulder heave.
static func _pose(state: Vector2i) -> Vector4:
	var f := float(state.y)
	match state.x:
		1:
			if state.y < CONTACT:
				var u := f/CONTACT
				var aim := smoothstep(0.03, 0.51, u)
				var brace := smoothstep(0.28, 0.66, u)
				var kick := smoothstep(LAUNCH, LAUNCH + 0.11, u) * (1.0 - smoothstep(LAUNCH + 0.11, 1.0, u))
				return Vector4(-6.0 * aim - 6.0 * kick, 3.0 * brace - 15.0 * kick,
						6.0 * aim - 3.8 * kick, 4.0 * brace - 2.0 * kick)
			var r := (f - CONTACT) / (END - CONTACT)
			var release := 1.0 - smoothstep(0.0, 0.18, r)
			var reload := smoothstep(0.06, 0.33, r) * (1.0 - smoothstep(0.72, 1.0, r))
			return Vector4(-6.0 * release + 11.0 * reload, 3.0 * release - 5.0 * reload,
					6.0 * release + 8.0 * reload, 4.0 * release + 6.0 * reload)
		2:
			var a := TAU*f/STRIDE_FRAMES
			var loaded_step := 0.5 + 0.5 * cos(2.0 * a - 0.45)
			return Vector4(1.2 * sin(a), 2.5 * sin(a), -0.80 * sin(a), 5.0 * loaded_step)
		3:
			var q := 1.0-smoothstep(0,1,f/12)
			return Vector4(-4.0*q,-8.5*q,-4.3*q,2.4*q)
		4:
			var q := smoothstep(0,1,f/15)
			return Vector4(9.0*q,-4.5*q,7.4*q,12.0*q)
	var breath := sin(f*TAU/20)
	return Vector4(0.75*breath,0,-0.50*breath,-1.45*breath)


static func _stock(pose: Vector4) -> Transform2D:
	return Transform2D(0, Vector2(pose.y,pose.w)) * C.around(Art.joints[&"butt"],deg_to_rad(pose.x))


static func _register() -> void:
	if not _rest.is_empty():
		return
	const W := 33
	const H := 35
	for row in H:
		for col in W:
			var uv := Vector2(float(col)/(W-1),float(row)/(H-1))
			var v := uv*Art.source_size
			var weapon := smoothstep(123,158,v.x)*smoothstep(193,233,v.y) + smoothstep(248,277,v.x)
			weapon = minf(1,weapon) * (1.0-smoothstep(297,319,v.y)) if v.x < 310 else 1.0
			var head := (1.0-smoothstep(162,213,v.y))*(1.0-smoothstep(260,285,v.x))
			# The shield-shaped tabard hangs from the belt. Its emblazoned
			# point overlaps both thighs and must not follow alternating boots.
			var tabard_width := lerpf(66.0, 12.0, smoothstep(372.0, 430.0, v.y))
			var tabard := 1.0 - smoothstep(tabard_width - 7.0, tabard_width + 10.0, absf(v.x - 178.0))
			tabard *= smoothstep(315.0, 342.0, v.y) * (1.0 - smoothstep(424.0, 443.0, v.y))
			var legs := smoothstep(331.0, 412.0, v.y) * (1.0 - tabard)
			var far := smoothstep(126,192,v.x)
			_rest.append(v)
			_uv.append(uv)
			_blend.append(Vector4(weapon,head,legs,far))
			if row>0 and col>0:
				var k := row*W+col
				_indices.append_array(PackedInt32Array([k-W-1,k,k-1,k-W-1,k-W,k]))


static func _sole(phase: float) -> Vector2:
	var u := fposmod(phase,1.0)
	if u < 0.5:
		return Vector2(lerpf(HALF_STEP, -HALF_STEP, 2.0 * u), 0.0)
	var swing := 2*(u-0.5)
	return Vector2(lerpf(-HALF_STEP, HALF_STEP, smoothstep(0,1,swing)), -23.0 * sin(PI * swing))


static func _reload_hand(r: float) -> Vector2:
	# The supporting arm reaches up to the track, draws back while the latch
	# moves, then presses the fresh shaft down and takes the weight again.
	var reach := smoothstep(0.06, 0.22, r) * (1.0 - smoothstep(0.24, 0.42, r))
	var draw := smoothstep(0.22, 0.47, r) * (1.0 - smoothstep(0.53, 0.72, r))
	var seat := smoothstep(0.53, 0.72, r) * (1.0 - smoothstep(0.78, 0.99, r))
	return Vector2(21, -16) * reach + Vector2(-25, -14) * draw + Vector2(13, -10) * seat


static func _hand_offset(state: Vector2i) -> Vector2:
	if state.x == 1 and state.y >= CONTACT:
		return _reload_hand(float(state.y - CONTACT) / (END - CONTACT))
	return Vector2.ZERO


static func _mesh(state: Vector2i) -> ArrayMesh:
	var key := state.x * 64 + state.y
	if _meshes.has(key):
		return _meshes[key]
	_register()
	var pose := _pose(state)
	var stock := _stock(pose)
	var neck: Vector2 = Art.joints[&"neck"]
	var head := Transform2D(0.0,Vector2(pose.y*0.39,pose.w*0.9)) * C.around(neck,deg_to_rad(pose.z))
	var points := PackedVector2Array()
	points.resize(_rest.size())
	var phase := float(state.y)/STRIDE_FRAMES
	var first := _sole(phase)
	var other := _sole(phase+0.5)
	var reload_offset := _hand_offset(state)
	for i in points.size():
		var v := _rest[i]
		var blend := _blend[i]
		var trunk := smoothstep(333,223,v.y)
		var base := Vector2(pose.y*0.23,pose.w*trunk) * trunk
		var shift := base.lerp(head*v-v,blend.y).lerp(stock*v-v,blend.x)
		if not reload_offset.is_zero_approx():
			var cuff := smoothstep(230, 265, v.x) * (1.0 - smoothstep(309, 328, v.x))
			cuff *= smoothstep(273, 289, v.y) * (1.0 - smoothstep(306, 322, v.y))
			shift += reload_offset * cuff
		if state.x == 2:
			shift += (first.lerp(other,blend.w)) * blend.z
		points[i] = v+shift
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=points
	a[Mesh.ARRAY_TEX_UV]=_uv
	a[Mesh.ARRAY_INDEX]=_indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	_meshes[key]=mesh
	return mesh


static func shot_origin(profile: Resource) -> Vector2:
	var release := _state(&"attack",0.0,LAUNCH,1.0,2.0)
	return C.fit(profile,Art.source_size)*(_stock(_pose(release))*Art.joints[&"nose"])


static func staff_anchor(profile: Resource, action: StringName, elapsed: float,p: float,hit: float,end: float) -> Vector2:
	return C.fit(profile,Art.source_size)*(_stock(_pose(_state(action,elapsed,p,hit,end)))*Art.joints[&"nose"])


static func draw_actor(canvas: CanvasItem, profile: Resource,side: int,action: StringName,t: float,p: float,hit: float,end: float,_stride: float,tint: Color) -> bool:
	var base: Texture2D = Art.plates[&"unloaded" if side==0 else &"unloaded_red"]
	if not base or not profile.standee_for(side) or base.get_size()!=Art.source_size:
		return false
	var state := _state(action,t,p,hit,end)
	var fit := C.fit(profile,Art.source_size)
	var stock := _stock(_pose(state))
	var grip := fit * stock
	var slack := 0.0
	var loading := 1.0
	if action == &"attack":
		var u := clampf(p/hit,0,1)
		var r := clampf((p-hit)/(end-hit),0,1)
		slack = smoothstep(LAUNCH - 0.012, LAUNCH + 0.045, u) * (1.0 - smoothstep(0.22, 0.53, r))
		loading = 1.0 if u < LAUNCH else smoothstep(0.56, 0.88, r)
	var latch: Vector2 = Art.joints[&"trigger"].lerp(Art.joints[&"slack"],slack)
	# Rear run passes behind the stock and the support hand. The upper run is in front.
	C.cable(canvas,Art.plates[&"cord"],grip,latch,Art.joints[&"lower_nock"],5.6,tint)
	canvas.draw_mesh(_mesh(state),base,fit,tint)
	C.cable(canvas,Art.plates[&"cord"],grip,Art.joints[&"upper_nock"],latch,5.7,tint)
	if loading>0.001:
		var insertion := Vector2(-50, -14) * (1.0 - loading)
		var ink := tint
		ink.a *= smoothstep(0.0, 0.24, loading)
		C.plate(canvas,Art.plates[&"bolt"],grip.translated_local(Vector2(234,185)+insertion),Vector2(283,50),ink)
		# The collector band on top of the near rail occludes the loaded bolt shaft.
		C.plate(canvas,Art.plates[&"clamp"],grip.translated_local(Vector2(366,196)),Vector2(27,29),tint)
	# The fingers remain a rigid foreground painting as the flexible sleeve
	# follows the wrist underneath. Their outline keeps its original volume.
	var palm := fit * Transform2D(0.0, _hand_offset(state)) * stock
	C.plate(canvas, Art.plates[&"palm"], palm.translated_local(Vector2(252, 251)), Vector2(70, 51), tint)
	return true


static func _flying_bolt(canvas: CanvasItem,position: Vector2,direction: Vector2,width: float,tint: Color) -> void:
	var size := Vector2(width,width*50.0/283.0)
	var t := Transform2D(direction.angle()+0.068,position)
	C.plate(canvas,Art.plates[&"bolt"],t.translated_local(-size*Vector2(0.985,0.40)),size,tint)


static func draw_approach(canvas: CanvasItem,start: Vector2,end: Vector2,fraction: float,_quality: int) -> void:
	if fraction < LAUNCH: return
	var q := clampf((fraction-LAUNCH)/(1.0-LAUNCH),0,1)
	_flying_bolt(canvas,start.lerp(end,q),end-start,38.0,Color.WHITE)


static func draw_impact(canvas: CanvasItem,start: Vector2,end: Vector2,age: float,duration: float,_radius: float,_depth_scale:=1.0,quality:=1) -> void:
	var f := clampf(age/maxf(0.001,duration),0,1)
	var direction := (end-start).normalized()
	var alpha := 1.0-smoothstep(0.28,0.95,f)
	_flying_bolt(canvas,end+direction*4.0,direction,29.0,Color(1,1,1,alpha))
	if quality>0:
		var size := Vector2(19,17)*(1.0+f*0.45)
		C.plate(canvas,GLINT,Transform2D(0.0,end-size*0.5),size,Color(0.90,0.93,1.0,alpha*0.76))
