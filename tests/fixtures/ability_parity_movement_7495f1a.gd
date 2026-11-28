extends "res://scripts/combat/simulation.gd"
## The stage-four replay fixes only locomotion to Git 7495f1a. Everything after
## movement, including contacts, target validity, skill clocks, damage, healing,
## deaths, income and the ordered signals, runs through the current BattleModel.


func _support_step(unit: Unit, patient: Unit, allies: Array, delta: float) -> Vector2:
	if patient:
		return unit.intended_step(patient.position, unit.stats.reach * 0.74, 0.0, delta, rules.movement_scale)
	var forward := 1 if unit.side == BLUE else -1
	var front: Unit = null
	for ally: Unit in allies:
		if ally.stats.role != Stats.Role.HEALER and (not front or forward * (ally.position.x - front.position.x) > 0):
			front = ally
	var goal := unit.position
	if front:
		goal = front.position - Vector2(forward * unit.stats.escort_gap, 0)
	return unit.intended_step(goal, Unit.BODY_DIAMETER * 0.6, 0.0, delta, rules.movement_scale)


func _combat_step(unit: Unit, target: Unit, allies: Array, _screens: Array, delta: float) -> Vector2:
	# Stage 4B's caller offers fast units a detour only after prior blocked movement.
	# Forget its last proposal here so the old motion is applied without steering.
	unit.flank_expected_x = NAN
	unit.flank_side = 0
	unit.flank_blocked_time = 0.0
	var goal := target.position if target else _castle_edge(1 - unit.side, unit.position.y)
	# The queen travels with the nearest wounded ally or frontline while no foe is in casting range.
	if unit.stats.support_radius > 0 and (not target or unit.position.distance_to(goal) > unit.stats.reach):
		var companion := Magic.escort_target(unit, allies)
		if companion:
			var forward := 1 if unit.side == BLUE else -1
			var escort := companion.position - Vector2(forward * unit.stats.escort_gap * 0.75, 0)
			return unit.intended_step(escort, 10.0, 0.0, delta, rules.movement_scale)
	var stop_distance := unit.stats.reach - 2.0
	var timing := unit.stats.attack_timing
	if timing and timing.anticipate_retreat and target and target.voluntary_velocity.dot(goal - unit.position) > 0.0:
		# Close to body contact against a retreating target. Movement still aims at its actual position.
		stop_distance = minf(stop_distance, Unit.BODY_DIAMETER)
	var next := unit.intended_step(goal, stop_distance, unit.stats.retreat_range if target else 0.0, delta, rules.movement_scale)
	if unit.stats.role != Stats.Role.RANGED or (timing and not timing.move_during_swing and unit.attack_phase in [Unit.AttackPhase.WINDUP, Unit.AttackPhase.FOLLOW_THROUGH]):
		return next
	# March behind a nearby shield. Stop holding formation if the escort is across the field.
	var guard: Unit = null
	var shortest := pow(unit.stats.reach * 1.6, 2.0)
	for ally: Unit in allies:
		var queen_front := unit.stats.support_radius > 0 and Magic.is_frontliner(ally, unit)
		if ally.stats.role == Stats.Role.GUARD or queen_front:
			var distance := unit.position.distance_squared_to(ally.position)
			if distance < shortest:
				guard = ally
				shortest = distance
	if guard:
		var forward := 1 if unit.side == BLUE else -1
		var cover_x := guard.position.x - forward * unit.stats.escort_gap
		if forward * (next.x - cover_x) > 0:
			next.x = move_toward(unit.position.x, cover_x, unit.stats.speed * rules.movement_scale * unit.effects.frost_speed * delta)
	return next.clamp(Unit.FIELD_MIN, Unit.FIELD_MAX)
