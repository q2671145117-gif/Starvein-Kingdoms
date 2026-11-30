extends RefCounted
## Anchors in artwork pixels are mapped into BattleView-local space. Castle
## collision, spawn sampling, firing times and projectile lifetimes stay in the model.
const Basin := preload("res://scripts/visuals/battlefield_projection.gd")
const Unit := preload("res://scripts/combat/unit.gd")
const Profile := preload("res://scripts/visuals/castle_art_profile.gd")
const VIEW_SCALE := preload("res://resources/visuals/battle_view_scale.tres")
const PROFILES: Array[Profile] = [preload("res://resources/visuals/castles/knight.tres"),
	preload("res://resources/visuals/castles/arcane.tres"), preload("res://resources/visuals/castles/celestial.tres")]
const GATE := Vector2(230, 608)
const WIDTH := 1920.0
const APRON_BLEND := 96.0
const DURABILITY_SIZE := Vector2(90, 10)
static var _apron_corner := _widest_frontage()
static var _field_bottom := Basin.ground(Unit.FIELD_MAX).y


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


static func durability_rect(side: int, age: int) -> Rect2:
	var point := art_transform(side, age) * PROFILES[age].durability
	return Rect2(point - Vector2(DURABILITY_SIZE.x * 0.5, 0), DURABILITY_SIZE)


static func evolution_title(side: int, age: int) -> Vector2:
	var center := gate_floor(side, age)
	return Vector2(center.x + (96.0 if side == 0 else -96.0), 174.0)


static func ground_in_front_of_castles(world: Vector2) -> Vector2:
	var ground := Basin.ground(world)
	var distance_to_side := minf(world.x, WIDTH - world.x)
	if distance_to_side >= _apron_corner.x + APRON_BLEND:
		return ground
	# Preserve depth order on the grass in front of the wall. Let the full
	# basin depth open up again as the ground moves away from the bases.
	var depth := clampf(inverse_lerp(Unit.FIELD_MIN.y, Unit.FIELD_MAX.y, world.y), 0.0, 1.0)
	var apron_y := lerpf(_apron_corner.y, _field_bottom, depth)
	var blend := 1.0 - smoothstep(_apron_corner.x, _apron_corner.x + APRON_BLEND, distance_to_side)
	ground.y += maxf(0.0, apron_y - ground.y) * blend
	return ground


static func _widest_frontage() -> Vector2:
	# Use the largest footprint for all three ages so troops remain planted
	# while either castle crossfades. Leave room at the toe of the wall.
	var corner := Vector2.ZERO
	for age in PROFILES.size():
		corner = corner.max(bounds(0, age).end)
	return corner + Vector2(36, 12)


static func gate_impact(side: int, model_contact: Vector2, age := 0) -> Vector2:
	var depth := clampf(inverse_lerp(545.0, 650.0, model_contact.y), 0.0, 1.0)
	var profile := PROFILES[age]
	return art_transform(side, age) * profile.hit_top.lerp(profile.hit_bottom, depth)
