extends RefCounted
## Anchors in artwork pixels are mapped into BattleView-local space. Castle
## collision, spawn sampling, firing times and projectile lifetimes stay in the model.
const Basin := preload("res://scripts/visuals/battlefield_projection.gd")
const Profile := preload("res://scripts/visuals/castle_art_profile.gd")
const VIEW_SCALE := preload("res://resources/visuals/battle_view_scale.tres")
const PROFILES: Array[Profile] = [preload("res://resources/visuals/castles/knight.tres"),
	preload("res://resources/visuals/castles/arcane.tres"), preload("res://resources/visuals/castles/celestial.tres")]
const GATE := Vector2(230, 608)
const WIDTH := 1920.0


static func gate_floor(side: int, _age := 0) -> Vector2:
	return Basin.ground(Vector2(GATE.x if side == 0 else WIDTH - GATE.x, GATE.y))


static func art_transform(side: int, age := 0) -> Transform2D:
	var profile := PROFILES[age]
	var scale_factor := profile.base_width * VIEW_SCALE.castle_scale / profile.texture.get_width()
	var signed_scale := Vector2(scale_factor if side == 0 else -scale_factor, scale_factor)
	return Transform2D(Vector2(signed_scale.x, 0), Vector2(0, signed_scale.y),
		gate_floor(side, age) - profile.threshold * signed_scale)


static func bounds(side: int, age := 0) -> Rect2:
	return art_transform(side, age) * Rect2(Vector2.ZERO, PROFILES[age].texture.get_size())


static func post_position(side: int, age: int, post: int) -> Vector2:
	return art_transform(side, age) * PROFILES[age].posts[post]


static func gate_impact(side: int, model_contact: Vector2, age := 0) -> Vector2:
	var depth := clampf(inverse_lerp(545.0, 650.0, model_contact.y), 0.0, 1.0)
	var profile := PROFILES[age]
	return art_transform(side, age) * profile.hit_top.lerp(profile.hit_bottom, depth)
