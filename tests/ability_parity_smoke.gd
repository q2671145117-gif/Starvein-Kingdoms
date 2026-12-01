extends "res://tests/smoke.gd"
## Compare native Variant bytes at 60 Hz, including unrounded floats.
## Preserve the historical 97b682f fixture, which encoded the removed objective.
## The new fixture has two replays (historical movement, then production formation) from
## detached 1b6b15c. We verified its unchanged historical replay matched all 1,200
## original digests, then disabled the old objective through the rules and removed only
## its listener and state fields from the recorder before recording both movement modes.
## Economy V2 compares combat against a separate projection of the two d083e61
## simulations. Both original fixtures remain immutable and checksum-verified.
## -- --parity-record=/tmp/file writes the combat projection outside the project.
## -- --parity-detail=mixed:12 prints the named step's complete state and ordered events.

const M := preload("res://scripts/combat/simulation.gd")
const OriginalMovement := preload("res://tests/fixtures/ability_parity_movement_7495f1a.gd")
const K := M.Stats.Kind
const U := M.Unit
const DT := 1.0 / 60.0
const FROST_STEPS := 540
const MIXED_STEPS := 660
const HISTORICAL_FIXTURE := "res://tests/fixtures/ability_parity_97b682f.bin"
const HISTORICAL_SHA256 := "9bdc89be303c81548be0dab29f9c66229115e2ad76361044de5f14ba221af101"
const FIXTURE := "res://tests/fixtures/ability_parity_1b6b15c_without_starwell.bin"
const FIXTURE_SHA256 := "488a2d1e7cf7872f062b1daacbcc1c683a10d04c7a5aaa33ee25e6aa1145896b"
const COMBAT_FIXTURE := "res://tests/fixtures/ability_combat_d083e61.bin"
const COMBAT_SHA256 := "f2a9d5a6d28ef412ec1bdecb1d59ea9d1a7fc084e8f4cc2bb39326e9cb9b632d"
const REPLAY_BYTES := 32 * (FROST_STEPS + MIXED_STEPS)
const COVERAGE_SEED := 972682

## The historical inputs supplied a question on demand. Deliver real ore at
## those same test steps, settling its return before the next recorded combat order.
class RecordedMovementReplay extends OriginalMovement:
	func _advance_collection(_delta: float) -> void:
		pass

class ProductionMovementReplay extends M:
	func _advance_collection(_delta: float) -> void:
		pass

var golden := PackedByteArray()
var produced := PackedByteArray()
var record_path := ""
var detail := ""
var events: Array = []
var observed := {}
var offset := 0
var differences := {"frost": 0, "mixed": 0}
var original_movement := true
var replay_start := 0
var unrecruited_hero_cooldown_stays_zero := true


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--parity-record="):
			record_path = arg.trim_prefix("--parity-record=")
		if arg.begins_with("--parity-detail="):
			detail = arg.trim_prefix("--parity-detail=")
	if not _check(FileAccess.get_file_as_bytes(HISTORICAL_FIXTURE).size() == REPLAY_BYTES
			and FileAccess.get_sha256(HISTORICAL_FIXTURE) == HISTORICAL_SHA256,
			"the historical 97b682f trace has its original length and SHA-256"):
		_finish()
		return
	if not _check(FileAccess.get_file_as_bytes(FIXTURE).size() == REPLAY_BYTES * 2 and FileAccess.get_sha256(FIXTURE) == FIXTURE_SHA256,
			"both pre-removal replays with the objective disabled have the expected length and checksum"):
		_finish()
		return
	if not record_path.is_empty():
		record_path = record_path.simplify_path()
		var project_path := ProjectSettings.globalize_path("res://").replace("\\", "/").trim_suffix("/") + "/"
		if not _check(record_path.is_absolute_path() and not record_path.contains("://") and
				not record_path.to_lower().begins_with(project_path.to_lower()), "record diagnostics outside the project"):
			_finish()
			return
	# A historical checkout can export the combat projection before that fixture exists.
	# Normal regression runs always require and compare the verified baseline.
	if record_path.is_empty() or FileAccess.file_exists(COMBAT_FIXTURE):
		golden = FileAccess.get_file_as_bytes(COMBAT_FIXTURE)
		if not _check(golden.size() == REPLAY_BYTES * 2 and FileAccess.get_sha256(COMBAT_FIXTURE) == COMBAT_SHA256,
				"the independent pre-V2 combat projection has its verified checksum and every frame"):
			_finish()
			return
	_run_replay(true)
	_run_replay(false)
	if not record_path.is_empty():
		var output := FileAccess.open(record_path, FileAccess.WRITE)
		if _check(output != null, "can write external parity recording"):
			output.store_buffer(produced)
			output.close()
	_finish()


