extends RefCounted
## Registered full-figure gesture keys under the orbiting court of worlds.
const D := preload("res://scripts/visuals/legendary_age/astral_canvas.gd")
const BlessedPose := preload("res://resources/visuals/hero_presentation/star_queen_cast.tres")
const Art := preload("res://resources/visuals/legendary_age/astral_queen.tres")
const Gestures := preload("res://assets/art/units/star_queen/painted/celestial_gestures.png")
const Seal := preload("res://assets/art/units/star_queen/painted/sky_seal.png")
const PALMS := [
	Vector2(390.63, 229.55),
	Vector2(388.6, 210.25),
	Vector2(391.69, 189.95),
	Vector2(385.84, 226.65),
	Vector2(366.96, 214.74),
	Vector2(343.36, 213.51),
	Vector2(411.35, 186.77),
	Vector2(400.2, 213.26),
	Vector2(357.86, 195.45),
	Vector2(379.88, 221.54),
	Vector2(374.39, 272.75),
	Vector2(346.45, 354.92)
]
const CONTACT := 18
const END := 36
const SEPARATE := 0.68
const PALM := Vector2(407,152)


static func _state(action: StringName, t: float,p: float,hit: float,end: float) -> Vector2i:
	match action:
		&"attack": return Vector2i(1,D.RC.attack_frame(p,hit,end,CONTACT,END))
		&"walk", &"fly": return Vector2i(2,floori(fposmod(t,2.8)/2.8*32))
		&"hit": return Vector2i(3,roundi(clampf(t/0.28,0,1)*10))
		&"die": return Vector2i(4,roundi(clampf(t/0.63,0,1)*18))
	return Vector2i(0,floori(fposmod(t,3.6)/3.6*32))


static func frame_for(action: StringName,t: float,p: float,hit: float,end: float,_stride:=0.0) -> int:
	return _state(action,t,p,hit,end).y


# Right sleeve angle, left sleeve angle, crown tilt, hair/train lag in source pixels.
static func joints(state: Vector2i) -> Vector4:
	var f := float(state.y)
	match state.x:
		1:
			if f <= CONTACT:
				var q := f/CONTACT
				return Vector4(-13,10,-4.5,-6)*smoothstep(0,0.47,q)+Vector4(30,-20,8,18)*smoothstep(0.5,0.9,q)
			return Vector4(17,-10,3.5,12)*(1.0-smoothstep(CONTACT,END,f))
		2:
			var drift := sin(TAU*f/32)
			return Vector4(3.6*drift,-1.7*drift,1.3*drift,9.0*sin(TAU*f/32-0.34))
		3: return Vector4(-9,-7,-3.7,-8)*(1.0-smoothstep(0,10,f))
		4: return Vector4(-15,18,-5.3,17)*smoothstep(0,18,f)
		5:
			var arc := sin(PI*f/30)
			return Vector4(-20,23,-3.8,18)*arc+Vector4(0,-5,1,0)*sin(TAU*f/30)
	var s := sin(TAU*f/32)
	return Vector4(-2*s,2.6*s,-0.8*s,3.8*s)


static func gesture(state: Vector2i) -> int:
	match state.x:
		1: # Gather at the actual palm and open it at detachment.
			if state.y < roundi(CONTACT * SEPARATE):
				return 4 if state.y < 5 else 5
			return 6 if state.y < CONTACT + 5 else 7
		2: return mini(3, state.y / 8)
		3: return 8 if state.y < 4 else (9 if state.y < 8 else 0)
		4: return 9 if state.y < 4 else (10 if state.y < 12 else 11)
	return mini(3, state.y / 8)


static func _sphere(state: Vector2i) -> Transform2D:
	# The guardian planet hovers above the palm, clear of the fingers.
	var hand: Vector2 = PALMS[gesture(state)]
	return Transform2D(0.0, hand + Vector2(0, -16) - PALM)


static func weapon_point(profile: Resource,action: StringName,t: float,p: float,hit: float,end: float) -> Vector2:
	return D.RC.fit(profile,Art.source_size)*(_sphere(_state(action,t,p,hit,end))*PALM)


static func shot_origin(profile: Resource) -> Vector2:
	return weapon_point(profile,&"attack",0,SEPARATE,1,2)


static func skill_release_anchor(_profile: Resource,_skill: StringName) -> Vector2:
	# Center of the planet in the open palm of the first dedicated blessing painting.
	return BlessedPose.release_point(0)


static func orbit(near: bool, seconds: float) -> Vector2:
	if near:
		return Vector2(14.7*sin(seconds*0.92),4.8*(cos(seconds*0.92)-1.0))
	return Vector2(-9.8*sin(seconds*1.43),4.6*(sin(seconds*1.43+0.86)-sin(0.86)))


