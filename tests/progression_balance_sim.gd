extends SceneTree
## Reproducible, accelerated experiments using the production quiz and combat simulation.
## godot --headless --path . --script res://tests/progression_balance_sim.gd

const Sim = preload("res://scripts/combat/simulation.gd")
const Rules = Sim.Rules
const Kind = Sim.Stats.Kind
const DEFAULT_RULES = preload("res://resources/combat/battle_rules.tres")
const BASE_SEED := 24931
const STEP := 0.25
const QUIZ_RUNS := 16
const MATCH_RUNS := 16
const QUIZ_SECONDS := 720.0
const OBSERVATION_SECONDS := 600.0
const LATE_RECRUIT_SECONDS := 12.0

enum Profile { SLOW, STEADY, CAREFUL, OCCASIONAL, QUICK, BLIND, ELIMINATE }
const NAMES := ["10s-perfect", "8s-perfect", "6s-perfect", "6s-80%", "3s-perfect", "blind", "eliminate"]
const SOLVE_SECONDS := [10.0, 8.0, 6.0, 6.0, 3.0, 0.25, 0.25]
const BASIC := [Kind.KNIGHT, Kind.ARCHER, Kind.SPEARMAN, Kind.LIGHT_CAVALRY, Kind.CROSSBOWMAN,
	Kind.CATAPULT, Kind.SWORDSMAN, Kind.CAPTAIN, Kind.ARCHER, Kind.SHARPSHOOTER]

const SOURCE_GROUPS := [
	[&"math", &"learning_bonus", &"study"], [&"summon", &"combat"], [&"spring", &"recapture"], [&"growth"],
]
var failures := 0


class Learner:
	var profile: int
	var rng := RandomNumberGenerator.new()
	var question: Dictionary
	var ready_at := 0.0
	var attempts := 0
	var correct := 0
	var math_crystals := 0

	func _init(behavior: int, trial_seed: int) -> void:
		profile = behavior
		rng.seed = trial_seed

	func update(model: Sim, side: int) -> void:
		if question.is_empty():
			question = model.begin_question(side)
			if question.is_empty():
				return
			ready_at = model.match_time + SOLVE_SECONDS[profile]
		if model.match_time + 0.000001 < ready_at:
			return
		var choice: int = question.correct
		var retry: bool = question.errors > 0
		# Sampling success first keeps paired runs comparable across question shuffles.
		# Only success/failure matters to the model; an incorrect choice is always a shown option.
		var chance := 1.0
		match profile:
			Profile.OCCASIONAL: chance = 0.85 if retry else 0.80
			Profile.BLIND: chance = 1.0 / 3.0
			Profile.ELIMINATE: chance = 0.5 if retry else 1.0 / 3.0
		if rng.randf() >= chance:
			choice = question.answers[(question.answers.find(choice) + (2 if retry else 1)) % 3]
		var balance := model.crystals[side]
		var result := model.answer_question(side, question.token, choice)
		attempts += 1
		math_crystals += model.crystals[side] - balance
		match result:
			&"wrong":
				question = model.active_questions[side].duplicate()
				ready_at = model.match_time + model.question_lock_left(side) + (2.0 if profile == Profile.OCCASIONAL else STEP)
			&"correct", &"corrected":
				correct += 1
				question = model.begin_question(side)
				ready_at = model.match_time + SOLVE_SECONDS[profile]
			&"missed":
				question = {} # begin_question enforces the full answer reveal interval.
			_:
				push_error("Unexpected answer result: %s" % result)
				attempts = -1000000


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("Seed=%d quiz=%d x %.0fs, matched duels=%d per scenario, observation cap=%.0fs; no changes to rewards, gates, HP or preparation."
		% [BASE_SEED, QUIZ_RUNS, QUIZ_SECONDS, MATCH_RUNS, OBSERVATION_SECONDS])
	print("Quiz-only control (time XP disabled): mean crystals and XP/min, accuracy, ages from kickoff incl. prep.")
	for p in NAMES.size():
		var runs := _group(p, QUIZ_RUNS, false, false)
		_quiz_summary(p, runs)
	var growth := Sim.new(DEFAULT_RULES.duplicate(true))
	growth.step(growth.rules.preparation_seconds + 250)
	var at_magic := growth.experience.duplicate()
	growth.step(500)
	print("No purchases/quiz/occupants: 250 formal seconds XP=%s; 750 seconds XP=%s, stock=%s" % [at_magic, growth.experience, growth.crystals])
	if at_magic != [50, 50] or growth.experience != [150, 150] or growth.ages != [Rules.Age.LEGENDARY, Rules.Age.LEGENDARY] or growth.crystals != [4, 4]:
		failures += 1
	print("Duels: focal profile vs 6s-80%; balanced colors, manual rotating unlocked roster, same seeds and recruitment order across paired conditions.")
	print("Full matches: age times from formal combat start, median [min,max] of reached. Duration includes setup. Income excludes starting crystals.")
	for p in NAMES.size():
		_match_summary(NAMES[p], _group(p, MATCH_RUNS, true, true))
	print("Early deployment: identical 6s-80% profiles; focal starts recruitment at 0s; opponent at 0s or 12s after preparation, both answer from 0s.")
	for other_delay in [0.0, DEFAULT_RULES.preparation_seconds + LATE_RECRUIT_SECONDS]:
		for spring in [false, true]:
			_match_summary("early(delay=%.0f,well=%s)" % [other_delay, spring],
				_group(Profile.OCCASIONAL, MATCH_RUNS, true, spring, other_delay))
	if failures:
		printerr("Simulation consistency checks failed: ", failures)
	quit(1 if failures else 0)


