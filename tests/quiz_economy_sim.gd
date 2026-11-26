extends "res://tests/smoke.gd"
## One-minute scenarios driven by scripted answer behaviors in the real simulation.

const Sim = preload("res://scripts/combat/simulation.gd")
const Kind := Sim.Stats.Kind
const TRIALS := 32
const SAMPLE_SECONDS := 60
const SAMPLE_STEP := 0.25
const PLAN := [Kind.KNIGHT, Kind.ARCHER, Kind.SPEARMAN, Kind.SWORDSMAN, Kind.LIGHT_CAVALRY, Kind.CROSSBOWMAN]

enum Behavior { SLOW_ACCURATE, FAST_ACCURATE, RANDOM_GUESS, OCCASIONAL_ERROR, ELIMINATING_GUESS }


func _run() -> void:
	seed(24931)
	var labels := ["slow accurate", "fast accurate", "random guess", "occasional error", "eliminating guess"]
	_sample(labels, Sim.Rules.new().correct_answer_reward)
	# Repeat the previous teacher three-crystal scenario to catch changes to quiz timing or correction rewards.
	var totals := _sample(labels, 3)
	_check(totals[Behavior.FAST_ACCURATE] > totals[Behavior.SLOW_ACCURATE], "fast accurate play keeps its normal advantage")
	_check(totals[Behavior.RANDOM_GUESS] < totals[Behavior.SLOW_ACCURATE], "blind guesses earn less with the original three-crystal preset")
	_check(totals[Behavior.ELIMINATING_GUESS] < totals[Behavior.SLOW_ACCURATE], "guesses without replacement earn less with the original preset")
	_check(totals[Behavior.OCCASIONAL_ERROR] > totals[Behavior.RANDOM_GUESS], "an occasional error outperforms blind tapping with the original preset")
	_finish()


func _sample(labels: Array, reward: int) -> Array:
	seed(24931)
	var totals := []
	print("Teacher first-correct crystal reward: ", reward)
	for behavior in labels.size():
		var earned := 0
		var correct := 0
		var attempts := 0
		var recruits := 0
		for trial in TRIALS:
			var result := _trial(behavior, reward)
			earned += result[0]
			correct += result[1]
			attempts += result[2]
			recruits += result[3]
		print("%s | %.2f crystals/min | %.1f%% correct per attempt | %.2f recruits/min" % [
			labels[behavior], float(earned) / TRIALS, 100.0 * correct / attempts, float(recruits) / TRIALS])
		totals.append(earned)
	return totals


func _trial(behavior: int, reward: int) -> Array[int]:
	var rules := Sim.Rules.new()
	rules.preparation_seconds = SAMPLE_SECONDS
	rules.evolution_enabled = false
	rules.correct_answer_reward = reward
	rules.reminders_enabled = false
	var model := Sim.new(rules)
	var question := model.begin_question(0)
	var completed := 0
	var correct := 0
	var attempts := 0
	var earned := 0
	var recruits := 0
	var eliminated: Array[int] = []
	var solve_seconds: float = [8.0, 3.0, 0.25, 6.0, 0.25][behavior]
	var answer_at := solve_seconds
	for tick in range(1, roundi(SAMPLE_SECONDS / SAMPLE_STEP) + 1):
		model.step(SAMPLE_STEP)
		var elapsed := tick * SAMPLE_STEP
		if question.is_empty():
			question = model.begin_question(0)
			answer_at = elapsed + solve_seconds
		if not question.is_empty() and elapsed >= answer_at and model.question_lock_left(0) == 0:
			var choice: int = question.correct
			match behavior:
				Behavior.RANDOM_GUESS:
					choice = question.answers.pick_random()
				Behavior.ELIMINATING_GUESS:
					var remaining: Array = question.answers.filter(func(value: int): return value not in eliminated)
					choice = remaining.pick_random()
				Behavior.OCCASIONAL_ERROR:
					if completed % 5 == 4 and eliminated.is_empty():
						choice = question.answers[(question.answers.find(choice) + 1) % 3]
			attempts += 1
			var stock := model.crystals[0]
			var result := model.answer_question(0, question.token, choice)
			earned += model.crystals[0] - stock
			match result:
				&"correct", &"corrected":
					completed += 1
					correct += 1
					eliminated.clear()
					question = model.begin_question(0)
					answer_at = elapsed + solve_seconds
				&"wrong":
					eliminated.append(choice)
					var retry_seconds := 2.0 if behavior == Behavior.OCCASIONAL_ERROR else SAMPLE_STEP
					answer_at = elapsed + model.question_lock_left(0) + retry_seconds
				&"missed":
					completed += 1
					eliminated.clear()
					question = {}
		if model.summon(0, PLAN[recruits % PLAN.size()]):
			recruits += 1
	return [earned, correct, attempts, recruits]
