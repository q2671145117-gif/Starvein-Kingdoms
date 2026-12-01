extends "res://tests/smoke.gd"
## -- --batch=A (B, C or D) runs only that recruitment batch. Default exercises all combat-ready profiles.
const Sim := preload("res://scripts/combat/simulation.gd")
const Animator := preload("res://scripts/visuals/unit_animation.gd")
const U := Sim.Unit
const K := Sim.Stats.Kind
const DT := 1.0 / 60.0
const CYCLES := 8
const BATCHES := {
	"A": [K.SWORDSMAN, K.KNIGHT, K.SPEARMAN, K.CAPTAIN],
	"B": [K.ARCHER, K.LIGHT_CAVALRY, K.CROSSBOWMAN, K.CATAPULT, K.SHARPSHOOTER],
	"C": [K.MAGE, K.PRIEST, K.GOLEM, K.MAGIC_SWORDSMAN, K.FROST_MAGE, K.GRIFFIN, K.FIRE_SPIRIT, K.ARCHMAGE, K.ELF_QUEEN],
	"D": [K.TEMPLAR, K.FROST_GIANT, K.WYVERN, K.SKY_WARRIOR, K.THUNDER_GIANT, K.PHOENIX, K.STAR_CANNON, K.DRAGON_KING, K.STAR_QUEEN, K.WUJI_SWORD_IMMORTAL],
}


func _run() -> void:
	var batch := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--batch="):
			batch = arg.trim_prefix("--batch=").to_upper()
	if not batch.is_empty() and not _check(BATCHES.has(batch), "recognized batch " + batch):
		_finish()
		return
	var roster := _battle()
	var covered := {}
	for key: String in BATCHES:
		for kind: int in BATCHES[key]:
			covered[kind] = true
	var playable := roster.unit_types.filter(func(stats): return stats.recruitable)
	_check(covered.size() == 28 and covered.size() == playable.size()
			and covered.keys().all(func(kind): return roster.unit_types[kind].recruitable),
			"batch membership covers all 28 combat-ready profiles")
	for key: String in BATCHES:
		if not batch.is_empty() and key != batch:
			continue
		print("Checking ordinary attack clocks for batch ", key)
		for kind: int in BATCHES[key]:
			var stats: Sim.Stats = roster.unit_types[kind]
			if not _check(stats.attack_timing != null, "%s has an explicit ordinary attack clock" % stats.id):
				continue
			var blue_trace := _test_cycles(kind, Sim.BLUE)
			var red_trace := _test_cycles(kind, Sim.RED)
			_check(not blue_trace.is_empty() and blue_trace == red_trace, "%s mirrors the complete release trace" % stats.id)
			_test_lost_target(kind)
		if not BATCHES[key].all(func(k: int) -> bool: return roster.unit_types[k].attack_timing != null):
			continue
		match key:
			"A":
				_test_lifecycle(K.KNIGHT)
				_test_range_policy(K.KNIGHT, false)
			"B":
				_test_range_policy(K.ARCHER, true)
				_test_independent_skill(K.SHARPSHOOTER)
				_test_charge(K.LIGHT_CAVALRY)
				_test_castle_and_air(K.CATAPULT)
			"C":
				_test_range_policy(K.PRIEST, true)
				_test_full_patient()
				_test_independent_skill(K.ARCHMAGE)
			"D":
				_test_charge(K.WYVERN)
				_test_independent_skill(K.DRAGON_KING)
				_test_castle_and_air(K.STAR_CANNON)
				_test_air_priority()
	_finish()


func _battle() -> Sim:
	var rules := Sim.Rules.new()
	rules.preparation_seconds = 0.0
	rules.castle_defense_enabled = false
	return Sim.new(rules)


func _place(m: Sim, kind: int, side: int, pos: Vector2) -> U:
	var unit := U.new(m.units.size(), side, kind, m.unit_types[kind], pos)
	m.units.append(unit)
	return unit


