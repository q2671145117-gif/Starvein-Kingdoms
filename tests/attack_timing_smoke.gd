extends "res://tests/smoke.gd"
## Frame zero is the physics step which starts the swing, with a full attack cycle remaining.
const Sim := preload("res://scripts/combat/simulation.gd")
const Figures := preload("res://scripts/combat/battle_figures.gd")
const U := Sim.Unit
const K := Sim.Stats.Kind
const DT := 1.0 / 60.0


func _run() -> void:
	_test_contact_and_poses()
	_test_fractional_hit_boundary()
	_test_sustained_output()
	_test_frost()
	_test_custom_timing()
	var blue_start := _test_receding_archer(Sim.BLUE)
	var red_start := _test_receding_archer(Sim.RED)
	_check(blue_start == red_start, "mirrored chases start on the same physics step")
	for side in [Sim.BLUE, Sim.RED]:
		_test_turn_during_chase(side)
		_test_retreat_at_field_edge(side)
	_test_misses()
	_test_attack_deaths()
	_test_match_lifecycle()
	_test_castle_target()
	_test_spring_settlement()
	_test_roster_actions()
	_finish()


func _battle(preparation := 0.0) -> Sim:
	var rules := Sim.Rules.new()
	rules.preparation_seconds = preparation
	rules.spring_enabled = false
	rules.castle_defense_enabled = false
	return Sim.new(rules)


func _place(m: Sim, side: int, kind: int, x: float) -> U:
	var stats := m.unit_types[kind].duplicate() as Sim.Stats
	var unit := U.new(m.units.size(), side, kind, stats, Vector2(x, 600))
	m.units.append(unit)
	return unit


func _dummy(m: Sim, side: int, x: float) -> U:
	var target := _place(m, side, K.ARCHER, x)
	target.stats.max_hp = 1000
	target.hp = 1000
	target.stats.speed = 0.0
	target.cooldown = 999.0
	return target


func _test_contact_and_poses() -> void:
	var m := _battle()
	var blue := _place(m, Sim.BLUE, K.SWORDSMAN, 900)
	var red := _place(m, Sim.RED, K.SWORDSMAN, 940)
	var started: Array = []
	var impacts: Array = []
	var finished: Array = []
	var swings: Array[int] = []
	m.attack_started.connect(func(u, seq): started.append([u.side, seq]))
	m.attack_impact.connect(func(u, seq, hit): impacts.append([u.side, seq, hit]))
	m.attack_finished.connect(func(u, seq, cancelled): finished.append([u.side, seq, cancelled]))
	m.attacked.connect(func(side, _kind, _origin, _target): swings.append(side))
	var blue_question := m.begin_question(Sim.BLUE)
	var red_question := m.begin_question(Sim.RED)
	var keyframes := {0: 0.0, 6: 1.0, 12: 2.0, 16: 3.0, 17: 3.5, 18: 4.0, 19: 4.0 + 1.0 / 6.0, 24: 5.0, 33: 6.0, 39: 7.0}
	for frame in 79:
		m.step(DT)
		if keyframes.has(frame):
			var pose := Figures.sword_pose_for(blue)
			_check(is_equal_approx(pose, keyframes[frame]) and is_equal_approx(Figures.sword_pose_for(red), pose)
				and blue.facing == 1 and red.facing == -1, "both facing directions sample the expected sword pose on step %d" % frame)
		match frame:
			0:
				_check(started == [[0,1],[1,1]] and impacts.is_empty() and blue.hp == 30 and red.hp == 30
					and blue.attack_phase == U.AttackPhase.WINDUP and blue.attack_result == U.AttackResult.PENDING
					and is_equal_approx(blue.attack_cycle, 1.0) and is_zero_approx(blue.attack_progress()), "raising the sword starts one full cycle without damage")
			17:
				_check(blue.hp == 30 and red.hp == 30 and swings.is_empty() and impacts.is_empty(), "no damage or impact effect through step 17")
				_check(m.answer_question(Sim.BLUE, blue_question.token, blue_question.correct) == &"correct"
					and m.answer_question(Sim.RED, red_question.token, red_question.correct) == &"correct" and m.crystals == [5,5],
					"both sides can answer independently during an active swing")
				_check_pause(m, blue, red)
			18:
				_check(blue.hp == 22 and red.hp == 22 and impacts == [[0,1,true],[1,1,true]] and swings == [0,1]
					and blue.attack_phase == U.AttackPhase.FOLLOW_THROUGH and blue.attack_result == U.AttackResult.HIT,
					"the fifth pose and both eight-damage impacts coincide at step 18")
			19:
				_check(blue.hp == 22 and red.hp == 22 and swings.size() == 2 and impacts.size() == 2, "step 19 cannot repeat the hit")
				_check_pause(m, blue, red)
			39:
				_check(blue.attack_phase == U.AttackPhase.RECOVERY and red.attack_phase == U.AttackPhase.RECOVERY, "both recover at 0.65 seconds")
			60:
				_check(finished == [[0,1,false],[1,1,false]] and started == [[0,1],[1,1],[0,2],[1,2]], "cycle completion and the next allowed start share a step")
			77:
				_check(blue.hp == 22 and red.hp == 22 and impacts.size() == 2, "second windup retains HP through step 77")
			78:
				_check(blue.hp == 14 and red.hp == 14 and impacts.slice(2) == [[0,2,true],[1,2,true]] and swings.size() == 4,
					"second simultaneous impact lands exactly one second after the first")


