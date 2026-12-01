extends SceneTree
## Replay real ore collection, questions, purchases and combat at the production physics rate.
## Add --sample to run one fixed seed per mode.
## godot --headless --path . --script res://tests/resource_collection_sim.gd -- --output=/tmp/collection.json

const Sim := preload("res://scripts/combat/simulation.gd")
const K := Sim.Stats.Kind
const RULES := preload("res://resources/combat/battle_rules.tres")
const SEEDS := [21107, 21121, 21139]
const MODES := ["local_duo", "solo_easy", "solo_normal", "solo_hard"]
const CONTROL_STEP := 0.25
const OBSERVATION_SECONDS := 480.0
const ORDINARY := [
	[K.KNIGHT, K.ARCHER, K.SPEARMAN, K.CATAPULT, K.LIGHT_CAVALRY, K.CROSSBOWMAN, K.SWORDSMAN],
	[K.GOLEM, K.MAGE, K.PRIEST, K.MAGIC_SWORDSMAN, K.GRIFFIN, K.FROST_MAGE, K.FIRE_SPIRIT],
	[K.FROST_GIANT, K.STAR_CANNON, K.WYVERN, K.SKY_WARRIOR, K.THUNDER_GIANT, K.PHOENIX, K.TEMPLAR],
]
const HEROES := [
	[K.CAPTAIN, K.SHARPSHOOTER], [K.ARCHMAGE, K.ELF_QUEEN], [K.DRAGON_KING, K.STAR_QUEEN, K.WUJI_SWORD_IMMORTAL],
]


class Human:
	var side: int
	var token := -1
	var answered := 0
	var ready_at := 0.0
	var next_purchase := 0.0
	var rotation: int
	var hero_rotation: int
	var correction_phase: int
	var solve_seconds: float

	func _init(team: int, variation: int) -> void:
		side = team
		rotation = variation + team
		hero_rotation = variation + team
		correction_phase = team * 2
		solve_seconds = 6.0 + ((variation + team) % 3)

	func update(m: Sim, inputs: Array) -> void:
		# The UI may poll every frame. Empty means the bank has no ore available yet.
		var q := m.begin_question(side)
		if not q.is_empty():
			if q.token != token:
				token = q.token
				answered += 1
				ready_at = m.match_time + solve_seconds
			if m.match_time + 0.000001 >= ready_at and m.question_lock_left(side) <= 0.0:
				var attempt := int(q.errors) + 1
				var ordinal := answered + correction_phase
				var wrong := (ordinal % 5 == 0) if attempt == 1 else (ordinal % 10 == 0)
				var choice: int = q.correct
				if wrong:
					choice = q.answers[(q.answers.find(q.correct) + 1) % q.answers.size()]
				var result := m.answer_question(side, token, choice, q.ore_id)
				inputs.append([snappedf(m.match_time, 0.001), side, q.ore_id, token, attempt, q.draw, choice, result])
				if result == &"wrong":
					ready_at = m.match_time + m.question_lock_left(side) + 2.0

		if m.match_time + 0.000001 < next_purchase:
			return
		next_purchase += 3.0
		purchase(m)

	func try_hero(m: Sim) -> bool:
		var heroes: Array = HEROES[m.ages[side]]
		for offset in heroes.size():
			var kind: int = heroes[(hero_rotation + offset) % heroes.size()]
			if m.summon(side, kind):
				hero_rotation += offset + 1
				return true
		return false

	func purchase(m: Sim) -> void:
		if try_hero(m):
			return
		var plan: Array = ORDINARY[m.ages[side]]
		for offset in plan.size():
			var kind: int = plan[(rotation + offset) % plan.size()]
			if m.summon(side, kind):
				rotation += offset + 1
				return