## Remove passive/periodic damage sources from an ordinary-attack measurement. No .tres is modified.
func _fixture(m: Sim, kind: int, side: int) -> Array[U]:
	var actor := _place(m, kind, side, Vector2(960, 600))
	var s := actor.stats
	var direction := 1.0 if side == Sim.BLUE else -1.0
	var offset := maxf(U.BODY_DIAMETER + 1.0, 0.82 * s.reach)
	var target_side := side if s.role == Sim.Stats.Role.HEALER else 1 - side
	var target := _dummy(m, target_side, actor.position + Vector2(direction * offset, 0))
	actor.skill_left = 2000.0
	actor.effects.breath_left = 2000.0
	actor.effects.judgment_left = 2000.0
	if actor.sword_art:
		actor.sword_art.cooldown_left = 2000.0 # Measure ordinary swords independently of the formation.
	return [actor, target]


func _dummy(m: Sim, side: int, pos: Vector2) -> U:
	var target := _place(m, K.ARCHER, side, pos)
	target.stats = target.stats.duplicate() as Sim.Stats
	target.stats.speed = 0.0
	target.stats.damage = 0
	target.stats.max_hp = 10000
	target.hp = 5000.0
	target.cooldown = 2000.0
	return target


func _steps(seconds: float) -> int:
	return ceili(seconds * 60.0 - 0.000001)


