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
var hp: int
var cooldown := 0.0
var hurt_flash := 0.0
var moving := false
var facing: int


func _init(number: int, team: int, role: int, profile: Stats, spawn: Vector2) -> void:
	serial = number
	side = team
	kind = role
	stats = profile
	position = spawn
	hp = stats.max_hp
	facing = 1 if team == 0 else -1


func intended_step(goal: Vector2, has_opponent: bool, delta: float) -> Vector2:
	cooldown = maxf(0.0, cooldown - delta)
	hurt_flash = maxf(0.0, hurt_flash - delta * 3.5)
	var distance := position.distance_to(goal)
	var direction := position.direction_to(goal)
	if absf(direction.x) > 0.1:
		facing = 1 if direction.x > 0.0 else -1
	var travel := minf(stats.speed * delta, maxf(0.0, distance - stats.reach + 2.0))
	# Ranged troops yield a little ground when pressed. Melee troops can catch them.
	if has_opponent and stats.reach > 100.0 and distance < stats.reach * 0.58:
		travel = -minf(stats.speed * delta * 0.32, stats.reach * 0.58 - distance)
	var result := (position + direction * travel).clamp(FIELD_MIN, FIELD_MAX)
	moving = result.distance_squared_to(position) > 0.002
	return result


func receive_hit(total_damage: int) -> void:
	hp = maxi(0, hp - total_damage)
	hurt_flash = 1.0