class TrialLedger:
	var clock: WeakRef
	var collected: Array[Dictionary] = [{}, {}]
	var dispatched: Array[Dictionary] = [{}, {}]
	var resolved: Array[Dictionary] = [{}, {}]
	var bound: Array[Dictionary] = [{}, {}]
	var outcomes := [{"correct": 0, "corrected": 0, "missed": 0}, {"correct": 0, "corrected": 0, "missed": 0}]
	var refined := [0, 0]
	var passive := [0, 0]
	var spent := [0, 0]
	var peak_population := [0, 0]
	var heroes := [0, 0]
	var ages := [[null, null], [null, null]]
	var inputs: Array = []
	var events: Array = []
	var errors: Array[String] = []

	func _init(m: Sim) -> void:
		clock = weakref(m)
		m.ore_collected.connect(_collected)
		m.refinement_started.connect(_dispatched)
		m.refinement_finished.connect(_refined)
		m.recruited.connect(_recruited)
		m.age_advanced.connect(_advanced)

	# Observe each real question and its bound ore, including those answered by the CPU.
	func observe_question(m: Sim, side: int) -> void:
		var q := m.active_questions[side]
		if q.is_empty():
			return
		if bound[side].has(q.ore_id) and bound[side][q.ore_id] != q.token:
			errors.append("ore bound to two question tokens")
		bound[side][q.ore_id] = q.token

	func _collected(side: int, ore_id: int) -> void:
		var m := clock.get_ref() as Sim
		if collected[side].size() != resolved[side].size() or collected[side].has(ore_id):
			errors.append("new ore overlaps an unresolved cycle on side %d, ore %d" % [side, ore_id])
		collected[side][ore_id] = true
		observe_question(m, side)
		events.append([snappedf(m.match_time, 0.001), "collect", side, ore_id])

	func _dispatched(side: int, ore_id: int, result: StringName) -> void:
		var m := clock.get_ref() as Sim
		if not bound[side].has(ore_id) or dispatched[side].has(ore_id) or m.collection_phase(side) != &"returning":
			errors.append("invalid ore departure %d/%d" % [side, ore_id])
		dispatched[side][ore_id] = {"time": m.match_time, "result": result}
		events.append([snappedf(m.match_time, 0.001), "return", side, ore_id, result])

	func _refined(side: int, ore_id: int, result: StringName, added: int) -> void:
		var m := clock.get_ref() as Sim
		if not collected[side].has(ore_id) or not bound[side].has(ore_id) or resolved[side].has(ore_id) or not outcomes[side].has(String(result)):
			errors.append("unexpected refinement %d/%d %s" % [side, ore_id, result])
			return
		var cargo: Dictionary = dispatched[side].get(ore_id, {})
		if result == &"missed":
			if not cargo.is_empty() or added != 0:
				errors.append("missed question dispatched a reward")
		elif cargo.is_empty() or cargo.result != result or m.match_time - cargo.time < Sim.OreCollection.RETURN_SECONDS - 0.000001:
			errors.append("missing, early or mismatched castle delivery")
		resolved[side][ore_id] = true
		observe_question(m, side)
		outcomes[side][String(result)] += 1
		refined[side] += added
		events.append([snappedf(m.match_time, 0.001), "refine", side, ore_id, result, added])

	func _recruited(side: int) -> void:
		var m := clock.get_ref() as Sim
		var unit := m.units.back() as Sim.Unit
		peak_population[side] = maxi(peak_population[side], m.population_used(side))
		if unit.stats.is_hero():
			heroes[side] += 1
		spent[side] += unit.stats.cost
		events.append([snappedf(m.match_time, 0.001), "recruit", side, unit.stats.id, unit.stats.cost, m.population_used(side)])

	func _advanced(side: int, _previous: int, next: int) -> void:
		var m := clock.get_ref() as Sim
		if m.experience[side] < m.rules.experience_for_age(next) or ages[side][next - 1] != null:
			errors.append("early or duplicate evolution")
		ages[side][next - 1] = snappedf(m.match_time, 0.001)
		events.append([ages[side][next - 1], "age", side, next])

	# Close the wallet for this interval after all player actions and simulation ticks.
	# A positive remainder is accepted only if the actual ten-second clock rolled over.
	func close_interval(m: Sim, before: Array, spending: Array, refining: Array, clocks: Array) -> void:
		for side in 2:
			var net := int(m.crystals[side] - before[side] + spent[side] - spending[side] - refined[side] + refining[side])
			if net != 0:
				if net != 1 or m.crystal_remaining_time(side) <= clocks[side]:
					errors.append("unexplained wallet movement for side %d at %.2f: %d" % [side, m.match_time, net])
				passive[side] += net
				events.append([snappedf(m.match_time, 0.001), "passive_received", side, net])


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var output_path := ""
	var trial_count := SEEDS.size()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			output_path = arg.trim_prefix("--output=")
		if arg == "--sample":
			trial_count = 1
	var runs := []
	var failed := false
	var durations := []
	for mode in MODES.size():
		var finished := 0
		var completed_seconds := 0.0
		for trial in trial_count:
			var result := _trial(mode, trial)
			runs.append(result)
			if result.winner != "unfinished":
				finished += 1
				completed_seconds += float(result.seconds)
			if not result.errors.is_empty():
				failed = true
				printerr(result.errors)
			print("%s seed=%d t=%.2f winner=%s resolved=%s refined=%s passive=%s heroes=%s ages=%s population=%s" %
				[result.mode, result.seed, result.seconds, result.winner, result.resolved, result.refined_crystals,
				result.passive_crystals, result.hero_entrances, result.age_seconds, result.peak_population])
		var mean_seconds: Variant = completed_seconds / finished if finished > 0 else null
		durations.append({"mode": MODES[mode], "finished": finished, "unfinished": trial_count - finished,
			"mean_completed_seconds": mean_seconds})
		print("%s finished=%d/%d mean_completed_seconds=%s" % [MODES[mode], finished, trial_count, mean_seconds])
	if not output_path.is_empty():
		var file := FileAccess.open(output_path, FileAccess.WRITE)
		if file:
			file.store_string(JSON.stringify({"physics_hz": 60, "poll_seconds": CONTROL_STEP,
				"limit_seconds": OBSERVATION_SECONDS, "includes_preparation": true, "preparation_seconds": RULES.preparation_seconds,
				"collection_seconds": RULES.collection_seconds, "passive_seconds": Sim.Rules.PASSIVE_CRYSTAL_SECONDS, "seeds": SEEDS.slice(0, trial_count),
				"return_seconds": Sim.OreCollection.RETURN_SECONDS, "hero_threshold": Sim.Rules.HERO_PROGRESS_LIMIT,
				"age_thresholds": [RULES.magic_experience, RULES.legendary_experience],
				"human_policy": "First choice 6–8s after a question appears. Every fifth question starts wrong; every tenth ends wrong. Second choice 2s after lock. Red ordinal offset 2. Try one legal purchase every 3s, prioritizing eligible heroes.",
				"input_scope": "Human selections. The solo opponent uses the production AI and its own real ore and question.",
				"age_seconds_origin": "match start, including preparation; null means unreached",
				"input_columns": ["seconds", "side", "ore_id", "question_token", "attempt", "question_graphic", "choice", "result"],
				"durations": durations, "runs": runs}, "\t"))
			file.close()
		else:
			printerr("Could not write ", output_path)
			failed = true
	quit(1 if failed else 0)


