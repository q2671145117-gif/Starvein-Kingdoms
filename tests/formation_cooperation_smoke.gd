extends "res://tests/smoke.gd"
## Comparison protocol. Run unmodified on each revision using Godot 4.7.2 Standard.
## -- --metrics-only runs behavioral measurements; -- --timing-only runs the isolated timer.
const CoverCases := preload("res://tests/fixtures/formation_cover_cases.gd")
const M := BattleModel
const K := M.Stats.Kind
const U := M.Unit
const DT := 1.0 / 60
const SEED := 42600
const EARLY := 360
const HORIZON := 10800
const SAMPLE := 30
const BENCH_TRIALS := 3


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--metrics-only" not in args:
		_benchmark()
	if "--timing-only" not in args:
		CoverCases.run(_check)
		for side in 2:
			_archers(side)
			_support(side)
			_column(side)
			_singletons(side)
		_full_match(false)
		_full_match(true)
	_finish()


func _model() -> M:
	seed(SEED)
	var rules := M.Rules.new()
	rules.preparation_seconds = 0
	return M.new(rules)


func _place(m: M, side: int, kind: int, blue_x: float, y: float) -> U:
	var x := blue_x if side == 0 else 1920.0 - blue_x
	var u := U.new(m._next_serial, side, kind, m.unit_types[kind], Vector2(x, y))
	m._next_serial += 1 # Later paid reinforcements also need unique serials.
	m.units.append(u)
	return u


func _archers(side: int) -> void:
	var direction := 1 if side == 0 else -1
	for kind in [K.ARCHER, K.MAGE, K.CROSSBOWMAN]:
		for offset in [0, -70, 70]:
			var m := _model()
			var rear := _place(m, side, kind, 800, 580)
			var start := rear.position
			if offset != 0:
				_place(m, side, K.KNIGHT, 800 + offset, 580)
			m.step(0.5)
			var advance := direction * (rear.position.x - start.x)
			print("quiet_rear side=%d id=%s guard_offset=%d advance=%.3f lateral=%.3f" % [
				side, rear.stats.id, offset, advance, absf(rear.position.y - start.y)])
			_check(rear.attack_sequence == 0 and rear.hp == rear.stats.max_hp and rear.position.is_finite(),
				"approach without any opponent does not attack or cause damage")
			if offset == 0:
				_check(absf(advance - rear.stats.speed * m.rules.movement_scale * 0.5) < 0.02,
					"unsupported healthy ranged unit keeps its usual solo approach speed")


func _support(side: int) -> void:
	var direction := 1 if side == 0 else -1
	for flyer in [false, true]:
		var m := _model()
		var priest := _place(m, side, K.PRIEST, 600, 580)
		var guard := _place(m, side, K.KNIGHT, 670, 580)
		if flyer:
			_place(m, side, K.WYVERN, 1150, 680)
		var at := priest.position
		m.step(DT)
		var first := priest.position
		m.step(59 * DT)
		print("support side=%d remote_flyer=%s first_forward=%.4f first_lateral=%.4f one_sec_forward=%.3f one_sec_gap=%.3f" % [
			side, flyer, direction * (first.x - at.x), first.y - at.y, direction * (priest.position.x - at.x),
			direction * (guard.position.x - priest.position.x)])
		_check(priest.attack_sequence == 0 and guard.hp == guard.stats.max_hp and priest.hp == priest.stats.max_hp,
			"no healing, attack or injury for healthy allies without threats")

	# Retain an actual injured target to verify that combat healing still has priority.
	var m := _model()
	var priest := _place(m, side, K.PRIEST, 600, 580)
	var patient := _place(m, side, K.KNIGHT, 700, 580)
	_place(m, side, K.WYVERN, 1150, 680)
	patient.hp = 40
	var net_heals: Array[float] = []
	m.health_restored.connect(func(who, gain):
		if who == patient:
			net_heals.append(gain))
	m.step(2)
	print("heal side=%d events=%d net_hp=%.1f patient_hp=%.1f" % [side, net_heals.size(), net_heals.reduce(func(total, gain): return total + gain, 0.0), patient.hp])
	_check(net_heals == [8.0] and priest.hp == priest.stats.max_hp,
		"real priest heals the nearby hurt guard with a distant healthy flyer present")


func _column(side: int) -> void:
	var direction := 1 if side == 0 else -1
	for with_golem in [false, true]:
		var m := _model()
		var horse := _place(m, side, K.LIGHT_CAVALRY, 500, 590)
		var front: U
		if with_golem:
			front = _place(m, side, K.GOLEM, 550, 590)
		var start := horse.position
		var passed_at := 0.0
		var max_sideways := 0.0
		for tick in 300:
			m.step(DT)
			max_sideways = maxf(max_sideways, absf(horse.position.y - start.y))
			if front and passed_at == 0 and direction * (horse.position.x - front.position.x) > 0:
				passed_at = m.match_time
		var advance := direction * (horse.position.x - start.x)
		var remaining := direction * (front.position.x - horse.position.x) if front else 0.0
		print("column side=%d with_golem=%s advance=%.3f max_lateral=%.3f front_gap=%.3f pass_sec=%.3f charge_run=%.3f" % [
			side, with_golem, advance, max_sideways, remaining, passed_at, horse.charge_run])
		_check(advance > 0 and horse.hp == horse.stats.max_hp and horse.attack_sequence == 0,
			"cavalry advances in its own simulation without manual orders or premature attacks")
		if front:
			_check(front.position.distance_to(horse.position) >= U.BODY_DIAMETER - 0.01,
				"two moving ground troops retain separate bodies")


