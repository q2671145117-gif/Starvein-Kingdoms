extends RefCounted

## Timed ordinary attacks only. Impact reports the decision on the simulation step that settles it.
signal attack_started(unit: Unit, sequence: int)
signal attack_impact(unit: Unit, sequence: int, did_hit: bool)
signal attack_finished(unit: Unit, sequence: int, cancelled: bool)
signal skill_performed(unit: Unit, action: StringName)
## One world geometry event per ring or segment, with its actual source unit.
signal skill_effect(unit: Unit, action: StringName, origin: Vector2, target: Vector2, extent: float)
## Presentation reads the exact targets already accepted by the two knight hero skills.
signal knight_hero_skill_resolved(unit: Unit, action: StringName, victims: Array[Unit])
signal sword_landed(shot: SwordFlight.Shot)
signal unit_removed(unit: Unit)
## Net healing after same-step damage, defeat/rebirth and the health cap.
signal health_restored(patient: Unit, amount: float)
## Post-mitigation HP loss and real shield/armor blocks, captured before rebirth or removal.
signal damage_settled(victim: Unit, hp_lost: float, category: StringName, blocked: bool)
signal castle_damage_settled(side: int, hp_lost: int, contact: Vector2, category: StringName)
## Attach the caster's shield artwork only when the recipient actually accepts protection.
signal blessing_shield_applied(caster: Unit, recipient: Unit)
## Accepted storm / breath victims or a queen patient whose HP actually rose.
signal hero_magic_recipient(caster: Unit, skill: StringName, recipient: Unit)
signal attacked(side: int, kind: int, origin: Vector2, target: Vector2)
signal piercing_fired(side: int, origin: Vector2, last_hit: Vector2)
signal spell_path(side: int, spell: StringName, origin: Vector2, end: Vector2, half_angle: float)
signal magic_cast(side: int, effect: StringName, at: Vector2, radius: float)
signal defeated(side: int, at: Vector2)
signal recruited(side: int)
signal hero_recruited(unit: Unit)
signal ore_collected(side: int, ore_id: int)
## Only a valid submitted attempt can announce a result, including CPU study.
signal answer_resolved(side: int, result: StringName)
signal crystals_credited(side: int, amount: int)
## A correct answer loads the cart. Rewards are credited only on arrival.
signal refinement_started(side: int, ore_id: int, result: StringName)
signal refinement_finished(side: int, ore_id: int, result: StringName, crystals_added: int)
signal experience_gained(side: int, amount: int, source: StringName)
signal age_advanced(side: int, from_age: int, to_age: int)
## Optional Chinese narration can subscribe to this event.
signal reminder_requested(side: int, text: String)

const Unit = preload("res://scripts/combat/unit.gd")
const LocalFormation := preload("res://scripts/combat/local_formation.gd")
const Legendary := preload("res://scripts/combat/legendary_abilities.gd")
const Magic := preload("res://scripts/combat/magic_abilities.gd")
const Abilities := preload("res://scripts/combat/combat_abilities.gd")
const Stats = preload("res://scripts/combat/unit_stats.gd")
const Rules = preload("res://scripts/combat/battle_rules.gd")
const OreCollection := preload("res://scripts/combat/ore_collection.gd")
const Bank = preload("res://scripts/math/question_bank.gd")
const Computer = preload("res://scripts/combat/computer_opponent.gd")
const SwordFlight := preload("res://scripts/combat/wuji_sword_flight.gd")
const Defense = preload("res://scripts/combat/castle_defense.gd")
const BLUE := 0
const RED := 1
const DRAW := 2
## Original default kept for callers that reference the published constant.
const ANSWER_REVEAL_SECONDS := Rules.DEFAULT_ANSWER_REVEAL
const MAX_COVER_WAIT := 1.5
const PREPARATION_EDGE := 405.0
const DANGER_DISTANCE := 330.0
const RECRUIT_IDLE_SECONDS := 12.0
const REMINDER_GAP := 14.0
const REMINDER_SECONDS := 4.0
const RECRUIT_REMINDER := "可以召唤伙伴啦"
const DANGER_REMINDER := "快召唤伙伴保护城堡吧"

var rules: Rules
var unit_types: Array[Stats] = [
	preload("res://resources/units/knight.tres"),
	preload("res://resources/units/archer.tres"),
	preload("res://resources/units/mage.tres"),
	preload("res://resources/units/swordsman.tres"),
	preload("res://resources/units/priest.tres"),
	preload("res://resources/units/golem.tres"),
	preload("res://resources/units/spearman.tres"),
	preload("res://resources/units/light_cavalry.tres"),
	preload("res://resources/units/crossbowman.tres"),
	preload("res://resources/units/catapult.tres"),
	preload("res://resources/units/captain.tres"),
	preload("res://resources/units/sharpshooter.tres"),
	preload("res://resources/units/magic_swordsman.tres"),
	preload("res://resources/units/frost_mage.tres"),
	preload("res://resources/units/griffin.tres"),
	preload("res://resources/units/fire_spirit.tres"),
	preload("res://resources/units/archmage.tres"),
	preload("res://resources/units/elf_queen.tres"),
	preload("res://resources/units/templar.tres"),
	preload("res://resources/units/frost_giant.tres"),
	preload("res://resources/units/wyvern.tres"),
	preload("res://resources/units/sky_warrior.tres"),
	preload("res://resources/units/thunder_giant.tres"),
	preload("res://resources/units/phoenix.tres"),
	preload("res://resources/units/star_cannon.tres"),
	preload("res://resources/units/dragon_king.tres"),
	preload("res://resources/units/star_queen.tres"),
	preload("res://resources/units/wuji_sword_immortal.tres"),
]
var units: Array[Unit] = []
var sword_flight := SwordFlight.new()
var defense: Defense
## Actual hit points removed by the defenders, after mitigation and overkill.
var defense_damage: Array[float] = []
# Only presentation attribution. Hits still share the original simultaneous damage settlement.
var _hero_contributions: Dictionary[Unit, float] = {}
var _heavy_contributions: Dictionary[Unit, float] = {}
var _armor_blocks: Dictionary[Unit, bool] = {}
var first_correct_count: Array[int] = []
var _questions_attempted: Array[int] = []
var _corrected_count: Array[int] = []
var _crystal_elapsed: Array[float] = []
var hero_progress: Array[int] = []
var crystals: Array[int] = []
var experience: Array[int] = []
var ages: Array[int] = []
var castle_hp: Array[int] = []
var paused := false
var winner := -1
var solo: bool
var match_time := 0.0
var preparation_left := 0.0
var auto_enabled: Array[bool] = []
var auto_kind: Array[int] = []
var reminder_left: Array[float] = []
var danger_left: Array[float] = []
var active_questions: Array[Dictionary] = [{}, {}]
var _banks: Array[Bank] = []
var _answer_reveal_until: Array[float] = []
var _collections: Array[OreCollection] = []
var _next_ore_id := 0
var _next_token := 0 # Never reused, including after a restart.
var _computer: Computer
var _next_serial := 0
var _spawn_count: Array[int] = []
var _summon_ready_at: Array[PackedFloat64Array] = []
var _last_recruit: Array[float] = []
var _next_idle_notice: Array[float] = []
var _next_danger_notice: Array[float] = []
var _last_castle_hit: Array[float] = []


