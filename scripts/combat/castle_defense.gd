extends RefCounted
## Two archers per castle. Flight and firing clocks use only formal battle time.

signal arrow_fired(side: int)

const Rules := preload("res://scripts/combat/battle_rules.gd")
const Unit := preload("res://scripts/combat/unit.gd")
const Stats := preload("res://scripts/combat/unit_stats.gd")
const POSTS := 2
const FLIGHT_SPEED := 760.0
const IMPACT_HEIGHT := Vector2(0, 27)

class Arrow:
	var side: int
	var age: int
	var target: Unit
	var start: Vector2
	var elapsed := 0.0
	var duration: float
	var damage: int

	func tip() -> Vector2:
		var t := clampf(elapsed / duration, 0.0, 1.0)
		return start.lerp(target.visual_position() - IMPACT_HEIGHT, t) - Vector2(0, 24 * sin(PI * t))

var arrows: Array[Arrow] = []
var _timers := PackedFloat64Array()
var _rules: Rules


func _init(rules: Rules) -> void:
	_rules = rules
	var offset := maxf(0.1, rules.castle_arrow_interval) / POSTS
	_timers = PackedFloat64Array([0.0, offset, 0.0, offset])


static func post_position(side: int, post: int) -> Vector2:
	var x := 108.0 if post == 0 else 182.0
	return Vector2(x if side == 0 else 1920.0 - x, 422.0)


func advance(delta: float, armies: Array[Array], ages: Array[int]) -> Array[Arrow]:
	var impacts: Array[Arrow] = []
	for i in range(arrows.size() - 1, -1, -1):
		var arrow := arrows[i]
		if arrow.target.hp <= 0.0 or not armies[1 - arrow.side].has(arrow.target):
			arrows.remove_at(i)
			continue
		arrow.elapsed += delta
		if arrow.elapsed + 0.000001 >= arrow.duration:
			impacts.append(arrow)
			arrows.remove_at(i)
	for side in 2:
		for post in POSTS:
			var index := side * POSTS + post
			_timers[index] -= delta
			if _timers[index] > 0.000001:
				continue
			_timers[index] += maxf(0.1, _rules.castle_arrow_interval)
			var target := _nearest(side, armies[1 - side])
			if target:
				_fire(side, post, ages[side], target)
	return impacts


func discard_shots_at(target: Unit) -> void:
	for i in range(arrows.size() - 1, -1, -1):
		if arrows[i].target == target:
			arrows.remove_at(i)


func _nearest(side: int, enemies: Array) -> Unit:
	# Measure on the ground from the front face of the gate, including its width along Y.
	var gate_x := 230.0 if side == 0 else 1690.0
	var best: Unit
	var best_distance := _rules.castle_arrow_range * _rules.castle_arrow_range
	for unit: Unit in enemies:
		if unit.hp <= 0.0 or (unit.stats.layer & (Stats.GROUND | Stats.AIR)) == 0:
			continue
		var gate := Vector2(gate_x, clampf(unit.position.y, 545.0, 650.0))
		var distance := gate.distance_squared_to(unit.position)
		if distance <= best_distance and (not best or distance < best_distance or unit.serial < best.serial):
			best = unit
			best_distance = distance
	return best


func _fire(side: int, post: int, age: int, target: Unit) -> void:
	var arrow := Arrow.new()
	arrow.side = side
	arrow.age = age
	arrow.target = target
	arrow.damage = maxi(0, _rules.castle_arrow_damage[age])
	arrow.start = post_position(side, post) + Vector2(12 if side == 0 else -12, -23)
	arrow.duration = maxf(0.12, arrow.start.distance_to(target.visual_position() - IMPACT_HEIGHT) / FLIGHT_SPEED)
	arrows.append(arrow)
	arrow_fired.emit(side)
