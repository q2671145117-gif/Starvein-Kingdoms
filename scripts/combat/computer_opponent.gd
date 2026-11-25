extends RefCounted
## All clocks run on battle time. The simulation pays for each chosen recruit.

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
	var front := 0
	var enemies := 0
	for unit in units:
		if unit.side == 1:
			allies += 1
			if unit.kind == 0:
				front += 1
		else:
			enemies += 1
	if allies >= FIELD_LIMIT[level]:
		return -1
	if level == 0:
		return [0, 0, 1][_purchases % 3]
	if level == 2:
		if front == 0:
			return 0
		if enemies >= 2:
			return 2
	return _purchases % 3


func recruited() -> void:
	_purchases += 1
