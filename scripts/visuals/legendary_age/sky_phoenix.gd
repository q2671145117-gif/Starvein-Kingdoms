extends "res://scripts/visuals/legendary_age/sky_motion.gd"

const Contact := preload("res://scripts/visuals/painted_contact.gd")
const SOLAR_FEATHERS := preload("res://assets/art/vfx/celestial_contact/sunfeathers.png")

const REBIRTH_STAGES := preload("res://assets/art/vfx/celestial_contact/phoenix_rebirth.png")

const DESIGN = preload("res://resources/visuals/legendary_age/sky_phoenix.tres")


static func frame_for(action: StringName, elapsed: float, p: float, hit: float, end: float, _stride:=0.0) -> int:
	return sample(DESIGN,action,elapsed,p,hit,end)


static func draw_actor(canvas: CanvasItem, profile: Resource, side: int, action: StringName,
		elapsed: float, p: float, hit: float, end: float, _stride: float, tint: Color) -> bool:
	return paint(DESIGN,canvas,profile,side,action,elapsed,p,hit,end,tint)


static func release_anchor(profile: Resource) -> Vector2:
	var poses = profile.painted_actions[&"attack"]
	return poses.release_point(poses.contact_frame)


static func weapon_point(profile: Resource,action: StringName,elapsed: float,p: float,hit: float,end: float) -> Vector2:
	var poses = profile.painted_actions.get(action)
	if poses and poses.release_uvs.size() == poses.frame_count:
		return poses.release_point(poses.frame_for(action, elapsed, p, hit, end))
	return anchor(DESIGN,profile,action,sample(DESIGN,action,elapsed,p,hit,end))


static func draw_named_actor(canvas: CanvasItem,profile: Resource,side: int,skill: StringName,elapsed: float,tint: Color) -> bool:
	return skill==&"rebirth" and paint(DESIGN,canvas,profile,side,skill,elapsed,0,.25,.55,tint)


static func draw_impact(canvas: CanvasItem,start: Vector2,end: Vector2,age: float,duration: float,
		_radius: float,_depth_scale:=1.0,quality:=1) -> void:
	if duration<=0 or age<0 or age>=duration: return
	var t:=age/duration
	var dir:=start.direction_to(end)
	if dir==Vector2.ZERO: dir=Vector2.RIGHT
	var size:=minf(52.0,start.distance_to(end))
	var fade:=1.0-smoothstep(.11,.95,t)
	# A light feather is already at the victim on the model's release step.
	if t < 0.42:
		Stamp.stamp(canvas,BOLT,end-dir*size*(.45-.25*t),dir,size,Color(1,1,1,1.0-smoothstep(.12,.42,t)),10+4*(1-t))
	Contact.draw(canvas, SOLAR_FEATHERS, end, dir, 69.0, t, Vector2(0.119792, 0.631944))
	if quality>0:
		Stamp.stamp(canvas,FEATHER,end+Vector2(-dir.x*5*t,-7*t),dir.rotated(-.39),13+2*t,Color(1,1,1,.82*fade))


static func draw_skill_effect(canvas: CanvasItem,skill: StringName,_start: Vector2,end: Vector2,radius: float,
		age: float,duration: float,_side: int,quality: int) -> void:
	if skill!=&"rebirth" or duration<=0 or age<0 or age>=duration: return
	var r:=maxf(radius,1)
	var phase:=life_stage(age)
	var glow:=1.0-smoothstep(.43,.65,age)
	# Only the rebirth event reaches this path. The registered painted flame closes
	# into an egg, cracks, unfolds wings and finally separates into rising feathers.
	Contact.draw(canvas, REBIRTH_STAGES, end, Vector2.RIGHT, r * 3.2, age / duration,
			Vector2(0.5, 0.583333))
	if phase >= 2 and quality > 0:
		var opening := smoothstep(.25, .48, age)
		var count := 3 if quality == 1 else 5
		for i in count:
			var angle := lerpf(-PI * .89, -PI * .11, float(i) / (count - 1))
			var direction := Vector2.from_angle(angle)
			var offset := direction * r * (.34 + 1.14 * opening) + Vector2.UP * r * .2 * opening
			Stamp.stamp(canvas, FEATHER, end + offset, direction.rotated(.36), r * (.3 + .24 * opening),
					Color(1, 1, 1, .78 * opening * glow))
