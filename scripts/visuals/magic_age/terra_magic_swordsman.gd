extends RefCounted

const Painted := preload("res://scripts/visuals/magic_age/terra_skin.gd")
const Rig := preload("res://resources/visuals/magic_age/terra_magic_swordsman.tres")

static func frame_for(action: StringName, t: float, p: float, hit: float, end: float, _stride:=0.0) -> int:
	return Painted.frame_for(action,t,p,hit,end)

static func draw_actor(canvas: CanvasItem, profile: Resource, side: int, action: StringName, t: float,
		p: float, hit: float, end: float, _stride: float, tint: Color) -> bool:
	return Painted.render(canvas,Rig,profile,side,action,t,p,hit,end,tint)

static func weapon_point(profile: Resource, action: StringName,t: float,p: float,hit: float,end: float) -> Vector2:
	return Painted.weapon_point(Rig,profile,action,t,p,hit,end)

static func draw_impact(canvas: CanvasItem,start: Vector2,end: Vector2,age: float,duration: float,
		_radius: float,_depth_scale:=1.0,quality:=1)->void:
	Painted.impact(Rig,canvas,start,end,age,duration,quality)

static func draw_skill_effect(canvas: CanvasItem,skill: StringName,start: Vector2,end: Vector2,radius: float,
		age: float,duration: float,side: int,quality: int)->void:
	if skill==&"cleave":
		Painted.cleave(canvas,Rig,start,end,radius,age,duration,side,quality)