func _test_cycles(kind: int, side: int) -> Array[int]:
	var m := _battle()
	var pair := _fixture(m, kind, side)
	var actor := pair[0]
	var target := pair[1]
	var profile := Animator.profile_for(actor.stats.id)
	var timing := actor.stats.attack_timing
	var is_healer := actor.stats.role == Sim.Stats.Role.HEALER
	var time := [0]
	var starts: Array[int] = []
	var hits: Array[int] = []
	var misses: Array[int] = []
	var ordinary_events: Array[int] = []
	m.attack_started.connect(func(unit: U, _seq: int):
		if unit == actor: starts.append(time[0]))
	m.attack_impact.connect(func(unit: U, _seq: int, hit: bool):
		if unit == actor:
			if hit: hits.append(time[0])
			else: misses.append(time[0]))
	m.attacked.connect(func(team: int, type: int, _from: Vector2, _to: Vector2):
		if team == side and type == kind: ordinary_events.append(time[0]))
	var cycle := actor.stats.interval * (1.0 if is_healer else m.rules.attack_interval_scale)
	# A priest winds up inside its original first heal interval; later starts use the full cycle.
	var warmup := _steps(cycle * (1.0 - actor.stats.attack_timing.hit_ratio)) - 1 if is_healer else 0
	var first_release := warmup + _steps(cycle * actor.stats.attack_timing.hit_ratio)
	# The fixture holds this target still. An ordinary spirit sword has a real flight after the release pose.
	var flight_steps := 0
	if actor.sword_art:
		var distance := actor.visual_position().distance_to(target.visual_position())
		flight_steps = _steps(maxf(0.12, distance / actor.stats.sword_speed))
	var first_hit := first_release + flight_steps
	var expected_starts: Array[int] = []
	var expected_hits: Array[int] = []
	for i in CYCLES:
		expected_starts.append(warmup + i * _steps(cycle))
		expected_hits.append(first_hit + i * _steps(cycle))
	var label := "%s team %d" % [actor.stats.id, side]
	var hp := target.hp
	_check(profile.resource_path == "res://resources/visuals/units/%s.tres" % actor.stats.id
		and profile.unit_id == actor.stats.id and profile.has_valid_poses(), label + ": an explicit visual resource owns valid key poses")
	_check(is_equal_approx(Animator.frame_for(profile, &"attack", 0, timing.hit_ratio, timing.hit_ratio,
		timing.follow_through_end_ratio, true), profile.hit_pose), label + ": exact continuous impact maps to this resource's own hit pose")
	if is_healer:
		# With the production .30 hit ratio both parts of the original 1.50 s wait are integral ticks.
		_check(first_hit + 1 == 90 and first_hit + 1 == _steps(cycle), label + ": first real heal lands on birth-to-heal step 90")
	var direct_effect := actor.stats.heal_amount if is_healer else -actor.stats.damage
	for frame in range(expected_hits.back() + 2):
		time[0] = frame
		m.step(DT)
		if frame == warmup:
			_check(is_equal_approx(actor.attack_cycle, cycle) and actor.attack_phase == U.AttackPhase.WINDUP and target.hp == hp,
				label + ": actual production cycle starts without a free hit or heal")
		if frame == warmup + _steps(cycle * timing.follow_through_end_ratio):
			var recovered := Animator.frame_for(profile, &"attack", 0, actor.attack_progress(), timing.hit_ratio, timing.follow_through_end_ratio, true)
			_check(actor.attack_phase == U.AttackPhase.RECOVERY and is_equal_approx(recovered, profile.pose_times.size() - 1),
				label + ": recovery ends the swing on its final pose")
		if frame in [first_release - 1, first_release]:
			var pose := Animator.frame_for(profile, &"attack", 0, actor.attack_progress(), timing.hit_ratio, timing.follow_through_end_ratio, true)
			var synchronized := pose < profile.hit_pose if frame < first_release else floori(pose + 0.000001) == profile.hit_pose
			_check(Animator.action_for(actor) == &"attack" and synchronized, label + ": visible strike crosses its release pose at the authored time")
		if frame == first_release:
			if actor.sword_art:
				_check(target.hp == hp and hits.is_empty() and ordinary_events.is_empty() and m.sword_flight.shots.size() == 1,
					label + ": the release pose launches exactly one blade and applies no immediate damage")
			var facing := 1 if side == Sim.BLUE else -1
			var at := actor.visual_position()
			var transform := Animator.actor_transform(profile, at, actor.attack_facing, 1, &"attack", 0, true)
			var local_anchor := (profile.weapon_anchor + profile.foot_offset) * profile.scale_factor
			_check(actor.attack_facing == facing and (transform * profile.weapon_anchor).is_equal_approx(at + local_anchor * Vector2(facing, 1)),
				label + ": asymmetric weapon anchor is reflected around the feet in the target direction")
		if frame == first_hit - 1:
			_check(target.hp == hp and hits.is_empty() and ordinary_events.is_empty(), label + ": no early ordinary effect")
		if frame == first_hit or frame == first_hit + 1:
			_check(target.hp == hp + direct_effect and hits == [first_hit] and ordinary_events == [first_hit],
				label + ": first release/impact applies the configured amount exactly once at step %d" % frame)
	_check(starts == expected_starts and hits == expected_hits, label + ": eight cycles retain their 60 Hz cadence")
	_check(ordinary_events == expected_hits and misses.is_empty(), label + ": all eight effective ordinary actions emit one compatible event with no spurious misses")
	return hits


func _test_lost_target(kind: int) -> void:
	var m := _battle()
	var pair := _fixture(m, kind, Sim.BLUE)
	var actor := pair[0]
	var original := pair[1]
	var results: Array[bool] = []
	m.attack_impact.connect(func(unit: U, _seq: int, hit: bool):
		if unit == actor: results.append(hit))
	for tick in 240:
		m.step(DT)
		if actor.is_attacking(): break
	if not _check(actor.is_attacking() and actor.attack_target != null and actor.attack_target.get_ref() == original, "%s locks its intended recipient" % actor.stats.id):
		return
	# Exchange a removed unit for a fresh, equally eligible unit at precisely the same coordinates.
	m.units.erase(original)
	var other := _dummy(m, original.side, original.position)
	var before := other.hp
	for tick in _steps(actor.attack_cycle) - 1:
		m.step(DT)
	_check(results == [false] and other.hp == before and original.hp == before and actor.attack_sequence == 1,
		"%s never transfers its lost lock, grants an early retry or emits a second impact" % actor.stats.id)


func _ready(m: Sim, actor: U) -> bool:
	for tick in range(240):
		m.step(DT)
		if actor.attack_phase == U.AttackPhase.WINDUP:
			return true
	return _check(false, "%s did not find the fixture target" % actor.stats.id)


