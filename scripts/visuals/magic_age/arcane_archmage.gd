extends Resource
## The two schools keep distinct gestures and event-specific effects.
const Paint := preload("res://scripts/visuals/magic_age/arcane_skin.gd")
const INK := preload("res://resources/visuals/magic_age/arcane_archmage.tres")

static func frame_for(action: StringName,elapsed: float,progress: float,hit: float,end: float,_stride: float) -> float:
	return Paint.sample(action,elapsed,progress,hit,end).y

static func draw_actor(canvas: CanvasItem,profile: Resource,_side: int,action: StringName,elapsed: float,progress: float,hit: float,end: float,_stride: float,tint: Color) -> bool:
	return Paint.draw(INK,canvas,profile,action,elapsed,progress,hit,end,tint)

static func weapon_point(profile: Resource,action: StringName,elapsed: float,progress: float,hit: float,end: float) -> Vector2:
	return Paint.muzzle(INK,profile,action,elapsed,progress,hit,end)

static func draw_approach(canvas: CanvasItem,start: Vector2,end: Vector2,windup_fraction: float,quality: int) -> void:
	Paint.approach(INK,canvas,start,end,windup_fraction,quality)

static func draw_impact(canvas: CanvasItem,start: Vector2,end: Vector2,age: float,duration: float,_radius: float,_depth: float,quality: int) -> void:
	Paint.impact(INK,canvas,start,end,age,duration,quality)

static func draw_named_actor(canvas: CanvasItem,profile: Resource,_side: int,skill: StringName,elapsed: float,tint: Color) -> bool:
	if skill not in [&"storm",&"barrier"]: return false
	return Paint.draw(INK,canvas,profile,skill,elapsed,0,0.3,0.70,tint)

## A single open-centred stellar front at the real storm centre. No later
## tick or extra enemy hit is implied by the receding starlight.
static func draw_skill_effect(canvas: CanvasItem,skill: StringName,start: Vector2,end: Vector2,radius: float,age: float,duration: float,_side: int,quality: int) -> void:
	var t := clampf(age/maxf(0.001,duration),0,1)
	var fade := 1.0-smoothstep(0.13,1,t)
	if skill==&"storm":
		var reach := maxf(15,radius)
		Paint.stamp(canvas,INK.glyph,end,reach*lerpf(1.48,1.98,ease(t,0.50)),(t-0.3)*0.09,Color(1,1,1,fade*0.97))
		Paint.stamp(canvas,INK.burst,end+Vector2(0,-reach*0.09),reach*lerpf(0.49,0.23,t),0.21*t,Color(1,1,1,fade*0.89))
		if quality>0:
			for point in [Vector2(-0.51,0.09),Vector2(0.47,-0.15)]:
				Paint.stamp(canvas,INK.burst,end+point*reach*(1+0.24*t),reach*0.23,0.1+0.23*t,Color(1,1,1,fade*0.72))
	elif skill==&"barrier":
		# Ground event and continuous body ward share its centre. This quick
		# four-point clasp is independent of the persistent border's expiry.
		var spot := end if end.is_finite() else start
		Paint.stamp(canvas,INK.burst,spot+Vector2(0,-17-6*t),lerpf(31,12,t),0.28*t,Color(1,1,1,fade))

static func draw_barrier_status(canvas: CanvasItem,center: Vector2,radius: float,seconds_left: float,quality: int) -> void:
	var fade := smoothstep(0,0.38,seconds_left)
	Paint.stamp(canvas,INK.veil,center+Vector2(0,-2),radius*2.03,0,Color(1,1,1,fade*0.70))
	if quality>0:
		Paint.stamp(canvas,INK.burst,center+Vector2(0.35,-0.89)*radius,radius*0.24,0.14,Color(1,1,1,fade*0.82))
