extends Resource
## The two schools keep distinct gestures and event-specific effects.
const Paint := preload("res://scripts/visuals/magic_age/arcane_skin.gd")
const INK := preload("res://resources/visuals/magic_age/arcane_archmage.tres")

static func draw_approach(canvas: CanvasItem,start: Vector2,end: Vector2,windup_fraction: float,quality: int) -> void:
	Paint.approach(INK,canvas,start,end,windup_fraction,quality)

static func draw_impact(canvas: CanvasItem,start: Vector2,end: Vector2,age: float,duration: float,_radius: float,_depth: float,_quality: int) -> void:
	const Strike := preload("res://assets/art/vfx/hero_manifestations/arcane_contact.png")
	const HeroContact := preload("res://scripts/visuals/hero_presentation/hero_event_art.gd")
	HeroContact.ordinary(canvas, Strike, start, end, age, duration, 63.0)


static func draw_named_actor(canvas: CanvasItem, _profile: Resource, side: int, skill: StringName, elapsed: float, tint: Color) -> bool:
	const StormPose := preload("res://resources/visuals/painted_actions/archmage/storm.tres")
	const BarrierPose := preload("res://resources/visuals/painted_actions/archmage/barrier.tres")
	if skill != &"storm" and skill != &"barrier":
		return false
	var pose := StormPose if skill == &"storm" else BarrierPose
	pose.draw_frame(canvas, side, pose.frame_for(skill, elapsed, 0, 0, 1), tint)
	return true

## A single open-centred stellar front at the real storm centre. No later
## tick or extra enemy hit is implied by the receding starlight.
static func draw_skill_effect(canvas: CanvasItem,skill: StringName,start: Vector2,end: Vector2,radius: float,age: float,duration: float,_side: int,quality: int) -> void:
	var t := clampf(age/maxf(0.001,duration),0,1)
	var fade := 1.0-smoothstep(0.13,1,t)
	if skill==&"storm":
		const Effects := preload("res://scripts/visuals/hero_presentation/hero_event_art.gd")
		Effects.storm(canvas,end,maxf(15,radius),t,quality)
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
