extends "res://scripts/visuals/legendary_age/sky_motion.gd"

const DESIGN = preload("res://resources/visuals/legendary_age/sky_phoenix.tres")


static func frame_for(action: StringName, elapsed: float, p: float, hit: float, end: float, _stride:=0.0) -> int:
	return sample(DESIGN,action,elapsed,p,hit,end)


static func draw_actor(canvas: CanvasItem, profile: Resource, side: int, action: StringName,
		elapsed: float, p: float, hit: float, end: float, _stride: float, tint: Color) -> bool:
	return paint(DESIGN,canvas,profile,side,action,elapsed,p,hit,end,tint)


static func release_anchor(profile: Resource) -> Vector2:
	return anchor(DESIGN,profile,&"attack",CONTACT)


static func weapon_point(profile: Resource,action: StringName,elapsed: float,p: float,hit: float,end: float) -> Vector2:
	return anchor(DESIGN,profile,action,sample(DESIGN,action,elapsed,p,hit,end))


static func draw_named_actor(canvas: CanvasItem,profile: Resource,side: int,skill: StringName,elapsed: float,tint: Color) -> bool:
	return skill==&"rebirth" and paint(DESIGN,canvas,profile,side,skill,elapsed,0,.25,.55,tint)


static func draw_impact(canvas: CanvasItem,start: Vector2,end: Vector2,age: float,duration: float,
		_radius: float,_depth_scale:=1.0,quality:=1) -> void:
	if duration<=0 or age<0 or age>=duration: return
	var t:=age/duration
	var dir:=start.direction_to(end)
	if dir==Vector2.ZERO: dir=Vector2.RIGHT
	var size:=minf(52.0,start.distance_to(end))
	var fade:=1.0-smoothstep(.11,.95,t)
	# A light feather is already at the victim on the model's release step.
	Stamp.stamp(canvas,BOLT,end-dir*size*(.45-.25*t),dir,size,Color(1,1,1,fade),10+4*(1-t))
	if quality>0:
		Stamp.stamp(canvas,FEATHER,end+Vector2(-dir.x*5*t,-7*t),dir.rotated(-.39),13+2*t,Color(1,1,1,.82*fade))


static func draw_skill_effect(canvas: CanvasItem,skill: StringName,_start: Vector2,end: Vector2,radius: float,
		age: float,duration: float,_side: int,quality: int) -> void:
	if skill!=&"rebirth" or duration<=0 or age<0 or age>=duration: return
	var r:=maxf(radius,1)
	var phase:=life_stage(age)
	var glow:=1.0-smoothstep(.43,.65,age)
	match phase:
		0:
			var t:=age/.10
			Stamp.stamp(canvas,SUN,end,Vector2.RIGHT.rotated(-.17*t),r*(1.96-.68*t),Color(1,1,1,.27+.54*t))
			Stamp.stamp(canvas,EGG,end,Vector2.RIGHT,r*(.62+1.04*t),Color(1,1,1,.28+.72*t))
		1:
			var t:=clampf((age-.10)/.15,0,1)
			Stamp.stamp(canvas,EGG,end,Vector2.RIGHT,r*(1.66+.32*t),Color.WHITE)
			if quality>0: Stamp.stamp(canvas,SUN,end,Vector2.RIGHT.rotated(-.17-.10*t),r*1.87,Color(1,1,1,.45+.20*t))
		_:
			var opening:=smoothstep(.25,.455,age)
			Stamp.stamp(canvas,SUN,end,Vector2.RIGHT.rotated(-.27+.25*opening),r*(1.45+1.31*opening),Color(1,1,1,.93*glow))
			if phase==2: Stamp.stamp(canvas,EGG,end,Vector2.RIGHT,r*(1.98+.18*opening),Color(1,1,1,1-smoothstep(.25,.398,age)))
			var total:=3 if quality<1 else (5 if quality<2 else 7)
			for i in total:
				var ratio:=float(i)/maxf(total-1,1)
				var angle:=lerpf(-PI*.91,-PI*.09,ratio)
				var dir:=Vector2.from_angle(angle)
				var off:=dir*r*(.38+.98*opening)+Vector2(0,-r*.21*opening)
				Stamp.stamp(canvas,FEATHER,end+off,dir.rotated(.42),r*(.32+.31*opening),Color(1,1,1,opening*glow))