func _trial(mode: int, trial: int) -> Dictionary:
	seed(SEEDS[trial])
	var rules := RULES.duplicate(true) as Sim.Rules
	rules.ai_level = maxi(0, mode - 1)
	var m := Sim.new(rules, mode > 0)
	var book := TrialLedger.new(m)
	var players: Array[Human] = []
	for side in 2:
		if m.is_human(side):
			players.append(Human.new(side, trial))
	while m.winner == -1 and m.match_time + 0.000001 < OBSERVATION_SECONDS:
		var before := m.crystals.duplicate()
		var spent := book.spent.duplicate()
		var refined := book.refined.duplicate()
		var clocks := [m.crystal_remaining_time(0), m.crystal_remaining_time(1)]
		for player in players:
			player.update(m, book.inputs)
		m.step(CONTROL_STEP)
		for side in 2:
			book.observe_question(m, side)
		book.close_interval(m, before, spent, refined, clocks)
	for side in 2:
		if m.crystals[side] != Sim.Rules.INITIAL_CRYSTALS + book.passive[side] + book.refined[side] - book.spent[side]:
			book.errors.append("end wallet imbalance")
		if book.peak_population[side] > m.population_limit(side):
			book.errors.append("population limit exceeded")
	var winner: String = ["blue", "red", "draw"][m.winner] if m.winner >= 0 else "unfinished"
	var think_seconds: Array = []
	for player in players:
		think_seconds.append(player.solve_seconds)
	return {"mode": MODES[mode], "seed": SEEDS[trial], "human_think_seconds": think_seconds, "seconds": snappedf(m.match_time, 0.001), "winner": winner,
		"collected": [book.collected[0].size(), book.collected[1].size()], "bound_questions": [book.bound[0].size(), book.bound[1].size()],
		"resolved": [book.resolved[0].size(), book.resolved[1].size()],
		"dispatched": [book.dispatched[0].size(), book.dispatched[1].size()],
		"outcomes": book.outcomes, "refined_crystals": book.refined, "passive_crystals": book.passive, "spent": book.spent,
		"final_wallet": m.crystals.duplicate(), "hero_entrances": book.heroes, "age_seconds": book.ages, "peak_population": book.peak_population,
		"castle_hp": m.castle_hp.duplicate(), "errors": book.errors, "inputs": book.inputs, "events": book.events, "final_phase": [m.collection_phase(0), m.collection_phase(1)]}