func _init(settings: Rules = preload("res://resources/combat/battle_rules.tres"),
		single_player := false, computer_level := -1, difficulty := -1) -> void:
	rules = settings
	if computer_level >= 0 or difficulty >= 0:
		rules = settings.duplicate(true) as Rules
		if computer_level >= 0:
			rules.ai_level = computer_level
		if difficulty >= 0:
			rules.math_level = difficulty
	for kind in unit_types.size():
		unit_types[kind] = unit_types[kind].resolved_profile()
	solo = single_player
	reset()


func reset() -> void:
	_cancel_attacks()
	units.clear()
	defense = Defense.new(rules) if rules.castle_defense_enabled else null
	defense_damage.assign([0.0, 0.0])
	first_correct_count.assign([0, 0])
	_questions_attempted.assign([0, 0])
	_corrected_count.assign([0, 0])
	_crystal_elapsed.assign([0.0, 0.0])
	hero_progress.assign([0, 0])
	crystals.assign([Rules.INITIAL_CRYSTALS, Rules.INITIAL_CRYSTALS])
	experience.assign([0, 0])
	ages.assign([Rules.Age.KNIGHT, Rules.Age.KNIGHT])
	castle_hp.assign([rules.castle_health, rules.castle_health])
	_spawn_count.assign([0, 0])
	active_questions.assign([{}, {}])
	_banks.assign([Bank.new(), Bank.new()])
	_collections.assign([OreCollection.new(), OreCollection.new()])
	_answer_reveal_until.assign([0.0, 0.0])
	_computer = Computer.new(rules.ai_level, rules.ai_easy_recruit_delay) if solo else null
	if _computer:
		_computer.set_era(ages[RED], unit_types)
	match_time = 0.0
	preparation_left = rules.preparation_seconds
	auto_kind.assign([Stats.Kind.KNIGHT, Stats.Kind.KNIGHT])
	# Human players start manually. Computer recruitment has its own scheduler.
	auto_enabled.assign([false, false])
	for side in 2:
		_remap_auto_target(side)
	_summon_ready_at.clear()
	for side in 2:
		var ready_times := PackedFloat64Array()
		ready_times.resize(unit_types.size())
		_summon_ready_at.append(ready_times)
	reminder_left.assign([0.0, 0.0])
	danger_left.assign([0.0, 0.0])
	_last_recruit.assign([0.0, 0.0])
	_last_castle_hit.assign([-INF, -INF])
	_next_idle_notice.assign([0.0, 0.0])
	_next_danger_notice.assign([0.0, 0.0])
	_next_serial = 0
	winner = -1
	paused = false


func is_human(side: int) -> bool:
	return side == BLUE or (side == RED and not solo)


func collection_phase(side: int) -> StringName:
	return _collections[side].phase


func collection_phase_progress(side: int) -> float:
	if collection_phase(side) == OreCollection.REVEAL:
		return clampf(1.0 - answer_reveal_left(side) / rules.answer_reveal_seconds, 0.0, 1.0)
	return _collections[side].phase_progress(rules.collection_seconds)


func collection_progress(side: int) -> float:
	return _collections[side].collection_progress(rules.collection_seconds)


## Readable inside refinement_finished. The hero meter may have changed during
## the journey (e.g. a hero was recruited), so report its actual deposit delta.
func refinement_hero_added(side: int, ore_id: int) -> int:
	var miner := _collections[side]
	return miner.last_hero_gain if miner.last_deposit_id == ore_id else 0


func answer_reveal_left(side: int) -> float:
	var remaining := _answer_reveal_until[side] - match_time
	return remaining if remaining > 0.000001 else 0.0


## Reading a permanent panel never creates an ore, regenerates a question or advances its bank.
func begin_question(side: int) -> Dictionary:
	if not is_human(side) or paused or winner != -1:
		return {}
	return active_questions[side].duplicate(true)


func _bind_mined_ore(side: int) -> void:
	_next_ore_id += 1
	var ore_id := _next_ore_id
	_collections[side].active_id = ore_id
	_next_token += 1
	var question := _banks[side].make_question(rules.math_level, rules.question_forms)
	question.token = _next_token
	question.ore_id = ore_id
	question.errors = 0
	question.retry_at = 0.0
	active_questions[side] = question
	ore_collected.emit(side, ore_id)


func _advance_collection(delta: float) -> void:
	for side in 2:
		_advance_miner(side, delta)


func _advance_miner(side: int, delta: float) -> void:
	var miner := _collections[side]
	match miner.phase:
		OreCollection.OUTBOUND, OreCollection.MINING:
			if miner.advance_to_ore(delta, rules.collection_seconds):
				_bind_mined_ore(side)
		OreCollection.RETURNING:
			if miner.advance_return(delta):
				_deposit_ore(side)
		OreCollection.REVEAL:
			if answer_reveal_left(side) == 0.0:
				var ore_id := miner.active_id
				miner.resume_mining(rules.collection_seconds)
				refinement_finished.emit(side, ore_id, &"missed", 0)


## Consume the cargo before emitting any signals. Delivery uses the balances
## at the castle now, allowing the child to spend resources during the journey.
func _deposit_ore(side: int) -> void:
	var miner := _collections[side]
	var ore_id := miner.active_id
	var result := miner.result
	miner.depart()
	miner.last_deposit_id = ore_id
	miner.last_hero_gain = 0
	var amount := Rules.RETRY_ANSWER_CRYSTALS
	var xp := Rules.RETRY_ANSWER_EXPERIENCE
	if result == &"correct":
		amount = Rules.FIRST_ANSWER_CRYSTALS
		xp = Rules.FIRST_ANSWER_EXPERIENCE
		if hero_progress[side] < Rules.HERO_PROGRESS_LIMIT:
			hero_progress[side] += 1
			miner.last_hero_gain = 1
	var added := _add_crystals(side, amount)
	_gain_experience(side, xp, &"math" if is_human(side) else &"study")
	refinement_finished.emit(side, ore_id, result, added)


func question_lock_left(side: int) -> float:
	var remaining: float = active_questions[side].get("retry_at", 0.0) - match_time
	return remaining if remaining > 0.000001 else 0.0


func answer_question(side: int, token: int, answer: int, ore_id: int = -1) -> StringName:
	if not is_human(side):
		return &"invalid"
	if ore_id == -1:
		ore_id = _collections[side].active_id
	return _answer_bound_ore(side, token, ore_id, answer)


