extends RefCounted
const Motion := preload("res://scripts/visuals/legendary_age/titan_motion.gd")
const Effects := preload("res://scripts/visuals/legendary_age/titan_effects.gd")
const Rig := preload("res://resources/visuals/legendary_age/titan_templar.tres")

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
	Effects.sword_hit(canvas,a,b,age/maxf(0.001,duration),quality)

static func draw_named_actor(canvas: CanvasItem, profile: Resource, side: int, skill: StringName, elapsed: float, tint: Color) -> bool:
	if skill != &"barrier":
		return false
	var cast = profile.painted_actions[&"cast"]
	cast.draw_frame(canvas, side, cast.frame_for(&"cast", elapsed, 0.0, 0.0, 1.0), tint)
	return true

static func draw_barrier_status(canvas:CanvasItem,at:Vector2,radius:float,seconds:float,quality:int)->void:
	Effects.barrier_status(canvas,at,radius,seconds,quality)

static func draw_skill_effect(canvas:CanvasItem,skill:StringName,_a:Vector2,b:Vector2,radius:float,
		age:float,duration:float,side:int,quality:int)->void:
	if skill==&"barrier":
		Effects.barrier_pulse(canvas,b,radius,age/maxf(0.001,duration),side,quality)
