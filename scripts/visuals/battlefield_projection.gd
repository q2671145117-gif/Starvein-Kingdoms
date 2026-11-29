extends RefCounted
## B「俯观浅盆地」. Returns points local to BattleView (its top is screen y=-58).
## Only distances *on the ground* change; pixel offsets above it retain their length.

const Unit := preload("res://scripts/combat/unit.gd")
const DEPTH_SCALE := 1.20
const WORLD_CENTER_Y := 590.0
const VIEW_CENTER_Y := 552.0


static func ground(world: Vector2) -> Vector2:
	return Vector2(world.x, VIEW_CENTER_Y + (world.y - WORLD_CENTER_Y) * DEPTH_SCALE)


static func unit_foot(unit: Unit) -> Vector2:
	return ground(unit.position) + (unit.visual_position() - unit.position)