## Human touches and computer study resolve the same uniquely bound ore.
func _answer_bound_ore(side: int, token: int, ore_id: int, answer: int) -> StringName:
	if paused or winner != -1 or ore_id <= 0 or _collections[side].active_id != ore_id:
		return &"invalid"
	var question := active_questions[side]
	if question.is_empty() or question.token != token or question.ore_id != ore_id or not question.answers.has(answer):
		return &"invalid"
	if question_lock_left(side) > 0.0:
		return &"locked"
	var human := is_human(side)
	if human and question.errors == 0:
		_questions_attempted[side] += 1
	if answer != question.correct and question.errors == 0:
		question.errors = 1
		question.retry_at = match_time + rules.first_error_lock_seconds
		answer_resolved.emit(side, &"wrong")
		return &"wrong"

	# A spent question cannot accept another touch, even while its cargo still
	# carries the same ore ID. Teaching statistics describe the answer itself.
	active_questions[side] = {}
	var result: StringName
	if answer != question.correct:
		result = &"missed"
		_answer_reveal_until[side] = match_time + rules.answer_reveal_seconds
	elif question.errors > 0:
		result = &"corrected"
		if human:
			_corrected_count[side] += 1
	else:
		result = &"correct"
		if human:
			first_correct_count[side] += 1
	_collections[side].finish_question(result)
	if result != &"missed":
		refinement_started.emit(side, ore_id, result)
	answer_resolved.emit(side, result)
	return result


func _add_crystals(side: int, amount: int) -> int:
	var previous := crystals[side]
	crystals[side] = mini(Rules.CRYSTAL_LIMIT, previous + amount)
	var added := crystals[side] - previous
	if added > 0:
		crystals_credited.emit(side, added)
	return added


func crystal_remaining_time(side: int) -> float:
	return Rules.PASSIVE_CRYSTAL_SECONDS - _crystal_elapsed[side]


## A read-only snapshot for the result screen. An open question counts when its
## first valid answer is chosen; a retry belongs to the same attempted question.
func teaching_summary(side: int) -> Dictionary:
	var attempted := _questions_attempted[side]
	var first := first_correct_count[side]
	return {
		"attempted": attempted,
		"first_correct": first,
		"first_percent": roundi(100.0 * first / attempted) if attempted > 0 else -1,
		"corrected": _corrected_count[side],
		"finally_correct": first + _corrected_count[side],
		"summoned": _spawn_count[side],
		"highest_age": ages[side],
	}


func _gain_experience(side: int, amount: int, source: StringName) -> void:
	if amount <= 0 or paused or winner != -1:
		return
	experience[side] += amount
	sync_progression(side)
	experience_gained.emit(side, amount, source)


## Also resolves experience banked while the earlier release stopped at the Magic age.
func sync_progression(side: int) -> void:
	if paused or winner != -1 or not rules.evolution_enabled:
		return
	while ages[side] < Rules.Age.LEGENDARY:
		var next := ages[side] + 1
		if experience[side] < rules.experience_for_age(next):
			break
		ages[side] = next
		_remap_auto_target(side)
		if _computer and side == RED:
			_computer.set_era(next, unit_types)
		age_advanced.emit(side, next - 1, next)


func _remap_auto_target(side: int) -> void:
	var previous := auto_kind[side]
	if is_auto_eligible(side, previous):
		return
	var preferred: StringName = &""
	if previous >= 0:
		preferred = rules.auto_successors.get(unit_types[previous].id, &"")
	var fallback := -1
	for kind in unit_types.size():
		if not is_auto_eligible(side, kind):
			continue
		if unit_types[kind].id == preferred:
			auto_kind[side] = kind
			return
		if fallback < 0 or unit_types[kind].cost < unit_types[fallback].cost:
			fallback = kind
	auto_kind[side] = fallback
	if fallback < 0:
		auto_enabled[side] = false


func is_unlocked(side: int, kind: int) -> bool:
	if side not in [BLUE, RED] or kind < 0 or kind >= unit_types.size():
		return false
	var profile := unit_types[kind]
	return profile.recruitable and profile.id not in rules.locked_unit_ids and ages[side] == profile.minimum_age


func set_auto_enabled(side: int, enabled: bool) -> void:
	if is_human(side) and not paused and winner == -1 and (not enabled or is_auto_eligible(side, auto_kind[side])):
		auto_enabled[side] = enabled


func set_auto_kind(side: int, kind: int) -> void:
	if is_human(side) and not paused and winner == -1 and is_auto_eligible(side, kind):
		auto_kind[side] = kind


func is_auto_eligible(side: int, kind: int) -> bool:
	return is_unlocked(side, kind) and not unit_types[kind].is_hero()


func hero_alive(side: int, kind: int) -> bool:
	if not unit_types[kind].is_hero():
		return false
	for unit in units:
		if unit.side == side and unit.kind == kind and unit.hp > 0.0:
			return true
	return false


func cooldown_duration(kind: int) -> float:
	var profile := unit_types[kind]
	return maxf(0.1, float(rules.summon_cooldown_overrides.get(profile.id, profile.summon_cooldown)))


func cooldown_left(side: int, kind: int) -> float:
	var remaining: float = _summon_ready_at[side][kind] - match_time
	return remaining if remaining > 0.000001 else 0.0


func population_used(side: int) -> int:
	var used := 0
	for unit in units:
		if unit.side == side and unit.hp > 0:
			used += unit.stats.population_cost
	return used


func population_limit(side: int) -> int:
	var limit: int = rules.population_limits_by_age.get(ages[side], rules.army_limit)
	if solo and side == RED:
		limit = mini(limit, Computer.FIELD_LIMIT[_computer.level])
	return maxi(0, limit)


func population_fits(side: int, kind: int) -> bool:
	return population_used(side) + unit_types[kind].population_cost <= population_limit(side)


func _can_deploy(side: int, kind: int) -> bool:
	if paused or winner != -1 or not is_unlocked(side, kind):
		return false
	if cooldown_left(side, kind) > 0.0 or not population_fits(side, kind):
		return false
	return not unit_types[kind].is_hero() or (hero_progress[side] == Rules.HERO_PROGRESS_LIMIT and not hero_alive(side, kind))


func can_summon(side: int, kind: int) -> bool:
	return _can_deploy(side, kind) and (unit_types[kind].is_hero() or crystals[side] >= unit_types[kind].cost)


func summon(side: int, kind: int) -> bool:
	return is_human(side) and _pay_and_spawn(side, kind)


func _pay_and_spawn(side: int, kind: int) -> bool:
	if not can_summon(side, kind):
		return false
	var profile := unit_types[kind]
	if profile.is_hero():
		hero_progress[side] = 0
	else:
		crystals[side] -= profile.cost
	_summon_ready_at[side][kind] = match_time + cooldown_duration(kind)
	var unit := Unit.new(_next_serial, side, kind, profile, _spawn_position(side))
	units.append(unit)
	_next_serial += 1
	_spawn_count[side] += 1
	_last_recruit[side] = match_time
	if danger_left[side] == 0.0:
		reminder_left[side] = 0.0
	if solo and side == RED:
		_computer.recruited()
	_gain_experience(side, rules.hero_summon_experience if profile.is_hero() else rules.ordinary_summon_experience, &"summon")
	recruited.emit(side)
	if profile.is_hero():
		hero_recruited.emit(unit)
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
	if paused or winner != -1 or delta <= 0.0:
		return
	for side in 2:
		sync_progression(side)
	# Bound displacement even when a simulation caller advances a long interval.
	var ticks := maxi(1, ceili(delta * 60.0 - 0.00001))
	for tick in ticks:
		_tick(delta / ticks)
		if winner != -1:
			break


