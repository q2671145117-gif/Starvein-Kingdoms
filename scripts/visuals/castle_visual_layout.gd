extends RefCounted
## Blue castle artwork coordinates. The red castle mirrors around the battlefield centre.
## Only the scenery moves inward. The doorway stays on the simulation's siege line.

const VIEW_SCALE := preload("res://resources/visuals/battle_view_scale.tres")
const WIDTH := 1920.0
const GATE := Vector2(230, 608)
const SHADOW_LEFT := -22.0
const FLAG := Vector2(124, 187)


static func scale_factor() -> float:
	return VIEW_SCALE.castle_scale


static func wall_inset() -> float:
	# Keep even the outer eave and its grounding shadow inside the screen.
	return maxf(0.0, GATE.x + (8.0 - GATE.x) / scale_factor() - SHADOW_LEFT)


static func flag_y() -> float:
	# World y=140 leaves ten design pixels between the finial and the toolbar.
	return maxf(FLAG.y, GATE.y + (140.0 - GATE.y) / scale_factor() + 4.0)


static func front_tower_x() -> float:
	return 239.0 - wall_inset() * 0.25


static func blueprint_transform(side: int) -> Transform2D:
	var s := scale_factor()
	var facing := 1.0 if side == 0 else -1.0
	var origin := GATE * (1.0 - s) + Vector2(wall_inset() * s, 0)
	if side == 1:
		origin.x = WIDTH - origin.x
	return Transform2D(Vector2(facing * s, 0), Vector2(0, s), origin)


## Convert a world-space post or bow position on either fort to its painted position.
static func project(side: int, model_point: Vector2) -> Vector2:
	if side == 1:
		model_point.x = WIDTH - model_point.x
	return blueprint_transform(side) * model_point


static func flag_tip(side: int) -> Vector2:
	return blueprint_transform(side) * Vector2(FLAG.x, flag_y())


static func tower_badge(side: int) -> Vector2:
	return blueprint_transform(side) * Vector2(125, 300)


static func bounds(side: int) -> Rect2:
	var top_left := Vector2(SHADOW_LEFT, flag_y() - 4.0)
	var bottom_right := Vector2(front_tower_x() + 39.0, 631)
	return blueprint_transform(side) * Rect2(top_left, bottom_right - top_left)


## The model uses a depth interval along the gate. Paint all those hits inside the arch.
static func gate_impact(side: int, model_gate_contact: Vector2) -> Vector2:
	var depth := clampf(inverse_lerp(545.0, 650.0, model_gate_contact.y), 0.0, 1.0)
	var y := GATE.y + (lerpf(530.0, 599.0, depth) - GATE.y) * scale_factor()
	return Vector2(GATE.x if side == 0 else WIDTH - GATE.x, y)
