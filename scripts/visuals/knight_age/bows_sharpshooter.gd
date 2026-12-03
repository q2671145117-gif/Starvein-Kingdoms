extends Resource
## Presentation adapter for sharpshooter, all weights and textures live in its rig.
const BowSkin := preload("res://scripts/visuals/knight_age/bows_skin.gd")
const INK := preload("res://resources/visuals/knight_age/bows_sharpshooter.tres")
const StarArrow := preload("res://scripts/visuals/knight_age/sharpshooter_piercing.gd")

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


static func draw_named_actor(canvas: CanvasItem, profile: Resource, side: int, skill: StringName,
		elapsed: float, tint: Color) -> bool:
	if skill != &"piercing":
		return false
	# The independent release is strong and short. The existing body settles
	# on its own without delaying the attack timer beneath this pose.
	return BowSkin.draw_body(INK, canvas, profile, side, &"skill", elapsed * 1.65,
			0.0, 0.3, 0.7, tint)


static func piercing_point(profile: Resource) -> Vector2:
	var pose := BowSkin.posture(INK, Vector2i(5, 0))
	var p := BowSkin._bow_shelf(INK, pose) + Vector2(21, 0)
	var rect: Rect2 = profile.standee_rect()
	return rect.position + p * rect.size / INK.canvas


static func draw_skill_effect(canvas: CanvasItem, skill: StringName, start: Vector2, end: Vector2,
		_radius: float, age: float, duration: float, _side: int, quality: int) -> void:
	if skill == &"piercing":
		StarArrow.draw_release(canvas, start, end, age, duration, quality)


static func draw_skill_contact(canvas: CanvasItem, skill: StringName, point: Vector2, axis: Vector2,
		age: float, duration: float, quality: int) -> void:
	if skill == &"piercing":
		StarArrow.draw_contact(canvas, point, axis, age, duration, quality)
