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


func producing() -> bool:
	return owner != NEUTRAL and not contested and challenger == NEUTRAL


## Called with one battle tick. Returns whether the current owner's cycle has paid out.
func advance(delta: float, units: Array[Unit]) -> bool:
	var presence := 0
	var radius_squared := radius * radius
	for unit in units:
		if unit != null and unit.hp > 0.0 and unit.side in [0, 1] and unit.position.distance_squared_to(CENTER) <= radius_squared:
			presence |= 1 << unit.side
			if presence == BOTH_SIDES:
				break

	contested = presence == BOTH_SIDES
	if contested:
		return false

	var side := NEUTRAL if presence == 0 else (0 if presence == 1 else 1)
	if side != NEUTRAL and side != owner:
		if challenger != side:
			challenger = side
			capture_elapsed = 0.0
		var remaining := capture_seconds - capture_elapsed
		if delta + EPSILON < remaining:
			capture_elapsed += delta
			return false
		delta = maxf(0.0, delta - remaining)
		owner = side
		income_elapsed = 0.0

	challenger = NEUTRAL
	capture_elapsed = 0.0
	if owner == NEUTRAL:
		return false
	income_elapsed += delta
	if income_elapsed + EPSILON < income_seconds:
		return false
	income_elapsed = maxf(0.0, income_elapsed - income_seconds)
	return true
