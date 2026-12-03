extends RefCounted
const Motion := preload("res://scripts/visuals/legendary_age/titan_motion.gd")
const Effects := preload("res://scripts/visuals/legendary_age/titan_effects.gd")
const Rig := preload("res://resources/visuals/legendary_age/titan_thunder_giant.tres")

static func frame_for(action: StringName, elapsed: float, progress: float, hit: float, end: float, _stride := 0.0) -> int:
	return Motion.frame_for(Rig.id, action, elapsed, progress, hit, end)


static func weapon_point(profile: Resource, action: StringName, elapsed: float, progress: float, hit: float, end: float) -> Vector2:
	return Motion.weapon_point(profile, action, elapsed, progress, hit, end)


static func draw_registered_overlay(canvas: CanvasItem, profile: Resource, _side: int, action: StringName,
		elapsed: float, _progress: float, _frame: int, tint: Color) -> void:
	if action == &"die":
		Effects.depart(canvas, Rig, profile, clampf(elapsed / 0.63, 0.0, 1.0), tint)


static func draw_impact(canvas:CanvasItem,a:Vector2,b:Vector2,age:float,duration:float,
		_radius:float,_depth:=1.0,quality:=1)->void:
	Effects.electricity(canvas,a,b,age/maxf(0.001,duration),false,quality)

static func draw_approach(canvas:CanvasItem,a:Vector2,_b:Vector2,p:float,quality:int)->void:
	Effects.thunder_charge(canvas,a,p,quality)

static func draw_skill_effect(canvas:CanvasItem,skill:StringName,a:Vector2,b:Vector2,_radius:float,
		age:float,duration:float,_side:int,quality:int)->void:
	if skill==&"chain":
		Effects.electricity(canvas,a,b,age/maxf(0.001,duration),true,quality)
