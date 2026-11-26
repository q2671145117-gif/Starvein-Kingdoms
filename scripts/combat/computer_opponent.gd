extends RefCounted
## All clocks run on battle time. The simulation pays for each chosen recruit.

const Stats := preload("res://scripts/combat/unit_stats.gd")
const Kind := Stats.Kind
# A full cycle contains both heroes. A planned costly recruit can wait while income accrues.
const LINEUPS := [
	[Kind.SWORDSMAN, Kind.ARCHER, Kind.KNIGHT, Kind.SPEARMAN, Kind.MAGE, Kind.LIGHT_CAVALRY,
		Kind.CROSSBOWMAN, Kind.CATAPULT, Kind.PRIEST, Kind.CAPTAIN, Kind.GOLEM, Kind.SHARPSHOOTER],
	[Kind.KNIGHT, Kind.ARCHER, Kind.LIGHT_CAVALRY, Kind.CATAPULT, Kind.CAPTAIN, Kind.SPEARMAN,
		Kind.MAGE, Kind.CROSSBOWMAN, Kind.PRIEST, Kind.GOLEM, Kind.SHARPSHOOTER, Kind.SWORDSMAN],
	[Kind.KNIGHT, Kind.CROSSBOWMAN, Kind.LIGHT_CAVALRY, Kind.SHARPSHOOTER, Kind.MAGE, Kind.SPEARMAN,
		Kind.CATAPULT, Kind.PRIEST, Kind.GOLEM, Kind.CAPTAIN, Kind.ARCHER, Kind.SWORDSMAN],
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


func choose_recruit(delta: float, units: Array, available: Callable) -> int:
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
	var fielded := {}
	var cavalry := 0
	var armor := 0
	var enemies := 0
	var wounded := 0
	for unit in units:
		if unit.hp <= 0:
			continue
		if unit.side == 1:
			allies += 1
			fielded[unit.kind] = true
			if unit.hp < unit.stats.max_hp:
				wounded += 1
		else:
			enemies += 1
			if unit.stats.tags & (Stats.Tag.CAVALRY | Stats.Tag.LARGE):
				cavalry += 1
			if unit.stats.tags & Stats.Tag.HEAVY_ARMOR:
				armor += 1
	if allies >= FIELD_LIMIT[level]:
		return -1
	var lineup: Array = LINEUPS[level]
	var picks: Array = []
	# Tactical slots react to visible units. Other slots keep the army mixed and save for heroes.
	if level > 0 and _purchases % 3 == 1 and lineup[_purchases % lineup.size()] not in [Kind.CAPTAIN, Kind.SHARPSHOOTER]:
		if cavalry > 0 and not fielded.has(Kind.SPEARMAN):
			picks.append(Kind.SPEARMAN)
		if armor > 0 and not fielded.has(Kind.CROSSBOWMAN):
			picks.append(Kind.CROSSBOWMAN)
		if level == 2 and enemies >= 3 and not fielded.has(Kind.MAGE):
			picks.append(Kind.MAGE)
		if wounded >= 2 and not fielded.has(Kind.PRIEST):
			picks.append(Kind.PRIEST)
	for offset in lineup.size():
		picks.append(lineup[(_purchases + offset) % lineup.size()])
	for kind: int in picks:
		if available.call(kind):
			return kind
	return -1


func recruited() -> void:
	_purchases += 1
