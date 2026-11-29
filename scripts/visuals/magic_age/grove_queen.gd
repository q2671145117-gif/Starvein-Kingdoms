extends RefCounted
## The queen's raised hand controls her painted leaf-seed. The other palm, long sleeves,
## hair and train have separate weights. No staff is added to the court portrait.
const CrowdDetail := preload("res://scripts/visuals/magic_age/crowd_detail.gd")
const Art := preload("res://resources/visuals/magic_age/grove_queen.tres")
const GroveSkin := preload("res://scripts/visuals/magic_age/grove_skin.gd")
const C := preload("res://scripts/visuals/knight_age/machine_canvas.gd")
const CONTACT := 19
const END := 37
const SEND := 0.68

static func _state(action: StringName,t: float,p: float,hit: float,end: float) -> Vector2i:
	match action:
		&"attack": return Vector2i(1,C.attack_frame(p,hit,end,CONTACT,END))
		&"walk", &"charge": return Vector2i(2,floori(fposmod(t,1.0)*44))
		&"hit": return Vector2i(3,roundi(clampf(t/0.28,0,1)*11))
		&"die": return Vector2i(4,roundi(clampf(t/0.63,0,1)*15))
	return Vector2i(0,floori(fposmod(t,3.2)/3.2*24))


static func frame_for(action: StringName, elapsed: float,p: float,hit: float,end: float,_stride:=0.0) -> int:
	return _state(action,elapsed,p,hit,end).y


# Raised wrist, open sleeve, crowned head, shoulder displacement.
static func _joints(state: Vector2i) -> Vector4:
	var f := float(state.y)
	match state.x:
		1:
			if f < CONTACT:
				var u := f/CONTACT
				var gather := smoothstep(0.0,0.54,u)
				var send := smoothstep(0.56,0.85,u)
				return Vector4(-10.0,6.2,-2.8,-2.0)*gather + Vector4(23.5,-10.7,4.7,3.1)*send
			return Vector4(13.5,-4.5,1.9,1.1)*(1.0-smoothstep(CONTACT,END,f))
		2:
			var rhythm := sin(TAU*f/44.0)
			return Vector4(-1.8*rhythm,3.4*rhythm,0.7*rhythm,-1.6*absf(rhythm))
		3: return Vector4(-9.0,-7.3,-3.2,3.0)*(1.0-smoothstep(0,11,f))
		4: return Vector4(14.2,-13.0,5.9,7.0)*smoothstep(0,15,f)
		5:
			# Blessing raises both hands outward; a slower second wave follows the first.
			var q := f/31.0
			return Vector4(-14.5,17.0,-3.0,-3.9)*sin(PI*q)+Vector4(1.5,4.8,-1.0,0)*sin(TAU*q)
		6:
			# Ward gathers the two sleeves inward, then settles into an enclosing shape.
			var q := f/31.0
			var draw_in := smoothstep(0,0.34,q)*(1.0-smoothstep(0.39,0.75,q))
			return Vector4(10.0,-15.0,3.7,2.2)*draw_in + Vector4(-8.6,7,-1.5,-0.9)*sin(PI*q)
	var breath := sin(TAU*f/24)
	return Vector4(-1.35*breath,1.75*breath,-0.52*breath,-1.8*breath)


static func _wrist(pose: Vector4) -> Transform2D:
	return GroveSkin.limb(Art.pivots[&"palm_shoulder"],pose.x,Vector2(0,pose.w))


static func _seed_drift(state: Vector2i) -> Vector2:
	match state.x:
		0: return Vector2(0.8*sin(TAU*state.y/24.0),-3.0*sin(TAU*state.y/24.0))
		1: return Vector2(0,-3.0*sin(PI*minf(1.0,float(state.y)/CONTACT)))
		5: return Vector2(-2.5,-8.0)*sin(PI*state.y/31.0)
		6: return Vector2(2.0,-3.6)*sin(PI*state.y/31.0)
	return Vector2.ZERO


static func _socket(profile: Resource,state: Vector2i) -> Vector2:
	var joint := _wrist(_joints(state))
	return C.fit(profile,Art.size)*(joint*(Art.pivots[&"seed"] + _seed_drift(state)))


static func staff_anchor(profile: Resource, action: StringName,t: float,p: float,hit: float,end: float) -> Vector2:
	return _socket(profile,_state(action,t,p,hit,end))


static func shot_origin(profile: Resource) -> Vector2:
	return _socket(profile,_state(&"attack",0,SEND,1,2))


