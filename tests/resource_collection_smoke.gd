extends "res://tests/smoke.gd"
## One collector per kingdom. A submitted answer becomes an economic transaction only at its castle.

const Sim := preload("res://scripts/combat/simulation.gd")
const DT := 1.0 / 60.0
const RETURN_SECONDS := 1.5


class Events:
	var ore: Array = [[], []]
	var departures: Array = [[], []]
	var deliveries: Array = [[], []]
	var accounts_at_delivery: Array = [[], []]

	func _init(model: Sim) -> void:
		var match_ref: WeakRef = weakref(model)
		model.ore_collected.connect(func(side, ore_id): ore[side].append(ore_id))
		model.refinement_started.connect(func(side, ore_id, result): departures[side].append([ore_id, result]))
		model.refinement_finished.connect(func(side, ore_id, result, crystals_added):
			deliveries[side].append([ore_id, result, crystals_added])
			var live: Sim = match_ref.get_ref()
			accounts_at_delivery[side].append([live.crystals[side], live.experience[side], live.hero_progress[side]]))


func _run() -> void:
	for period in [5, 8, 10]:
		_test_round_trip(period)
	_test_same_step_returns()
	_test_correction()
	_test_failed_ore(0.0, 5)
	_test_failed_ore(5.0, 10)
	_test_ages_and_warmup()
	_test_pause_restart_and_end()
	_test_computer()
	_test_armies()
	_finish()


func _game(period := 5) -> Sim:
	var rules := Sim.Rules.new()
	rules.preparation_seconds = 120.0
	rules.collection_seconds = period
	return Sim.new(rules)


func _wrong(q: Dictionary) -> int:
	return q.answers[(q.answers.find(q.correct) + 1) % 3]


func _test_round_trip(period: int) -> void:
	var m := _game(period)
	var e := Events.new(m)
	for side in 2:
		_check(m.begin_question(side).is_empty() and m.active_questions[side].is_empty()
			and m.collection_phase(side) == &"outbound" and is_zero_approx(m.collection_phase_progress(side)),
			"%d s: each kingdom sends one empty collector out at match start" % period)
	m.step(period * 0.5)
	_check(m.collection_phase(0) == &"mining" and m.collection_phase(1) == &"mining"
		and m.begin_question(0).is_empty() and m.begin_question(1).is_empty(), "the mining portion precedes both math questions")
	m.step(period * 0.5 - DT)
	_check(e.ore == [[], []] and m.begin_question(0).is_empty() and m.begin_question(1).is_empty(),
		"%d s: no ore a physics step before collection finishes" % period)
	m.step(DT)
	var first: Array = [m.begin_question(0), m.begin_question(1)]
	for side in 2:
		if not _check(first[side].has("ore_id") and e.ore[side] == [first[side].get("ore_id")]
				and m.collection_phase(side) == &"question", "the collection event and active question share one ore"):
			return
	_check(first[0].token != first[1].token and first[0].ore_id != first[1].ore_id,
		"same-step questions and ores have distinct identities across kingdoms")
	m.step(2.5 * period)
	_check(m.begin_question(0) == first[0] and m.begin_question(1) == first[1]
		and e.ore[0].size() == 1 and e.ore[1].size() == 1 and e.departures == [[], []] and e.deliveries == [[], []],
		"an unanswered question occupies its collector; no second ore, reserve or trip is created")
	var blue: Dictionary = first[0]
	var red: Dictionary = first[1]
	_check(m.answer_question(0, blue.token, blue.correct, red.ore_id) == &"invalid"
		and m.answer_question(1, blue.token, blue.correct, blue.ore_id) == &"invalid"
		and m.answer_question(0, red.token, blue.correct, blue.ore_id) == &"invalid"
		and m.answer_question(0, blue.token, -100, blue.ore_id) == &"invalid" and e.departures == [[], []],
		"cross-team, wrong-token, wrong-ore and non-option clicks cannot start a shipment")
	_check(m.answer_question(0, blue.token, blue.correct, blue.ore_id) == &"correct"
		and e.departures[0] == [[blue.ore_id, &"correct"]] and m.collection_phase(0) == &"returning"
		and m.begin_question(0).is_empty() and m.begin_question(1) == red, "a first answer sends exactly its ore home while red keeps deciding")
	_check(m.answer_question(0, blue.token, blue.correct, blue.ore_id) == &"invalid"
		and e.departures[0].size() == 1 and e.deliveries == [[], []] and m.crystals == [4, 4]
		and m.experience == [0, 0] and m.hero_progress == [0, 0], "two releases on a retired answer cannot credit or dispatch twice")
	m.step(RETURN_SECONDS - DT)
	_check(m.collection_phase(0) == &"returning" and e.ore[0].size() == 1 and e.deliveries == [[], []]
		and m.crystals == [4, 4] and m.experience == [0, 0] and m.hero_progress == [0, 0],
		"all three accounts still have zero reward one physics step before castle arrival")
	m.step(DT)
	_check(e.deliveries[0] == [[blue.ore_id, &"correct", 2]] and e.accounts_at_delivery[0] == [[6, 10, 1]]
		and m.crystals == [6, 4] and m.experience == [10, 0] and m.hero_progress == [1, 0],
		"the castle delivery atomically credits two crystals, ten XP and one hero charge exactly once")
	_check(m.collection_phase(0) == &"outbound" and is_zero_approx(m.collection_phase_progress(0)) and m.begin_question(0).is_empty(),
		"arrival starts a complete new collection; there is no instant replacement question")
	m.step(period - DT)
	_check(m.begin_question(0).is_empty() and e.ore[0].size() == 1 and e.deliveries[0].size() == 1,
		"waiting and return travel did not bank progress toward the next ore")
	m.step(DT)
	var next := m.begin_question(0)
	if not _check(next.has("ore_id") and next.ore_id != blue.ore_id and next.ore_id != red.ore_id
			and next.token != blue.token and e.ore[0] == [blue.ore_id, next.ore_id] and m.begin_question(1) == red,
			"blue obtains a fresh identity after a full new trip; red retains its original ore"):
		return
	_check(m.answer_question(0, next.token, next.correct, blue.ore_id) == &"invalid"
		and m.answer_question(0, blue.token, blue.correct, blue.ore_id) == &"invalid"
		and m.experience == [10, 0] and e.departures[0].size() == 1,
		"expired touch callbacks cannot refine the next trip or pay an old shipment again")


