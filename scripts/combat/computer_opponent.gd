extends RefCounted
## All clocks run on battle time. The simulation pays for each chosen recruit.

const Stats := preload("res://scripts/combat/unit_stats.gd")
const Kind := Stats.Kind
const LINEUPS := [
	[Kind.SWORDSMAN, Kind.ARCHER, Kind.KNIGHT, Kind.MAGE, Kind.GOLEM, Kind.PRIEST],
	[Kind.KNIGHT, Kind.ARCHER, Kind.SWORDSMAN, Kind.PRIEST, Kind.MAGE, Kind.GOLEM],
	[Kind.KNIGHT, Kind.MAGE, Kind.ARCHER, Kind.PRIEST, Kind.GOLEM, Kind.SWORDSMAN],
]
const DECISION_SECONDS := [11.0, 8.0, 5.5]
const FIELD_LIMIT := [3, 5, 7]

var level: int
var income_interval: float
var _recruit_delay: float
var _income_clock := 0.0
var _study_clock := 0.0
var _decision_clock := 0.0
var _purchases := 0


func _init(difficulty: int, income_intervals: Vector3, reward: int, easy_delay: float) -> void:
	level = clampi(difficulty, 0, 2)
	# Match part of the teacher's income change. Easy never speeds up above its base rate.
	var income_scale := lerpf(1.0, reward / 3.0, 0.5)
	if level == 0:
		income_scale = minf(income_scale, 1.0)
	income_interval = maxf(1.0, income_intervals[level] / income_scale)
	_recruit_delay = maxf(0.0, easy_delay) if level == 0 else 0.0


func income_due(delta: float) -> bool:
	_income_clock += delta
	if _income_clock < income_interval:
		return false
	_income_clock -= income_interval
	return true


func study_due(delta: float, interval: float) -> bool:
	_study_clock += delta
	if _study_clock + 0.000001 < interval:
		return false
	_study_clock = maxf(0.0, _study_clock - interval)
	return true


func choose_recruit(delta: float, units: Array) -> int:
	if _recruit_delay > 0.0:
		_recruit_delay = maxf(0.0, _recruit_delay - delta)
		if _recruit_delay > 0.000001:
			return -1
		_recruit_delay = 0.0
		_decision_clock = DECISION_SECONDS[level]
	else:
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