static func _render(canvas: CanvasItem, profile: Resource, side: int, state: Vector2i, tint: Color) -> bool:
	var formal: Texture2D = profile.standee_for(side)
	if not formal or not Art.body or not Art.articulated or formal.get_size()!=Art.size:
		return false
	var fit := C.fit(profile,Art.size)
	var pose := _joints(state)
	var raised := _wrist(pose)
	var opened := GroveSkin.limb(Art.pivots[&"open_shoulder"],pose.y,Vector2(0,pose.w))
	canvas.draw_mesh(GroveSkin.queen(Art,state,pose,raised,opened,CrowdDetail.is_active(canvas)),Art.body,fit,tint)
	var drift := _seed_drift(state)
	var seed_tint := tint
	if state.x == 1:
		var phase := float(state.y)/CONTACT
		var recharge := smoothstep(0.12,0.70,float(state.y-CONTACT)/(END-CONTACT))
		if phase >= SEND:
			seed_tint.a *= 0.20+0.80*recharge
	var stamp := fit*raised.translated_local(Art.articulated_origin+drift)
	C.plate(canvas,Art.articulated,stamp,Art.articulated.get_size(),seed_tint)
	if state.x in [5,6]:
		var q := float(state.y)/31.0
		var location := _socket(profile,state)
		var sprite: Texture2D = Art.prints[&"restorative_anemone" if state.x==5 else &"leafward"]
		GroveSkin.print_at(canvas,sprite,location+Vector2(0,-6.0*q),8+8*sin(PI*q),0.08*q,Color(1,1,1,sin(PI*q)*tint.a))
	elif state.x == 4:
		var q := float(state.y)/15.0
		var ink := Color(1,1,1,sin(PI*q)*0.86)
		var center := Vector2(-2,-31)
		GroveSkin.print_at(canvas,Art.prints[&"leafward"],center+Vector2(-7-9*q,-9*q),6+4*q,-0.38-q*0.22,ink)
		GroveSkin.print_at(canvas,Art.prints[&"germination"],center+Vector2(8+7*q,-12*q),7+4*q,0.27+q*0.24,ink)
	return true


static func draw_actor(canvas: CanvasItem, profile: Resource, side: int, action: StringName, t: float, p: float, hit: float, end: float, _stride: float, tint: Color) -> bool:
	return _render(canvas,profile,side,_state(action,t,p,hit,end),tint)


static func draw_named_actor(canvas: CanvasItem, profile: Resource, side: int, skill: StringName, t: float, tint: Color) -> bool:
	if skill not in [&"ward",&"blessing"]:
		return false
	var state := Vector2i(5 if skill==&"blessing" else 6,roundi(clampf(t/0.55,0,1)*31))
	return _render(canvas,profile,side,state,tint)


static func draw_approach(canvas: CanvasItem, start: Vector2, end: Vector2, fraction: float, _quality: int) -> void:
	if fraction < SEND or start.is_equal_approx(end):
		return
	var p := clampf((fraction-SEND)/(1-SEND),0,1)
	var path := end-start
	var offset := Vector2(0,-5.0*sin(PI*p))
	var tangent := path+Vector2(0,-5*PI*cos(PI*p))
	var width := minf(30.0,6.0+42.0*p)
	GroveSkin.print_at(canvas,Art.prints[&"seed_comet"],start.lerp(end,p)+offset,width,tangent.angle(),Color.WHITE,Vector2(0.96,0.48))


static func draw_impact(canvas: CanvasItem,start: Vector2,end: Vector2,age: float,duration: float,_radius: float,_depth_scale:=1.0,quality:=1) -> void:
	var q := clampf(age/maxf(duration,0.001),0,1)
	var ink := Color(1,1,1,1.0-smoothstep(0.28,1,q))
	var angle := (end-start).angle() * 0.16
	GroveSkin.print_at(canvas,Art.prints[&"germination"],end,24+12*sin(PI*q),angle,ink,Vector2(0.32,0.69))
	if quality>0:
		GroveSkin.print_at(canvas,Art.prints[&"germination"],end+Vector2(-6.0*q,5*q),11+4*q,angle+2.2,Color(1,1,1,ink.a*0.79))


static func draw_skill_effect(canvas: CanvasItem,skill: StringName,_start: Vector2,end: Vector2,radius: float,age: float,duration: float,_side: int,quality: int) -> void:
	if skill not in [&"ward",&"blessing"] or radius<=0:
		return
	var q := clampf(age/maxf(duration,0.001),0,1)
	var opacity := (0.8+0.2*sin(PI*q))*(1.0-smoothstep(0.52,1,q))
	var breadth := minf(55.0,radius*0.48)
	# Place the flower call and enclosing boughs below waist-height; actual healed
	# and protected units get separate stamps from their own model state.
	for sign_x in [-1.0,1.0]:
		var sign_f := float(sign_x)
		if skill == &"blessing":
			var at := end+Vector2(sign_f*breadth*(0.25+0.73*q),-6-18*q+5*q*q)
			GroveSkin.print_at(canvas,Art.prints[&"restorative_anemone"],at,20-5*q,sign_f*(0.48-0.40*q),Color(1,1,1,opacity))
			if quality>1:
				GroveSkin.print_at(canvas,Art.prints[&"germination"],at+Vector2(sign_f*6*q,-6),9,sign_f*0.8,Color(1,1,1,opacity*0.8))
		else:
			var at := end+Vector2(sign_f*breadth*(0.85-0.26*q),-10-6*sin(PI*q))
			var angle := -0.92 if sign_f<0 else 0.56
			GroveSkin.print_at(canvas,Art.prints[&"leafward"],at,13.0+3.6*sin(PI*q),angle,Color(1,1,1,opacity))


static func draw_ward(canvas: CanvasItem,center: Vector2,radius: float,remaining: float,_side: int,quality: int) -> void:
	if remaining <= 0:
		return
	var r := minf(radius,22.0)
	var alpha := clampf(remaining/0.35,0,1)
	var angle := 0.10*sin(remaining*2.1)
	GroveSkin.print_at(canvas,Art.prints[&"leafward"],center+Vector2(-r*0.73,1),7.6,-0.93+angle,Color(1,1,1,alpha*0.92))
	if quality>0:
		GroveSkin.print_at(canvas,Art.prints[&"leafward"],center+Vector2(r*0.73,0),8.8,0.78-angle,Color(1,1,1,alpha*0.92))
