extends "res://tests/smoke.gd"
## Ore gates the permanent math panels. Drive only the production model and its simulation clock.

const Sim := preload("res://scripts/combat/simulation.gd")
const DT := 1.0 / 60.0


class Events:
	var ore: Array = [[], []]
	var settlements: Array = [[], []]

	func _init(model: Sim) -> void:
		model.ore_collected.connect(func(side, ore_id): ore[side].append(ore_id))
		model.refinement_finished.connect(func(side, ore_id, result, crystals_added):
			settlements[side].append([ore_id, result, crystals_added]))


func _run() -> void:
	for period in [5, 8, 10]:
		_test_period(period)
	_test_retries()
	_test_reveal(false)
	_test_reveal(true)
	_test_age_and_warmup()
	_test_pause_restart_and_settlement()
	_test_computer()
	_test_armies()
	_finish()


func _game(period := 5) -> Sim:
	var rules := Sim.Rules.new()
	rules.preparation_seconds = 120.0
	rules.collection_seconds = period
	return Sim.new(rules)


func _wrong(question: Dictionary) -> int:
	return question.answers[(question.answers.find(question.correct) + 1) % 3]


func _test_period(period: int) -> void:
	var model := _game(period)
	var events := Events.new(model)
	var dt_left := float(period) - DT
	for side in 2:
		_check(model.begin_question(side).is_empty() and model.active_questions[side].is_empty()
			and not model.has_prepared_ore(side) and model.collection_progress(side) == 0.0,
			"%d s: each kingdom starts collecting without a question or spare ore" % period)
	model.step(dt_left)
	for side in 2:
		_check(model.begin_question(side).is_empty() and events.ore[side].is_empty()
			and is_equal_approx(model.collection_progress(side), dt_left / period),
			"%d s: last physics step before the first ore is still waiting" % period)
	model.step(DT)
	var first: Array = [model.begin_question(0), model.begin_question(1)]
	for side in 2:
		if not _check(first[side].has("ore_id") and events.ore[side] == [first[side].get("ore_id")],
				"%d s: first ore binds its own question on the boundary" % period):
			return
		_check(model.begin_question(side) == first[side] and not model.has_prepared_ore(side)
			and is_zero_approx(model.collection_progress(side)),
			"reading an open panel cannot collect another ore or start a second question")
	_check(first[0].token != first[1].token and first[0].ore_id != first[1].ore_id,
		"same-step deliveries to both kingdoms have distinct ore and question identities")
	model.step(dt_left)
	_check(not model.has_prepared_ore(0) and not model.has_prepared_ore(1),
		"neither spare arrives a physics step early")
	model.step(DT)
	for side in 2:
		_check(model.has_prepared_ore(side) and events.ore[side].size() == 2
			and model.begin_question(side) == first[side] and model.collection_progress(side) == 1.0,
			"the second delivery fills a single spare slot without replacing the open question")
	var distinct := {}
	for side in 2:
		for ore_id in events.ore[side]:
			distinct[ore_id] = true
	_check(distinct.size() == 4, "all two active and two spare ores have distinct IDs")
	model.step(2.5 * period)
	_check(events.ore[0].size() == 2 and events.ore[1].size() == 2 and model.crystals == [4, 4]
		and model.experience == [0, 0] and model.hero_progress == [0, 0],
		"full queues cannot farm more deliveries, rewards or hidden progress")
	var blue: Dictionary = first[0]
	_check(model.answer_question(0, blue.token, blue.correct, first[1].ore_id) == &"invalid"
		and model.answer_question(0, blue.token, blue.correct, events.ore[0][1]) == &"invalid"
		and model.answer_question(1, blue.token, blue.correct, blue.ore_id) == &"invalid"
		and model.answer_question(0, blue.token, -100, blue.ore_id) == &"invalid"
		and events.settlements == [[], []],
		"cross-team, wrong-ore and non-option inputs cannot refine an active ore")
	var instant := model.match_time
	_check(model.answer_question(0, blue.token, blue.correct, blue.ore_id) == &"correct"
		and events.settlements[0] == [[blue.ore_id, &"correct", 2]]
		and model.crystals == [6, 4] and model.experience == [10, 0] and model.hero_progress == [1, 0],
		"one valid first attempt settles two crystals, ten XP and one hero charge")
	var second := model.begin_question(0)
	if not _check(second.get("ore_id") == events.ore[0][1] and second.get("token") != blue.token
			and not model.has_prepared_ore(0) and model.match_time == instant and model.begin_question(1) == first[1]
			and model.has_prepared_ore(1), "only the answering side immediately binds its spare without advancing time"):
		return
	_check(model.answer_question(0, blue.token, blue.correct, blue.ore_id) == &"invalid"
		and model.answer_question(0, second.token, second.correct, blue.ore_id) == &"invalid"
		and events.settlements[0].size() == 1, "a retired question and a mismatched ore never pay again")
	_check(model.answer_question(0, second.token, second.correct, second.ore_id) == &"correct"
		and model.begin_question(0).is_empty() and events.settlements[0].size() == 2,
		"immediate second refinement exhausts the queue, leaving no manufactured question")
	model.step(dt_left)
	_check(model.begin_question(0).is_empty() and events.ore[0].size() == 2,
		"waiting at a full queue did not bank time for another delivery")
	model.step(DT)
	_check(events.ore[0].size() == 3 and model.begin_question(0).get("ore_id") == events.ore[0].back()
		and not distinct.has(events.ore[0].back()) and events.ore[1].size() == 2,
		"the next blue ore needs a full fresh interval while the red spare remains parked")