func _run_replay(use_original_movement: bool) -> void:
	original_movement = use_original_movement
	unrecruited_hero_cooldown_stays_zero = true
	replay_start = 0 if use_original_movement else REPLAY_BYTES
	offset = replay_start
	differences = {"frost": 0, "mixed": 0}
	seed(COVERAGE_SEED)
	_frost_trace(RecordedMovementReplay.new() if original_movement else ProductionMovementReplay.new())
	seed(COVERAGE_SEED)
	_mixed_trace(RecordedMovementReplay.new() if original_movement else ProductionMovementReplay.new())
	_check(unrecruited_hero_cooldown_stays_zero, "the new hero is never purchased in the historical fixture and has no cooldown on either side of either replay")
	_check(offset == replay_start + REPLAY_BYTES, "every fixed physics step is accounted for")
	if golden.is_empty():
		print("Recorded %d combat steps (historical movement=%s)" % [FROST_STEPS + MIXED_STEPS, original_movement])
		return
	print("Parity movement=%s; differing steps frost=%d/%d mixed=%d/%d" % [
		"7495f1a" if original_movement else "production", differences.frost, FROST_STEPS, differences.mixed, MIXED_STEPS])


func _serial(ref: WeakRef) -> int:
	var unit: U = ref.get_ref() if ref else null
	return unit.serial if unit else -1


func _observe(key: String) -> void:
	observed[key] = observed.get(key, 0) + 1


func _listen(m: M) -> void:
	m.attack_started.connect(func(u, n): events.append(["start", u.serial, n, _serial(u.attack_target), u.attack_castle_side, u.attack_facing]))
	m.attack_impact.connect(func(u, n, hit):
		events.append(["impact", u.serial, n, _serial(u.attack_target), u.attack_castle_side, hit])
		if hit: _observe("hit/%s/%s" % [u.side, u.stats.id]))
	m.attack_finished.connect(func(u, n, cancelled): events.append(["finish", u.serial, n, cancelled]))
	m.skill_performed.connect(func(u, action):
		events.append(["skill", u.serial, action])
		_observe("skill/" + String(action)))
	m.attacked.connect(func(s, k, a, b): events.append(["attack", s, k, a, b]))
	m.piercing_fired.connect(func(s, a, b): events.append(["pierce", s, a, b]))
	m.spell_path.connect(func(s, spell, a, b, angle): events.append(["path", s, spell, a, b, angle]))
	m.magic_cast.connect(func(s, spell, p, radius): events.append(["cast", s, spell, p, radius]))
	m.unit_removed.connect(func(u):
		events.append(["removed", _unit_state(u)])
		_observe("death"))
	m.health_restored.connect(func(u, amount):
		events.append(["heal", u.serial, amount])
		_observe("heal"))
	m.defeated.connect(func(s, p): events.append(["defeat", s, p]))
	m.recruited.connect(func(s): events.append(["recruit", s]))
	m.experience_gained.connect(func(s, amount, source):
		# Only answer rewards and the removed passive time XP changed. Keep ordered
		# combat/summon XP and the absolute age transitions in the comparison.
		if source not in [&"math", &"growth", &"learning_bonus"]:
			events.append(["xp", s, amount, source]))
	m.age_advanced.connect(func(s, prev, next): events.append(["age", s, prev, next]))
	m.reminder_requested.connect(func(s, message): events.append(["notice", s, message]))


