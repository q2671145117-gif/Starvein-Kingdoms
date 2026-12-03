extends Resource
## Presentation adapter for sharpshooter, all weights and textures live in its rig.
const BowSkin := preload("res://scripts/visuals/knight_age/bows_skin.gd")
const INK := preload("res://resources/visuals/knight_age/bows_sharpshooter.tres")

static func frame_for(action: StringName, elapsed: float, progress: float, hit: float, end: float, _stride: float) -> float:
	return BowSkin.sample(action,elapsed,progress,hit,end).y

static func draw_actor(canvas: CanvasItem,profile: Resource,side: int,action: StringName,elapsed: float,
		progress: float,hit: float,end: float,_stride: float,tint: Color) -> bool:
	return BowSkin.draw_body(INK,canvas,profile,side,action,elapsed,progress,hit,end,tint)

static func weapon_point(profile: Resource,action: StringName,elapsed: float,progress: float,hit: float,end: float) -> Vector2:
	return BowSkin.muzzle(INK,profile,action,elapsed,progress,hit,end)

static func draw_impact(canvas: CanvasItem,start: Vector2,end: Vector2,age: float,
		duration: float,_radius: float,_depth: float,quality: int) -> void:
	BowSkin.impact(INK,canvas,start,end,age,duration,quality)

static func piercing_point(profile: Resource) -> Vector2:
	var pose := BowSkin.posture(INK, Vector2i(5, 0))
	var p := BowSkin._bow_shelf(INK, pose) + Vector2(21, 0)
	var rect: Rect2 = profile.standee_rect()
	return rect.position + p * rect.size / INK.canvas

## All victims of the genuine piercing skill are solved together by the model.
## Sweep one gilded arrow and a tail along the complete solved segment.
static func draw_skill_effect(canvas: CanvasItem,skill: StringName,start: Vector2,end: Vector2,
        _radius: float,age: float,duration: float,_side: int,quality: int) -> void:
	if skill != &"piercing":
		return
	var axis := start.direction_to(end)
	var distance := start.distance_to(end)
	if distance < 1.0:
		return
	var t := clampf(age/maxf(0.001,duration),0,1)
	var alpha := 1.0-smoothstep(0.18,1.0,t)
	var advance := clampf(age / clampf(distance / 3000.0, 0.038, 0.11), 0.0, 1.0)
	var front := start.lerp(end, advance)
	var pieces := clampi(ceili(distance*advance/115.0),1,4 if quality > 0 else 2)
	for i in pieces:
		var tail := start.lerp(front,float(i)/pieces)
		var tip := start.lerp(front,float(i+1)/pieces)
		var phase_alpha := alpha * (0.34 + 0.58 * (i + 1) / pieces)
		BowSkin._stretched_ink(canvas,INK.piercing_wake,tail,tip,
				lerpf(15,4,t),Color(1,1,1,phase_alpha))
	BowSkin._arrow_stamp(canvas,INK.arrow,front,axis,48,Color(1,1,1,alpha))
	BowSkin._arrow_stamp(canvas,INK.impact,end+axis*8,axis,22+12*t,Color(1,1,1,alpha))
	if quality > 0:
		BowSkin._arrow_stamp(canvas,INK.wake,front-axis*26,axis,61,Color(1,1,1,alpha*0.78))