func _test_same_step_returns() -> void:
	var m := _game()
	var e := Events.new(m)
	m.step(5.0)
	var ores: Array = [m.begin_question(0), m.begin_question(1)]
	# Both wallets and hero meters are full at departure. Blue spends during the
	# return trip; red keeps both full. The receipts must use the arrival balances.
	m.crystals.assign([10, 10])
	m.hero_progress.assign([6, 6])
	for side in 2:
		var q: Dictionary = ores[side]
		if not _check(q.has("ore_id"), "two players each have an actual ore for simultaneous input"):
			return
		_check(m.answer_question(side, q.token, q.correct, q.ore_id) == &"correct"
			and m.answer_question(side, q.token, q.correct, q.ore_id) == &"invalid",
			"two releases from one side in the same step still dispatch only one shipment")
	_check(m.summon(0, Sim.Stats.Kind.CAPTAIN) and m.summon(0, Sim.Stats.Kind.ARCHER)
		and m.crystals == [8, 10] and m.hero_progress == [0, 6], "already-held crystals and hero readiness remain spendable in transit")
	m.step(RETURN_SECONDS - DT)
	_check(e.deliveries == [[], []] and m.experience == [4, 0] and m.crystals == [8, 10] and m.hero_progress == [0, 6],
		"simultaneous shipments cannot spend or credit each other's wallets; only the two summons have earned XP")
	m.step(DT)
	_check(e.deliveries == [[[ores[0].ore_id, &"correct", 2]], [[ores[1].ore_id, &"correct", 0]]]
		and e.accounts_at_delivery == [[[10, 14, 1]], [[10, 10, 6]]],
		"simultaneous castle arrivals each settle once with the headroom remaining at arrival")
	_check(m.refinement_hero_added(0, ores[0].ore_id) == 1 and m.refinement_hero_added(1, ores[1].ore_id) == 0
		and m.refinement_hero_added(0, ores[1].ore_id) == 0, "per-ore feedback reports the actual delivered hero progress on the matching side")


