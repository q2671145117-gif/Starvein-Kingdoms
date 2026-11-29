extends "res://tests/smoke.gd"

const Sim := preload("res://scripts/combat/simulation.gd")
const Steering := preload("res://scripts/combat/local_formation.gd")
const K := Sim.Stats.Kind
const U := Sim.Unit
const DT := 1.0 / 60.0


func _run() -> void:
	var m := Sim.new()
	var fast: Array[int] = []
	for kind in m.unit_types.size():
		if not m.unit_types[kind].recruitable:
			continue
		var u := U.new(kind, 0, kind, m.unit_types[kind], Vector2.ZERO)
		if Steering.can_overtake(u):
			fast.append(kind)
	_check(fast == [K.LIGHT_CAVALRY, K.GRIFFIN, K.WYVERN], "only the three mobile melee profiles can overtake")
	for kind in fast:
		for side in 2:
			_test_overtake(kind, side)
	_test_neighbours()
	_test_motion_budget()
	_test_open_march()
	_test_attack_lock()
	_finish()


func _place(m: Sim, kind: int, side: int, x: float, y: float) -> U:
	var unit := U.new(m.units.size(), side, kind, m.unit_types[kind], Vector2(x, y))
	m.units.append(unit)
	return unit


func _test_overtake(kind: int, side: int) -> void:
	var m := Sim.new()
	m.preparation_left = 0
	m.auto_enabled.assign([false, false])
	var start_x := 620.0 if side == 0 else 1300.0
	var forward := 1.0 if side == 0 else -1.0
	var u := _place(m, kind, side, start_x, 590)
	var guard := _place(m, K.KNIGHT if u.stats.layer == Sim.Stats.GROUND else K.DRAGON_KING, side,
			start_x + U.BODY_DIAMETER * forward, 590)
	var first := -1
	var largest_y := 0.0
	var flips := false
	var chosen_side := 0
	var budget_ok := true
	for tick in 220:
		m.step(DT)
		budget_ok = budget_ok and u.voluntary_velocity.length() <= u.stats.speed * m.rules.movement_scale + 0.02
		if u.flank_side != 0:
			if first < 0:
				first = tick
				chosen_side = u.flank_side
			flips = flips or chosen_side != u.flank_side
		largest_y = maxf(largest_y, absf(u.position.y - 590))
	_check(first >= ceili(Steering.BLOCKED_SECONDS / DT) and largest_y > U.BODY_DIAMETER * 0.8,
			"%s side %d waits for sustained contact then moves around the blocker" % [u.stats.id, side])
	_check(not flips and (u.position.x - guard.position.x) * forward > U.BODY_DIAMETER,
			"%s side %d passes the moving ally without weaving" % [u.stats.id, side])
	_check(budget_ok, "%s side %d retains the original per-step movement budget" % [u.stats.id, side])


func _test_neighbours() -> void:
	var m := Sim.new()
	var u := _place(m, K.LIGHT_CAVALRY, 0, 900, U.FIELD_MIN.y + 5)
	var front := _place(m, K.KNIGHT, 0, 936, u.position.y)
	var intended := u.position + Vector2(2, 0)
	u.flank_blocked_time = Steering.BLOCKED_SECONDS
	u.flank_expected_x = intended.x
	var next := Steering.steer(u, intended, null, m.units, {}, DT)
	_check(next.y > u.position.y and next.x == u.position.x, "at the top boundary only the inward corridor is used")
	var enemy := _place(m, K.SWORDSMAN, 1, u.position.x, u.position.y + U.BODY_DIAMETER + 3)
	next = Steering.steer(u, intended, null, m.units, {}, DT)
	_check(next == intended and u.flank_side == 0, "do not slide into an enemy or through the battlefield edge")
	enemy.position += Vector2(200, 0)
	front.stats = front.stats.duplicate()
	front.stats.layer = Sim.Stats.AIR
	u.flank_blocked_time = Steering.BLOCKED_SECONDS
	_check(Steering.steer(u, intended, null, m.units, {}, DT) == intended and u.flank_blocked_time == 0,
			"a ground unit never detours around the projected feet of an airborne ally")
	front.stats.layer = Sim.Stats.GROUND
	front.side = 1
	u.flank_blocked_time = Steering.BLOCKED_SECONDS
	_check(Steering.steer(u, intended, front, m.units, {}, DT) == intended and u.flank_side == 0,
			"an enemy in front is fought normally")


