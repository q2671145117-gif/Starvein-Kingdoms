extends RefCounted

const Stats = preload("res://scripts/combat/unit_stats.gd")
const BODY_DIAMETER := 36.0
const FIELD_MIN := Vector2(225, 465)
const FIELD_MAX := Vector2(1695, 715)

var serial: int
var side: int
var kind: int
var stats: Stats
var position: Vector2
var hp: float
var cooldown := 0.0
var hurt_flash := 0.0
var moving := false
var facing: int


func _init(number: int, team: int, unit_kind: int, profile: Stats, spawn: Vector2) -> void:
	serial = number
	side = team
	kind = unit_kind
	stats = profile
	position = spawn
	hp = stats.max_hp
	facing = 1 if team == 0 else -1
	if stats.heal_amount > 0:
		cooldown = stats.interval


func intended_step(goal: Vector2, stop_distance: float, retreat: float, delta: float, speed_scale := 1.0) -> Vector2:
	cooldown = maxf(0.0, cooldown - delta)
	hurt_flash = maxf(0.0, hurt_flash - delta * 3.5)
	var distance := position.distance_to(goal)
	var direction := position.direction_to(goal)
	if absf(direction.x) > 0.1:
		facing = 1 if direction.x > 0.0 else -1
	var velocity := stats.speed * speed_scale
	var travel := minf(velocity * delta, maxf(0.0, distance - stop_distance))
	if distance < retreat:
		travel = -minf(velocity * delta * 0.4, retreat - distance)
	return (position + direction * travel).clamp(FIELD_MIN, FIELD_MAX)


func receive_hit(total_damage: float) -> void:
	hp = maxf(0.0, hp - total_damage)
	hurt_flash = 1.0