func _check_pause(m: Sim, attacker: U, target: U) -> void:
	var phase := attacker.attack_phase
	var position := attacker.position
	var progress := attacker.attack_progress()
	var pose := Figures.sword_pose_for(attacker)
	var health := target.hp
	m.paused = true
	m.step(5)
	_check(attacker.attack_phase == phase and attacker.position == position and attacker.attack_progress() == progress
		and Figures.sword_pose_for(attacker) == pose and target.hp == health, "pause freezes both the live pose and the model in phase %d" % phase)
	m.paused = false


func _test_fractional_hit_boundary() -> void:
	var m := _battle()
	var sword := _place(m, Sim.BLUE, K.SWORDSMAN, 900)
	var target := _dummy(m, Sim.RED, 940)
	m.step(DT)
	m.step(0.30 - 0.000002)
	_check(target.hp == 1000 and Figures.sword_pose_for(sword) < 4.0,
		"a partial physics step just before impact cannot prematurely select the fifth sprite frame")
	m.step(0.000002)
	_check(target.hp == 992 and Figures.sword_pose_for(sword) == 4.0,
		"the remaining fraction of the step selects the fifth frame and applies damage together")


func _test_sustained_output() -> void:
	for timed in [false, true]:
		var m := _battle()
		var sword := _place(m, Sim.BLUE, K.SWORDSMAN, 900)
		var target := _dummy(m, Sim.RED, 940)
		if not timed:
			sword.stats.attack_timing = null # The old instant-attack path on an isolated copy.
		var hit_steps: Array[int] = []
		var expected: Array[int] = []
		for frame in 3600:
			var before := target.hp
			m.step(DT)
			if target.hp != before:
				hit_steps.append(frame)
		for cycle in 60:
			expected.append(cycle * 60 + (18 if timed else 0))
		_check(hit_steps == expected and target.hp == 520,
			"60 complete cycles deliver exactly 480 damage at every expected impact, timing=%s" % timed)


func _test_frost() -> void:
	var m := _battle()
	var sword := _place(m, Sim.BLUE, K.SWORDSMAN, 900)
	var target := _dummy(m, Sim.RED, 940)
	m.step(DT)
	m.step(6 * DT)
	# Effects expire before movement clocks advance. Exactly twelve ticks use the doubled interval.
	sword.effects.chill(12.5 * DT, 0.75, 2.0)
	m.step(12 * DT)
	_check(is_equal_approx(sword.attack_progress(), 0.20) and target.hp == 1000 and sword.effects.frost_interval == 2,
		"frost applied mid-windup slows the single sword clock and delays the pose")
	m.step(5 * DT)
	_check(sword.effects.frost_interval == 1 and target.hp == 1000 and Figures.sword_pose_for(sword) < 4, "thaw restores normal attack speed without skipping the remaining windup")
	m.step(DT)
	_check(target.hp == 992 and is_equal_approx(Figures.sword_pose_for(sword), 4.0), "post-thaw fifth pose still coincides with the delayed hit")
	m.step(59 * DT)
	_check(target.hp == 992, "post-thaw cycle has no early strike")
	m.step(DT)
	_check(target.hp == 984, "normal one-second hit spacing resumes")