func _test_motion_budget() -> void:
	var m := Sim.new()
	var u := _place(m, K.LIGHT_CAVALRY, 0, 900, 590)
	_place(m, K.KNIGHT, 0, 936, 590)
	m.preparation_left = 0
	u.charge_run = 17.0
	u.skill_left = 1.0
	u.cooldown = 1.0
	u.flank_blocked_time = Steering.BLOCKED_SECONDS
	u.flank_expected_x = 902
	m.step(DT)
	_check(u.flank_side != 0 and absf(u.voluntary_velocity.x) < 0.001 and u.charge_run == 0,
			"pure sidestepping contributes zero charge distance")
	_check(is_equal_approx(u.cooldown, 1.0 - DT) and is_equal_approx(u.skill_left, 1.0 - DT),
			"steering never advances attack or skill clocks a second time")
	var at := u.position
	var side := u.flank_side
	var time := u.flank_blocked_time
	m.paused = true
	m.step(1.0)
	_check(u.position == at and u.flank_side == side and u.flank_blocked_time == time, "pausing freezes the detour")
	m.reset()
	var fresh := _place(m, K.LIGHT_CAVALRY, 0, 900, 590)
	_check(fresh.flank_side == 0 and fresh.flank_blocked_time == 0.0 and is_nan(fresh.flank_expected_x),
			"freshly recruited cavalry starts with no detour or remembered collision")

func _test_open_march() -> void:
	var m := Sim.new()
	m.preparation_left = 0
	m.auto_enabled.assign([false, false])
	var first := _place(m, K.LIGHT_CAVALRY, 0, 900, 580)
	var second := _place(m, K.LIGHT_CAVALRY, 0, 936, 580)
	for tick in 60:
		m.step(DT)
	_check(first.position.y == 580 and second.position.y == 580 and first.flank_blocked_time == 0.0,
			"touching allies marching freely at equal pace keep their course")
	first.flank_blocked_time = Steering.BLOCKED_SECONDS * 0.9
	first.flank_expected_x = first.position.x
	m.step(DT)
	_check(first.flank_blocked_time == 0.0, "gaining normal ground breaks the sustained obstruction")
	var empty_index := {}
	var intended := first.position + Vector2(2, 0)
	first.flank_expected_x = first.position.x
	Steering.steer(first, intended, null, m.units, empty_index, DT)
	_check(empty_index.is_empty(), "ordinary unobstructed movement does not build a neighbourhood index")


func _test_attack_lock() -> void:
	var m := Sim.new()
	var rider := _place(m, K.LIGHT_CAVALRY, 0, 900, 590)
	_place(m, K.KNIGHT, 0, 936, 590)
	var enemy := _place(m, K.ARCHER, 1, 948, 600)
	var direction := rider.position.direction_to(enemy.position)
	var intended := rider.position + direction * 2.0
	for phase in [U.AttackPhase.IDLE, U.AttackPhase.WINDUP, U.AttackPhase.FOLLOW_THROUGH]:
		rider.begin_attack(enemy, -1, m.normal_attack_cycle(rider.stats))
		rider.attack_phase = phase
		rider.flank_expected_x = intended.x
		rider.flank_blocked_time = Steering.BLOCKED_SECONDS
		var chosen := Steering.steer(rider, intended, enemy, m.units, {}, DT)
		_check(chosen == intended and rider.attack_target.get_ref() == enemy and rider.flank_side == 0,
				"an enemy at contact retains its target and movement during attack phase %d" % phase)
