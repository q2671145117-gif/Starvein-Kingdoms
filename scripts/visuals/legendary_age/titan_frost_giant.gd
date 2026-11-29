extends RefCounted
const Motion := preload("res://scripts/visuals/legendary_age/titan_motion.gd")
const Effects := preload("res://scripts/visuals/legendary_age/titan_effects.gd")
const Rig := preload("res://resources/visuals/legendary_age/titan_frost_giant.tres")

static func frame_for(action:StringName,t:float,p:float,hit:float,end:float,_stride:=0.0)->int:
	return Motion.frame_for(Rig,action,t,p,hit,end)

static func draw_actor(canvas:CanvasItem,profile:Resource,side:int,action:StringName,t:float,p:float,
		hit:float,end:float,_stride:float,tint:Color)->bool:
	if not Motion.draw_body(canvas,Rig,profile,side,action,t,p,hit,end,tint): return false
	if action==&"die":
		Effects.depart(canvas,Rig,profile,clampf(t/0.63,0,1),tint)
	return true

static func weapon_point(profile:Resource,action:StringName,t:float,p:float,hit:float,end:float)->Vector2:
	return Motion.weapon_point(Rig,profile,action,t,p,hit,end)

static func draw_impact(canvas:CanvasItem,a:Vector2,b:Vector2,age:float,duration:float,
		_radius:float,_depth:=1.0,quality:=1)->void:
	Effects.ice_hit(canvas,a,b,age/maxf(0.001,duration),quality)

static func draw_frost_status(canvas:CanvasItem,at:Vector2,radius:float,seconds:float,quality:int)->void:
	Effects.ice_status(canvas,at,radius,seconds,quality)