func _singletons(side: int) -> void:
	var m := _model()
	var priest := _place(m, side, K.PRIEST, 600, 580)
	var start := priest.position
	m.step(1)
	print("solo side=%d id=%s advance=%.3f lateral=%.3f" % [side, priest.stats.id, absf(priest.position.x - start.x), priest.position.y - start.y])
	_check(priest.position == start and priest.stats.damage == 0 and priest.attack_sequence == 0,
		"unsupported priest does not attack the castle or imaginary allies")
	for kind in [K.SWORDSMAN, K.GRIFFIN]:
		m = _model()
		var unit := _place(m, side, kind, 700, 580)
		start = unit.position
		m.step(1)
		var dx := absf(unit.position.x - start.x)
		var expected := unit.stats.speed * m.rules.movement_scale
		print("solo side=%d id=%s advance=%.3f lateral=%.3f" % [side, unit.stats.id, dx, unit.position.y - start.y])
		_check(absf(dx - expected) < 0.02 and unit.position.y == start.y,
			"a lone ground/air attacker retains its normal direct advance")


func _crowd() -> M:
	var m := _model()
	# Baseline review used the original 27 kinds; its comparison depends on their order and frequency.
	var kinds := range(K.STAR_QUEEN + 1)
	for i in 60:
		for side in 2:
			# Exact mixed layout from the pre-development 7495f1a review.
			_place(m, side, kinds[i % kinds.size()], 805.0 - float(i / 6) * 40.0, 485.0 + (i % 6) * 42.0)
	return m


func _percentile(values: PackedInt64Array, percentage: float) -> int:
	if values.is_empty():
		return 0
	return values[ceili(percentage * values.size()) - 1]


func _benchmark() -> void:
	# No signal listeners, formation sampling, serialization, drawing or recruitment in this pass.
	# Timer encloses only the model step. Only steps starting with all 120 troops count.
	var p95 := PackedInt64Array()
	for trial in BENCH_TRIALS:
		var m := _crowd()
		var costs := PackedInt64Array()
		for tick in EARLY:
			var population := m.units.size()
			var start := Time.get_ticks_usec()
			m.step(DT)
			var elapsed := Time.get_ticks_usec() - start
			if population == 120:
				costs.append(elapsed)
		costs.sort()
		var tail := _percentile(costs, 0.95)
		print("perf full120 trial=%d ticks=%d median_us=%d p95_us=%d" % [trial + 1, costs.size(), _percentile(costs, 0.5), tail])
		p95.append(tail)
		_check(costs.size() > 0, "isolated full-population sample exists")
	p95.sort()
	print("perf median_of_p95_us=", _percentile(p95, 0.5))