func _hit_steps(actor: U) -> int:
	return _steps(actor.attack_cycle * actor.stats.attack_timing.hit_ratio)


func _test_range_policy(kind: int, can_return: bool) -> void:
	for returns in [false, true]:
		var m := _battle()
		var pair := _fixture(m, kind, Sim.BLUE)
		var actor := pair[0]
		var target := pair[1]
		if not _ready(m, actor): return
		var place := target.position
		target.position = Vector2(1600, 600)
		m.step(DT)
		if returns: target.position = place
		m.step((_hit_steps(actor) - 1) * DT)
		var landed: bool = can_return and returns
		var effect := actor.stats.heal_amount if actor.stats.role == Sim.Stats.Role.HEALER else -actor.stats.damage
		_check(actor.attack_result == (U.AttackResult.HIT if landed else U.AttackResult.MISS)
			and target.hp == 5000.0 + (effect if landed else 0),
			"%s checks its authored range policy, returned before release: %s" % [actor.stats.id, returns])


func _test_lifecycle(kind: int) -> void:
	var m := _battle()
	var pair := _fixture(m, kind, Sim.BLUE)
	var actor := pair[0]
	var target := pair[1]
	m.preparation_left = 2.0
	m.step(2.0)
	_check(actor.attack_sequence == 0 and target.hp == 5000, "no windup or damage through the last preparation step")
	if not _ready(m, actor): return
	m.step(DT)
	m.paused = true
	var frozen := actor.attack_progress()
	m.step(3.0)
	_check(actor.attack_progress() == frozen and target.hp == 5000, "pause freezes the guard mid-windup")
	m.paused = false
	m.step(DT)
	_check(actor.attack_progress() > frozen and target.hp == 5000, "resume advances the same guard swing")
	m.reset()
	_check(m.units.is_empty() and not actor.is_attacking() and target.hp == 5000, "reset removes active guard windup")
	pair = _fixture(m, kind, Sim.BLUE)
	actor = pair[0]
	target = pair[1]
	if not _ready(m, actor): return
	target.effects.ignite(actor, DT, DT, target.hp)
	m.step(actor.attack_cycle - DT)
	_check(target.hp == 0 and not m.units.has(target) and actor.attack_result == U.AttackResult.MISS,
		"a recipient killed on an earlier tick cannot receive the locked attack")
	m.reset()
	pair = _fixture(m, kind, Sim.BLUE)
	actor = pair[0]
	target = pair[1]
	if not _ready(m, actor): return
	actor.effects.ignite(target, DT, DT, actor.hp)
	m.step(actor.attack_cycle + DT)
	_check(actor.hp == 0 and not m.units.has(actor) and not actor.is_attacking() and target.hp == 5000,
		"a guard killed inside windup never releases a posthumous hit")
	m.reset()
	pair = _fixture(m, kind, Sim.BLUE)
	actor = pair[0]
	target = pair[1]
	if not _ready(m, actor): return
	# Defeat is settled by the usual castle check at the end of the physics tick.
	m.castle_hp[Sim.BLUE] = 0
	m.step(DT)
	m.step(5.0)
	_check(m.winner == Sim.RED and not actor.is_attacking() and target.hp == 5000, "settlement discards the guard windup")


func _test_charge(kind: int) -> void:
	var m := _battle()
	var actor := _place(m, kind, Sim.BLUE, Vector2(680, 600))
	var target := _dummy(m, Sim.RED, Vector2(965, 600))
	if not _ready(m, actor): return
	var s := actor.stats
	var ticks := _hit_steps(actor)
	m.step((ticks - 1) * DT)
	_check(actor.charge_run == s.charge_distance and actor.charge_left == 0 and target.hp == 5000,
		"%s banks a real uninterrupted approach until the physical impact" % s.id)
	m.step(DT)
	_check(target.hp == 5000 - s.damage * s.charge_multiplier and actor.charge_left == s.charge_cooldown,
		"%s consumes its one original charge at the ordinary hit" % s.id)


