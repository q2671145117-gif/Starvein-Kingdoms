extends RefCounted

signal attacked(side: int, kind: int, origin: Vector2, target: Vector2)
signal defeated(side: int, at: Vector2)

const Unit = preload("res://scripts/combat/unit.gd")
const Stats = preload("res://scripts/combat/unit_stats.gd")
const Rules = preload("res://scripts/combat/battle_rules.gd")
const Bank = preload("res://scripts/math/question_bank.gd")
const Computer = preload("res://scripts/combat/computer_opponent.gd")
const BLUE := 0
const RED := 1
const DRAW := 2

var rules: Rules
var unit_types: Array[Stats] = [
	preload("res://resources/units/knight.tres"),
	preload("res://resources/units/archer.tres"),
	preload("res://resources/units/mage.tres"),
]
var units: Array[Unit] = []
var crystals: Array[int] = []
var castle_hp: Array[int] = []
var paused := false
var pause_on_solo_question := false
var winner := -1
var solo: bool
var ai_level: int
var math_level: int
var active_questions: Array[Dictionary] = [{}, {}]
var _banks: Array[Bank] = []
var _next_token := 0 # Never reused, including after a restart.
var _computer: Computer
var _next_serial := 0
var _spawn_count: Array[int] = []


func _init(settings: Rules = preload("res://resources/combat/battle_rules.tres"),
		single_player := false, computer_level := 1, difficulty := 1) -> void:
	rules = settings
	solo = single_player
	ai_level = computer_level
	math_level = difficulty
	reset()


func reset() -> void:
	units.clear()
	var initial := mini(rules.initial_crystals, rules.crystal_limit)
	crystals.assign([initial, initial])
	castle_hp.assign([rules.castle_health, rules.castle_health])
	_spawn_count.assign([0, 0])
	active_questions.assign([{}, {}])
	_banks.assign([Bank.new(), Bank.new()])
	_computer = Computer.new(ai_level) if solo else null
	_next_serial = 0
	winner = -1
	paused = false


func is_human(side: int) -> bool:
	return side == BLUE or (side == RED and not solo)


## Answer input stays available during a teacher-requested pause.
func is_battle_paused() -> bool:
	return paused or (solo and pause_on_solo_question and not active_questions[BLUE].is_empty())


func begin_question(side: int) -> Dictionary:
	if not is_human(side) or paused or winner != -1 or crystals[side] >= rules.crystal_limit:
		return {}
	if active_questions[side].is_empty():
		_next_token += 1
		var question := _banks[side].make_question(math_level)
		question.token = _next_token
		active_questions[side] = question
	return active_questions[side].duplicate(true)


func answer_question(side: int, token: int, answer: int) -> StringName:
	if not is_human(side) or paused or winner != -1:
		return &"invalid"
	var question := active_questions[side]
	if question.is_empty() or question.token != token or not question.answers.has(answer):
		return &"invalid"
	if answer != question.correct:
		return &"wrong"
	active_questions[side] = {}
	crystals[side] += 1
	return &"correct"


func cancel_question(side: int) -> void:
	if is_human(side):
		active_questions[side] = {}


func summon(side: int, kind: int) -> bool:
	if not is_human(side) or is_battle_paused() or winner != -1:
		return false
	return _pay_and_spawn(side, kind)


func _pay_and_spawn(side: int, kind: int) -> bool:
	if kind < 0 or kind >= unit_types.size():
		return false
	var profile := unit_types[kind]
	if crystals[side] < profile.cost:
		return false
	crystals[side] -= profile.cost
	units.append(Unit.new(_next_serial, side, kind, profile, _spawn_position(side)))
	_next_serial += 1
	_spawn_count[side] += 1
	return true


func _spawn_position(side: int) -> Vector2:
	var forward := 1 if side == BLUE else -1
	var gate := 270.0 if side == BLUE else 1650.0
	# Try different open spots outside the gate. These are starting points, not paths.
	var best := Vector2(gate, 590.0)
	var best_space := -1.0
	for attempt in 48:
		var phase := fposmod((_spawn_count[side] + attempt) * 0.618034, 1.0)
		var spot := Vector2(gate + forward * int(attempt / 12.0) * 40.0, 490.0 + phase * 196.0)
		var space := INF
		for other in units:
			space = minf(space, spot.distance_squared_to(other.position))
		if space >= Unit.BODY_DIAMETER * Unit.BODY_DIAMETER:
			return spot
		if space > best_space:
			best_space = space
			best = spot
	return best