func _test_correction() -> void:
	var m := _game()
	var e := Events.new(m)
	m.step(5.0)
	var blue := m.begin_question(0)
	var red := m.begin_question(1)
	if not _check(blue.has("ore_id") and red.has("ore_id"), "both sides hold a real ore for the retry fixture"):
		return
	_check(m.answer_question(0, blue.token, _wrong(blue), blue.ore_id) == &"wrong" and m.question_lock_left(0) == 5
		and m.begin_question(0).ore_id == blue.ore_id and m.collection_phase(0) == &"question" and e.departures[0].is_empty(),
		"an initial mistake locks this ore without payment, replacement or a return trip")
	m.answer_question(1, red.token, red.correct, red.ore_id)
	m.step(RETURN_SECONDS)
	_check(m.crystals == [4, 6] and m.experience == [0, 10] and m.hero_progress == [0, 1]
		and m.question_lock_left(0) > 0 and e.deliveries[1] == [[red.ore_id, &"correct", 2]], "red reaches its own castle during the blue retry lock")
	m.step(5.0 - RETURN_SECONDS - DT)
	_check(m.answer_question(0, blue.token, blue.correct, blue.ore_id) == &"locked"
		and e.ore[0].size() == 1, "the last locked physics step does not launch another shipment")
	m.step(DT)
	_check(m.answer_question(0, blue.token, blue.correct, blue.ore_id) == &"corrected"
		and e.departures[0] == [[blue.ore_id, &"corrected"]] and m.begin_question(0).is_empty(),
		"the eligible retry loads only the partially refined ore")
	m.step(RETURN_SECONDS - DT)
	_check(m.crystals == [4, 6] and m.experience == [0, 10] and m.hero_progress == [0, 1]
		and e.deliveries[0].is_empty(), "a corrected load cannot pay before its return frame")
	m.step(DT)
	_check(e.deliveries[0] == [[blue.ore_id, &"corrected", 1]] and e.accounts_at_delivery[0] == [[5, 5, 0]]
		and m.crystals == [5, 6] and m.experience == [5, 10] and m.hero_progress == [0, 1],
		"the returned correction grants one crystal, five XP and no hero progress")
	_check(m.answer_question(0, blue.token, blue.correct, blue.ore_id) == &"invalid" and e.deliveries[0].size() == 1
		and m.teaching_summary(0).corrected == 1 and m.teaching_summary(0).first_correct == 0,
		"the original correction stays one teaching success and one return payout")


func _test_failed_ore(lock: float, period: int) -> void:
	var m := _game(period)
	m.rules.first_error_lock_seconds = lock
	var e := Events.new(m)
	m.step(period)
	var q := m.begin_question(0)
	if not _check(q.has("ore_id"), "an actual freshly mined ore is available for the failure fixture"):
		return
	m.answer_question(0, q.token, _wrong(q), q.ore_id)
	m.step(lock)
	_check(m.answer_question(0, q.token, _wrong(q), q.ore_id) == &"missed" and m.begin_question(0).is_empty()
		and m.collection_phase(0) == &"reveal" and m.answer_reveal_left(0) > 0 and e.departures[0].is_empty(),
		"a second mistake retires the ore and reveals the answer without dispatching a load")
	m.step(0.5)
	m.paused = true
	var remaining := m.answer_reveal_left(0)
	m.step(7.0)
	_check(is_equal_approx(m.answer_reveal_left(0), remaining), "pausing freezes the correct-answer reveal")
	m.paused = false
	m.step(remaining - DT)
	_check(m.answer_question(0, q.token, q.correct, q.ore_id) == &"invalid" and m.collection_phase(0) == &"reveal"
		and m.crystals == [4, 4] and m.experience == [0, 0] and m.hero_progress == [0, 0], "a third touch cannot rescue a failed ore or pay during the reveal")
	m.step(DT)
	_check(e.departures[0].is_empty() and e.deliveries[0] == [[q.ore_id, &"missed", 0]]
		and m.collection_phase(0) == &"mining" and is_zero_approx(m.collection_phase_progress(0)) and m.begin_question(0).is_empty(),
		"the failed ore has one zero receipt and resumes digging at the site without an empty return journey")
	var digging_seconds := period - minf(period * 0.24, 1.2)
	m.step(digging_seconds - DT)
	_check(m.begin_question(0).is_empty() and e.ore[0].size() == 1, "an ore mined from the site remains unready until the entire digging leg elapses")
	m.step(DT)
	var next := m.begin_question(0)
	_check(next.has("ore_id") and next.ore_id != q.ore_id and next.token != q.token and m.crystals == [4, 4]
		and m.experience == [0, 0] and m.hero_progress == [0, 0] and e.departures[0].is_empty(),
		"resuming collection after a failure has not produced any real income or hero charge")