class Metrics:
	var hit := [0, 0]
	var miss := [0, 0]
	var healed := [0.0, 0.0]
	var heal_events := [0, 0]
	var minimum_gap := INF
	var overlap_pairs := 0
	var behind := 0
	var matched_rears := 0
	var gaps := 0.0
	var blocked := 0
	var mobile_samples := 0
	var max_block_streak := 0
	var previous := {}
	var blocked_streak := {}
	var first_hit := -1.0
	var dead := [0, 0]
	var paid := [0, 0]

	func bind(m: M) -> void:
		var model_clock: WeakRef = weakref(m)
		m.attack_impact.connect(func(unit, _seq, valid):
			if valid:
				hit[unit.side] += 1
				if first_hit < 0:
					first_hit = model_clock.get_ref().match_time
			else:
				miss[unit.side] += 1)
		m.health_restored.connect(func(unit, gain):
			healed[unit.side] += gain
			heal_events[unit.side] += 1)
		m.unit_removed.connect(func(unit): dead[unit.side] += 1)
		m.recruited.connect(func(side): paid[side] += 1)
		for unit in m.units:
			previous[unit.serial] = unit.position

	func sample(m: M) -> void:
		for i in m.units.size():
			var u := m.units[i]
			for j in range(i):
				var other := m.units[j]
				if u.stats.layer == other.stats.layer:
					var gap := u.position.distance_to(other.position)
					minimum_gap = minf(minimum_gap, gap)
					overlap_pairs += int(gap < U.BODY_DIAMETER * 0.85)
			if u.stats.layer != M.Stats.GROUND:
				continue
			if u.stats.role in [M.Stats.Role.RANGED, M.Stats.Role.HEALER]:
				_measure_escort(u, m.units)
			else:
				_measure_progress(u, m)
			previous[u.serial] = u.position

	func _measure_escort(u: U, units: Array[U]) -> void:
		var nearest: U
		var best := 250.0 * 250.0
		for ally in units:
			if ally.side == u.side and ally.stats.layer == M.Stats.GROUND and ally.stats.role in [M.Stats.Role.GUARD, M.Stats.Role.MELEE]:
				var distance := ally.position.distance_squared_to(u.position)
				if distance < best:
					nearest = ally
					best = distance
		if nearest:
			var gap := (nearest.position.x - u.position.x) * (1 if u.side == 0 else -1)
			behind += int(gap >= 0)
			matched_rears += 1
			gaps += gap

	func _measure_progress(u: U, m: M) -> void:
		# A body already engaging, in reach of a legal enemy, or at the castle is allowed to stand still.
		# Otherwise measure the actual half-second displacement including sideways movement.
		var can_march := previous.has(u.serial) and not u.is_attacking()
		var reach := (u.stats.reach + 1.0) ** 2
		if can_march and u.position.distance_squared_to(m._castle_edge(1 - u.side, u.position.y)) > reach:
			for enemy in m.units:
				if enemy.side != u.side and u.stats.can_target(enemy.stats.layer) and u.position.distance_squared_to(enemy.position) <= reach:
					can_march = false
					break
		else:
			can_march = false
		if can_march:
			mobile_samples += 1
			var expected := u.stats.speed * m.rules.movement_scale * u.effects.frost_speed * SAMPLE * DT
			if u.position.distance_to(previous[u.serial]) < expected * 0.1:
				blocked += 1
				blocked_streak[u.serial] = blocked_streak.get(u.serial, 0) + 1
				max_block_streak = maxi(max_block_streak, blocked_streak[u.serial])
				return
		blocked_streak[u.serial] = 0

	func report(label: String, m: M) -> void:
		print("formation %s t=%.3f winner=%d hp=%s units=%d first_hit_sec=%.3f hit=%s miss=%s heals=%s net_hp=%s dead=%s paid=%s "
			% [label, m.match_time, m.winner, m.castle_hp, m.units.size(), first_hit, hit, miss, heal_events, healed, dead, paid],
			"rear_behind=%d/%d mean_gap=%.3f min_same_layer_gap=%.4f overlaps_lt_85pct=%d blocked=%d/%d max_stall_sec=%.2f" %
			[behind, matched_rears, gaps / maxi(1, matched_rears), minimum_gap, overlap_pairs, blocked, mobile_samples, max_block_streak * SAMPLE * DT])


func _reinforce(m: M, tick: int) -> void:
	var rotation := [
		[K.SWORDSMAN, K.ARCHER, K.KNIGHT], [K.MAGIC_SWORDSMAN, K.MAGE, K.GOLEM], [K.TEMPLAR, K.SKY_WARRIOR, K.FROST_GIANT],
	]
	for side in 2:
		var q := m.begin_question(side)
		if not _check(not q.is_empty() and m.answer_question(side, q.token, q.correct) == &"correct", "a live reinforcement turn rewards a real answer"):
			continue
		var slot := ((tick - EARLY) / 240) % 3
		var kind: int = rotation[m.ages[side]][slot]
		var balance := m.crystals[side]
		var occupied := m.population_used(side)
		var old_cooldown := m.cooldown_left(side, kind)
		var allowed := m.can_summon(side, kind)
		var success := m.summon(side, kind)
		_check(success == allowed and m.crystals[side] == balance - (m.unit_types[kind].cost if success else 0)
			and m.population_used(side) == occupied + int(success)
			and (m.cooldown_left(side, kind) > 0 if success else m.cooldown_left(side, kind) == old_cooldown),
			"reinforcement observes the ordinary population, price, current-age and cooldown gates")


func _full_match(reinforce: bool) -> void:
	var m := _crowd()
	var counts := Metrics.new()
	counts.bind(m)
	var label := "reinforced" if reinforce else "fixed"
	_check(m.population_used(0) == 60 and m.population_used(1) == 60, "both initial mixed formations use 60 population")
	for tick in HORIZON:
		if reinforce and tick >= EARLY and (tick - EARLY) % 240 == 0:
			_reinforce(m, tick)
		m.step(DT)
		if tick % SAMPLE == SAMPLE - 1:
			counts.sample(m)
		if tick == EARLY - 1:
			counts.report(label + "@6s", m)
			_check(counts.hit[0] > 0 and counts.hit[1] > 0 and counts.matched_rears > 0 and counts.mobile_samples > 0,
				"both armies attack and early samples include real escorts and moving ground troops")
		if m.winner >= 0:
			break
	counts.report(label + "@end", m)
	_check(m.units.all(func(u: U): return u.hp > 0 and u.position.is_finite() and u.position == u.position.clamp(U.FIELD_MIN, U.FIELD_MAX)),
		"the final roster contains only living, bounded and finite units")
	_check(not reinforce or (counts.paid[0] > 0 and counts.paid[1] > 0), "actual reinforcements joined both armies")