func step(delta: float) -> void:
	if is_battle_paused() or winner != -1 or delta <= 0.0:
		return
	# Bound displacement even when a simulation caller advances a long interval.
	var ticks := maxi(1, ceili(delta * 60.0 - 0.00001))
	for tick in ticks:
		_tick(delta / ticks)
		if winner != -1:
			break


func _tick(delta: float) -> void:
	if _computer:
		if _computer.income_due(delta):
			crystals[RED] = mini(crystals[RED] + 1, rules.crystal_limit)
		var kind := _computer.choose_recruit(delta, units)
		if kind >= 0 and _pay_and_spawn(RED, kind):
			_computer.recruited()
	if units.is_empty():
		return

	var targets: Array[Unit] = []
	var next_positions := PackedVector2Array()
	for unit in units:
		var target := _nearest_opponent(unit)
		targets.append(target)
		var goal := target.position if target else _castle_edge(1 - unit.side, unit.position.y)
		next_positions.append(unit.intended_step(goal, target != null, delta))
	for i in units.size():
		units[i].position = next_positions[i]
	_separate_bodies()

	# Collect attacks before applying damage so equally timed blows are simultaneous.
	var hits: Dictionary[Unit, int] = {}
	for i in units.size():
		var unit := units[i]
		var target := targets[i]
		var goal := target.position if target else _castle_edge(1 - unit.side, unit.position.y)
		if unit.cooldown > 0.00001 or unit.position.distance_to(goal) > unit.stats.reach + 0.5:
			continue
		unit.cooldown = unit.stats.interval
		attacked.emit(unit.side, unit.kind, unit.position, goal)
		if not target:
			var enemy_side := 1 - unit.side
			castle_hp[enemy_side] = maxi(0, castle_hp[enemy_side] - unit.stats.damage)
		elif unit.stats.splash <= 0:
			_record_hit(hits, target, unit.stats.damage)
		else:
			for other in units:
				if other.side != unit.side and other.position.distance_to(goal) <= unit.stats.splash:
					_record_hit(hits, other, unit.stats.damage)
	for victim: Unit in hits:
		victim.receive_hit(hits[victim])
		if victim.hp == 0:
			defeated.emit(victim.side, victim.position)
			units.erase(victim)
	if castle_hp[BLUE] == 0 or castle_hp[RED] == 0:
		active_questions.assign([{}, {}])
		if castle_hp[BLUE] == castle_hp[RED]:
			winner = DRAW
		else:
			winner = BLUE if castle_hp[RED] == 0 else RED


func _castle_edge(side: int, y: float) -> Vector2:
	return Vector2(230 if side == BLUE else 1690, clampf(y, 545, 650))


func _nearest_opponent(unit: Unit) -> Unit:
	var best: Unit = null
	var shortest := INF
	for other in units:
		if other.side == unit.side:
			continue
		var distance := unit.position.distance_squared_to(other.position)
		if distance < shortest:
			shortest = distance
			best = other
	return best


func _record_hit(hits: Dictionary[Unit, int], victim: Unit, damage: int) -> void:
	hits[victim] = hits.get(victim, 0) + maxi(1, damage - victim.stats.defense)


func _separate_bodies() -> void:
	for pass_index in 3:
		var separated := false
		var corrections := PackedVector2Array()
		corrections.resize(units.size())
		for i in units.size():
			var a := units[i]
			for j in range(i + 1, units.size()):
				var b := units[j]
				var offset := b.position - a.position
				var squared := offset.length_squared()
				if squared >= Unit.BODY_DIAMETER * Unit.BODY_DIAMETER:
					continue
				var distance := sqrt(squared)
				var normal := offset / distance if distance > 0.001 else Vector2.from_angle((a.serial + b.serial) * 2.4)
				var push := normal * (Unit.BODY_DIAMETER - distance) * 0.5
				corrections[i] -= push
				corrections[j] += push
				separated = true
		if not separated:
			break
		for i in units.size():
			units[i].position = (units[i].position + corrections[i]).clamp(Unit.FIELD_MIN, Unit.FIELD_MAX)
