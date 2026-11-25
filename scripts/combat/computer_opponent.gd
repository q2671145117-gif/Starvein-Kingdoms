extends RefCounted
## All clocks run on battle time. The simulation pays for each chosen recruit.

const Stats := preload("res://scripts/combat/unit_stats.gd")
const Kind := Stats.Kind
const LINEUPS := [
	[Kind.SWORDSMAN, Kind.ARCHER, Kind.KNIGHT, Kind.MAGE, Kind.GOLEM, Kind.PRIEST],
	[Kind.KNIGHT, Kind.ARCHER, Kind.SWORDSMAN, Kind.PRIEST, Kind.MAGE, Kind.GOLEM],
	[Kind.KNIGHT, Kind.MAGE, Kind.ARCHER, Kind.PRIEST, Kind.GOLEM, Kind.SWORDSMAN],
]
const INCOME_SECONDS := [12.0, 8.0, 5.0]
const DECISION_SECONDS := [11.0, 8.0, 5.5]
const FIELD_LIMIT := [3, 5, 7]

var level: int
var _income_clock := 0.0
var _decision_clock := 0.0
var _purchases := 0


func _init(difficulty: int) -> void:
	level = clampi(difficulty, 0, 2)


func income_due(delta: float) -> bool:
	_income_clock += delta
	if _income_clock < INCOME_SECONDS[level]:
		return false
	_income_clock -= INCOME_SECONDS[level]
	return true


func choose_recruit(delta: float, units: Array) -> int:
	_decision_clock += delta
	if _decision_clock < DECISION_SECONDS[level]:
		return -1
	_decision_clock -= DECISION_SECONDS[level]
	var allies := 0
	var frontline := 0
	var healers := 0
	var mages := 0
	var wounded := 0
	var enemies := 0
	for unit in units:
		if unit.side != 1:
			enemies += 1
			continue
		allies += 1
		if unit.stats.role in [Stats.Role.GUARD, Stats.Role.MELEE, Stats.Role.SIEGE]:
			frontline += 1
		if unit.stats.heal_amount > 0:
			healers += 1
		if unit.stats.splash > 0:
			mages += 1
		if unit.hp < unit.stats.max_hp:
			wounded += 1
	if allies >= FIELD_LIMIT[level]:
		return -1
	var next: int = LINEUPS[level][_purchases % LINEUPS[level].size()]
	if frontline == 0 and (allies > 0 or next == Kind.PRIEST):
		return Kind.KNIGHT
	if level == 2 and frontline > 0:
		if enemies >= 3 and mages == 0:
			return Kind.MAGE
		if wounded >= 2 and healers == 0:
			return Kind.PRIEST
	if next == Kind.PRIEST and healers > 0:
		return Kind.ARCHER
	return next


func recruited() -> void:
	_purchases += 1
