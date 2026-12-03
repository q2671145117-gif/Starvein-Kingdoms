extends "res://scripts/visuals/magic_age/wing_motion.gd"

const Contact := preload("res://scripts/visuals/painted_contact.gd")
const TALON := preload("res://assets/art/vfx/elemental_contact/talon.png")

const DESIGN := preload("res://resources/visuals/magic_age/wing_griffin.tres")


static func frame_for(action: StringName, elapsed: float, p: float, hit: float, end: float, _stride := 0.0) -> int:
	return sample(DESIGN,action,elapsed,p,hit,end)


static func draw_actor(canvas: CanvasItem, profile: Resource, side: int, action: StringName,
		elapsed: float, p: float, hit: float, end: float, _stride: float, tint: Color) -> bool:
	return paint(DESIGN,canvas,profile,side,action,elapsed,p,hit,end,tint)


static func weapon_point(profile: Resource, action: StringName, elapsed: float, p: float, hit: float, end: float) -> Vector2:
	return contact(DESIGN,profile,action,sample(DESIGN,action,elapsed,p,hit,end))


static func release_anchor(profile: Resource) -> Vector2:
	return contact(DESIGN,profile,&"attack",CONTACT)

## Close rake. A painted feather and wind claw lie at the struck target only.
static func draw_impact(canvas: CanvasItem, start: Vector2, end: Vector2, age: float,
		duration: float, _radius: float, _depth_scale := 1.0, quality := 1) -> void:
	if duration <= 0 or age < 0 or age >= duration: return
	var t := age / duration
	var axis := (end-start).normalized()
	if axis == Vector2.ZERO: axis = Vector2.RIGHT
	var sweep := axis.rotated(-0.55*signf(axis.x))
	var fade := 1.0-smoothstep(0.13,0.95,t)
	Contact.draw(canvas, TALON, end, axis, 48.0, t)
	if quality > 0:
		stamp(canvas,PINION,end+Vector2(-axis.x*7*t,-4-8*t),sweep.rotated(0.37),9.0-2.8*t,Color(1,1,1,0.7*fade))