func _test_ages_and_warmup() -> void:
	var m := _game()
	m.rules.preparation_seconds = 7
	m.reset()
	var e := Events.new(m)
	m.step(5)
	var original := m.begin_question(0)
	if not _check(original.has("ore_id"), "collection continues during preparation"):
		return
	m._gain_experience(0, 60, &"combat")
	m.hero_progress[0] = 5 # Isolate the final seal while the wallet also has only one free slot.
	m.crystals[0] = 9
	m.step(1.5)
	m.answer_question(0, original.token, original.correct, original.ore_id)
	m.step(RETURN_SECONDS - DT)
	_check(m.preparation_left == 0.0 and m.ages == [Sim.Rules.Age.KNIGHT, Sim.Rules.Age.KNIGHT]
		and m.collection_phase(0) == &"returning" and m.crystals == [9, 4] and m.experience == [60, 0]
		and m.hero_progress == [5, 0] and not m.can_summon(0, Sim.Stats.Kind.CAPTAIN),
		"crossing warmup while carrying the sixth seal cannot unlock its hero or grant an age early")
	m.step(DT)
	_check(m.experience == [70, 0] and m.ages == [Sim.Rules.Age.MAGIC, Sim.Rules.Age.KNIGHT]
		and m.hero_progress == [6, 0] and m.can_summon(0, Sim.Stats.Kind.ARCHMAGE)
		and e.deliveries[0] == [[original.ore_id, &"correct", 1]] and e.accounts_at_delivery[0] == [[10, 70, 6]],
		"the sixth seal and the 70 XP upgrade settle together on arrival, reporting actual wallet headroom")
	var red := m.begin_question(1)
	m._gain_experience(1, 70, &"combat")
	_check(m.begin_question(1) == red and m.collection_phase(1) == &"question", "an independent age transition preserves a held ore")
	m.step(5.0)
	var next := m.begin_question(0)
	m._gain_experience(0, 70, &"combat")
	m.answer_question(0, next.token, next.correct, next.ore_id)
	m.step(RETURN_SECONDS - DT)
	_check(m.experience[0] == 140 and m.ages[0] == Sim.Rules.Age.MAGIC and e.deliveries[0].size() == 1,
		"140 XP remains magic until the second load reaches the castle")
	m.step(DT)
	_check(m.experience[0] == 150 and m.ages[0] == Sim.Rules.Age.LEGENDARY and m.hero_progress[0] == 6
		and e.deliveries[0].back() == [next.ore_id, &"correct", 0], "a full wallet and hero meter still allow a true 150 XP legendary delivery")
	m.step(2.5 - DT)
	_check(m.crystals[1] == 4, "red's unanswered ore has not paid passive crystals early")
	m.step(DT)
	_check(m.crystals[1] == 5 and e.deliveries[1].is_empty(), "ordinary passive income remains on its own ten-second formal battle clock")


func _test_pause_restart_and_end() -> void:
	var m := _game()
	var e := Events.new(m)
	m.step(5.0 - DT)
	var progress := m.collection_phase_progress(0)
	m.paused = true
	m.step(15.0)
	_check(m.collection_phase_progress(0) == progress and e.ore == [[], []], "pause freezes the mining boundary")
	m.paused = false
	m.step(DT)
	var first := m.begin_question(0)
	if not _check(first.has("ore_id"), "resuming mining produces the original single ore"):
		return
	m.answer_question(0, first.token, first.correct, first.ore_id)
	m.step(RETURN_SECONDS - DT)
	progress = m.collection_phase_progress(0)
	m.paused = true
	m.step(20.0)
	_check(m.collection_phase_progress(0) == progress and m.crystals[0] == 4 and e.deliveries[0].is_empty(),
		"pause at the final transport step freezes the load, wallet and receipt")
	m.paused = false
	m.step(DT)
	_check(e.deliveries[0] == [[first.ore_id, &"correct", 2]] and m.experience[0] == 10,
		"resuming the final step deposits precisely once")
	m.step(5.0)
	var stale := m.begin_question(0)
	m.answer_question(0, stale.token, stale.correct, stale.ore_id)
	m.step(RETURN_SECONDS - DT)
	m.rules.preparation_seconds = 0.0
	m.reset()
	_check(m.collection_phase(0) == &"outbound" and m.begin_question(0).is_empty() and m.crystals == [4, 4]
		and m.experience == [0, 0] and m.hero_progress == [0, 0] and m.population_used(0) == 0,
		"restart discards an undelivered load and clears all economy state")
	m.step(5.0)
	var fresh := m.begin_question(0)
	if not _check(fresh.has("ore_id") and fresh.token != stale.token and fresh.ore_id != stale.ore_id
			and e.deliveries[0].size() == 1 and m.crystals == [4, 4] and m.experience == [0, 0],
			"a fresh trip did not pay or reuse the old pending identity"):
		return
	_check(m.answer_question(0, stale.token, stale.correct, stale.ore_id) == &"invalid"
		and m.answer_question(0, fresh.token, fresh.correct, stale.ore_id) == &"invalid",
		"stale touches from the last match cannot retire the new ore")
	m.answer_question(0, fresh.token, fresh.correct, fresh.ore_id)
	m.castle_hp[Sim.RED] = 1
	m.summon(Sim.BLUE, Sim.Stats.Kind.SWORDSMAN)
	m.units[0].position = Vector2(1690, 590)
	m.step(1.0)
	if not _check(m.winner == Sim.BLUE and e.deliveries[0].size() == 1 and m.experience[0] == 1,
			"a real castle hit ends combat ahead of the in-flight reward; the military summon alone earned XP"):
		return
	var saved := [m.crystals.duplicate(), m.experience.duplicate(), m.hero_progress.duplicate(), m.match_time]
	m.step(31.0)
	_check(m.begin_question(0).is_empty() and m.answer_question(0, fresh.token, fresh.correct, fresh.ore_id) == &"invalid"
		and m.summon(0, Sim.Stats.Kind.CAPTAIN) == false and e.deliveries[0].size() == 1
		and saved == [m.crystals, m.experience, m.hero_progress, m.match_time],
		"no late delivery or old input can change any account after the result")


