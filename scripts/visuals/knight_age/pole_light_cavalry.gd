extends "res://scripts/visuals/knight_age/pole_motion.gd"

const DESIGN := preload("res://resources/visuals/knight_age/pole_light_cavalry.tres")


static func frame_for(action: StringName, elapsed: float, progress: float, hit: float, end: float, stride := 0.0) -> int:
	return sample_frame(action, elapsed, progress, hit, end, stride)


static func draw_actor(canvas: CanvasItem, profile: Resource, side: int, action: StringName,
		elapsed: float, progress: float, hit: float, end: float, stride: float, tint: Color) -> bool:
	return paint(DESIGN, canvas, profile, side, action, elapsed, progress, hit, end, stride, tint)


static func release_anchor(profile: Resource) -> Vector2:
	return registered_tip(DESIGN, profile, &"attack", CONTACT)


static func weapon_point(profile: Resource, action: StringName, elapsed: float, progress: float, hit: float, end: float) -> Vector2:
	return registered_tip(DESIGN, profile, action, sample_frame(action, elapsed, progress, hit, end))


static func draw_aimed_striding_actor(canvas: CanvasItem, profile: Resource, side: int,
		elapsed: float, progress: float, hit: float, end: float, stride: float, tint: Color, target: Vector2) -> bool:
	return paint(DESIGN, canvas, profile, side, &"attack", elapsed, progress, hit, end, stride, tint,
			aim_correction(DESIGN, profile, target))


static func weapon_point_aimed(profile: Resource, progress: float, hit: float, end: float, target: Vector2) -> Vector2:
	var frame := sample_frame(&"attack", 0.0, progress, hit, end)
	return registered_tip(DESIGN, profile, &"attack", frame, aim_correction(DESIGN, profile, target))


static func draw_impact(canvas: CanvasItem, start: Vector2, end: Vector2, age: float,
		duration: float, radius: float, depth_scale := 1.0, quality := 1) -> void:
	impact(DESIGN, canvas, start, end, age, duration, radius, depth_scale, quality)


## Called only when the model consumed the accumulated ride in this attack.
static func draw_charged_impact(canvas: CanvasItem, start: Vector2, end: Vector2, age: float,
		duration: float, radius: float, depth_scale := 1.0, quality := 1) -> void:
	impact(DESIGN, canvas, start, end, age, duration, radius, depth_scale, quality, true)