func _unit_state(u: U) -> Array:
	var e := u.effects
	return [u.serial, u.side, u.kind, u.stats.layer, u.position, u.hp, u.facing, u.moving, u.voluntary_velocity,
		u.attack_phase, u.attack_result, u.attack_sequence, u.attack_cycle, _serial(u.attack_target), u.attack_castle_side,
		u.attack_facing, u.cooldown, u.skill_left, u.charge_run, u.charge_left, u._start_x, u._intended_forward,
		u.reborn, u.blessings_remaining, u.hurt_flash, e.frost_left, e.frost_speed, e.frost_interval,
		e.shield_hp, e.shield_left, e.ward_left, e._ward_reduction, e.storm_left, e.barrier_left, e.blessing_left,
		e.shelter_left, e.sword_hits, e.chain_left, e.breath_left, e.siege_left, e.threat_left, e.engaged_left,
		e.burn_left, _serial(e._burn_source), e._burn_tick_left, e._burn_interval, e._burn_damage]


func _snapshot(m: M, scenario: String, tick: int) -> void:
	var army: Array = []
	for u in m.units:
		army.append(_unit_state(u))
	var missiles: Array = []
	for arrow in m.defense.arrows:
		missiles.append([arrow.side, arrow.age, arrow.target.serial, arrow.start, arrow.elapsed, arrow.duration, arrow.damage])
	# The original trace recorded a fixed array of 27 per-kind cooldowns.
	# Check the new slot independently before writing the original schema.
	var original_cooldowns: Array[PackedFloat64Array] = []
	for ready_times in m._summon_ready_at:
		unrecruited_hero_cooldown_stays_zero = unrecruited_hero_cooldown_stays_zero and ready_times.size() == K.WUJI_SWORD_IMMORTAL + 1 \
				and ready_times[K.WUJI_SWORD_IMMORTAL] == 0
		original_cooldowns.append(ready_times.slice(0, K.WUJI_SWORD_IMMORTAL))
	var state := [scenario, tick, m.match_time, m.preparation_left, m.paused, m.winner,
		m.castle_hp, m.ages, m.auto_enabled, m.auto_kind,
		original_cooldowns, m._spawn_count,
		m._next_serial, m._next_token, m.active_questions, m._answer_reveal_until, m.teaching_summary(0), m.teaching_summary(1),
		m._last_recruit, m._last_castle_hit, m._next_idle_notice, m._next_danger_notice, m.reminder_left, m.danger_left,
		m.defense_damage, m.defense._timers, missiles, army, events]
	var bytes := var_to_bytes(state)
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(bytes)
	var sum := digest.finish()
	if not record_path.is_empty():
		produced.append_array(sum)
	var expected := golden.slice(offset, offset + 32)
	if not golden.is_empty() and sum != expected:
		if differences[scenario] == 0:
			print("First difference movement=%s %s step %d expected %s actual %s; use --parity-detail=%s:%d" % [
				"7495f1a" if original_movement else "production", scenario, tick, expected.hex_encode(), sum.hex_encode(), scenario, tick])
		differences[scenario] += 1
	if detail == "%s:%d" % [scenario, tick]:
		print("PARITY ", detail, " movement=", "7495f1a" if original_movement else "production", " hash=", sum.hex_encode(), " state=", var_to_str(state))
	offset += 32
	events.clear()


func _spawn_fixture(m: M, side: int, kind: int, x: float, y: float) -> U:
	var u := U.new(m._next_serial, side, kind, m.unit_types[kind], Vector2(x, y))
	m._next_serial += 1
	m.units.append(u)
	return u


func _answer_replayed_question(m: M, side: int) -> void:
	m._advance_miner(side, m.rules.collection_seconds)
	var question := m.begin_question(side)
	m.answer_question(side, question.token, question.correct, question.ore_id)
	m._advance_miner(side, M.OreCollection.RETURN_SECONDS)