func _tick(delta: float) -> void:
	match_time += delta
	var preparation_delta := minf(preparation_left, delta)
	preparation_left = maxf(0.0, preparation_left - delta)
	if preparation_left < 0.000001:
		preparation_left = 0.0
	# Only time spent with this exact question ready counts towards the AI response.
	# Collection can first bind a question at the *end* of this physics step.
	var previous_red_question := active_questions[RED]
	_advance_collection(delta)
	if _computer:
		var study_interval := maxf(0.1, rules.ai_study_seconds[_computer.level])
		if not previous_red_question.is_empty() and _computer.study_due(delta, study_interval):
			_answer_bound_ore(RED, previous_red_question.token, previous_red_question.ore_id, previous_red_question.correct)
		var kind := _computer.choose_recruit(delta, units, _computer_candidate, crystals[RED])
		if kind >= 0:
			_pay_and_spawn(RED, kind)
	for side in 2:
		if auto_enabled[side] and is_auto_eligible(side, auto_kind[side]):
			_pay_and_spawn(side, auto_kind[side])
	_update_reminders(delta)
	if preparation_delta > 0.0:
		_separate_bodies(true)
		delta -= preparation_delta
	if delta < 0.000001:
		return
	if units.is_empty() and sword_flight.shots.is_empty():
		if defense:
			defense.advance(delta, [[], []], ages)
		_advance_crystals(delta)
		return

	var teams: Array[Array] = [[], []]
	# Eligibility is shared by every backliner and is stable throughout movement.
	var screens: Array[Array] = [[], []]
	var hits: Dictionary[Unit, float] = {}
	var protectors: Array[Unit] = []
	for unit in units:
		if unit.stats.aura_reduction > 0.0:
			protectors.append(unit)
		teams[unit.side].append(unit)
		var role := unit.stats.role
		if role == Stats.Role.GUARD or role == Stats.Role.MELEE or role == Stats.Role.SIEGE:
			screens[unit.side].append(unit)
		var burn := unit.effects.advance(delta)
		if unit.sword_art and unit.sword_art.shield_pending and unit.hp > 0:
			_try_sword_guard(unit, unit.hp)
		if burn > 0:
			hits[unit] = burn
	var targets: Array[Unit] = []
	var next_positions := PackedVector2Array()
	var local_cells := {}
	for unit in units:
		var allies := teams[unit.side]
		if unit.stats.role == Stats.Role.HEALER:
			var patient := _find_patient(unit, allies)
			targets.append(patient)
			next_positions.append(_support_step(unit, patient, allies, delta))
		else:
			var target := _nearest_enemy(unit, teams[1 - unit.side])
			targets.append(target)
			var next := _combat_step(unit, target, allies, screens[unit.side], delta)
			if LocalFormation.can_overtake(unit):
				next = LocalFormation.steer(unit, next, target, units, local_cells, delta)
			next_positions.append(next)
	for i in units.size():
		units[i].voluntary_velocity = (next_positions[i] - units[i].position) / delta
		units[i].move_to(next_positions[i])
	_separate_bodies()

	# All actions in this tick use the same living roster and post-movement positions.
	var heals: Dictionary[Unit, float] = {}
	var queen_patients: Dictionary[Unit, Unit] = {}
	if not sword_flight.shots.is_empty():
		sword_flight.advance(delta, teams, castle_hp.duplicate(), _settle_sword.bind(hits))
	for i in units.size():
		var fighter := units[i]
		if fighter.stats.damage <= 0:
			continue
		var opponent := targets[i]
		var point := opponent.position if opponent else _castle_edge(1 - fighter.side, fighter.position.y)
		if fighter.position.distance_squared_to(point) <= (fighter.stats.reach + 0.5) ** 2:
			fighter.effects.engaged_left = 2.0
	for i in units.size():
		var unit := units[i]
		unit.update_charge()
		var target := targets[i]
		if unit.sword_art and unit.hp > 0.0:
			sword_flight.advance_formation(unit, target, teams[1 - unit.side], delta, skill_performed, skill_effect)
		if unit.stats.judgment_limit > 0 and unit.effects.judgment_left <= 0.000001:
			_try_royal_judgment(unit, teams[1 - unit.side], hits)
		if unit.stats.breath_limit > 0:
			Legendary.breath(unit, target, teams[1 - unit.side], hits, _show_skill_path, skill_performed, _note_spell_contact.bind(unit, &"breath"))
		if unit.stats.barrier_cooldown > 0 or unit.stats.storm_cooldown > 0:
			Magic.arcane(unit, target, teams[1 - unit.side], hits, _show_skill_area, skill_performed, _note_spell_contact.bind(unit, &"storm"))
		if unit.stats.dome_cooldown > 0:
			Magic.star_dome(unit, teams[unit.side], _show_skill_area, skill_performed, blessing_shield_applied)
		elif unit.stats.support_radius > 0:
			Magic.forest(unit, teams[unit.side], heals, _show_skill_area, skill_performed, blessing_shield_applied, queen_patients)
		if unit.stats.piercing_targets > 0 and unit.skill_left <= 0.00001 and target:
			_try_piercing_arrow(unit, target, teams[1 - unit.side], hits)
		if unit.stats.attack_timing:
			if unit.is_attacking():
				_advance_timed_attack(unit, teams, hits, heals)
			if unit.is_attacking() or unit.hp <= 0.0:
				continue
		if unit.cooldown > 0.00001:
			continue
		var goal := target.position if target else _castle_edge(1 - unit.side, unit.position.y)
		if unit.position.distance_to(goal) > unit.stats.reach + 0.5:
			continue
		if not target and (unit.stats.role == Stats.Role.HEALER or not unit.stats.can_target(Stats.GROUND)):
			continue
		if unit.stats.attack_timing:
			var timing := unit.stats.attack_timing
			var cycle := normal_attack_cycle(unit.stats)
			if target and timing.anticipate_retreat:
				var windup := cycle * timing.hit_ratio * unit.effects.frost_interval
				var forecast := (target.position + target.voluntary_velocity * windup).clamp(Unit.FIELD_MIN, Unit.FIELD_MAX)
				if unit.position.distance_to(forecast) > unit.stats.reach + 0.5:
					continue
			unit.begin_attack(target, -1 if target else 1 - unit.side, cycle)
			attack_started.emit(unit, unit.attack_sequence)
		else:
			_resolve_normal_attack(unit, target, goal, teams, hits, heals)

	# An arrow uses the target's current armor at impact and shares the one-death settlement.
	var defense_hits: Dictionary[Unit, float] = {}
	if defense and castle_hp[BLUE] > 0 and castle_hp[RED] > 0:
		for arrow in defense.advance(delta, teams, ages):
			var damage_type := Stats.Damage.PHYSICAL if arrow.age == Rules.Age.KNIGHT else Stats.Damage.MAGIC
			var dealt := _damage_after_armor(arrow.target, arrow.damage, damage_type)
			_note_armor_block(arrow.target, arrow.damage, dealt)
			defense_hits[arrow.target] = defense_hits.get(arrow.target, 0.0) + dealt
			hits[arrow.target] = hits.get(arrow.target, 0.0) + dealt
	# Resolve coverage before removing any simultaneous casualties. All incoming
	# damage, including direct spells and burns, receives the strongest aura once.
	var categories: Dictionary[Unit, StringName] = {}
	if damage_settled.has_connections():
		for victim: Unit in hits:
			categories[victim] = _damage_category(victim, hits[victim])
	if not protectors.is_empty():
		for victim: Unit in hits:
			var before_aura := hits[victim]
			hits[victim] = _protected_damage(victim, before_aura, protectors)
			if defense_hits.has(victim) and before_aura > 0.0:
				defense_hits[victim] *= hits[victim] / before_aura
	for victim: Unit in hits:
		var before := victim.hp
		var was_alive := before > 0.0
		var shield_before := victim.effects.shield_hp
		victim.receive_hit(hits[victim])
		if categories.has(victim):
			var blocked := shield_before > victim.effects.shield_hp or _armor_blocks.has(victim)
			if before > victim.hp or blocked:
				damage_settled.emit(victim, before - victim.hp, categories[victim], blocked)
		if victim.sword_art and victim.hp > 0:
			_try_sword_guard(victim, before)
		if defense_hits.has(victim) and hits[victim] > 0:
			defense_damage[1 - victim.side] += (before - victim.hp) * defense_hits[victim] / hits[victim]
		if victim.hp <= 0.0:
			if not sword_flight.shots.is_empty():
				sword_flight.discard_target(victim, _sword_missed)
			if victim.sword_art:
				victim.sword_art.clear()
			if victim.is_attacking():
				_finish_attack(victim, true)
			if victim.try_rebirth(rules.attack_interval_scale):
				# A new life cannot inherit an opponent's swing at the former one.
				for attacker in units:
					if attacker.attack_target and attacker.attack_target.get_ref() == victim:
						attacker.attack_target = null
				if defense:
					defense.discard_shots_at(victim)
				heals.erase(victim)
				skill_performed.emit(victim, &"rebirth")
				_show_skill_area(victim, &"rebirth", victim.visual_position(), 32.0)
				continue
			units.erase(victim)
			unit_removed.emit(victim)
			if victim.stats.is_hero():
				_summon_ready_at[victim.side][victim.kind] = match_time + cooldown_duration(victim.kind)
			if was_alive and castle_hp[BLUE] > 0 and castle_hp[RED] > 0:
				var amount := victim.stats.defeat_experience
				if victim.stats.is_hero():
					amount = rules.hero_defeat_experience
				elif amount < 0:
					amount = rules.heavy_defeat_experience if victim.stats.experience_class == Stats.ExperienceClass.HEAVY else rules.ordinary_defeat_experience
				_gain_experience(1 - victim.side, amount, &"combat")
			defeated.emit(victim.side, victim.visual_position())
	_hero_contributions.clear()
	_heavy_contributions.clear()
	_armor_blocks.clear()
	for patient: Unit in heals:
		if patient.hp > 0.0:
			var previous := patient.hp
			patient.hp = minf(patient.stats.max_hp, previous + heals[patient])
			if patient.hp > previous:
				if queen_patients.has(patient):
					hero_magic_recipient.emit(queen_patients[patient], &"queen_restored", patient)
				health_restored.emit(patient, patient.hp - previous)
	if castle_hp[BLUE] == 0 or castle_hp[RED] == 0:
		active_questions.assign([{}, {}])
		if defense:
			defense.arrows.clear()
		if castle_hp[BLUE] == castle_hp[RED]:
			winner = DRAW
		else:
			winner = BLUE if castle_hp[RED] == 0 else RED
		_cancel_attacks()
	else:
		_advance_crystals(delta)


