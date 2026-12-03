extends "res://scripts/visuals/magic_age/wing_motion.gd"

const Contact := preload("res://scripts/visuals/painted_contact.gd")
const JET := preload("res://assets/art/vfx/elemental_contact/dragonfire.png")

const DESIGN := preload("res://resources/visuals/magic_age/wing_fire_spirit.tres")


static func frame_for(action: StringName, elapsed: float, p: float, hit: float, end: float, _stride := 0.0) -> int:
	return sample(DESIGN,action,elapsed,p,hit,end)


static func draw_actor(canvas: CanvasItem, profile: Resource, side: int, action: StringName,
		elapsed: float, p: float, hit: float, end: float, _stride: float, tint: Color) -> bool:
	return paint(DESIGN,canvas,profile,side,action,elapsed,p,hit,end,tint)


static func weapon_point(profile: Resource, action: StringName, elapsed: float, p: float, hit: float, end: float) -> Vector2:
	return contact(DESIGN,profile,action,sample(DESIGN,action,elapsed,p,hit,end))


static func release_anchor(profile: Resource) -> Vector2:
	return contact(DESIGN,profile,&"attack",CONTACT)

const STATUS_FLAME := preload("res://assets/art/effects/magic_wings/status_flame.png")
const BLOOM := preload("res://assets/art/effects/magic_wings/bloom.png")


## The existing primary hit is immediate. The jet is already at its victim
## on the release step, with no invented flight time and no gameplay callback.
static func draw_impact(canvas: CanvasItem, start: Vector2, end: Vector2, age: float,
		duration: float, _radius: float, _depth_scale := 1.0, quality := 1) -> void:
	if duration <= 0 or age < 0 or age >= duration: return
	var t := age / duration
	var axis := (end-start).normalized()
	if axis == Vector2.ZERO: axis = Vector2.RIGHT
	var length := start.distance_to(end)
	if length > 1.0:
		var release := smoothstep(0.41, 1.0, t)
		var tail := start.lerp(end, 0.55 * release)
		var width := tail.distance_to(end) / 0.80
		Contact.draw(canvas, JET, tail, axis, width, t, Vector2(0.052083, 0.541667),
				clampf(length * 0.29, 18.0, 50.0))
	if quality > 0:
		stamp(canvas,EMBER,end+Vector2(0,-4*t),axis,12*(1.0-.43*t),Color(1,1,1,1.0-smoothstep(.05,.78,t)))


## Called once from the primary hit's ground_burst. Spread remains within
## the model's real secondary radius. No marks are attached to nearby victims.
static func draw_ground(canvas: CanvasItem, center: Vector2, radius: float, t: float,
		depth_scale: float, quality: int) -> void:
	if radius <= 0 or t < 0 or t >= 1: return
	var fade := (1.0-smoothstep(.13,1.0,t))*0.94
	var span := radius*(0.69+0.63*smoothstep(0,0.78,t))
	stamp(canvas,BLOOM,center+Vector2(0,-3.0-3*t),Vector2.RIGHT,span,Color(1,1,1,fade),span*(0.25+depth_scale*0.25))
	if quality >= 2:
		stamp(canvas,EMBER,center+Vector2(7*t,-7*t),Vector2.RIGHT.rotated(-.15),span*.28,Color(1,1,1,fade*.68))


## Victim-local coordinates; sprites may be blue/red, large/small or flying.
## The body painter owns the transform here, so do not replace it.
static func draw_burn_status(canvas: CanvasItem, center: Vector2, radius: float, remaining: float, quality: int) -> void:
	if remaining <= 0 or radius <= 0: return
	var phase := fposmod(-remaining,0.7)/0.7
	var intensity := clampf(remaining/0.25,0,1)
	# The original dragon's red/orange tail flame stays recognizable even on
	# gilded armour. The fine hand-painted sparks alone disappear on that metal.
	var at := center+Vector2(radius*(-0.42+0.08*sin(TAU*phase)), -radius*(0.24+0.10*phase))
	stamp(canvas,STATUS_FLAME,at,Vector2.RIGHT.rotated(0.10*sin(TAU*phase)),radius*(0.60+0.08*sin(TAU*phase)),Color(1,0.92,0.84,0.90*intensity))
	if quality>=1:
		stamp(canvas,EMBER,at+Vector2(0,-radius*.35),Vector2.RIGHT,radius*.83,Color(1,1,1,0.93*intensity))
	if quality >= 2:
		var t := fposmod(phase+0.5,1.0)
		stamp(canvas,EMBER,center+Vector2(-radius*.32,radius*(.10-.29*t)),Vector2.RIGHT,radius*.34,Color(1,1,1,0.5*intensity))
