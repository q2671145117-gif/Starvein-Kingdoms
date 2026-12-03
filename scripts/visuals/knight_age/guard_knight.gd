extends RefCounted

const Motion := preload("res://scripts/visuals/knight_age/guard_motion.gd")
const Rig := preload("res://resources/visuals/knight_age/guard_knight.tres")


static func frame_for(action: StringName, elapsed: float, progress: float, hit: float, finish: float, _stride := 0.0) -> int:
	return Motion.frame_for(action, elapsed, progress, hit, finish)


static func draw_actor(canvas: CanvasItem, profile: Resource, side: int, action: StringName,
		elapsed: float, progress: float, hit: float, finish: float, _stride: float, tint: Color) -> bool:
	return Motion.render(canvas, Rig, profile, side, action, elapsed, progress, hit, finish, tint)


static func weapon_point(profile: Resource, _action: StringName, _elapsed: float, progress: float,
		hit: float, finish: float) -> Vector2:
	return Motion.weapon_point(Rig,profile,progress,hit,finish)


static func draw_impact(canvas: CanvasItem, start: Vector2, end: Vector2, age: float,
		duration: float, _radius: float, _depth_scale := 1.0, quality := 1) -> void:
	draw_facing_impact(canvas,start,end,age,duration,_radius,_depth_scale,quality,signf(end.x-start.x))


static func draw_facing_impact(canvas: CanvasItem, _start: Vector2, end: Vector2, age: float,
		duration: float, _radius: float, _depth_scale: float, _quality: int, facing: float) -> void:
	Motion.shield_impact(Rig,canvas,end,age,duration,facing)