func _group(profile: int, count: int, battle: bool, spring: bool, delay := 0.0) -> Array:
	var runs := []
	for i in count:
		runs.append(_trial(profile, i, battle, spring, delay))
	return runs


func _trial(profile: int, trial: int, battle: bool, spring: bool, delay: float) -> Dictionary:
	# Two color assignments for each match seed. Rotate the preferred opening unit between seeds.
	var replicate := floori(trial / 4.0) if battle else trial
	var opening := floori(trial / 2.0) % 2 if battle else 0
	var focal := trial % 2 if battle else Sim.BLUE
	var trial_seed := BASE_SEED + replicate * 1009
	seed(trial_seed)
	var rules := DEFAULT_RULES.duplicate(true) as Rules
	rules.spring_enabled = spring
	if not battle:
		rules.growth_experience = 0
	var m := Sim.new(rules)
	var plans: Array[Array] = [BASIC, [], []]
	for kind in m.unit_types.size():
		var age := m.unit_types[kind].minimum_age
		if age != Rules.Age.KNIGHT and m.unit_types[kind].recruitable:
			plans[age].append(kind)
	var other := 1 - focal
	var learners: Array[Learner] = [null, null]
	learners[focal] = Learner.new(profile, trial_seed + (31 if opening == 0 else 79))
	learners[other] = Learner.new(Profile.OCCASIONAL, trial_seed + (79 if opening == 0 else 31))
	var rotation: Array[int] = [0, 0]
	rotation[focal] = (replicate + opening) % BASIC.size()
	rotation[other] = (replicate + 1 - opening) % BASIC.size()
	var sources: Array[Dictionary] = [{}, {}]
	m.experience_gained.connect(func(side: int, amount: int, source: StringName):
		sources[side][source] = sources[side].get(source, 0) + amount)
	var purchases := [0, 0]
	var heroes := [0, 0]
	var spent := [0, 0]
	var well_crystals := [0, 0]
	m.spring_produced.connect(func(side: int, amount: int, _xp: int): well_crystals[side] += amount)
	var roster := m.units
	m.recruited.connect(func(side: int):
		var recruit := roster.back() as Sim.Unit
		purchases[side] += 1
		spent[side] += recruit.stats.cost
		if recruit.stats.is_hero():
			heroes[side] += 1)
	var reached := [-1.0, -1.0]
	var prep_xp := -1
	var clock_ref: WeakRef = weakref(m)
	m.age_advanced.connect(func(side: int, previous: int, next: int):
		if side == focal:
			for age in range(previous + 1, next + 1):
				reached[age - 1] = clock_ref.get_ref().match_time)

	var gap_seconds := 0.0
	var peak_gap := 0
	var leader_at_45 := -1
	var sampled_lead := false
	var horizon := OBSERVATION_SECONDS if battle else QUIZ_SECONDS
	while m.winner == -1 and m.match_time + 0.000001 < horizon:
		for side in 2:
			if not battle and side != focal:
				continue
			learners[side].update(m, side)
			if battle and (side == focal or m.match_time >= delay - 0.000001):
				var plan: Array = plans[m.ages[side]]
				for offset in plan.size():
					var kind: int = plan[(rotation[side] + offset) % plan.size()]
					# Saving for the next planned recruit is intentional. Skip occupied hero slots.
					if not m.is_unlocked(side, kind) or m.cooldown_left(side, kind) > 0.0:
						continue
					if m.hero_alive(side, kind):
						continue
					if m.summon(side, kind):
						rotation[side] += offset + 1
					break
		var before := m.match_time
		var gap := absi(m.ages[0] - m.ages[1])
		m.step(STEP)
		if gap:
			gap_seconds += m.match_time - before
		peak_gap = maxi(peak_gap, maxi(gap, absi(m.ages[0] - m.ages[1])))
		if prep_xp < 0 and m.preparation_left == 0.0:
			prep_xp = m.experience[focal]
		if not sampled_lead and m.match_time >= 45.0 - 0.000001:
			sampled_lead = true
			if m.experience[0] != m.experience[1]:
				leader_at_45 = 0 if m.experience[0] > m.experience[1] else 1
	for side in 2:
		var accounted := 0
		for source in sources[side]:
			accounted += int(sources[side][source])
		var income: int = learners[side].math_crystals + well_crystals[side]
		if accounted != m.experience[side] or learners[side].attempts < 0 or m.crystals[side] != rules.initial_crystals + income - spent[side]:
			failures += 1
	return {"seconds": m.match_time, "xp": m.experience[focal], "sources": sources[focal],
		"crystals": learners[focal].math_crystals + well_crystals[focal], "math_income": learners[focal].math_crystals,
		"ordinary": purchases[focal] - heroes[focal], "heroes": heroes[focal], "def_damage": m.defense_damage[focal],
		"xp_diff": m.experience[focal] - m.experience[other], "prep_xp": prep_xp,
		"prep_magic": prep_xp >= rules.magic_experience, "prep_duration": rules.preparation_seconds if battle else 0.0,
		"correct": learners[focal].correct,
		"attempts": learners[focal].attempts, "ages": reached, "gap": gap_seconds, "peak": peak_gap,
		"finished": m.winner >= 0, "won": m.winner == focal,
		"pre_legend": m.winner >= 0 and maxi(m.ages[0], m.ages[1]) < Rules.Age.LEGENDARY,
		"leader_observed": leader_at_45 >= 0 and m.winner in [Sim.BLUE, Sim.RED],
		"leader_won": leader_at_45 >= 0 and m.winner == leader_at_45}


