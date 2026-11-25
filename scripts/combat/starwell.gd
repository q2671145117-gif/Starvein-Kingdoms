extends RefCounted
## The objective reads positions after combat without participating in movement or targeting.

const Rules := preload("res://scripts/combat/battle_rules.gd")
const Unit := preload("res://scripts/combat/unit.gd")
const CENTER := Vector2(960.0, 590.0)
const NEUTRAL := -1
const BOTH_SIDES := 3
const EPSILON := 0.000001

var radius: float
var capture_seconds: float
var income_seconds: float
var income: int
var owner := NEUTRAL
var challenger := NEUTRAL
var contested := false
var capture_elapsed := 0.0
var income_elapsed := 0.0


func _init(rules: Rules) -> void:
	radius = maxf(1.0, rules.spring_radius)
	capture_seconds = maxf(0.1, rules.spring_capture_seconds)
	income_seconds = maxf(0.1, rules.spring_income_seconds)
	income = maxi(0, rules.spring_income)


## Called with one battle tick. Returns the award, if earned, for the current owner.
func advance(delta: float, units: Array[Unit]) -> int:
	var presence := 0
	var radius_squared := radius * radius
	for unit in units:
		if unit != null and unit.hp > 0.0 and unit.side in [0, 1] and unit.position.distance_squared_to(CENTER) <= radius_squared:
			presence |= 1 << unit.side
			if presence == BOTH_SIDES:
				break

	contested = presence == BOTH_SIDES
	if contested:
		income_elapsed = 0.0
		return 0
	if presence == 0:
		challenger = NEUTRAL
		capture_elapsed = 0.0
		income_elapsed = 0.0
		return 0

	var side := 0 if presence == 1 else 1
	if side != owner:
		income_elapsed = 0.0
		if challenger != side:
			challenger = side
			capture_elapsed = 0.0
		var remaining := capture_seconds - capture_elapsed
		if delta + EPSILON < remaining:
			capture_elapsed += delta
			return 0
		delta = maxf(0.0, delta - remaining)
		owner = side

	challenger = NEUTRAL
	capture_elapsed = 0.0
	income_elapsed += delta
	if income_elapsed + EPSILON < income_seconds:
		return 0
	income_elapsed = maxf(0.0, income_elapsed - income_seconds)
	return income
