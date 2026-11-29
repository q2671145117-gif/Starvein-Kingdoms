extends "res://scripts/visuals/legendary_age/sky_motion.gd"

const DESIGN = preload("res://resources/visuals/legendary_age/sky_wyvern.tres")


static func frame_for(action: StringName, elapsed: float, p: float, hit: float, end: float, _stride:=0.0) -> int:
	return sample(DESIGN,action,elapsed,p,hit,end)


static func draw_actor(canvas: CanvasItem, profile: Resource, side: int, action: StringName,
		elapsed: float, p: float, hit: float, end: float, _stride: float, tint: Color) -> bool:
	return paint(DESIGN,canvas,profile,side,action,elapsed,p,hit,end,tint)


static func release_anchor(profile: Resource) -> Vector2:
	return anchor(DESIGN,profile,&"attack",CONTACT)


static func weapon_point(profile: Resource,action: StringName,elapsed: float,p: float,hit: float,end: float) -> Vector2:
	return anchor(DESIGN,profile,action,sample(DESIGN,action,elapsed,p,hit,end))


static func draw_impact(canvas: CanvasItem,start: Vector2,end: Vector2,age: float,duration: float,
		_radius: float,_depth_scale:=1.0,quality:=1) -> void:
	if duration<=0 or age<0 or age>=duration: return
	var t:=age/duration
	var dir:=start.direction_to(end)
	if dir==Vector2.ZERO: dir=Vector2.RIGHT
	var ink:=Color(1,1,1,1.0-smoothstep(.10,.94,t))
	Stamp.stamp(canvas,CLAW,end+dir*(3*t),dir.rotated(-.45*signf(dir.x)),22+4*t,ink)
	if quality>1: Stamp.stamp(canvas,WIND,end-dir*4,dir,18,Color(1,1,1,.36*ink.a))


## Drawn only when the simulator consumed a full charge. The short crest
## follows the dive, distinct from the ordinary single bright claw.
static func draw_charged_impact(canvas: CanvasItem,start: Vector2,end: Vector2,age: float,duration: float,
		radius: float,depth_scale:=1.0,quality:=1) -> void:
	draw_impact(canvas,start,end,age,duration,radius,depth_scale,quality)
	if duration<=0 or age<0 or age>=duration: return
	var t:=age/duration
	var dir:=start.direction_to(end)
	if dir==Vector2.ZERO: dir=Vector2.RIGHT
	var span:=38.0+12*t
	Stamp.stamp(canvas,WIND,end-dir*(span*.30-4*t),dir,span,Color(1,1,1,(1-smoothstep(.13,.95,t))*.96),16+3*t)