func _sum(runs: Array, field: String) -> float:
	var total := 0.0
	for r in runs:
		total += float(r[field])
	return total


func _age_time(runs: Array, slot: int) -> String:
	var times: Array[float] = []
	for r in runs:
		if r.ages[slot] >= 0:
			times.append(snappedf(r.ages[slot] - r.prep_duration, 0.01))
	if times.is_empty():
		return "--(0/%d)" % runs.size()
	times.sort()
	var middle := floori(times.size() / 2.0)
	var median := (times[middle] + times[(times.size() - 1) / 2]) * 0.5
	return "%.1f[%.1f,%.1f](%d/%d)" % [median, times.front(), times.back(), times.size(), runs.size()]


func _quiz_summary(profile: int, runs: Array) -> void:
	var minutes := _sum(runs, "seconds") / 60.0
	print("%s crystals/min=%.2f XP/min=%.2f correct/attempt=%.1f%% magic=%s legend=%s" % [NAMES[profile],
		_sum(runs, "crystals") / minutes, _sum(runs, "xp") / minutes, 100.0 * _sum(runs, "correct") / _sum(runs, "attempts"),
		_age_time(runs, 0), _age_time(runs, 1)])


func _match_summary(label: String, runs: Array) -> void:
	var seconds := _sum(runs, "seconds")
	var xp := _sum(runs, "xp")
	var peak := 0
	var shares := PackedStringArray()
	for group: Array in SOURCE_GROUPS:
		var source_total := 0
		for r in runs:
			for key: StringName in group:
				source_total += int(r.sources.get(key, 0))
			peak = maxi(peak, r.peak)
		shares.append("%.1f" % (100.0 * source_total / maxf(1.0, xp)))
	print(("%s time=%.1f crystal/min=%.2f(math=%.2f) XP/min=%.2f share(learn/army/well/growth)=%s magic=%s legend=%s " +
		"prepXP=%.1f earlyII=%d troops=%.2f heroes=%.2f defense=%.1f xpDiff=%+.1f peak=%d gap=%.1f%% wins=%d/%d preLegend=%d/%d leader45wins=%d/%d censored=%d") % [
		label, seconds / runs.size(), 60 * _sum(runs, "crystals") / seconds, 60 * _sum(runs, "math_income") / seconds,
		60.0 * xp / seconds, "/".join(shares), _age_time(runs, 0), _age_time(runs, 1), _sum(runs,"prep_xp") / runs.size(),
		int(_sum(runs, "prep_magic")), _sum(runs,"ordinary") / runs.size(), _sum(runs,"heroes") / runs.size(),
		_sum(runs,"def_damage") / runs.size(), _sum(runs,"xp_diff") / runs.size(),
		peak, 100.0 * _sum(runs, "gap") / seconds, int(_sum(runs, "won")), int(_sum(runs, "finished")),
		int(_sum(runs, "pre_legend")), int(_sum(runs, "finished")), int(_sum(runs, "leader_won")),
		int(_sum(runs, "leader_observed")), runs.size() - int(_sum(runs, "finished"))])