func _test_custom_timing() -> void:
	var m := _battle()
	var sword := _place(m, Sim.BLUE, K.SWORDSMAN, 900)
	var target := _dummy(m, Sim.RED, 940)
	var timing := sword.stats.attack_timing.duplicate() as Sim.Stats.AttackTiming
	sword.stats.attack_timing = timing
	timing.hit_ratio = 0.4
	timing.follow_through_end_ratio = 0.8
	timing.move_during_swing = true
	m.step(DT)
	var start := sword.position
	target.position.x += 8
	m.step(23 * DT)
	_check(sword.position.x > start.x and target.hp == 1000 and Figures.sword_pose_for(sword) < 4,
		"a mobile profile can follow its original target while its later hit point is pending")
	m.step(DT)
	_check(target.hp == 992 and Figures.sword_pose_for(sword) == 4.0 and sword.attack_phase == U.AttackPhase.FOLLOW_THROUGH,
		"the same fifth sprite frame lands on the profile's actual hit point")
	m.step(24 * DT)
	_check(sword.attack_phase == U.AttackPhase.RECOVERY and Figures.sword_pose_for(sword) == 7.0,
		"the configured follow-through ends at its own boundary")
	timing.hit_ratio = 0.9
	_check(timing.follow_through_end_ratio > timing.hit_ratio, "moving the hit point beyond an old pose boundary keeps the clip ordered")


func _test_receding_archer(side: int) -> int:
	var m := _battle()
	var direction := 1 if side == Sim.BLUE else -1
	var sword := _place(m, side, K.SWORDSMAN, 960)
	var bow := _place(m, 1 - side, K.ARCHER, 960 + 48 * direction)
	bow.cooldown = 2.0 # Keep the target retreating throughout the approach.
	var first_bow_x := bow.position.x
	m.step(DT)
	var gap := sword.position.distance_to(bow.position)
	_check(gap <= sword.stats.reach + 0.5 and (bow.position.x - first_bow_x) * direction > 0
		and sword.attack_sequence == 0, "a foe already in range but retreating too fast for this swing is pursued")
	var steps := 1
	while steps < 30 and not sword.is_attacking():
		m.step(DT)
		steps += 1
	_check(sword.attack_phase == U.AttackPhase.WINDUP and sword.attack_sequence == 1 and steps > 1
		and sword.position.distance_to(bow.position) < gap and bow.hp == bow.stats.max_hp,
		"the sword closes the gap and commits within half a second while the archer keeps retreating")
	m.step(17 * DT)
	_check(bow.hp == bow.stats.max_hp and sword.attack_result == U.AttackResult.PENDING,
		"pursuing a moving target still requires the whole windup")
	m.step(DT)
	_check(bow.hp == bow.stats.max_hp - 8 and sword.attack_result == U.AttackResult.HIT,
		"the first swing against the retreating archer connects once at the normal impact step")
	return steps


func _test_turn_during_chase(side: int) -> void:
	var m := _battle()
	var direction := 1 if side == Sim.BLUE else -1
	var sword := _place(m, side, K.SWORDSMAN, 960)
	var bow := _place(m, 1 - side, K.ARCHER, 960 + 48 * direction)
	bow.cooldown = 2.0
	m.step(DT)
	var retreat_x := bow.position.x
	# The archer retreats from the nearer ally on its opposite flank, reversing its velocity.
	var flank := _dummy(m, side, retreat_x + 40 * direction)
	m.step(DT)
	_check((bow.position.x - retreat_x) * direction < 0 and sword.attack_phase == U.AttackPhase.WINDUP
		and is_zero_approx(sword.attack_progress()), "a sudden reversal is evaluated immediately on either side")
	m.units.erase(flank)
	m.step(18 * DT)
	_check(sword.position.distance_to(bow.position) > sword.stats.reach + 0.5 and bow.hp == bow.stats.max_hp
		and sword.attack_result == U.AttackResult.MISS, "a renewed retreat after commitment still makes the locked attack miss")