# The CPU may save for a siege unit, so it tests the price separately.
func _computer_candidate(kind: int) -> bool:
	return _can_deploy(RED, kind)


func _advance_crystals(delta: float) -> void:
	for side in 2:
		_crystal_elapsed[side] += delta
		if _crystal_elapsed[side] + 0.000001 >= Rules.PASSIVE_CRYSTAL_SECONDS:
			_crystal_elapsed[side] = maxf(0.0, _crystal_elapsed[side] - Rules.PASSIVE_CRYSTAL_SECONDS)
			_add_crystals(side, 1)


func _castle_edge(side: int, y: float) -> Vector2:
	return Vector2(230 if side == BLUE else 1690, clampf(y, 545, 650))


func _nearest_enemy(unit: Unit, enemies: Array) -> Unit:
	var best: Unit = null
	var priority: Unit = null
	var shortest := INF
	var priority_distance := INF
	var range_squared := unit.stats.acquisition_radius ** 2
	var guard_gate := unit.stats.siege_guard_radius > 0 and unit.position.distance_squared_to(_castle_edge(1 - unit.side, unit.position.y)) <= unit.stats.reach ** 2
	if guard_gate:
		range_squared = unit.stats.siege_guard_radius ** 2
	for other: Unit in enemies:
		if other.hp <= 0.0 or not unit.stats.can_target(other.stats.layer):
			continue
		var distance := unit.position.distance_squared_to(other.position)
		if range_squared > 0 and distance > range_squared:
			continue
		if distance < shortest:
			shortest = distance
			best = other
		var preferred := unit.stats.prefer_air and (other.stats.layer & Stats.AIR) != 0 and distance <= unit.stats.reach ** 2
		if unit.stats.backline_priority_radius > 0 and distance <= unit.stats.backline_priority_radius ** 2:
			preferred = other.stats.role in [Stats.Role.RANGED, Stats.Role.HEALER]
		if preferred and distance < priority_distance:
			priority = other
			priority_distance = distance
	return priority if priority else best


func _find_patient(healer: Unit, allies: Array) -> Unit:
	var best: Unit = null
	var lowest_ratio := INF
	var closest := INF
	var casting_range := healer.stats.reach * healer.stats.reach
	for ally: Unit in allies:
		if ally == healer or ally.hp >= ally.stats.max_hp or not healer.stats.can_target(ally.stats.layer):
			continue
		var distance := healer.position.distance_squared_to(ally.position)
		var ratio := ally.hp / ally.stats.max_hp
		# Treat a patient already in reach before walking towards a distant casualty.
		if distance <= casting_range:
			if closest > casting_range or ratio < lowest_ratio or (ratio == lowest_ratio and distance < closest):
				best = ally
				lowest_ratio = ratio
				closest = distance
		elif distance < closest:
			best = ally
			closest = distance
	return best


func _support_step(unit: Unit, patient: Unit, allies: Array, delta: float) -> Vector2:
	if patient:
		return unit.intended_step(patient.position, unit.stats.reach * 0.74, 0.0, delta, rules.movement_scale)
	var forward := 1 if unit.side == BLUE else -1
	var nearest: Unit
	var nearest_distance := INF
	var front: Unit
	for ally: Unit in allies:
		if ally.stats.role == Stats.Role.HEALER or not unit.stats.can_target(ally.stats.layer):
			continue
		var distance := unit.position.distance_squared_to(ally.position)
		if distance < nearest_distance:
			nearest = ally
			nearest_distance = distance
		if distance <= unit.stats.reach ** 2 and (not front or forward * (ally.position.x - front.position.x) > 0):
			front = ally
	var companion := front if front else nearest
	var goal := unit.position
	if companion:
		goal = companion.position - Vector2(forward * unit.stats.escort_gap, 0)
		# A healthy screen can catch up. A wounded patient still gets the original pursuit.
		if forward * (goal.x - unit.position.x) < 0:
			goal.x = unit.position.x
	return unit.intended_step(goal, Unit.BODY_DIAMETER * 0.6, 0.0, delta, rules.movement_scale)


