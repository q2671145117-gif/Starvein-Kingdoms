extends "res://tests/resource_collection_sim.gd"
## Paired full matches using production combat, collection, CPU and weighted recruitment.
## godot --headless -s res://tests/global_balance_match_sim.gd -- --output=/tmp/matches.json

const ANSWER_SECONDS := [3.0, 7.0, 12.0]
const SAVING_LIMIT := 21.0
const MATCH_LIMIT := 600.0
const MATCH_MODES := ["local_duo", "solo_easy", "solo_normal", "solo_hard", "local_equal"]


class BalancePlayer extends Human:
	var saving_kind := -1
	var saving_since := 0.0

	func _init(team: int, variation: int) -> void:
		super(team, variation)
		solve_seconds = ANSWER_SECONDS[(variation + team) % ANSWER_SECONDS.size()]

	func purchase(m: Sim) -> void:
		if try_hero(m):
			return
		var plan: Array = ORDINARY[m.ages[side]]
		for offset in plan.size():
			var kind: int = plan[(rotation + offset) % plan.size()]
			if not m.is_unlocked(side, kind) or not m.population_fits(side, kind) or m.cooldown_left(side, kind) > 0.0:
				continue
			if m.summon(side, kind):
				rotation += offset + 1
				saving_kind = -1
				return
			if offset == 0 and m.preparation_left <= 0.0:
				if saving_kind != kind:
					saving_kind = kind
					saving_since = m.match_time
				if m.match_time - saving_since < SAVING_LIMIT:
					return


class BalanceLedger extends TrialLedger:
	enum HeroGate { NOT_FULL, FULL, POPULATION_BLOCKED }
	var roster := [{}, {}]
	var costs := [{}, {}]
	var ready_time := [0.0, 0.0]
	var blocked_time := [0.0, 0.0]
	var first_castle_hit := [null, null]

	func _recruited(side: int) -> void:
		super(side)
		var m := clock.get_ref() as Sim
		var unit := m.units.back() as Sim.Unit
		roster[side][unit.stats.id] = int(roster[side].get(unit.stats.id, 0)) + 1
		if not unit.stats.is_hero():
			var cost := str(unit.stats.cost)
			costs[side][cost] = int(costs[side].get(cost, 0)) + 1

	func availability(m: Sim, side: int) -> int:
		if m.hero_progress[side] < Sim.Rules.HERO_PROGRESS_LIMIT:
			return HeroGate.NOT_FULL
		var population_only := false
		for kind in HEROES[m.ages[side]]:
			if not m.is_unlocked(side, kind) or m.hero_alive(side, kind) or m.cooldown_left(side, kind) > 0.0:
				continue
			if m.population_fits(side, kind):
				return HeroGate.FULL
			population_only = true
		return HeroGate.POPULATION_BLOCKED if population_only else HeroGate.FULL

	func sample(m: Sim, elapsed: float, availability_before: Array) -> void:
		for side in 2:
			observe_question(m, side)
			if first_castle_hit[side] == null and m.castle_hp[side] < m.rules.castle_health:
				first_castle_hit[side] = snappedf(m.match_time, 0.01)
			if availability_before[side] != HeroGate.NOT_FULL:
				ready_time[side] += elapsed
			if availability_before[side] == HeroGate.POPULATION_BLOCKED:
				blocked_time[side] += elapsed


func _run() -> void:
	var runs := []
	var failed := false
	for mode in MATCH_MODES.size():
		for trial in SEEDS.size():
			var result := _trial(mode, trial)
			runs.append(result)
			failed = failed or not result.errors.is_empty()
			print("%s %d %s %.2fs errors=%s" % [result.mode, result.seed, result.winner, result.seconds, result.errors])
	var report := {"horizon_s": MATCH_LIMIT, "preparation_s": RULES.preparation_seconds,
		"controller_step_s": CONTROL_STEP, "seeds": SEEDS, "runs": runs}
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			var file := FileAccess.open(arg.trim_prefix("--output="), FileAccess.WRITE)
			if not file:
				printerr("Cannot write result: ", FileAccess.get_open_error())
				failed = true
			else:
				file.store_string(JSON.stringify(report, "\t") + "\n")
	quit(1 if failed else 0)


func _trial(mode: int, trial: int) -> Dictionary:
	seed(SEEDS[trial])
	var rules := RULES.duplicate(true) as Sim.Rules
	var solo: bool = MATCH_MODES[mode].begins_with("solo_")
	if solo:
		rules.ai_level = mode - 1
	var m := Sim.new(rules, solo)
	var book := BalanceLedger.new(m)
	var players: Array[BalancePlayer] = []
	var speeds := []
	for side in 2:
		if m.is_human(side):
			var player := BalancePlayer.new(side, trial)
			if MATCH_MODES[mode] == "local_equal":
				player.solve_seconds = ANSWER_SECONDS[trial]
				player.rotation = trial
				player.hero_rotation = trial
				player.correction_phase = 0
			players.append(player)
			speeds.append(player.solve_seconds)
		else:
			speeds.append(null)
	while m.winner == -1 and m.match_time < MATCH_LIMIT - 0.000001:
		var start := m.match_time
		var before := m.crystals.duplicate()
		var spending := book.spent.duplicate()
		var refining := book.refined.duplicate()
		var clocks := [m.crystal_remaining_time(0), m.crystal_remaining_time(1)]
		var available := [book.availability(m, 0), book.availability(m, 1)]
		for player in players:
			player.update(m, book.inputs)
		m.step(CONTROL_STEP)
		book.sample(m, m.match_time - start, available)
		book.close_interval(m, before, spending, refining, clocks)
	for side in 2:
		if m.crystals[side] != Sim.Rules.INITIAL_CRYSTALS + book.passive[side] + book.refined[side] - book.spent[side]:
			book.errors.append("final wallet mismatch")
		if book.peak_population[side] > m.population_limit(side):
			book.errors.append("population limit exceeded")
		book.ready_time[side] = snappedf(book.ready_time[side], 0.01)
		book.blocked_time[side] = snappedf(book.blocked_time[side], 0.01)
	var winner: String = ["blue", "red", "draw"][m.winner] if m.winner >= 0 else "unfinished"
	return {"mode": MATCH_MODES[mode], "seed": SEEDS[trial], "human_think_s": speeds,
		"seconds": snappedf(m.match_time, 0.01), "winner": winner, "castle_hp": m.castle_hp,
		"castle_first_hit_s": book.first_castle_hit, "age_s": book.ages, "question_outcomes": book.outcomes,
		"delivered_crystals": book.refined, "passive_crystals": book.passive, "spent": book.spent,
		"wallet": m.crystals, "hero_entrances": book.heroes, "hero_full_s": book.ready_time,
		"hero_population_blocked_s": book.blocked_time, "population_peak": book.peak_population,
		"ordinary_cost_counts": book.costs, "recruits_by_id": book.roster, "errors": book.errors}
