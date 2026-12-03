extends RefCounted

const Contact := preload("res://scripts/visuals/painted_contact.gd")
const PRISM := preload("res://assets/art/vfx/celestial_contact/starprism.png")
const CURRENT := preload("res://assets/art/vfx/celestial_contact/stellar_current.png")
## The engraved aperture and prism carry the royal beam. It is a ground siege
## weapon with an airborne art anchor. There are no wheel or leg actions.
const D := preload("res://scripts/visuals/legendary_age/astral_canvas.gd")
const Art := preload("res://resources/visuals/legendary_age/astral_cannon.tres")
const CONTACT := 23
const END := 43
const TIP := Vector2(505,158)
const CORE := Vector2(250,153)
const SEPARATE := 0.85


static func _state(action: StringName,t: float,p: float,hit: float,end: float) -> Vector2i:
	match action:
		&"attack": return Vector2i(1,D.RC.attack_frame(p,hit,end,CONTACT,END))
		&"walk", &"fly": return Vector2i(2,floori(fposmod(t,2.4)/2.4*26))
		&"hit": return Vector2i(3,roundi(clampf(t/.28,0,1)*9))
		&"die": return Vector2i(4,roundi(clampf(t/.63,0,1)*18))
	return Vector2i(0,floori(fposmod(t,3.7)/3.7*30))


static func frame_for(action:StringName,t:float,p:float,hit:float,end:float,_stride:=0.0) -> int:
	return _state(action,t,p,hit,end).y


# Muzzle travel, angular prism displacement, double-coil travel, armoured fin opening.
static func joints(state: Vector2i) -> Vector4:
	var f := float(state.y)
	match state.x:
		1:
			if f < CONTACT:
				var q := f/CONTACT
				return Vector4(-10.0,-7.0,-5.7,9.8)*smoothstep(0,0.63,q)+Vector4(23.0,15.2,13.0,11.2)*smoothstep(.69,1,q)
			var q := clampf((f-CONTACT)/(END-CONTACT),0,1)
			return Vector4(13,8.2,7.3,21)*(1.0-smoothstep(0,.32,q))+Vector4(-10,-5,-5,6)*(smoothstep(0,.32,q)-smoothstep(.32,1,q))
		2:
			var glide := sin(TAU*f/26)
			return Vector4(-1.5*glide,3.5*glide,1.0*glide,7.2*glide)
		3: return Vector4(-10,-4.3,-4.0,-5.2)*(1.0-smoothstep(0,9,f))
		4: return Vector4(18,19,-11,19)*smoothstep(0,18,f)
		5:
			var charge := sin(PI*f/30)
			return Vector4(8,13,8,18)*charge
	var hum := sin(TAU*f/30)
	return Vector4(hum,2.5*hum,1.5*hum,3.6*hum)


static func muzzle_joint(state: Vector2i) -> Transform2D:
	var pose := joints(state)
	var yoff := -9.0*smoothstep(0,18,float(state.y)) if state.x==4 else 0.0
	return Transform2D(0,Vector2(pose.x,yoff))


static func weapon_point(profile: Resource,action:StringName,t:float,p:float,hit:float,end:float) -> Vector2:
	return D.RC.fit(profile,Art.source_size)*(muzzle_joint(_state(action,t,p,hit,end))*TIP)


static func shot_origin(profile: Resource) -> Vector2:
	return weapon_point(profile,&"attack",0,SEPARATE,1,2)