func _frost_trace(m: M) -> void:
	var giants: Array[U] = []
	observed.clear()
	_listen(m)
	m.preparation_left = 0
	for side in 2:
		var direction := 1 if side == 0 else -1
		for i in 2:
			var caster := _spawn_fixture(m, side, K.FROST_MAGE, 960 - 105 * direction, 558 + i * 63)
			caster.cooldown = 0.25 * i
		giants.append(_spawn_fixture(m, side, K.FROST_GIANT, 960 - 20 * direction, 590))
	var refreshed := false
	var expired := false
	var moved_while_chilled := false
	var paused_with_frost := false
	var previous := [0.0, 0.0]
	var seen_casters := {}
	m.attack_impact.connect(func(u, _seq, hit):
		if hit and u.kind == K.FROST_MAGE: seen_casters[u.serial] = true)
	for tick in FROST_STEPS:
		match tick:
			65: m.paused = true
			79: m.paused = false
			120:
				# Disengage to let existing debuffs expire in live movement.
				for u in m.units:
					u.position.x = (270 if u.side == 0 else 1650) + (u.serial % 3) * 9
			420:
				# Reset mid-battle, then use a real paid unit, question and castle hit to end the new match.
				m.reset()
				m.preparation_left = 0
				_answer_replayed_question(m, 0)
				if _check(m.summon(0, K.SWORDSMAN), "restart allows paid recruitment"):
					m.units[0].position = Vector2(1670,590)
				m.castle_hp[1] = 1
		m.step(DT)
		if tick < 420:
			for side in 2:
				var giant := giants[side]
				var frost := giant.effects.frost_left
				refreshed = refreshed or (previous[side] > 0.1 and frost > previous[side])
				expired = expired or (previous[side] > 0 and frost == 0)
				moved_while_chilled = moved_while_chilled or (frost > 0 and giant.moving)
				paused_with_frost = paused_with_frost or (m.paused and frost > 0)
				previous[side] = frost
		_snapshot(m, "frost", tick)
	for side in 2:
		_check(observed.has("hit/%s/frost_giant" % side), "a real giant lands its frost-bearing hit on side %d" % side)
	_check(seen_casters.size() == 4, "both independent mages on both sides land a real ordinary attack")
	_check(refreshed and expired and moved_while_chilled and paused_with_frost, "recorded frost refresh, expiry, slowed motion, pause and resume")
	_check(m.winner == M.BLUE and m.castle_hp[1] == 0, "recorded restart, victory and frozen post-settlement steps")
	if not golden.is_empty():
		_check(differences.frost == 0, "every frost and lifecycle step matches the pre-V2 combat projection")


func _mixed_trace(m: M) -> void:
	observed.clear()
	_listen(m)
	# This stress fixture keeps the same 54 combatants, independently of the normal
	# roster-size limit. Each purchase still passes the simulation's normal gate.
	m.rules = m.rules.duplicate(true) as M.Rules
	m.rules.army_limit = 120
	# The setup grants exactly the recorded study XP before buying each era.
	m.rules.magic_experience = 50
	for era in 3:
		for side in 2:
			m._gain_experience(side, m.rules.experience_for_age(era) - m.experience[side], &"study")
			var i := 0
			# Reproduce the exact paid roster from 97b682f; the later hero has a separate combat suite.
			for kind in range(K.STAR_QUEEN + 1):
				if m.unit_types[kind].minimum_age != era:
					continue
				m.crystals[side] = m.unit_types[kind].cost
				# Fund the historical hero recruitment through the current opportunity gate.
				if m.unit_types[kind].is_hero() and "hero_progress" in m:
					m.get("hero_progress")[side] = M.Rules.HERO_PROGRESS_LIMIT
				if _check(m.summon(side, kind), "paid %s enters mixed roster on side %d" % [m.unit_types[kind].id, side]):
					var u := m.units.back() as U
					var direction := 1 if side == 0 else -1
					u.position = Vector2(960 - (48 + 29 * (i % 3) + 10 * era) * direction, 492 + (i / 3) * 63 + 9 * era)
					# Put the defensive/healing heroes in their normal eligible state immediately.
					if u.stats.is_hero() or i % 3 == 0:
						u.hp = floorf(u.hp * 0.42)
				i += 1
	_check(m.units.size() == 54, "all 27 authored profiles fielded in both colors")
	m.preparation_left = 0
	for tick in MIXED_STEPS:
		if tick in [15, 137]:
			for side in 2:
				_answer_replayed_question(m, side)
		m.step(DT)
		_snapshot(m, "mixed", tick)
	var required := ["death", "heal", "skill/storm", "skill/barrier", "skill/blessing", "skill/ward", "skill/chain", "skill/breath", "skill/piercing"]
	for key in required:
		_check(observed.has(key), "mixed trace contains " + key)
	if not golden.is_empty():
		_check(differences.mixed == 0, "every mixed-army step matches the pre-V2 combat projection")