func _test_retreat_at_field_edge(side: int) -> void:
	var m := _battle()
	var direction := 1 if side == Sim.BLUE else -1
	var edge := U.FIELD_MAX.x if side == Sim.BLUE else U.FIELD_MIN.x
	var sword := _place(m, side, K.SWORDSMAN, edge - 49 * direction)
	var bow := _place(m, 1 - side, K.ARCHER, edge - direction)
	bow.cooldown = 2.0
	m.step(DT)
	_check(sword.attack_phase == U.AttackPhase.WINDUP, "the edge prevents a nearby archer escaping beyond reach")
	m.step(17 * DT)
	_check(bow.position.x == edge and bow.hp == bow.stats.max_hp, "the archer has reached the boundary before impact")
	# An actual enemy attack kills the swordsman on the last step before its scheduled hit.
	sword.hp = 1
	# A charged independent piercing shot can arrive between the last two physics samples.
	var sharpshooter := _place(m, 1 - side, K.SHARPSHOOTER, sword.position.x - direction * 95)
	sharpshooter.cooldown = 99.0
	sharpshooter.skill_left = 0
	m.step(DT * 0.5)
	m.step(2 * DT)
	_check(not m.units.has(sword) and sword.hp == 0 and sword.attack_phase == U.AttackPhase.IDLE
		and bow.hp == bow.stats.max_hp, "death after an accepted approach cancels the pending hit on both teams")


func _test_misses() -> void:
	for reason in ["out and back", "removed", "killed"]:
		var m := _battle()
		var sword := _place(m, Sim.BLUE, K.SWORDSMAN, 900)
		var target := _dummy(m, Sim.RED, 940)
		var impacts: Array = []
		var strikes: Array = []
		m.attack_impact.connect(func(u, seq, hit): impacts.append([u.side, seq, hit]))
		m.attacked.connect(func(_side, kind, _from, _to):
			if kind == K.SWORDSMAN: strikes.append(kind))
		m.step(DT)
		var alternate := _dummy(m, Sim.RED, 900)
		alternate.position.y += 47 # In sword range, outside the independent archer's piercing line.
		var origin := sword.position
		match reason:
			"out and back":
				target.position.x = 970
				m.step(DT)
				target.position.x = 940
			"removed":
				m.units.erase(target)
				m.step(DT)
			"killed":
				target.hp = 1
				# A ready independent piercing shot kills on this specific windup tick.
				var sharpshooter := _place(m, Sim.BLUE, K.SHARPSHOOTER, 1110)
				sharpshooter.cooldown = 999
				sharpshooter.skill_left = 0
				m.step(DT)
				_check(not m.units.has(target) and target.hp == 0, "the original target died during windup")
		var prior_hp := target.hp
		m.step(17 * DT)
		_check(impacts == [[0,1,false]] and strikes.is_empty() and target.hp == prior_hp and alternate.hp == 1000
			and sword.attack_result == U.AttackResult.MISS and is_equal_approx(Figures.sword_pose_for(sword), 4.0),
			"the locked target %s causes a full swing without transfer, damage or a hit effect" % reason)
		m.step(20 * DT)
		_check(sword.position == origin and sword.attack_phase == U.AttackPhase.FOLLOW_THROUGH
			and Figures.sword_pose_for(sword) > 6.0, "a missed swing completes its follow-through: %s" % reason)
		m.step(21 * DT)
		_check(sword.attack_sequence == 1 and strikes.is_empty(), "a miss cannot buy an early second attack: %s" % reason)
		m.step(DT)
		_check(sword.attack_sequence == 2 and strikes.is_empty(), "only the next normal cycle can select another target: %s" % reason)

	var m := _battle()
	var sword := _place(m, Sim.BLUE, K.SWORDSMAN, 900)
	var target := _dummy(m, Sim.RED, 940)
	m.step(DT)
	var origin := sword.position
	target.position.x = 1100
	m.step(38 * DT)
	_check(sword.position == origin, "windup and follow-through hold only the sword's voluntary movement")
	m.step(2 * DT)
	_check(sword.attack_phase == U.AttackPhase.RECOVERY and sword.position.x > origin.x, "the sword can pursue again after 0.65 seconds")