func _test_computer() -> void:
	for level in 3:
		var rules := Sim.Rules.new()
		rules.ai_level = level
		rules.preparation_seconds = 120
		var m := Sim.new(rules, true)
		for profile in m.unit_types:
			rules.locked_unit_ids.append(profile.id) # Isolate income from ordinary purchases.
		var e := Events.new(m)
		m.step(5.0 - DT)
		_check(m.active_questions[1].is_empty() and e.departures[1].is_empty(), "the AI cannot pre-answer while mining")
		m.step(DT)
		var q := m.active_questions[1].duplicate()
		if not _check(q.has("ore_id") and m.begin_question(1).is_empty(), "computer ore remains outside human input"):
			continue
		_check(m.answer_question(1, q.token, q.correct, q.ore_id) == &"invalid", "a human release cannot start the computer's shipment")
		var interval: float = [14.0, 10.0, 7.0][level]
		m.step(interval - DT)
		_check(e.departures[1].is_empty() and m.active_questions[1].ore_id == q.ore_id and m.hero_progress == [0, 0],
			"the full difficulty-specific thinking interval runs after the question arrives")
		m.step(DT)
		_check(e.departures[1] == [[q.ore_id, &"correct"]] and m.collection_phase(1) == &"returning"
			and m.experience == [0, 0] and m.crystals == [4, 4], "AI finishing its answer launches a real shipment without paying early")
		m.step(RETURN_SECONDS - DT)
		_check(e.deliveries[1].is_empty() and m.hero_progress == [0, 0] and m.crystals == [4, 4],
			"CPU receives no resources before arrival, including the final pre-delivery frame")
		m.step(DT)
		_check(e.deliveries[1] == [[q.ore_id, &"correct", 2]] and m.crystals == [4, 6] and m.experience == [0, 10]
			and m.hero_progress == [0, 1] and m.active_questions[1].is_empty(), "computer credits all three first-answer rewards only on arrival")
		m.step(5.0)
		var next := m.active_questions[1].duplicate()
		if not _check(next.has("ore_id") and next.ore_id != q.ore_id and e.ore[1] == [q.ore_id, next.ore_id], "CPU must mine another ore after returning"):
			continue
		m.step(interval + RETURN_SECONDS)
		_check(e.departures[1].size() == 2 and e.deliveries[1].back() == [next.ore_id, &"correct", 2]
			and m.crystals == [4, 8] and m.experience == [0, 20] and m.hero_progress == [0, 2],
			"two full CPU trips settle exactly twice at the same rates as human trips")


func _test_armies() -> void:
	var m := _game()
	m.rules.preparation_seconds = 0.0
	m.reset()
	var e := Events.new(m)
	m.step(10.0)
	_check(e.ore[0].size() == 1 and e.ore[1].size() == 1 and m.units.is_empty()
		and m.population_used(0) == 0 and m.population_used(1) == 0 and m.defense.arrows.is_empty()
		and m.defense_damage == [0.0, 0.0] and m.castle_hp == [300, 300],
		"collectors do not enter the combat-unit list, consume population or trigger castle defenses")
	m.summon(1, Sim.Stats.Kind.KNIGHT)
	var intruder := m.units[0]
	intruder.position = Vector2(340, 590)
	var saw_arrow := false
	var targets_valid := true
	for frame in 150:
		m.step(DT)
		for arrow in m.defense.arrows:
			saw_arrow = true
			targets_valid = targets_valid and arrow.target == intruder
	_check(saw_arrow and targets_valid and intruder.hp < intruder.stats.max_hp and m.units == [intruder]
		and m.population_used(1) == intruder.stats.population_cost,
		"the real intruder is the sole valid castle target while both collectors remain outside combat")
