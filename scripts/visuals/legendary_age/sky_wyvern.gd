extends "res://scripts/visuals/legendary_age/sky_motion.gd"

const Wind := preload("res://scripts/visuals/legendary_age/wyvern_wind.gd")
const Flight := preload("res://scripts/visuals/legendary_age/wyvern_flight.gd")
const DESIGN = preload("res://resources/visuals/legendary_age/sky_wyvern.tres")


static func frame_for(action: StringName, elapsed: float, p: float, hit: float, end: float, _stride:=0.0) -> int:
	return sample(DESIGN,action,elapsed,p,hit,end)


static func draw_actor(canvas: CanvasItem, profile: Resource, _side: int, action: StringName,
		elapsed: float, p: float, hit: float, end: float, _stride: float, tint: Color) -> bool:
	return Flight.paint(canvas,profile,action,frame_for(action,elapsed,p,hit,end),tint)


static func draw_aimed_actor(canvas: CanvasItem, profile: Resource, _side: int, elapsed: float,
		p: float, hit: float, end: float, tint: Color, local_target: Vector2) -> bool:
	return Flight.paint(canvas,profile,&"attack",frame_for(&"attack",elapsed,p,hit,end),tint,local_target)


static func release_anchor(profile: Resource) -> Vector2:
	return Flight.socket(profile,&"attack",CONTACT)


static func weapon_point(profile: Resource,action: StringName,elapsed: float,p: float,hit: float,end: float) -> Vector2:
	return Flight.socket(profile,action,frame_for(action,elapsed,p,hit,end))


static func weapon_point_aimed(profile: Resource, p: float, hit: float, end: float, local_target: Vector2) -> Vector2:
	return Flight.socket(profile,&"attack",frame_for(&"attack",0,p,hit,end),local_target)


static func breath_mouth(profile: Resource, action: StringName, elapsed: float, p: float, hit: float,
		end: float, aim: Vector2) -> Vector2:
	return Flight.socket(profile, action, frame_for(action, elapsed, p, hit, end), aim)


static func draw_approach(canvas: CanvasItem, mouth: Vector2, target: Vector2,
		windup_fraction: float, _quality := 1) -> void:
	Wind.windup(canvas, mouth, target, windup_fraction)


static func draw_impact(canvas: CanvasItem, start: Vector2, end: Vector2, age: float,
		duration: float, _radius: float, _depth_scale := 1.0, quality := 1) -> void:
	if age >= 0.0 and age < duration:
		Wind.release(canvas, start, end, age / duration, false, quality)


static func draw_charged_impact(canvas: CanvasItem, start: Vector2, end: Vector2, age: float,
		duration: float, _radius: float, _depth_scale := 1.0, quality := 1) -> void:
	if age >= 0.0 and age < duration:
		Wind.release(canvas, start, end, age / duration, true, quality)
