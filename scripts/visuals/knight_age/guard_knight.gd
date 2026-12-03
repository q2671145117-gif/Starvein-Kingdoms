extends RefCounted

const Motion := preload("res://scripts/visuals/knight_age/guard_motion.gd")
const Rig := preload("res://resources/visuals/knight_age/guard_knight.tres")
const WALK_CELL := Vector2(252, 258)
const WALK_ANCHOR := Vector2(116, 238)
const WALK_SCALE := 0.305
const WALK_ATLASES: Array[Texture2D] = [
	preload("res://assets/art/units/knight/walk/painted_walk.png"),
	preload("res://assets/art/units/knight/walk/painted_walk_red.png"),
]
# Normalized travel within one cycle. Heel contact is brief, while the plates
# carrying the weight and the two passing poses stay readable at match scale.
const WALK_EXPOSURE_ENDS := [0.105, 0.24, 0.365, 0.50, 0.605, 0.74, 0.865, 1.0]


static func walk_frame(travel_phase: float) -> int:
	var phase := fposmod(travel_phase, 1.0)
	for frame in WALK_EXPOSURE_ENDS.size():
		if phase < WALK_EXPOSURE_ENDS[frame]:
			return frame
	return WALK_EXPOSURE_ENDS.size() - 1


static func frame_for(action: StringName, elapsed: float, progress: float, hit: float, finish: float, _stride := 0.0) -> int:
	if action in [&"walk", &"charge"]:
		return walk_frame(elapsed)
	return Motion.frame_for(action, elapsed, progress, hit, finish)


static func draw_actor(canvas: CanvasItem, profile: Resource, side: int, action: StringName,
		elapsed: float, progress: float, hit: float, finish: float, _stride: float, tint: Color) -> bool:
	if action in [&"walk", &"charge"]:
		var draw_scale := WALK_SCALE * float(profile.standee_height) / 64.0
		var destination := Rect2(-WALK_ANCHOR * draw_scale, WALK_CELL * draw_scale)
		var region := Rect2(Vector2(walk_frame(elapsed) * WALK_CELL.x, 0.0), WALK_CELL)
		canvas.draw_texture_rect_region(WALK_ATLASES[side], destination, region, tint)
		return true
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