func _test_attack_deaths() -> void:
	var m := _battle()
	var sword := _place(m, Sim.BLUE, K.SWORDSMAN, 900)
	var target := _dummy(m, Sim.RED, 940)
	sword.hp = 1
	var finished: Array = []
	var impacts: Array = []
	m.attack_finished.connect(func(u, seq, cancelled): finished.append([u.side, seq, cancelled]))
	m.attack_impact.connect(func(u, seq, hit): impacts.append([u.side, seq, hit]))
	m.step(DT)
	var sharpshooter := _place(m, Sim.RED, K.SHARPSHOOTER, 1080)
	sharpshooter.cooldown = 999
	sharpshooter.skill_left = 0
	m.step(DT)
	m.step(60 * DT)
	_check(not m.units.has(sword) and sword.attack_phase == U.AttackPhase.IDLE and finished == [[0,1,true]]
		and impacts.is_empty() and target.hp == 1000, "a killed attacker cancels its unspent hit once")
	for reverse in [false, true]:
		m = _battle()
		var blue := _place(m, Sim.BLUE, K.SWORDSMAN, 900)
		var red := _place(m, Sim.RED, K.SWORDSMAN, 940)
		if reverse:
			m.units.reverse()
		blue.hp = 8
		red.hp = 8
		m.step(19 * DT)
		_check(m.units.is_empty() and blue.hp == 0 and red.hp == 0, "lethal impacts can trade in either iteration order")


func _test_match_lifecycle() -> void:
	var m := _battle(30)
	var sword := _place(m, Sim.BLUE, K.SWORDSMAN, 900)
	var target := _dummy(m, Sim.RED, 940)
	var ends: Array = []
	m.attack_finished.connect(func(u, seq, cancelled):
		if u.kind == K.SWORDSMAN:
			ends.append([u.side, seq, cancelled]))
	m.step(30)
	_check(sword.attack_phase == U.AttackPhase.IDLE and target.hp == 1000, "even enemies already within reach cannot attack through preparation")
	m.step(DT)
	m.step(17 * DT)
	m.reset()
	_check(m.units.is_empty() and m.castle_hp == [300,300] and m.preparation_left == 30 and target.hp == 1000
		and sword.attack_phase == U.AttackPhase.IDLE and ends == [[0,1,true]], "restart immediately restores the initial state and cancels the pending sword once")
	m.step(2)
	_check(roundi(m.preparation_left / DT) == 28 * 60 and target.hp == 1000 and ends == [[0,1,true]],
		"two seconds after restart the new preparation clock advances and the removed attack remains cancelled")
	m.preparation_left = 0
	m.castle_hp[Sim.BLUE] = 1
	var raider := _place(m, Sim.RED, K.KNIGHT, 230)
	raider.stats.acquisition_radius = 50
	if not raider.stats.attack_timing:
		raider.cooldown = 2 * DT
	if raider.stats.attack_timing:
		m.step(DT)
		m.step(_windup_seconds(m, raider) - 2 * DT)
	sword = _place(m, Sim.BLUE, K.SWORDSMAN, 900)
	target = _dummy(m, Sim.RED, 940)
	m.step(DT)
	m.step(DT)
	m.step(3)
	_check(m.winner == Sim.RED and target.hp == 1000 and sword.attack_phase == U.AttackPhase.IDLE and ends == [[0,1,true],[0,1,true]],
		"actual defeat cancels the new match's swing; no damage can arrive after the result")


