extends "res://tests/formation_cooperation_smoke.gd"
## The same live model, hit clocks and mixed-roster fixture as the formation comparison.

class CountedUnit extends U:
	var proposals := 0

	func intended_step(goal: Vector2, stop_distance: float, retreat: float, delta: float, scale := 1.0) -> Vector2:
		proposals += 1
		return super.intended_step(goal, stop_distance, retreat, delta, scale)


func _run() -> void:
	for side in 2:
		_passing_friend(side)
		_parked_guard(side)
		_engaged_screen(side)
		_hold_cover_edge(side)
	_one_proposal_per_unit()
	_dense_contact()
	_finish()


func _passing_friend(side: int) -> void:
	var m := _model()
	var archer := _place(m, side, K.ARCHER, 770, 580)
	_place(m, side, K.SWORDSMAN, 803, 635)
	var start := archer.position
	m.step(DT)
	var forward := 1 if side == 0 else -1
	_check(absf((archer.position.x - start.x) * forward - archer.stats.speed * m.rules.movement_scale * DT) < 0.001,
		"an unengaged passing swordsman does not stall a marching archer")


func _parked_guard(side: int) -> void:
	var m := _model()
	var archer := _place(m, side, K.ARCHER, 690, 575)
	var guard := _place(m, side, K.KNIGHT, 625, 630)
	var distant := _place(m, 1 - side, K.SWORDSMAN, 1920 - 1090, 575)
	for unit in [guard, distant]:
		unit.stats = unit.stats.duplicate()
		unit.stats.speed = 0.0
	var start := archer.position.x
	var forward := 1 if side == 0 else -1
	var worst := 0.0
	for tick in 150:
		m.step(DT)
		worst = minf(worst, (archer.position.x - start) * forward)
	_check(worst >= -0.001 and (archer.position.x - start) * forward > U.BODY_DIAMETER,
		"a distant inactive foe does not let a parked shield hold the rear indefinitely")


func _engaged_screen(side: int) -> void:
	var m := _model()
	var archer := _place(m, side, K.ARCHER, 900, 575)
	var guard := _place(m, side, K.KNIGHT, 842, 630)
	var enemy := _place(m, 1 - side, K.SWORDSMAN, 1920 - 1095, 575)
	var forward := 1 if side == 0 else -1
	var hits := []
	m.attack_impact.connect(func(unit, _seq, valid):
		if unit == archer:
			hits.append(valid))
	m.step(DT)
	_check(archer.voluntary_velocity.x * forward < 0 and archer.attack_target and archer.attack_target.get_ref() == enemy,
		"an exposed archer moves toward real cover and still locks its original opponent")
	for tick in 50:
		m.step(DT)
	_check(hits == [true] and enemy.hp < enemy.stats.max_hp and guard.hp > 0,
		"the screened shot settles once at its ordinary impact")
	m.units.erase(guard)
	for tick in 90:
		if archer.attack_phase not in [U.AttackPhase.WINDUP, U.AttackPhase.FOLLOW_THROUGH]:
			break
		m.step(DT)
	enemy.position.x += forward * 250
	m.step(DT)
	_check(archer.voluntary_velocity.x * forward > 0,
		"loss of the active screen immediately releases the rear to its actual target")


func _hold_cover_edge(side: int) -> void:
	var m := _model()
	var bow := _place(m, side, K.ARCHER, 890, 575)
	_place(m, side, K.KNIGHT, 890 + bow.stats.escort_gap - 0.3, 630)
	_place(m, 1 - side, K.SWORDSMAN, 1920 - 1090, 575)
	bow.cover_wait = M.MAX_COVER_WAIT
	m.step(DT)
	_check(bow.voluntary_velocity == Vector2.ZERO and bow.cover_wait == 0.0,
		"real contact clears the quiet wait and a sub-step cover error does not reverse movement")


func _one_proposal_per_unit() -> void:
	var m := _model()
	for kind in m.unit_types.size():
		if not m.unit_types[kind].recruitable:
			continue
		for side in 2:
			var p := Vector2(870 - 40 * (kind / 6), 495 + 36 * (kind % 6))
			if side == 1:
				p.x = 1920 - p.x
			var u := CountedUnit.new(m.units.size(), side, kind, m.unit_types[kind], p)
			m.units.append(u)
	var once := true
	for tick in 150:
		var before := {}
		for u: CountedUnit in m.units:
			before[u] = u.proposals
		m.step(DT)
		for u: CountedUnit in before:
			once = once and u.proposals == before[u] + 1
	_check(once, "all 27 profiles propose exactly one move per live physical step, including impact and detour steps")


func _dense_contact() -> void:
	var m := _crowd()
	var counts := Metrics.new()
	counts.bind(m)
	for tick in EARLY:
		m.step(DT)
		if tick % SAMPLE == SAMPLE - 1:
			counts.sample(m)
	counts.report("contact@6s", m)
	# These reference the rejected c5bb35f opening. The assertion compares both
	# attempts and valid hits so refraining from all combat cannot pass.
	var hits: int = counts.hit[0] + counts.hit[1]
	var misses: int = counts.miss[0] + counts.miss[1]
	_check(counts.matched_rears > 0 and counts.behind * 690 > 382 * counts.matched_rears, "rear cover exceeds the rejected opening")
	_check(mini(counts.hit[0], counts.hit[1]) > 0 and misses < 42 and misses * 156 < 42 * (hits + misses),
		"both armies fight with fewer failed releases in absolute and proportional terms")
	_check(counts.healed[0] > 0 and counts.healed[1] > 0 and counts.healed[0] + counts.healed[1] > 91.2,
		"actual post-settlement healing exceeds the rejected opening")
	_check(counts.overlap_pairs == 0 and counts.max_block_streak * SAMPLE * DT <= 2.5, "sampled same-layer bodies stay separate and blockage stays bounded")