func _combat_step(unit: Unit, target: Unit, allies: Array, screens: Array, delta: float) -> Vector2:
	var goal := target.position if target else _castle_edge(1 - unit.side, unit.position.y)
	# The queen travels with the nearest wounded ally or frontline while no foe is in casting range.
	if unit.stats.support_radius > 0 and (not target or unit.position.distance_to(goal) > unit.stats.reach):
		var companion := Magic.escort_target(unit, allies)
		if companion:
			var forward := 1 if unit.side == BLUE else -1
			var escort := companion.position - Vector2(forward * unit.stats.escort_gap * 0.75, 0)
			if companion.hp < companion.stats.max_hp or forward * (escort.x - unit.position.x) > 10.0:
				return unit.intended_step(escort, 10.0, 0.0, delta, rules.movement_scale)
			# A healthy companion behind the queen can catch up under the same bounded wait.
	var stop_distance := unit.stats.reach - 2.0
	var timing := unit.stats.attack_timing
	if timing and timing.anticipate_retreat and target and target.voluntary_velocity.dot(goal - unit.position) > 0.0:
		# Close to body contact against a retreating target. Movement still aims at its actual position.
		stop_distance = minf(stop_distance, Unit.BODY_DIAMETER)
	var hostile := target != null and target.stats.damage > 0 and target.stats.can_target(unit.stats.layer)
	var retreat := unit.stats.retreat_range if hostile else 0.0
	var next := unit.intended_step(goal, stop_distance, retreat, delta, rules.movement_scale)
	var long_siege := unit.stats.role == Stats.Role.SIEGE and unit.stats.reach > Unit.BODY_DIAMETER * 2
	if unit.stats.role != Stats.Role.RANGED and not long_siege:
		return next
	if timing and not timing.move_during_swing and unit.attack_phase in [Unit.AttackPhase.WINDUP, Unit.AttackPhase.FOLLOW_THROUGH]:
		return next
	return _march_with_cover(unit, target, hostile, screens, next, delta)


func _march_with_cover(unit: Unit, target: Unit, hostile: bool, screens: Array, next: Vector2, delta: float) -> Vector2:
	var forward := 1 if unit.side == BLUE else -1
	var guard: Unit
	var position := unit.position
	var screen_radius := unit.stats.reach * 1.6
	var shortest := screen_radius * screen_radius
	for ally: Unit in screens:
		if ally.stats.layer != unit.stats.layer:
			continue
		var distance := position.distance_squared_to(ally.position)
		if distance >= shortest:
			continue
		# A passing melee body is not a screen. A shorter-reach fighter already
		# holding combat can screen the rear; queens also escort a marching frontline.
		if ally.stats.role != Stats.Role.GUARD:
			if unit.stats.support_radius <= 0.0 and ally.effects.engaged_left <= 0.0:
				continue
			if not Magic.is_frontliner(ally, unit):
				continue
		shortest = distance
		guard = ally
	if not guard:
		unit.cover_wait = 0.0
		return next
	var cover_x := guard.position.x - forward * unit.stats.escort_gap
	if forward * (next.x - cover_x) <= 0.0:
		unit.cover_wait = 0.0
		return next
	if hostile and _front_in_contact(unit, guard, target, forward, screen_radius):
		unit.cover_wait = 0.0
		var budget := unit.stats.speed * rules.movement_scale * unit.effects.frost_speed * delta
		var overrun := forward * (position.x - cover_x)
		if overrun >= 0.0 and overrun <= budget:
			# Within a single movement step of the slot: hold progress without
			# backing up for a sub-step correction. A genuine retreat still applies.
			if forward * (next.x - position.x) > 0.0:
				next.x = position.x
		else:
			next.x = move_toward(position.x, cover_x, budget)
			next = position.move_toward(next, budget)
	elif forward * (cover_x - position.x) > 0.0:
		next.x = cover_x
	elif forward * (next.x - position.x) > 0.0:
		unit.cover_wait += delta
		if unit.cover_wait <= MAX_COVER_WAIT:
			next.x = position.x
	return next.clamp(Unit.FIELD_MIN, Unit.FIELD_MAX)


## Only used for positioning. Attack acquisition and impact still test the actual target.
func _front_in_contact(unit: Unit, guard: Unit, target: Unit, forward: int, screen_radius: float) -> bool:
	var distance := unit.position.distance_squared_to(target.position)
	var reach := maxf(unit.stats.reach, target.stats.reach)
	if distance <= reach * reach or guard.effects.engaged_left > 0.0 or unit.effects.threat_left > 0.0:
		return true
	# A shield advancing into a local encounter can cover this march. A parked
	# shield in quiet terrain gets only the ordinary bounded wait.
	if forward * guard.voluntary_velocity.x <= 0.0:
		return false
	var approach_speed := target.stats.speed * rules.movement_scale * target.effects.frost_speed
	var lookout := maxf(screen_radius, target.stats.reach) + approach_speed * MAX_COVER_WAIT
	return minf(distance, guard.position.distance_squared_to(target.position)) <= lookout * lookout


func _damage_after_armor(victim: Unit, base: float, type: int, penetration := 0.0) -> float:
	return Abilities.after_armor(victim, base, type, penetration, rules.physical_reduction_cap)


func _protected_damage(victim: Unit, amount: float, protectors: Array[Unit]) -> float:
	var source := Abilities.aura_source(victim, protectors)
	return amount * (1.0 - source.stats.aura_reduction) if source else amount


func normal_attack_cycle(profile: Stats) -> float:
	return profile.interval * (1.0 if profile.role == Stats.Role.HEALER else rules.attack_interval_scale)


func _finish_attack(unit: Unit, cancelled: bool) -> void:
	unit.clear_attack()
	attack_finished.emit(unit, unit.attack_sequence, cancelled)


func _cancel_attacks() -> void:
	sword_flight.shots.clear()
	for unit in units:
		if unit.sword_art:
			unit.sword_art.clear()
		if unit.is_attacking():
			_finish_attack(unit, true)