static func _paint(canvas: CanvasItem,profile: Resource,side:int,state: Vector2i,t:float,tint:Color) -> bool:
	var formal: Texture2D = profile.standee_for(side)
	if not formal or formal.get_size()!=Art.source_size:
		return false
	var fit := D.RC.fit(profile,Art.source_size)
	var pose := joints(state)
	var crowd := D.Crowd.is_active(canvas)
	var clock := D.remove_time_discontinuity(canvas,t)
	var surge := 0.0
	if state.x == 1:
		surge = smoothstep(0,CONTACT-1,float(state.y))*(1.0-smoothstep(CONTACT,CONTACT+7,float(state.y)))
	elif state.x == 5:
		surge = sin(PI*state.y/30.0)
	var death := smoothstep(0,18,float(state.y)) if state.x==4 else 0.0
	canvas.draw_mesh(D.body_mesh(Art,state,false,crowd,pose),Art.plates[&"body"],fit,tint)
	var crystal := Transform2D(0,Vector2(0,2.5*sin(clock*1.2)-12*death))*D.RC.around(CORE,deg_to_rad(pose.y+2*sin(clock)))
	D.mounted(canvas,Art,&"prism",fit,crystal,tint)
	if surge>0.001:
		D.stamp(canvas,D.GALAXY,fit*(crystal*CORE),5+13*surge,-0.62,Color(1,1,1,0.76*surge*tint.a))
	var rear := Transform2D(0,Vector2(pose.z,6*death))*D.RC.around(Vector2(327,160),0.085*sin(clock*1.2)+0.10*surge)
	var front := Transform2D(0,Vector2(pose.z*1.38,-10*death))*D.RC.around(Vector2(367,158),-0.075*sin(clock*1.66)-0.08*surge)
	D.turning_plate(canvas,Art,&"crown_coil_turn",fit,rear,clock*0.31+0.18*surge,tint)
	D.turning_plate(canvas,Art,&"throat_coil_turn",fit,front,-clock*0.49-0.27*surge,tint)
	var muzzle := muzzle_joint(state)
	D.mounted(canvas,Art,&"muzzle",fit,muzzle,tint)
	if surge > .01:
		D.stamp(canvas,D.IMPACT,fit*(muzzle*TIP),3+10*surge,0.0,Color(1,1,1,surge*tint.a),Vector2(.24,.50))
	if death>0:
		var alpha := sin(PI*death)*tint.a
		var center := fit*CORE
		D.stamp(canvas,D.IMPACT,center+Vector2(-5,-13)*death,12+11*death,-.92-0.4*death,Color(1,1,1,alpha))
		D.stamp(canvas,D.GALAXY,center+Vector2(8,-4)*death,11+11*death,.21+0.4*death,Color(1,1,1,alpha))
	return true


static func draw_actor(canvas:CanvasItem,profile:Resource,side:int,action:StringName,t:float,p:float,hit:float,end:float,_stride:float,tint:Color) -> bool:
	return _paint(canvas,profile,side,_state(action,t,p,hit,end),t,tint)


static func draw_named_actor(canvas:CanvasItem,profile:Resource,side:int,skill:StringName,t:float,tint:Color) -> bool:
	if skill!=&"siege":
		return false
	return _paint(canvas,profile,side,Vector2i(5,roundi(clampf(t/.55,0,1)*30)),t,tint)


static func draw_approach(canvas:CanvasItem,start:Vector2,end:Vector2,fraction:float,_quality:int) -> void:
	if fraction < SEPARATE:
		return
	var q := clampf((fraction-SEPARATE)/(1.0-SEPARATE),0,1)
	var tip := start.lerp(end,q)
	# The ordinary single-target bolt is a short leading lance, even against a gate.
	var length := minf(51.0, start.distance_to(tip))
	var direction := start.direction_to(end)
	Contact.draw(canvas, CURRENT, tip, direction, length, q * 0.65, Vector2(1.0, 0.5), 11.0)


static func draw_impact(canvas:CanvasItem,start:Vector2,end:Vector2,age:float,duration:float,_radius:float,_depth:=1.0,_quality:=1) -> void:
	var q := clampf(age/maxf(duration,.001),0,1)
	Contact.draw(canvas, PRISM, end, end - start, 65.0, q)


static func draw_skill_effect(canvas:CanvasItem,skill:StringName,start:Vector2,end:Vector2,_radius:float,age:float,duration:float,_side:int,quality:int) -> void:
	if skill!=&"siege":
		return
	var q := clampf(age/maxf(.001,duration),0,1)
	var fade := 1.0-smoothstep(.18,1.0,q)
	var axis := end - start
	Contact.draw(canvas, CURRENT, start, axis, axis.length(), q, Vector2(0.0, 0.5), 20.0 + 8.0 * sin(PI * q))
	D.stamp(canvas,D.CORONA,start,16+7*q,(end-start).angle()-PI*.5,Color(1,1,1,fade))
	if quality>0:
		Contact.draw(canvas, PRISM, end, end - start, 82.0, q)