static func _paint(canvas:CanvasItem,profile:Resource,side:int,state:Vector2i,t:float,tint:Color) -> bool:
	var formal: Texture2D = profile.standee_for(side)
	if not formal or formal.get_size()!=Art.source_size:
		return false
	var fit := D.RC.fit(profile,Art.source_size)
	var clock := D.remove_time_discontinuity(canvas,t)
	var ring := fit.translated_local(Vector2(13, 9)) * D.RC.around(Vector2(246, 181), 0.022 * sin(clock * 0.48))
	D.RC.plate(canvas, Seal, ring, Vector2(488, 363), tint)
	D.turning_plate(canvas,Art,&"foot_ring",fit,Transform2D.IDENTITY,-clock/3.7,tint)
	var cell := Gestures.get_size() / Vector2(4, 3)
	var index := gesture(state)
	@warning_ignore("integer_division")
	var region := Rect2(Vector2(index % 4, index / 4) * cell, cell)
	canvas.draw_texture_rect_region(Gestures, profile.standee_rect(), region, tint)
	var death := smoothstep(0,18,float(state.y)) if state.x==4 else 0.0
	var west := Transform2D(0,orbit(true,clock)+Vector2(-16,-15)*death)*D.RC.around(Vector2(93,131),0.13*sin(clock*1.10))
	var east := Transform2D(0,orbit(false,clock)+Vector2(13,-11)*death)*D.RC.around(Vector2(482,143),-0.16*sin(clock*1.43))
	D.mounted(canvas,Art,&"west_planet",fit,west,tint)
	D.mounted(canvas,Art,&"east_planet",fit,east,tint)
	var gem := Transform2D(0,Vector2(1.9*sin(clock),3.2*sin(clock*0.75)-7.0*death))
	D.mounted(canvas,Art,&"crown_gem",fit,gem,tint)
	var globe := _sphere(state)
	var seed_tint := tint
	if state.x==1 and state.y>=floori(CONTACT*SEPARATE):
		seed_tint.a *= 0.28 + 0.72*smoothstep(CONTACT+3,END,float(state.y))
	D.mounted(canvas,Art,&"palm_orb",fit,globe,seed_tint)
	var core := fit*(globe*PALM)
	if state.x==1 and state.y<CONTACT:
		var surge := sin(PI*state.y/CONTACT)
		D.stamp(canvas,D.GALAXY,core,6.5+13.0*surge,-0.52+surge*0.34,Color(1,1,1,surge*0.84*tint.a))
	elif state.x==5:
		var surge := sin(PI*state.y/30.0)
		D.stamp(canvas,D.GALAXY,core,11.0+16.0*surge,-0.53+surge*0.3,Color(1,1,1,surge*tint.a))
	elif state.x==4:
		var a := sin(PI*death)*tint.a
		D.stamp(canvas,D.GALAXY,fit*Vector2(255,322)+Vector2(-10*death,-5*death),19+18*death,-0.36*death,Color(1,1,1,a))
		D.stamp(canvas,D.CORONA,fit*Vector2(300,144)+Vector2(0,-16*death),10+12*death,-0.22*death,Color(1,1,1,a))
	return true


static func draw_actor(canvas:CanvasItem,profile:Resource,side:int,action:StringName,t:float,p:float,hit:float,end:float,_stride:float,tint:Color) -> bool:
	return _paint(canvas,profile,side,_state(action,t,p,hit,end),t,tint)


static func draw_named_actor(canvas:CanvasItem,_profile:Resource,side:int,skill:StringName,t:float,tint:Color) -> bool:
	if skill!=&"blessing":
		return false
	BlessedPose.draw_frame(canvas,side,BlessedPose.frame_for(&"skill",t,0,0,1),tint)
	return true


static func draw_approach(canvas:CanvasItem,start:Vector2,end:Vector2,fraction:float,quality:int) -> void:
	if fraction < SEPARATE:
		return
	var q := clampf((fraction-SEPARATE)/(1.0-SEPARATE),0,1)
	var path := end-start
	var tip := start.lerp(end,q)+Vector2(0,-9*sin(PI*q))
	var tangent := path+Vector2(0,-9*PI*cos(PI*q))
	var tilt := tangent.angle()+0.41
	D.stamp(canvas,D.GALAXY,tip,8+25*sin(PI*q*0.72),tilt,Color.WHITE,Vector2(0.82,0.28))
	if quality > 0:
		const Planet := preload("res://assets/art/vfx/star_descent/ringed_world.png")
		var orbit := Vector2.from_angle(q*TAU)*Vector2(7,3)
		D.stamp(canvas,Planet,tip+orbit,9.0+3.0*sin(PI*q),tilt*0.17,Color.WHITE)


static func draw_impact(canvas:CanvasItem,start:Vector2,end:Vector2,age:float,duration:float,_radius:float,_depth:=1.0,_quality:=1) -> void:
	const Strike := preload("res://assets/art/vfx/hero_manifestations/gravity_contact.png")
	const HeroContact := preload("res://scripts/visuals/hero_presentation/hero_event_art.gd")
	HeroContact.ordinary(canvas, Strike, start, end, age, duration, 64.0)


static func draw_skill_effect(canvas:CanvasItem,skill:StringName,start:Vector2,end:Vector2,radius:float,age:float,duration:float,side:int,quality:int) -> void:
	if skill!=&"blessing" or radius<=0:
		return
	var q := clampf(age/maxf(.001,duration),0,1)
	var spread := minf(radius*0.40,57.0)
	var sign_x := 1 if side==0 else -1
	var ink := Color(1,1,1,1.0-smoothstep(0.43,1,q))
	D.stamp(canvas,D.CORONA,start+Vector2(0,-5*q),13+18*q,-0.22*sign_x,ink)
	for hand in [-1,1]:
		var crest := end+Vector2(hand*spread*(0.24+0.73*q),-8-13*sin(PI*q))
		D.stamp(canvas,D.GALAXY,crest,22+14*sin(PI*q),hand*0.38,ink)
		if quality>1:
			D.stamp(canvas,D.IMPACT,crest+Vector2(hand*9,-8*q),9+6*q,hand*0.37,Color(1,1,1,ink.a*0.78))


static func draw_blessing_shield(canvas:CanvasItem,center:Vector2,radius:float,remaining:float,quality:int) -> void:
	const Effects := preload("res://scripts/visuals/hero_presentation/hero_event_art.gd")
	if remaining > 0.0:
		Effects.shield(canvas,center,radius,remaining,quality)