func _test_castle_target() -> void:
	var m := _battle()
	var sword := _place(m, Sim.BLUE, K.SWORDSMAN, 1660)
	m.step(DT)
	var closer := _dummy(m, Sim.RED, 1622)
	m.step(17 * DT)
	_check(m.castle_hp == [300,300], "a sword attacking a castle waits for its hit point")
	m.step(DT)
	_check(m.castle_hp == [300,292] and closer.hp == 1000 and sword.attack_result == U.AttackResult.HIT,
		"a new enemy inside reach cannot intercept the swing locked to the gate")


func _test_spring_settlement() -> void:
	var rules := Sim.Rules.new()
	rules.preparation_seconds = 0
	rules.growth_experience = 0
	rules.castle_defense_enabled = false
	var m := Sim.new(rules)
	var center := Sim.Starwell.CENTER.x
	var defender := _dummy(m, Sim.BLUE, center)
	defender.hp = 8
	m.step(3)
	_place(m, Sim.RED, K.SWORDSMAN, center + 40)
	m.step(18 * DT) # Start and seventeen windup steps.
	_check(m.well.owner == Sim.BLUE and m.well.contested and defender.hp == 8,
		"a live occupant still contests the spring through the last step before impact")
	m.step(DT)
	_check(defender.hp == 0 and not m.well.contested and m.well.challenger == Sim.RED,
		"the actual sword hit removes the occupant before that same tick polls the spring")

	m.reset()
	_dummy(m, Sim.BLUE, center)
	m.step(3)
	m.units.clear() # Owned, empty spring continues its existing payout cycle.
	m.castle_hp[Sim.BLUE] = 8
	_place(m, Sim.RED, K.SWORDSMAN, 250)
	m.step(18 * DT)
	_check(m.winner == -1 and m.castle_hp[Sim.BLUE] == 8, "the gate survives the entire windup")
	m.well.income_elapsed = rules.spring_income_seconds - 0.01
	var balance := m.crystals.duplicate()
	var xp := m.experience.duplicate()
	m.step(DT)
	m.step(20)
	_check(m.winner == Sim.RED and m.castle_hp[Sim.BLUE] == 0 and m.crystals == balance and m.experience == xp,
		"victory on the actual hit step suppresses the due spring payout, even after more time passes")


func _test_roster_actions() -> void:
	var roster := _battle().unit_types.filter(func(stats): return stats.recruitable)
	_check(roster.size() == 28, "all three eras have their 28 combat-ready units")
	for kind in roster.size():
		if kind == K.SWORDSMAN:
			_check(roster[kind].attack_timing != null, "the swordsman retains its original attack timing")
			continue
		var m := _battle()
		var unit := _place(m, Sim.BLUE, kind, 900)
		# Only ordinary actions are being sampled. Independent area spells have their own fixtures.
		unit.effects.breath_left = 30
		unit.effects.storm_left = 30
		var healer := unit.stats.role == Sim.Stats.Role.HEALER
		var patient := _dummy(m, Sim.BLUE if healer else Sim.RED, 940)
		if healer:
			patient.hp = 1
			unit.cooldown = 0 # Exercise the ready action after the ordinary healer's initial cooldown.
		var actions: Array = []
		m.attacked.connect(func(_side, action_kind, _origin, _target): actions.append(action_kind))
		m.step(DT)
		if unit.stats.attack_timing:
			_check(unit.attack_phase == U.AttackPhase.WINDUP and actions.is_empty()
				and patient.hp == (1 if healer else 1000), "%s starts before its ordinary attack or heal lands" % unit.stats.id)
			m.step(_windup_seconds(m, unit))
			if kind == K.WUJI_SWORD_IMMORTAL:
				if not _check(patient.hp == 1000 and actions.is_empty() and m.sword_flight.shots.size() == 1,
						"the sword immortal releases a projectile at its authored pose before ordinary damage"):
					continue
				m.step(m.sword_flight.shots[0].duration)
		else:
			_check(unit.attack_phase == U.AttackPhase.IDLE, "%s uses its unconfigured immediate action" % unit.stats.id)
		var effective := patient.hp == 1 + unit.stats.heal_amount if healer else patient.hp < 1000
		_check(actions == [kind] and effective, "%s resolves one effective ordinary action with its original signal" % unit.stats.id)
