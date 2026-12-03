extends RefCounted

const Contact := preload("res://scripts/visuals/painted_contact.gd")
const BLOOM := preload("res://assets/art/vfx/elemental_contact/orchid.png")
## Two hands guide the same flowering staff around a point between the wrists.
## The green anemone on a patient is subscribed exclusively to positive model restoration.
const CrowdDetail := preload("res://scripts/visuals/magic_age/crowd_detail.gd")
const Art := preload("res://resources/visuals/magic_age/grove_priest.tres")
const GroveSkin := preload("res://scripts/visuals/magic_age/grove_skin.gd")
const C := preload("res://scripts/visuals/knight_age/machine_canvas.gd")
const CONTACT := 16
const END := 31

static func _state(action: StringName, elapsed: float, p: float, hit: float, end: float) -> Vector2i:
	match action:
		&"attack", &"cast": return Vector2i(1,C.attack_frame(p,hit,end,CONTACT,END))
		&"walk", &"charge": return Vector2i(2,floori(fposmod(elapsed,1.0)*48))
		&"hit": return Vector2i(3,roundi(clampf(elapsed/0.28,0,1)*9))
		&"die": return Vector2i(4,roundi(clampf(elapsed/0.63,0,1)*14))
	return Vector2i(0,floori(fposmod(elapsed,2.8)/2.8*22))


static func frame_for(action: StringName, elapsed: float, p: float, hit: float, end: float, _stride:=0.0) -> int:
	return _state(action,elapsed,p,hit,end).y


# Staff pitch, attentive nod, shoulder lift, and follow-through along the long braid.
static func _joints(state: Vector2i) -> Vector4:
	var f := float(state.y)
	match state.x:
		1:
			if f < CONTACT:
				var u := f/CONTACT
				var lift := smoothstep(0,0.54,u)
				var offer := smoothstep(0.57,1.0,u)
				return Vector4(-9.5,-3.1,-4.5,-3.0)*lift + Vector4(21,5,6.8,6.2)*offer
			return Vector4(11.5,1.9,2.3,3.2)*(1.0-smoothstep(CONTACT,END,f))
		2:
			var wave := sin(TAU*f/48.0)
			return Vector4(2.7*wave,-1.6*wave,-2.5*absf(wave),5.4*sin(TAU*f/48.0-0.46))
		3: return Vector4(-5.7,-3.5,3.0,-4.2)*(1.0-smoothstep(0,9,f))
		4: return Vector4(7.8,6.4,8.0,4.2)*smoothstep(0,14,f)
	var breath := sin(TAU*f/22.0)
	return Vector4(1.45*breath,-0.66*breath,-1.6*breath,1.7*breath)


static func _branch(pose: Vector4) -> Transform2D:
	return GroveSkin.limb(Art.pivots[&"grip"],pose.x,Vector2(0,pose.z))


static func staff_anchor(profile: Resource, action: StringName, t: float, p: float, hit: float, end: float) -> Vector2:
	return C.fit(profile,Art.size)*(_branch(_joints(_state(action,t,p,hit,end)))*Art.pivots[&"charm"])


static func draw_actor(canvas: CanvasItem, profile: Resource, side: int, action: StringName, t: float, p: float, hit: float, end: float, _stride: float, tint: Color) -> bool:
	var formal: Texture2D = profile.standee_for(side)
	if not formal or not Art.body or not Art.articulated or formal.get_size()!=Art.size:
		return false
	var state := _state(action,t,p,hit,end)
	var pose := _joints(state)
	var staff := _branch(pose)
	var fit := C.fit(profile,Art.size)
	canvas.draw_mesh(GroveSkin.priest(Art,state,pose,staff,CrowdDetail.is_active(canvas)),Art.body,fit,tint)
	C.plate(canvas,Art.articulated,fit*staff,Art.size,tint)
	if action == &"attack" and p < hit:
		var glow := sin(PI*clampf(p/hit,0,1))
		var gem := fit*(staff*Art.pivots[&"charm"])
		GroveSkin.print_at(canvas,Art.prints[&"germination"],gem+Vector2(2,-2),3.5+6.8*glow,-0.29,Color(1,1,0.88,glow*tint.a))
	elif action == &"die":
		var f := clampf(t/0.63,0,1)
		GroveSkin.print_at(canvas,Art.prints[&"restorative_anemone"],Vector2(-7-6*f,-25-14*f),7.0+4*f,-0.3+0.4*f,Color(1,1,1,sin(PI*f)*0.86))
	return true


static func draw_restored(canvas: CanvasItem, center: Vector2, age: float, duration: float, quality: int) -> void:
	var t := clampf(age / maxf(0.001,duration),0,1)
	var at := center+Vector2(0,-4-15*smoothstep(0,1,t))
	Contact.draw(canvas, BLOOM, at, Vector2.RIGHT, 61.0, t, Vector2(0.369792, 0.743056))
	if quality>0:
		GroveSkin.print_at(canvas,Art.prints[&"germination"],at+Vector2(13*t,-9*t),8,0.22,Color(1,1,1,sin(PI*t)*0.8))
