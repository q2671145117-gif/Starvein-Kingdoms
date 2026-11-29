extends RefCounted

const Motion := preload("res://scripts/visuals/knight_age/guard_motion.gd")
const Rig := preload("res://resources/visuals/knight_age/guard_captain.tres")


static func frame_for(action: StringName, elapsed: float, progress: float, hit: float, finish: float, _stride := 0.0) -> int:
	return Motion.frame_for(action, elapsed, progress, hit, finish)


static func draw_actor(canvas: CanvasItem, profile: Resource, side: int, action: StringName,
		elapsed: float, progress: float, hit: float, finish: float, _stride: float, tint: Color) -> bool:
	return Motion.render(canvas, Rig, profile, side, action, elapsed, progress, hit, finish, tint)


static func draw_impact(canvas: CanvasItem, start: Vector2, end: Vector2, age: float,
		duration: float, _radius: float, _depth_scale := 1.0, quality := 1) -> void:
	Motion.impact(Rig, canvas, start, end, age, duration, quality)

## A passive royal standard, sampled only on another living ally within the
## authoritative aura radius. Gold paint is isolated from the original tabard.
static func draw_protection(canvas: CanvasItem, at: Vector2, clock: float, side: int, quality := 1) -> void:
	if not Rig.crest:
		return
	var phase := 0.5 + 0.5 * sin(TAU * clock / 2.8)
	var height := 14.0 if quality > 0 else 11.0
	var size := Rig.crest.get_size() * (height / Rig.crest.get_height())
	var direction := -1.0 if side == 0 else 1.0
	var center := at + Vector2(direction * 14, -7 - 1.4 * phase)
	var rect := Rect2(center - size * 0.5, size)
	canvas.draw_set_transform(Vector2.ZERO)
	if quality > 0:
		canvas.draw_texture_rect(Rig.crest, Rect2(rect.position + Vector2(0.6, 0.9),size), false, Color(0.35,0.25,0.20,0.75))
	canvas.draw_texture_rect(Rig.crest, rect, false, Color(1,1,0.93,0.72 + 0.24 * phase))