func _test_retries() -> void:
	var model := _game()
	var events := Events.new(model)
	model.step(5.0)
	var blue := model.begin_question(0)
	var red := model.begin_question(1)
	if not _check(blue.has("ore_id") and red.has("ore_id"), "a separate ore is ready on each side for the correction fixture"):
		return
	_check(model.answer_question(0, blue.token, _wrong(blue), blue.ore_id) == &"wrong"
		and model.question_lock_left(0) == 5.0 and model.begin_question(0).ore_id == blue.ore_id
		and events.settlements[0].is_empty(), "the first mistake locks the original ore with no payment or settlement")
	_check(model.answer_question(1, red.token, red.correct, red.ore_id) == &"correct" and model.begin_question(1).is_empty(),
		"the other kingdom can refine while a retry is locked")
	model.step(5.0 - DT)
	_check(model.answer_question(0, blue.token, blue.correct, blue.ore_id) == &"locked"
		and model.crystals == [4, 6] and events.settlements[0].is_empty(), "one step before the retry there is still no payout")
	model.step(DT)
	_check(model.has_prepared_ore(0) and not model.has_prepared_ore(1)
		and model.begin_question(1).get("ore_id") == events.ore[1][1], "a mistake allows collecting a spare while red directly binds its second ore")
	_check(model.answer_question(0, blue.token, blue.correct, blue.ore_id) == &"corrected"
		and events.settlements[0] == [[blue.ore_id, &"corrected", 1]] and model.crystals == [5, 6]
		and model.experience == [5, 10] and model.hero_progress == [0, 1],
		"the eligible retry grants one crystal and five XP without a hero charge")
	_check(model.begin_question(0).get("ore_id") == events.ore[0][1]
		and model.answer_question(0, blue.token, blue.correct, blue.ore_id) == &"invalid"
		and model.teaching_summary(0).corrected == 1 and model.teaching_summary(0).first_correct == 0,
		"successful correction binds the spare and counts once as a correction")


func _test_reveal(spare_already_waiting: bool) -> void:
	var model := _game()
	model.rules.first_error_lock_seconds = 0.0
	var events := Events.new(model)
	model.step(10.0 if spare_already_waiting else 9.5)
	var q := model.begin_question(0)
	if not _check(q.has("ore_id") and model.has_prepared_ore(0) == spare_already_waiting,
			"double-error fixture starts with the intended reserve occupancy"):
		return
	_check(model.answer_question(0, q.token, _wrong(q), q.ore_id) == &"wrong"
		and model.answer_question(0, q.token, _wrong(q), q.ore_id) == &"missed"
		and events.settlements[0] == [[q.ore_id, &"missed", 0]] and model.begin_question(0).is_empty(),
		"the second error retires exactly one ore at zero reward and reserves the answer reveal")
	model.step(0.5)
	_check(model.begin_question(0).is_empty() and model.has_prepared_ore(0)
		and model.answer_question(0, q.token, q.correct, q.ore_id) == &"invalid",
		"a waiting or newly arriving spare cannot interrupt the correct-answer reveal")
	var remaining := model.rules.answer_reveal_seconds - 0.5
	model.paused = true
	model.step(12.0)
	model.paused = false
	model.step(remaining - DT)
	_check(model.begin_question(0).is_empty(), "the reveal still holds the last physics step across pause and resume")
	model.step(DT)
	var next := model.begin_question(0)
	_check(next.get("ore_id") == events.ore[0][1] and not model.has_prepared_ore(0)
		and model.experience == [0, 0] and model.crystals == [4, 4] and model.hero_progress == [0, 0]
		and events.settlements[0].size() == 1, "after the full reveal, the spare becomes the new question exactly once")


