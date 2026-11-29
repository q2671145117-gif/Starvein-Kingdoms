extends RefCounted

const Motion := preload("res://scripts/visuals/knight_age/guard_motion.gd")
const Rig := preload("res://resources/visuals/knight_age/guard_knight.tres")


static func frame_for(action: StringName, elapsed: float, progress: float, hit: float, finish: float, _stride := 0.0) -> int:
	return Motion.frame_for(action, elapsed, progress, hit, finish)


static func draw_actor(canvas: CanvasItem, profile: Resource, side: int, action: StringName,
		elapsed: float, progress: float, hit: float, finish: float, _stride: float, tint: Color) -> bool:
	return Motion.render(canvas, Rig, profile, side, action, elapsed, progress, hit, finish, tint)


static func draw_impact(canvas: CanvasItem, start: Vector2, end: Vector2, age: float,
		duration: float, _radius: float, _depth_scale := 1.0, quality := 1) -> void:
	Motion.impact(Rig, canvas, start, end, age, duration, quality)