func _test_independent_skill(kind: int) -> void:
	var m := _battle()
	var pair := _fixture(m, kind, Sim.BLUE)
	var actor := pair[0]
	var target := pair[1]
	if not _ready(m, actor): return
	var s := actor.stats
	var skills: Array[StringName] = []
	m.piercing_fired.connect(func(_side, _start, _end): skills.append(&"piercing"))
	m.magic_cast.connect(func(_side, name, _at, _radius): skills.append(name))
	m.spell_path.connect(func(_side, name, _start, _end, _angle): skills.append(name))
	var name: StringName
	var amount: float
	match kind:
		K.SHARPSHOOTER:
			name = &"piercing"
			amount = s.piercing_damage
			actor.skill_left = DT
		K.ARCHMAGE:
			name = &"storm"
			amount = s.storm_damage
			for offset in [-40,40]:
				_dummy(m, Sim.RED, target.position + Vector2(0, offset))
		K.DRAGON_KING:
			name = &"breath"
			amount = s.breath_damage
			actor.effects.breath_left = DT
	m.step(DT)
	_check(skills == [name] and target.hp == 5000 - amount and actor.attack_result == U.AttackResult.PENDING,
		"%s retains its own cooldown and can fire during ordinary windup" % name)
	m.step((_hit_steps(actor) - 1) * DT)
	_check(skills == [name] and target.hp == 5000 - amount - s.damage and actor.attack_result == U.AttackResult.HIT,
		"%s does not repeat or replace the ordinary attack on its release frame" % name)


func _test_full_patient() -> void:
	var m := _battle()
	var pair := _fixture(m, K.PRIEST, Sim.BLUE)
	var priest := pair[0]
	var patient := pair[1]
	if not _ready(m, priest): return
	patient.hp = patient.stats.max_hp
	var other := _dummy(m, Sim.BLUE, patient.position + Vector2(0, 45))
	var enemy := _dummy(m, Sim.RED, priest.position + Vector2(45, 0))
	var heals: Array = []
	m.attacked.connect(func(team, kind, _origin, goal):
		if team == priest.side and kind == K.PRIEST: heals.append(goal))
	m.step(_hit_steps(priest) * DT)
	_check(priest.attack_result == U.AttackResult.MISS and heals.is_empty() and patient.hp == patient.stats.max_hp
		and other.hp == 5000 and enemy.hp == 5000, "healing cannot switch to a new patient, a full ally or an enemy")


func _test_castle_and_air(kind: int) -> void:
	var m := _battle()
	var actor := _place(m, kind, Sim.BLUE, Vector2(1550, 600))
	var air := _dummy(m, Sim.RED, Vector2(1600, 600))
	air.stats.layer = Sim.Stats.AIR
	if not _ready(m, actor): return
	var hp := m.castle_hp[Sim.RED]
	m.step((_hit_steps(actor) - 1) * DT)
	_check(actor.attack_castle_side == Sim.RED and m.castle_hp[Sim.RED] == hp and air.hp == 5000, "ground siege holds the gate shot through windup")
	m.step(DT)
	_check(m.castle_hp[Sim.RED] == hp - roundi(actor.stats.damage * actor.stats.castle_multiplier)
		and air.hp == 5000, "castle damage is applied once at release and never hits the flier")


func _test_air_priority() -> void:
	var m := _battle()
	var pair := _fixture(m, K.SKY_WARRIOR, Sim.BLUE)
	var actor := pair[0]
	var ground := pair[1]
	var air := _dummy(m, Sim.RED, ground.position + Vector2(0, 45))
	air.stats.layer = Sim.Stats.AIR
	if not _ready(m, actor): return
	m.step(_hit_steps(actor) * DT)
	_check(ground.hp == 5000 and air.hp == 5000 - actor.stats.damage * actor.stats.air_multiplier,
		"preferred flying target keeps the original anti-air multiplier")