func _test_age_and_warmup() -> void:
	var model := _game()
	model.rules.preparation_seconds = 7.0
	model.reset()
	var events := Events.new(model)
	model.step(5.0)
	var original := model.begin_question(0)
	if not _check(original.has("ore_id"), "ore collection runs during preparation"):
		return
	model.step(2.5)
	var progress := model.collection_progress(0)
	_check(model.preparation_left == 0.0 and is_equal_approx(progress, 0.5) and model.crystals == [4, 4],
		"start of battle neither grants a crystal nor resets the half-finished second trip")
	model._gain_experience(0, 50, &"combat")
	_check(model.ages == [Sim.Rules.Age.MAGIC, Sim.Rules.Age.KNIGHT]
		and model.begin_question(0) == original and is_equal_approx(model.collection_progress(0), progress),
		"the active ore, question and partial collection survive an independent magic-age upgrade")
	model.step(2.5)
	var spare_id: int = events.ore[0].back()
	model._gain_experience(0, 100, &"combat")
	_check(model.ages[0] == Sim.Rules.Age.LEGENDARY and model.begin_question(0) == original and model.has_prepared_ore(0),
		"a second age transition leaves both occupied slots intact")
	model.step(7.0 - DT)
	_check(model.crystals == [4, 4], "ore deliveries never masquerade as passive crystals")
	model.step(DT)
	_check(model.crystals == [5, 5] and events.ore[0].size() == 2, "the separate passive clock funds both kingdoms exactly ten combat seconds later")
	model.crystals[0] = 9
	model.answer_question(0, original.token, original.correct, original.ore_id)
	_check(model.crystals[0] == 10 and model.experience[0] == 160 and model.hero_progress[0] == 1
		and events.settlements[0] == [[original.ore_id, &"correct", 1]] and model.begin_question(0).get("ore_id") == spare_id,
		"near the cap, settlement reports the actual crystal increase and the same pre-upgrade spare")


func _test_pause_restart_and_settlement() -> void:
	var model := _game()
	var events := Events.new(model)
	model.step(5.0 - DT)
	var progress := model.collection_progress(0)
	var clock := model.match_time
	model.paused = true
	model.step(30.0)
	_check(model.match_time == clock and model.collection_progress(0) == progress and events.ore == [[], []],
		"pause at the last outbound step freezes both ready clocks and signals")
	model.paused = false
	model.step(DT)
	var stale := model.begin_question(0)
	if not _check(stale.has("ore_id"), "resuming completes the pending delivery"):
		return
	model.step(5.0)
	_check(model.has_prepared_ore(0) and model.has_prepared_ore(1), "restart fixture has full queues on both sides")
	var retired: Array = events.ore[0].duplicate()
	retired.append_array(events.ore[1])
	model.rules.preparation_seconds = 0.0
	model.reset()
	_check(model.begin_question(0).is_empty() and model.begin_question(1).is_empty()
		and not model.has_prepared_ore(0) and not model.has_prepared_ore(1)
		and model.collection_progress(0) == 0.0 and model.crystals == [4, 4] and model.experience == [0, 0],
		"restart clears active questions, spare ores, collection clocks and account balances")
	model.step(5.0)
	var fresh := model.begin_question(0)
	if not _check(fresh.has("ore_id") and fresh.token != stale.token and not retired.has(fresh.ore_id)
			and not retired.has(model.begin_question(1).get("ore_id")), "new-match ore and question identities are distinct from all retired IDs"):
		return
	_check(model.answer_question(0, stale.token, stale.correct, stale.ore_id) == &"invalid"
		and model.answer_question(0, fresh.token, fresh.correct, stale.ore_id) == &"invalid",
		"callbacks from a previous match cannot refine the new ore")
	model.castle_hp[Sim.RED] = 1
	_check(model.summon(Sim.BLUE, Sim.Stats.Kind.SWORDSMAN), "a real paid attacker starts the settlement fixture")
	model.units[0].position = Vector2(1690, 590)
	model.step(1.0)
	if not _check(model.winner == Sim.BLUE, "a real unit brings the opposing castle to zero"):
		return
	var list_before := events.ore.duplicate(true)
	var saved := [model.collection_progress(0), model.crystals.duplicate(), model.experience.duplicate(), model.match_time]
	model.step(31.0)
	_check(model.begin_question(0).is_empty() and model.answer_question(0, fresh.token, fresh.correct, fresh.ore_id) == &"invalid"
		and events.ore == list_before and events.settlements == [[], []]
		and saved == [model.collection_progress(0), model.crystals, model.experience, model.match_time],
		"finished combat cannot advance collection, emit another ore or pay an old question")