func _advance_timed_attack(unit: Unit, teams: Array[Array], hits: Dictionary[Unit, float], heals: Dictionary[Unit, float]) -> void:
	if unit.hp <= 0.0:
		_finish_attack(unit, true)
		return
	var progress := unit.attack_progress()
	var timing := unit.stats.attack_timing
	if unit.attack_phase == Unit.AttackPhase.WINDUP:
		var target: Unit = unit.attack_target.get_ref() if unit.attack_target else null
		var goal := unit.position
		var valid := false
		var release_due := progress + Stats.AttackTiming.BOUNDARY_EPSILON >= timing.hit_ratio
		var is_heal := timing.target_rule == Stats.AttackTiming.TargetRule.PATIENT
		var expected_side := unit.side if is_heal else 1 - unit.side
		if target and target.hp > 0.0 and teams[expected_side].has(target) and unit.stats.can_target(target.stats.layer):
			goal = target.position
			valid = true
		elif unit.attack_castle_side >= 0 and castle_hp[unit.attack_castle_side] > 0:
			goal = _castle_edge(unit.attack_castle_side, unit.position.y)
			valid = true
		# Contact must stay unbroken. Bolts and heals validate range on release.
		if release_due or timing.target_rule == Stats.AttackTiming.TargetRule.CONTACT:
			valid = valid and unit.position.distance_to(goal) <= unit.stats.reach + 0.5
		if is_heal and release_due:
			valid = valid and target != null and target != unit and target.hp < target.stats.max_hp
		if not valid:
			# Forgotten targets stay lost, even if they return before the hit frame.
			unit.attack_target = null
			unit.attack_castle_side = -1
		if release_due:
			unit.attack_phase = Unit.AttackPhase.FOLLOW_THROUGH
			if unit.stats.sword_speed <= 0 or not valid:
				unit.attack_result = Unit.AttackResult.HIT if valid else Unit.AttackResult.MISS
			if valid:
				_resolve_normal_attack(unit, target, goal, teams, hits, heals)
			if unit.stats.sword_speed <= 0 or not valid:
				attack_impact.emit(unit, unit.attack_sequence, valid)
	if progress + Stats.AttackTiming.BOUNDARY_EPSILON >= timing.follow_through_end_ratio:
		unit.attack_phase = Unit.AttackPhase.RECOVERY
	if unit.cooldown <= 0.00001:
		_finish_attack(unit, false)


func _sword_missed(shot: SwordFlight.Shot) -> void:
	if shot.wave == 0:
		_report_sword_impact(shot, false)


func _report_sword_impact(shot: SwordFlight.Shot, landed: bool) -> void:
	var source := shot.source
	if source.is_attacking() and source.attack_sequence == shot.sequence:
		source.attack_result = Unit.AttackResult.HIT if landed else Unit.AttackResult.MISS
	attack_impact.emit(source, shot.sequence, landed)


func _settle_sword(shot: SwordFlight.Shot, valid: bool, hits: Dictionary[Unit, float]) -> void:
	if not valid:
		_sword_missed(shot)
		return
	var source := shot.source
	var stats := source.stats
	if shot.target:
		var raw := shot.damage
		if shot.wave == 0:
			raw *= stats.damage_multiplier_against(shot.target.stats.tags)
			if shot.target.stats.layer & Stats.AIR:
				raw *= stats.air_multiplier
		_add_armored_hit(hits, shot.target, raw, stats, shot.wave > 0)
	else:
		var damage := roundi(shot.damage * stats.castle_multiplier)
		_hit_castle(shot.castle_side, damage, shot.tip(), stats)
	if shot.wave == 0:
		if source.hp > 0 and units.has(source) and not source.sword_art.casting:
			source.sword_art.intent = mini(source.sword_art.intent + 1, stats.intent_limit)
		_report_sword_impact(shot, true)
		attacked.emit(shot.side, source.kind, shot.start, shot.tip())
	sword_landed.emit(shot)


func _try_sword_guard(unit: Unit, previous_hp: float) -> void:
	var s := unit.stats
	var threshold := s.max_hp * s.sword_shield_threshold
	if unit.sword_art.shield_used or s.sword_shield_ratio <= 0:
		return
	if unit.hp > threshold:
		unit.sword_art.shield_pending = false
		return
	if previous_hp > threshold:
		unit.sword_art.shield_pending = true
	if unit.sword_art.shield_pending and unit.effects.shield(s.max_hp * s.sword_shield_ratio, s.sword_shield_duration):
		unit.sword_art.shield_pending = false
		unit.sword_art.shield_used = true
		skill_performed.emit(unit, &"sword_guard")
		skill_effect.emit(unit, &"sword_guard", unit.visual_position(), unit.visual_position(), 0.0)


func _resolve_normal_attack(unit: Unit, target: Unit, goal: Vector2, teams: Array[Array],
		hits: Dictionary[Unit, float], heals: Dictionary[Unit, float]) -> void:
	if unit.stats.sword_speed > 0:
		# Release at the attack pose. Successful contact belongs to the future flight.
		sword_flight.launch(unit, target, -1 if target else 1 - unit.side, unit.visual_position(),
				target.visual_position() if target else goal, unit.stats.damage)
		if not unit.stats.attack_timing:
			unit.cooldown = normal_attack_cycle(unit.stats)
		return
	if unit.stats.role == Stats.Role.HEALER:
		heals[target] = heals.get(target, 0.0) + unit.stats.heal_amount
	elif not target:
		var enemy_side := 1 - unit.side
		var damage := roundi(unit.stats.damage * unit.stats.castle_multiplier * unit.attack_multiplier())
		if unit.stats.siege_charge_cooldown > 0 and unit.effects.siege_left <= 0.000001:
			damage += roundi(unit.stats.siege_charge_damage)
			unit.effects.siege_left = unit.stats.siege_charge_cooldown
			skill_performed.emit(unit, &"siege")
			_show_skill_path(unit, &"siege", unit.visual_position(), goal, 0.0)
		_hit_castle(enemy_side, damage, goal, unit.stats)
	elif unit.stats.splash <= 0.0:
		_record_hit(hits, target, unit.stats, unit.attack_multiplier())
	else:
		var multiplier := unit.attack_multiplier()
		for other: Unit in teams[1 - unit.side]:
			if unit.stats.can_target(other.stats.layer) and other.position.distance_to(goal) <= unit.stats.splash:
				_record_hit(hits, other, unit.stats, multiplier)
	if target and not unit.stats.chain_damage.is_empty():
		Legendary.chain(unit, target, teams[1 - unit.side], hits, _show_skill_path, skill_performed)
	if unit.stats.secondary_limit > 0 or unit.stats.frost_duration > 0 or unit.stats.independent_burn:
		Magic.on_attack(unit, target, teams[1 - unit.side], hits, _show_skill_area, skill_performed)
	if not unit.stats.attack_timing:
		unit.cooldown = normal_attack_cycle(unit.stats)
	attacked.emit(unit.side, unit.kind, unit.visual_position(), target.visual_position() if target else goal)


func _record_hit(hits: Dictionary[Unit, float], victim: Unit, attack: Stats, multiplier: float) -> void:
	var raw := attack.damage * multiplier * attack.damage_multiplier_against(victim.stats.tags)
	if victim.stats.layer & Stats.AIR:
		raw *= attack.air_multiplier
	_add_armored_hit(hits, victim, raw, attack)


func _hit_castle(side: int, damage: int, contact: Vector2, attack: Stats) -> void:
	var previous := castle_hp[side]
	castle_hp[side] = maxi(0, previous - damage)
	if damage > 0:
		_last_castle_hit[side] = match_time
	if previous > castle_hp[side]:
		castle_damage_settled.emit(side, previous - castle_hp[side], contact, &"heavy" if _heavy_attack(attack) else &"damage")


