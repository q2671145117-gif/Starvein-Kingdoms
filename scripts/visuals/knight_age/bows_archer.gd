extends Resource
## Presentation adapter for archer, all weights and textures live in its rig.
const BowSkin := preload("res://scripts/visuals/knight_age/bows_skin.gd")
const INK := preload("res://resources/visuals/knight_age/bows_archer.tres")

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