func _test_computer() -> void:
	for level in 3:
		var rules := Sim.Rules.new()
		rules.ai_level = level
		rules.preparation_seconds = 120.0
		var model := Sim.new(rules, true)
		for profile in model.unit_types:
			rules.locked_unit_ids.append(profile.id) # Isolate the earning clock from real recruitment.
		var events := Events.new(model)
		model.step(5.0 - DT)
		_check(model.active_questions[1].is_empty() and events.settlements[1].is_empty(), "AI cannot pre-answer an ore that is still being collected")
		model.step(DT)
		var q := model.active_questions[1].duplicate()
		if not _check(q.has("ore_id") and model.begin_question(1).is_empty(), "computer ore binds to a virtual question only"):
			continue
		_check(model.answer_question(1, q.token, q.correct, q.ore_id) == &"invalid", "a human cannot manually refine an AI-owned ore")
		var interval: float = [14.0, 10.0, 7.0][level]
		model.step(interval - DT)
		_check(events.settlements[1].is_empty() and model.crystals == [4, 4] and model.experience == [0, 0]
			and model.active_questions[1].ore_id == q.ore_id, "AI keeps the full existing answer delay from its first bound ore")
		model.step(DT)
		_check(events.settlements[1] == [[q.ore_id, &"correct", 2]] and model.crystals == [4, 6]
			and model.experience == [0, 10] and model.hero_progress == [0, 1],
			"the virtual answer pays the same wallet, XP and hero charge at exactly 5 + %d seconds" % int(interval))
		var next := model.active_questions[1].duplicate()
		if not _check(next.get("ore_id") == events.ore[1][1] and next.get("token") != q.token,
				"CPU consumes the real spare and receives a new question for its next delay"):
			continue
		model.step(interval - DT)
		_check(events.settlements[1].size() == 1, "a buffered ore cannot skip the next full AI answer delay")
		model.step(DT)
		_check(events.settlements[1] == [[q.ore_id, &"correct", 2], [next.ore_id, &"correct", 2]]
			and model.crystals == [4, 8] and model.experience == [0, 20] and model.hero_progress == [0, 2],
			"two real ores result in exactly two virtual refinements, without hidden income")


func _test_armies() -> void:
	var model := _game()
	model.rules.preparation_seconds = 0.0
	model.reset()
	var events := Events.new(model)
	model.step(10.0)
	_check(events.ore[0].size() == 2 and events.ore[1].size() == 2 and model.units.is_empty()
		and model.population_used(0) == 0 and model.population_used(1) == 0
		and model.defense.arrows.is_empty() and model.defense_damage == [0.0, 0.0] and model.castle_hp == [300, 300],
		"working collectors never enter the army, collision list, castle-defense targets or occupied population")
	model.summon(Sim.RED, Sim.Stats.Kind.KNIGHT)
	var intruder := model.units[0]
	intruder.position = Vector2(340, 590)
	var saw_arrow := false
	var valid_targets := true
	for tick in 150:
		model.step(DT)
		for arrow in model.defense.arrows:
			saw_arrow = true
			valid_targets = valid_targets and arrow.target == intruder
	_check(saw_arrow and valid_targets and intruder.hp < intruder.stats.max_hp
		and model.units == [intruder] and model.population_used(1) == intruder.stats.population_cost,
		"an actual enemy gives castle archers a live target while the collectors remain outside combat")