func _add_armored_hit(hits: Dictionary[Unit, float], victim: Unit, raw: float, stats: Stats, hero_skill := false) -> void:
	var dealt := _damage_after_armor(victim, raw, stats.damage_type, stats.armor_penetration)
	hits[victim] = hits.get(victim, 0.0) + dealt
	if not damage_settled.has_connections():
		return
	_note_armor_block(victim, raw, dealt)
	if hero_skill:
		_note_hero_hit(victim, dealt)
	elif _heavy_attack(stats):
		_heavy_contributions[victim] = _heavy_contributions.get(victim, 0.0) + dealt


func _heavy_attack(stats: Stats) -> bool:
	return stats.experience_class == Stats.ExperienceClass.HEAVY or (stats.tags & Stats.Tag.SIEGE) != 0 or stats.id == &"crossbowman"


func _note_spell_contact(victim: Unit, dealt: float, caster: Unit, skill: StringName) -> void:
	_note_hero_hit(victim, dealt)
	hero_magic_recipient.emit(caster, skill, victim)


func _note_hero_hit(victim: Unit, dealt: float) -> void:
	if damage_settled.has_connections():
		_hero_contributions[victim] = _hero_contributions.get(victim, 0.0) + dealt


func _note_armor_block(victim: Unit, raw: float, dealt: float) -> void:
	if victim.stats.id == &"knight" and dealt < raw and damage_settled.has_connections():
		_armor_blocks[victim] = true


func _damage_category(victim: Unit, total: float) -> StringName:
	# A simultaneous mixed settlement has one HP delta. Give it neutral styling:
	# assigning the whole amount to a hero would overstate that skill's damage.
	if _hero_contributions.has(victim) and is_equal_approx(_hero_contributions[victim], total):
		return &"hero_skill"
	if _heavy_contributions.has(victim) and is_equal_approx(_heavy_contributions[victim], total):
		return &"heavy"
	return &"damage"


func _try_royal_judgment(unit: Unit, enemies: Array, hits: Dictionary[Unit, float]) -> void:
	var stats := unit.stats
	var targets := Magic.nearby(unit.position, enemies, stats.judgment_radius, stats.target_mask)
	if targets.is_empty():
		return
	var count := mini(targets.size(), stats.judgment_limit)
	for index in count:
		var victim := targets[index]
		_add_armored_hit(hits, victim, stats.judgment_damage, stats, true)
		skill_effect.emit(unit, &"royal_judgment", unit.visual_position(), victim.visual_position(), 0.0)
	unit.effects.judgment_left = stats.judgment_cooldown
	skill_performed.emit(unit, &"royal_judgment")
	if knight_hero_skill_resolved.has_connections():
		knight_hero_skill_resolved.emit(unit, &"royal_judgment", targets.slice(0, count))


func _try_piercing_arrow(unit: Unit, target: Unit, enemies: Array, hits: Dictionary[Unit, float]) -> void:
	if unit.position.distance_squared_to(target.position) > unit.stats.reach ** 2:
		return
	var victims := Abilities.piercing_victims(unit, target, enemies, _castle_edge(BLUE, 600).x, _castle_edge(RED, 600).x)
	if victims.is_empty():
		return
	for victim in victims:
		_add_armored_hit(hits, victim, unit.stats.piercing_damage, unit.stats, true)
	unit.skill_left = unit.stats.piercing_interval
	skill_performed.emit(unit, &"piercing")
	var end: Vector2 = victims.back().visual_position()
	piercing_fired.emit(unit.side, unit.visual_position(), end)
	skill_effect.emit(unit, &"piercing", unit.visual_position(), end, 0.0)
	knight_hero_skill_resolved.emit(unit, &"piercing", victims)


func _show_skill_area(unit: Unit, action: StringName, at: Vector2, radius: float) -> void:
	magic_cast.emit(unit.side, action, at, radius)
	skill_effect.emit(unit, action, at, at, radius)


func _show_skill_path(unit: Unit, action: StringName, origin: Vector2, target: Vector2, half_angle: float) -> void:
	spell_path.emit(unit.side, action, origin, target, half_angle)
	skill_effect.emit(unit, action, origin, target, half_angle)


func _separate_bodies(staging := false) -> void:
	var ordered: Array[Unit] = units.duplicate()
	for pass_index in 3:
		ordered.sort_custom(func(a: Unit, b: Unit): return a.position.x < b.position.x)
		var separated := false
		var corrections := PackedVector2Array()
		corrections.resize(ordered.size())
		for i in ordered.size():
			var a := ordered[i]
			for j in range(i + 1, ordered.size()):
				var b := ordered[j]
				var offset := b.position - a.position
				if offset.x >= Unit.BODY_DIAMETER:
					break
				var squared := offset.length_squared()
				if squared >= Unit.BODY_DIAMETER * Unit.BODY_DIAMETER or (a.stats.layer & b.stats.layer) == 0:
					continue
				var distance := sqrt(squared)
				var normal := offset / distance if distance > 0.001 else Vector2.from_angle((a.serial + b.serial) * 2.4)
				var push := normal * (Unit.BODY_DIAMETER - distance) * 0.5
				corrections[i] -= push
				corrections[j] += push
				separated = true
		if not separated:
			break
		for i in ordered.size():
			var unit := ordered[i]
			unit.position = (unit.position + corrections[i]).clamp(Unit.FIELD_MIN, Unit.FIELD_MAX)
			if staging:
				if unit.side == BLUE:
					unit.position.x = minf(unit.position.x, PREPARATION_EDGE)
				else:
					unit.position.x = maxf(unit.position.x, 1920.0 - PREPARATION_EDGE)


func _update_reminders(delta: float) -> void:
	if not rules.reminders_enabled:
		return
	for side in 2:
		if not is_human(side):
			continue
		reminder_left[side] = maxf(0.0, reminder_left[side] - delta)
		danger_left[side] = maxf(0.0, danger_left[side] - delta)
		if preparation_left <= 0.0 and match_time >= _next_danger_notice[side] and _castle_in_danger(side):
			_next_danger_notice[side] = match_time + REMINDER_GAP
			danger_left[side] = REMINDER_SECONDS
			reminder_left[side] = REMINDER_SECONDS
			reminder_requested.emit(side, DANGER_REMINDER)
		elif reminder_left[side] == 0.0 and match_time >= _next_idle_notice[side] and match_time - _last_recruit[side] >= RECRUIT_IDLE_SECONDS:
			for kind in unit_types.size():
				if can_summon(side, kind):
					_next_idle_notice[side] = match_time + REMINDER_GAP
					reminder_left[side] = REMINDER_SECONDS
					reminder_requested.emit(side, RECRUIT_REMINDER)
					break


func _castle_in_danger(side: int) -> bool:
	if castle_hp[side] < rules.castle_health * 0.3 or match_time - _last_castle_hit[side] < 1.0:
		return true
	var edge := _castle_edge(side, 600).x
	for unit in units:
		if unit.side != side and unit.stats.damage > 0 and absf(unit.position.x - edge) <= DANGER_DISTANCE:
			return true
	return false
