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
const MATCH_RUNS := 8
const QUIZ_SECONDS := 720.0
const OBSERVATION_SECONDS := 300.0
const EARLY_DELAY := 22.0

enum Profile { SLOW, STEADY, CAREFUL, OCCASIONAL, QUICK, BLIND, ELIMINATE }
const NAMES := ["10s-perfect", "8s-perfect", "6s-perfect", "6s-80%", "3s-perfect", "blind", "eliminate"]
const SOLVE_SECONDS := [10.0, 8.0, 6.0, 6.0, 3.0, 0.25, 0.25]
const BASIC := [Kind.KNIGHT, Kind.ARCHER, Kind.SWORDSMAN]
const ADVANCED := [Kind.GOLEM, Kind.MAGE, Kind.ARCHER, Kind.PRIEST, Kind.KNIGHT, Kind.SWORDSMAN]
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
	print("Quiz-only: mean math crystals/min, XP/min, accepted attempts correct, magic/legend seconds (median [min,max], reached/observed).")
	for p in NAMES.size():
		var runs := _group(p, QUIZ_RUNS, false, false)
		_quiz_summary(p, runs)
	print("Duels: focal profile vs 6s-80%; balanced colors, manual rotating unlocked roster, same seeds and recruitment order across paired conditions.")
	print("XP sources are percentages of focal XP. Age times omit unreached observations. Gap is peak ages and pooled fraction of battle time in different ages.")
	for p in NAMES.size():
		_match_summary(NAMES[p], _group(p, MATCH_RUNS, true, true))
	print("Early deployment: identical 6s-80% profiles; focal starts recruitment at 0s; opponent at 0s or 22s, both answer from 0s.")
	for other_delay in [0.0, EARLY_DELAY]:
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
	var replicate := floori(trial / 2.0) if battle else trial
	var focal := trial % 2 if battle else Sim.BLUE
	var trial_seed := BASE_SEED + replicate * 1009
	seed(trial_seed)
	var rules := DEFAULT_RULES.duplicate(true) as Rules
	rules.spring_enabled = spring
	var m := Sim.new(rules)
	var other := 1 - focal
	var learners: Array[Learner] = [null, null]
	learners[focal] = Learner.new(profile, trial_seed + 31)
	learners[other] = Learner.new(Profile.OCCASIONAL, trial_seed + 79)
	var rotation: Array[int] = [0, 0]
	rotation[focal] = replicate % BASIC.size()
	rotation[other] = (replicate + 1) % BASIC.size()
	var sources: Array[Dictionary] = [{}, {}]
	m.experience_gained.connect(func(side: int, amount: int, source: StringName):
		sources[side][source] = sources[side].get(source, 0) + amount)
	var reached := [-1.0, -1.0]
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
				var plan: Array = ADVANCED if m.ages[side] >= Rules.Age.MAGIC else BASIC
				if m.summon(side, plan[rotation[side] % plan.size()]):
					rotation[side] += 1
		var before := m.match_time
		var gap := absi(m.ages[0] - m.ages[1])
		m.step(STEP)
		if gap:
			gap_seconds += m.match_time - before
		peak_gap = maxi(peak_gap, maxi(gap, absi(m.ages[0] - m.ages[1])))
		for age in [Rules.Age.MAGIC, Rules.Age.LEGENDARY]:
			if reached[age - 1] < 0.0 and m.ages[focal] >= age:
				reached[age - 1] = m.match_time
		if not sampled_lead and m.match_time >= 45.0 - 0.000001:
			sampled_lead = true
			if m.experience[0] != m.experience[1]:
				leader_at_45 = 0 if m.experience[0] > m.experience[1] else 1
	for side in 2:
		var accounted := 0
		for source in sources[side]:
			accounted += int(sources[side][source])
		if accounted != m.experience[side] or learners[side].attempts < 0:
			failures += 1
	return {"seconds": m.match_time, "xp": m.experience[focal], "sources": sources[focal],
		"crystals": learners[focal].math_crystals, "correct": learners[focal].correct,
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
			times.append(r.ages[slot])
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
	for key in [&"math", &"combat", &"spring", &"study"]:
		var source_total := 0
		for r in runs:
			source_total += int(r.sources.get(key, 0))
			peak = maxi(peak, r.peak)
		shares.append("%.1f" % (100.0 * source_total / maxf(1.0, xp)))
	print("%s time=%.1fs XP/min=%.2f share(math/kill/spring/study)=%s magic=%s legend=%s peak=%d gap=%.1f%% wins=%d/%d preLegend=%d/%d leader45wins=%d/%d censored=%d" % [
		label, seconds / runs.size(), 60.0 * xp / seconds, "/".join(shares), _age_time(runs, 0), _age_time(runs, 1),
		peak, 100.0 * _sum(runs, "gap") / seconds, int(_sum(runs, "won")), int(_sum(runs, "finished")),
		int(_sum(runs, "pre_legend")), int(_sum(runs, "finished")), int(_sum(runs, "leader_won")),
		int(_sum(runs, "leader_observed")), runs.size() - int(_sum(runs, "finished"))])
