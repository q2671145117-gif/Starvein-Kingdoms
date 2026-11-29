extends SceneTree
## Run unchanged on each version under comparison. Every MATCH line is JSON.
## godot --headless --path . --script res://tests/match_tempo_sim.gd

const Sim := preload("res://scripts/combat/simulation.gd")
const Rules = Sim.Rules
const DEFAULT_RULES := preload("res://resources/combat/battle_rules.tres")
const BASE_SEED := 30847
const TRIALS := 4
const STEP := 0.25
const HORIZON := 600.0
const LEADER_SAMPLE := 60.0
const STAGGERED_RECRUITMENT := 42.0
const ANSWER_SECONDS := [6.0, 8.0, 12.0]
const FIRST_TRY_ACCURACY := [0.90, 0.80, 0.75]

var _failures := 0


class Learner:
	var period: float
	var accuracy: float
	var next_answer: float
	var random := RandomNumberGenerator.new()

	func _init(seconds: float, first_try_accuracy: float, trial_seed: int) -> void:
		period = seconds
		accuracy = first_try_accuracy
		random.seed = trial_seed
		next_answer = period + random.randi_range(0, 3) * STEP

	func try_answer(model: Sim, side: int) -> int:
		if model.match_time + 0.000001 < next_answer:
			return 0
		var question := model.begin_question(side)
		if question.is_empty():
			return -1
		var answer: int = question.correct
		if question.errors == 0 and random.randf() >= accuracy:
			answer = question.answers[(question.answers.find(answer) + 1) % question.answers.size()]
		var balance := model.crystals[side]
		var outcome := model.answer_question(side, question.token, answer)
		match outcome:
			&"wrong":
				next_answer += model.question_lock_left(side) + STEP
			&"correct", &"corrected":
				next_answer += period
			_:
				return -1
		return model.crystals[side] - balance


func _initialize() -> void:
	for difficulty in [-1, 0, 1, 2]:
		for profile in ANSWER_SECONDS.size():
			for trial in TRIALS:
				print("MATCH ", JSON.stringify(_run_match(difficulty, profile, trial)))
	print("Match tempo: %d trials, %d accounting or answer failures" %
		[4 * ANSWER_SECONDS.size() * TRIALS, _failures])
	quit(1 if _failures > 0 else 0)


func _run_match(difficulty: int, profile: int, trial: int) -> Dictionary:
	var trial_seed := BASE_SEED + trial * 1009
	seed(trial_seed)
	var model := Sim.new(DEFAULT_RULES, difficulty >= 0, difficulty)
	var learners: Array[Learner] = [null, null]
	var plans: Array[Array] = [[], [], []]
	for kind in model.unit_types.size():
		var stats := model.unit_types[kind]
		if stats.recruitable:
			plans[stats.minimum_age].append(kind)
	for plan in plans:
		plan.sort_custom(func(a: int, b: int) -> bool:
			return model.unit_types[a].display_order < model.unit_types[b].display_order)
	var rotation := [trial, trial + 1]
	for side in 2:
		model.set_auto_enabled(side, false)
		if model.is_human(side):
			learners[side] = Learner.new(ANSWER_SECONDS[profile], FIRST_TRY_ACCURACY[profile],
				trial_seed + 37 * (side + 1))

	var purchases := [0, 0]
	var spent := [0, 0]
	var math_income := [0, 0]
	var field_income := [0, 0]
	var upgrade_times := [[-1.0, -1.0], [-1.0, -1.0]]
	var last_purchase := [0.0, 0.0]
	var max_purchase_gap := [0.0, 0.0]
	var max_population := [0, 0]
	var leading_side := -1
	var sample_taken := false
	var income_gap_at_sample := 0
	var empty_seconds := 0.0
	var max_empty_seconds := 0.0
	# Signal closures use a weak reference so each 600-second trial can release its model.
	var match_ref: WeakRef = weakref(model)
	model.recruited.connect(func(side: int) -> void:
		var match_model: Sim = match_ref.get_ref()
		purchases[side] += 1
		spent[side] += match_model.units.back().stats.cost
		max_purchase_gap[side] = maxf(max_purchase_gap[side], match_model.match_time - last_purchase[side])
		last_purchase[side] = match_model.match_time)
	model.age_advanced.connect(func(side: int, previous: int, next: int) -> void:
		for age in range(previous + 1, next + 1):
			upgrade_times[side][age - 1] = match_ref.get_ref().match_time)

	while model.winner < 0 and model.match_time + 0.000001 < HORIZON:
		var before := model.match_time
		for side in 2:
			if not model.is_human(side):
				continue
			var reward := learners[side].try_answer(model, side)
			if reward < 0:
				_failures += 1
			else:
				math_income[side] += reward
			# Alternate the early advantage by seat in the symmetric-answer local scenarios.
			if difficulty >= 0 or side == trial % 2 or before + 0.000001 >= STAGGERED_RECRUITMENT:
				_recruit(model, side, plans[model.ages[side]], rotation)
		var balances := model.crystals.duplicate()
		var paid := spent.duplicate()
		model.step(STEP)
		for side in 2:
			# Balance movement plus known spending isolates non-quiz income.
			var received: int = model.crystals[side] - balances[side] + spent[side] - paid[side]
			field_income[side] += received
			if received < 0:
				_failures += 1
			max_population[side] = maxi(max_population[side], model.population_used(side))
		if not sample_taken and model.match_time + 0.000001 >= LEADER_SAMPLE:
			sample_taken = true
			if model.experience[0] != model.experience[1]:
				leading_side = Sim.BLUE if model.experience[0] > model.experience[1] else Sim.RED
				income_gap_at_sample = _income_gap(leading_side, math_income, field_income)
		if model.preparation_left <= 0 and model.units.is_empty():
			empty_seconds += maxf(0.0, model.match_time - maxf(before, model.rules.preparation_seconds))
			max_empty_seconds = maxf(max_empty_seconds, empty_seconds)
		else:
			empty_seconds = 0.0

	for side in 2:
		if model.crystals[side] != model.rules.initial_crystals + math_income[side] + field_income[side] - spent[side]:
			_failures += 1
		max_purchase_gap[side] = maxf(max_purchase_gap[side], model.match_time - last_purchase[side])
		if max_population[side] > model.population_limit(side):
			_failures += 1
	return {"seed": trial_seed, "difficulty": difficulty, "answer_s": ANSWER_SECONDS[profile],
		"first_try_accuracy": FIRST_TRY_ACCURACY[profile], "seconds": model.match_time, "winner": model.winner,
		"purchases": purchases, "math_income": math_income, "field_income": field_income,
		"balance": model.crystals, "upgrades": upgrade_times, "max_population": max_population,
		"leading_side_at_60": leading_side, "income_gap_at_60": income_gap_at_sample,
		"income_gap_end": _income_gap(leading_side, math_income, field_income) if leading_side >= 0 else 0,
		"longest_buy_gap": max_purchase_gap, "longest_empty": max_empty_seconds}


func _recruit(model: Sim, side: int, plan: Array, rotation: Array) -> void:
	for offset in plan.size():
		var kind: int = plan[(rotation[side] + offset) % plan.size()]
		if model.cooldown_left(side, kind) > 0.0 or model.hero_alive(side, kind):
			continue
		# Wait until we can afford this planned unit.
		if model.summon(side, kind):
			rotation[side] += offset + 1
		return


func _income_gap(leader: int, math_income: Array, field_income: Array) -> int:
	var other := 1 - leader
	return math_income[leader] + field_income[leader] - math_income[other] - field_income[other]
