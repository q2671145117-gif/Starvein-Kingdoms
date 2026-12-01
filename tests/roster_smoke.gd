extends "res://tests/smoke.gd"

const Sim = preload("res://scripts/combat/simulation.gd")
const Kind = Sim.Stats.Kind
const TICK := 1.0 / 60.0


func _run() -> void:
	_test_escort(0)
	_test_escort(1)
	_test_damage_and_layers()
	_test_healing()
	_test_siege()
	_test_equal_budgets()
	_test_crowd()
	_test_castle_clearance()
	_test_computer_lineups()
	_test_computer_roster_access()
	_test_computer_counters()
	_finish()


func _match(blue: Array, red: Array, budget: int) -> Sim:
	var rules := Sim.Rules.new()
	rules.ordinary_summon_experience = 0 # Set up fixed formations before a deliberate training upgrade.
	rules.castle_defense_enabled = false # Isolate troop abilities and formations from castle archers.
	rules.preparation_seconds = 90
	var model := Sim.new(rules)
	var remaining := [budget, budget] # Staged formation budget can exceed the gameplay wallet capacity.
	for side in 2:
		var group: Array = [blue, red][side]
		for age in Sim.Rules.Age.values():
			for kind: int in group:
				if model.unit_types[kind].minimum_age != age:
					continue
				if age != model.ages[side]:
					model._gain_experience(side, rules.experience_for_age(age) - model.experience[side], &"math")
				model.step(model.cooldown_left(side, kind))
				model.crystals[side] = mini(remaining[side], Sim.Rules.CRYSTAL_LIMIT)
				if model.summon(side, kind):
					remaining[side] -= model.unit_types[kind].cost
				else:
					_check(false, "formation must be affordable in its current age")
	model.step(model.preparation_left)
	return model


func _test_escort(side: int) -> void:
	var model := Sim.new()
	model.crystals.assign([8, 8])
	model.summon(side, Kind.ARCHER)
	model.summon(side, Kind.KNIGHT)
	model.summon(1 - side, Kind.SWORDSMAN)
	model.summon(1 - side, Kind.ARCHER)
	model.step(model.preparation_left)
	var bow := model.units[0]
	var guard := model.units[1]
	var enemy := model.units[2]
	var bow_fired := [false]
	model.attacked.connect(func(team, kind, _start, _end):
		if team == side and kind == Kind.ARCHER:
			bow_fired[0] = true)
	for frame in 1800:
		model.step(TICK)
		if guard.hp < guard.stats.max_hp:
			break
	_check(guard.hp < guard.stats.max_hp and bow.hp == bow.stats.max_hp,
		"shield takes first contact for the archer on side %d" % side)
	var forward := 1 if side == 0 else -1
	_check((guard.position.x - bow.position.x) * forward > Sim.Unit.BODY_DIAMETER,
		"guard gets ahead even when recruited after the bow")
	for frame in 240:
		model.step(TICK)
		if bow_fired[0]:
			break
	_check(bow_fired[0] and bow.position.distance_to(enemy.position) > guard.stats.reach, "archer fires from cover")


func _test_damage_and_layers() -> void:
	var model := _match([Kind.MAGE], [Kind.KNIGHT, Kind.SWORDSMAN, Kind.SWORDSMAN], 8)
	var caster := model.units[0]
	caster.position = Vector2(710, 600)
	var shield := model.units[1]
	shield.position = Vector2(850, 600)
	var ground := model.units[2]
	ground.position = Vector2(884, 618)
	var air := model.units[3]
	air.position = Vector2(850, 600)
	air.stats = air.stats.duplicate()
	air.stats.layer = Sim.Stats.AIR
	model.step(TICK)
	model.step(_windup_seconds(model, caster))
	_check(shield.hp == shield.stats.max_hp - caster.stats.damage and ground.hp == ground.stats.max_hp - caster.stats.damage and air.hp == air.stats.max_hp,
		"magic bypasses physical reduction and splashes only eligible targets")
	model = _match([Kind.ARCHER, Kind.SWORDSMAN], [Kind.SWORDSMAN], 5)
	var flyer := model.units[2]
	flyer.stats = flyer.stats.duplicate()
	flyer.stats.layer = Sim.Stats.AIR
	model.units[0].position = Vector2(730, 580)
	model.units[1].position = Vector2(845, 580)
	flyer.position = Vector2(880, 580)
	model.step(TICK)
	model.step(_windup_seconds(model, model.units[0]))
	_check(flyer.hp == flyer.stats.max_hp - model.units[0].stats.damage and model.units[1].cooldown == 0, "bow can target air, ground melee cannot")
	_check(model.unit_types[Kind.KNIGHT].physical_reduction == 0.25, "shield has exactly 25 percent physical reduction")


func _test_healing() -> void:
	var model := _match([Kind.PRIEST, Kind.KNIGHT, Kind.GOLEM], [Kind.KNIGHT], 12)
	var guard := model.units[0]
	var healer := model.units[1]
	var giant := model.units[2]
	var enemy := model.units[3]
	for i in model.units.size():
		model.units[i].position = Vector2(700 + 45 * i, 590)
		if model.units[i] != healer:
			model.units[i].cooldown = 20.0
	guard.hp = 55
	var giant_hp := float(giant.stats.max_hp - 2)
	giant.hp = giant_hp
	enemy.hp = 45
	healer.hp = 10
	model.castle_hp.assign([70, 81])
	model.step(89 * TICK)
	_check(guard.hp == 55, "first heal waits for the 1.5 second interval")
	model.step(TICK)
	_check(guard.hp == 63 and giant.hp == giant_hp and healer.hp == 10 and enemy.hp == 45,
		"one cast heals the most injured nearby ally by eight")
	model.step(90 * TICK)
	_check(guard.hp == 71 and model.castle_hp == [70, 81], "heals repeat on cooldown and never restore castles")
	guard.hp = guard.stats.max_hp - 1
	giant.hp = giant.stats.max_hp
	model.step(90 * TICK)
	_check(guard.hp == guard.stats.max_hp, "healing is capped at maximum health")
	model = _match([Kind.PRIEST, Kind.GOLEM], [], 9)
	var origin := model.units[0].position
	model.step(4)
	_check(model.units[0].position.x > origin.x and model.units[0].position.x < model.units[1].position.x,
		"an idle priest follows its advancing ally")
	model = _match([Kind.PRIEST], [], 4)
	model.units[0].position = Vector2(1680, 600)
	model.units[0].hp = 30
	model.step(5)
	_check(model.units[0].hp == 30 and model.castle_hp == [300, 300], "a lone priest never heals itself or attacks a castle")


func _test_siege() -> void:
	var model := _match([Kind.GOLEM], [Kind.SWORDSMAN], 5)
	var giant := model.units[0]
	var foe := model.units[1]
	giant.position = Vector2(1630, 600)
	foe.position = Vector2(1674, 600)
	model.step(TICK)
	model.step(_windup_seconds(model, giant))
	_check(foe.hp == foe.stats.max_hp - giant.stats.damage and model.castle_hp[1] == 300, "golem hits the defending soldier for normal damage")
	model.step(2 * model.normal_attack_cycle(giant.stats))
	_check(not model.units.has(foe), "defeated defender leaves the target list")
	model.step(3.0)
	_check(model.castle_hp[1] == 273, "golem deals 27 siege damage after clearing the defender")


func _test_equal_budgets() -> void:
	var swords := [Kind.SWORDSMAN, Kind.SWORDSMAN, Kind.SWORDSMAN, Kind.SWORDSMAN, Kind.SWORDSMAN, Kind.SWORDSMAN]
	var bows := [Kind.ARCHER, Kind.ARCHER, Kind.ARCHER, Kind.ARCHER]
	var casters := [Kind.MAGE, Kind.MAGE, Kind.SWORDSMAN, Kind.SWORDSMAN, Kind.SWORDSMAN]
	var protected_bows := [Kind.KNIGHT, Kind.ARCHER, Kind.ARCHER, Kind.ARCHER]
	var protected_mages := [Kind.KNIGHT, Kind.MAGE, Kind.MAGE, Kind.MAGE]
	var all_mages := [Kind.MAGE, Kind.MAGE, Kind.MAGE, Kind.MAGE]
	var ranged_screen := [Kind.CROSSBOWMAN, Kind.CROSSBOWMAN, Kind.SWORDSMAN]
	var cavalry_screen := [Kind.LIGHT_CAVALRY, Kind.LIGHT_CAVALRY, Kind.LIGHT_CAVALRY]
	# Compare the same twelve-crystal formations on each color.
	for matchup in [[swords, bows], [bows, casters], [casters, swords], [protected_mages, protected_bows],
			[ranged_screen, all_mages], [cavalry_screen, all_mages]]:
		var results: Array[int] = []
		for side in 2:
			var model := _match(matchup[side], matchup[1 - side], 12)
			_check(model.crystals == [0, 0], "both formations spend exactly twelve")
			model.step(240.0)
			results.append(model.winner)
		print("Twelve-crystal matchup %s vs %s, winners by color %s" % [matchup[0], matchup[1], results])
		_check(results in [[Sim.BLUE, Sim.RED], [Sim.RED, Sim.BLUE], [Sim.DRAW, Sim.DRAW]],
				"reversing colors reproduces the equal-budget matchup outcome: %s %s" % [matchup, results])


func _test_crowd() -> void:
	var rules := Sim.Rules.new()
	rules.preparation_seconds = 30
	rules.army_limit = 80 # Forty mixed recruits on either side weigh eighty population.
	rules.ordinary_summon_experience = 0
	for profile in Sim.new().unit_types:
		rules.summon_cooldown_overrides[profile.id] = 0.5
	var model := Sim.new(rules)
	var basic := [Kind.KNIGHT, Kind.SWORDSMAN, Kind.ARCHER, Kind.SWORDSMAN, Kind.ARCHER]
	var advanced := [Kind.PRIEST, Kind.MAGE, Kind.GOLEM]

	for ranks: Array in [basic, advanced]:
		if ranks == advanced:
			for side in 2:
				model._gain_experience(side, rules.magic_experience, &"math")
		for i in 5 * ranks.size():
			for side in 2:
				var kind: int = ranks[(i + side) % ranks.size()]
				model.step(model.cooldown_left(side, kind))
				model.crystals[side] = model.unit_types[kind].cost
				model.summon(side, kind)
	_check(model.units.size() == 80, "both crowded gates accept forty recruits")
	model.step(model.preparation_left)
	var formation := model.units.duplicate()
	var removals := {}
	var combat_rewards := [0, 0]
	var rewardable_deaths := [0, 0]
	var breached := [false, false]
	var castles := model.castle_hp
	model.unit_removed.connect(func(unit: Sim.Unit):
		removals[unit.serial] = removals.get(unit.serial, 0) + 1
		if castles.min() > 0:
			rewardable_deaths[1 - unit.side] += 1)
	model.attack_impact.connect(func(unit: Sim.Unit, _seq, hit):
		var gate := 1 - unit.side
		if hit and unit.attack_castle_side == gate and castles[gate] == 0:
			breached[gate] = true)
	model.experience_gained.connect(func(side, _amount, source):
		if source == &"combat":
			combat_rewards[side] += 1)
	var actions := [0, 0]
	model.attacked.connect(func(side, _kind, _from, _to): actions[side] += 1)
	var min_gap := INF
	for checkpoint in 8:
		model.step(4.0)
		for i in model.units.size():
			for j in range(i):
				min_gap = minf(min_gap, model.units[i].position.distance_to(model.units[j].position))
	_check(min_gap >= Sim.Unit.BODY_DIAMETER * 0.85, "crowded formations maintain distinct body positions")
	_check(actions[0] >= 50 and actions[1] >= 50 and model.units.size() < 40,
		"both sides reach combat and resolve losses in a dense mixed formation")
	# Keep the full observation window. Either a verified gate impact ends the match,
	# or both mobile armies disappear while both castles remain in play.
	var deadline := model.match_time + 150.0
	for frame in 150 * 60:
		if model.units.is_empty() or model.winner != -1:
			break
		var last: Sim.Unit = model.units[0] if model.units.size() == 1 else null
		var remaining := last.hp if last else 0.0
		var defenders := model.defense_damage[1 - last.side] if last else 0.0
		model.step(TICK)
		if last and model.units.is_empty() and model.winner == -1:
			_check(remaining > 0 and is_equal_approx(model.defense_damage[1 - last.side] - defenders, remaining),
					"castle archers settle the isolated last attacker's remaining hit points")
	var living := [0, 0]
	var accounted := true
	for unit: Sim.Unit in formation:
		if unit.hp > 0:
			living[unit.side] += unit.stats.population_cost
			accounted = accounted and model.units.has(unit) and not removals.has(unit.serial)
		else:
			accounted = accounted and not model.units.has(unit) and removals.get(unit.serial) == 1
			accounted = accounted and not unit.is_attacking() and unit.attack_target == null and unit.attack_castle_side == -1
	_check(accounted and removals.size() + model.units.size() == 80 and combat_rewards == rewardable_deaths,
			"all eighty originals are accounted for, with one removal and opposing combat credit per eligible death")
	_check(living == [model.population_used(Sim.BLUE), model.population_used(Sim.RED)],
			"only surviving original units occupy population")
	print("80-unit crowd: castle HP %s, surviving population %s, winner %d, combat credits %s" % [castles, living, model.winner, combat_rewards])
	if model.winner == -1:
		if not _check(model.units.is_empty() and castles.min() > 0 and combat_rewards == [40, 40],
				"unsettled crowd cleared both armies, credited all eighty and left both castles standing"):
			return
		_wait_and_reinforce(model, deadline - model.match_time)
		return
	var expected := Sim.DRAW if castles.max() == 0 else (Sim.BLUE if castles[Sim.RED] == 0 else Sim.RED)
	_check(castles.min() == 0 and model.winner == expected
			and breached == [castles[Sim.BLUE] == 0, castles[Sim.RED] == 0],
			"each fallen gate received a real opposing impact and the surviving castle determines the result")
	_check(model.defense.arrows.is_empty() and formation.all(func(u: Sim.Unit):
		return not u.is_attacking() and u.attack_target == null and u.attack_castle_side == -1),
		"settlement cancels all pending arrows and attacks")
	var settled := [model.match_time, castles.duplicate(), model.experience.duplicate(), model.crystals.duplicate(),
			model.defense_damage.duplicate(), actions.duplicate(), removals.duplicate(), combat_rewards.duplicate(), model.winner]
	model.step(150.0)
	_check(settled == [model.match_time, model.castle_hp, model.experience, model.crystals,
			model.defense_damage, actions, removals, combat_rewards, model.winner], "the settled crowd cannot produce ghost actions or rewards")


func _test_castle_clearance() -> void:
	var rules := Sim.Rules.new()
	rules.preparation_seconds = 0
	var model := Sim.new(rules)
	model.crystals.fill(model.unit_types[Kind.SWORDSMAN].cost)
	var fighters: Array[Sim.Unit] = []
	var deaths := [0, 0]
	var credits := [0, 0]
	model.unit_removed.connect(func(u: Sim.Unit): deaths[u.side] += 1)
	model.experience_gained.connect(func(side, _amount, source):
		if source == &"combat":
			credits[side] += 1)
	for side in 2:
		if not _check(model.summon(side, Kind.SWORDSMAN), "original swordsman is paid for on side %d" % side):
			return
		var u := model.units.back() as Sim.Unit
		fighters.append(u)
		u.position = Vector2(1580 if side == Sim.BLUE else 340, 590)
		u.hp = 1.0 # Wounded in opposing defender range. Real arrows must do the remaining damage.
	for tick in 400:
		model.step(TICK)
		if model.units.is_empty():
			break
	if not _check(model.units.is_empty() and model.winner == -1 and model.castle_hp == [300, 300]
			and model.defense_damage == [1.0, 1.0], "both castles survive and their archers settle both remaining hit points"):
		return
	_check(fighters.all(func(u: Sim.Unit):
		return u.hp == 0 and not u.is_attacking() and u.attack_target == null and u.attack_castle_side == -1),
		"each old body is dead and holds no pending attack")
	_check(deaths == [1, 1] and credits == [1, 1] and model.population_used(0) == 0 and model.population_used(1) == 0,
			"each real defender kill grants the opponent credit once and releases its population")
	_check(model.crystals == [0, 0], "neither side receives crystals for a defending kill")
	_wait_and_reinforce(model, 150.0)


func _wait_and_reinforce(model: Sim, seconds: float) -> void:
	var castles := model.castle_hp.duplicate()
	var damage := model.defense_damage.duplicate()
	var expected_crystals := model.crystals.duplicate()
	var expected_xp := model.experience.duplicate()
	for side in 2:
		var first := model.crystal_remaining_time(side)
		var periods := maxi(0, 1 + floori((seconds - first + 0.000001) / Sim.Rules.PASSIVE_CRYSTAL_SECONDS))
		expected_crystals[side] = mini(Sim.Rules.CRYSTAL_LIMIT, expected_crystals[side] + periods)
	var events: Array[StringName] = []
	model.attack_impact.connect(func(_u, _seq, _hit): events.append(&"impact"))
	model.attacked.connect(func(_s, _k, _a, _b): events.append(&"attack"))
	model.unit_removed.connect(func(_u): events.append(&"removal"))
	model.experience_gained.connect(func(_s, _n, source):
		events.append(source))
	var deadline := model.match_time + seconds
	model.step(seconds)
	_check(is_equal_approx(model.match_time, deadline) and model.winner == -1 and model.units.is_empty()
			and model.population_used(0) == 0 and model.population_used(1) == 0, "an empty field stays open for both kingdoms")
	_check(model.castle_hp == castles and model.defense_damage == damage and model.crystals == expected_crystals
			and model.experience == expected_xp and model.defense.arrows.is_empty()
			and events.is_empty(), "only capped passive crystal income continues, with no orphan attack or duplicate kill reward")

	var exchanges := {}
	var impacts: Array[Sim.Unit] = []
	model.attack_impact.connect(func(u: Sim.Unit, _seq, hit):
		impacts.append(u)
		if hit and u.attack_target:
			exchanges[u.serial] = u.attack_target.get_ref().serial)
	var recruits: Array[Sim.Unit] = []
	for side in 2:
		var balance := model.crystals[side]
		var opposite_balance := model.crystals[1 - side]
		var question := model.begin_question(side)
		if not _check(not question.is_empty(), "side %d can answer after the crowd is cleared" % side):
			return
		_check(model.answer_question(side, question.token, question.correct) == &"correct"
			and model.answer_question(side, question.token, question.correct) == &"invalid"
			and model.crystals[side] == balance, "one ore starts a return without an early or duplicate reward")
		model.step(Sim.OreCollection.RETURN_SECONDS)
		_check(model.crystals[side] == mini(Sim.Rules.CRYSTAL_LIMIT, balance + Sim.Rules.FIRST_ANSWER_CRYSTALS)
			and model.crystals[1 - side] == opposite_balance, "one independent capped payout for side %d" % side)
		var kind: int = [Kind.SWORDSMAN, Kind.MAGIC_SWORDSMAN, Kind.TEMPLAR][model.ages[side]]
		balance = model.crystals[side]
		if not _check(model.summon(side, kind), "side %d can deploy a current-age reinforcement" % side):
			return
		recruits.append(model.units.back())
		_check(model.population_used(side) == 1 and model.crystals[side] == balance - model.unit_types[kind].cost
			and model.cooldown_left(side, kind) > 0, "the new recruit uses normal cost, population and cooldown")
	# Let both recruits cross the original field, acquire each other and exchange real damage.
	for frame in 1800:
		model.step(TICK)
		if recruits.all(func(u: Sim.Unit): return u.hp < u.stats.max_hp):
			break
	_check(recruits.all(func(u: Sim.Unit): return impacts.has(u) and u.hp < u.stats.max_hp)
		and exchanges.get(recruits[0].serial) == recruits[1].serial and exchanges.get(recruits[1].serial) == recruits[0].serial
		and impacts.all(func(u: Sim.Unit): return u in recruits) and model.castle_hp == castles
		and model.winner == -1, "only the new units exchange effective attacks in the same ongoing match")


func _test_computer_lineups() -> void:
	var roster := {}
	for difficulty in 3:
		var rules := Sim.Rules.new()
		rules.evolution_enabled = false
		rules.castle_health = 3000
		rules.ai_level = difficulty
		var model := Sim.new(rules, true)
		var deployed := model.units
		var purchases := {}
		var received := [0]
		var paid := [0]
		model.crystals_credited.connect(func(side, amount):
			if side == Sim.RED: received[0] += amount)
		model.recruited.connect(func(side):
			if side == Sim.RED:
				var recruit := deployed.back() as Sim.Unit
				purchases[recruit.serial] = true
				roster[recruit.kind] = true
				paid[0] += recruit.stats.cost)
		var within_limit := true
		for second in 360:
			# An opposing player earns reinforcements through the actual quiz economy.
			if second % [24, 17, 12][difficulty] == 0:
				var question := model.begin_question(0)
				if not question.is_empty():
					model.answer_question(0, question.token, question.correct)
				model.summon(0, Kind.KNIGHT)
			model.step(1.0)
			within_limit = within_limit and model.population_used(Sim.RED) <= Sim.Computer.FIELD_LIMIT[difficulty]
			if model.winner != -1:
				break
		var available := Sim.Rules.INITIAL_CRYSTALS + int(received[0])
		_check(purchases.size() >= Sim.Computer.FIELD_LIMIT[difficulty] and within_limit and model.crystals[Sim.RED] >= 0
			and paid[0] + model.crystals[Sim.RED] == available, "computer fields a paid and bounded army at level %d" % difficulty)
	_check(roster.size() >= 6 and roster.has(Kind.CATAPULT), "solo matches field varied armies including siege engines")

func _test_computer_roster_access() -> void:
	var catalog := Sim.new().unit_types
	for kind in catalog.size():
		var rules := Sim.Rules.new()
		rules.preparation_seconds = 120.0
		rules.ai_level = 2
		rules.ai_study_seconds.z = 1.0 # Allow six verified deliveries while still in preparation.
		for other in catalog.size():
			if other != kind:
				rules.locked_unit_ids.append(catalog[other].id)
		var model := Sim.new(rules, true)
		model._gain_experience(Sim.RED, rules.experience_for_age(catalog[kind].minimum_age), &"study")
		rules.evolution_enabled = false # Keep this per-entry test in its authored era.
		var received := [0]
		model.crystals_credited.connect(func(side, amount):
			if side == Sim.RED: received[0] += amount)
		var arrivals: Array[Sim.Unit] = []
		var roster := model.units
		model.recruited.connect(func(side: int):
			if side == Sim.RED:
				arrivals.append(roster.back()))
		model.step(67.0)
		var profile := catalog[kind]
		var spent := 0
		for recruit in arrivals:
			spent += recruit.stats.cost
		_check(not arrivals.is_empty() and arrivals.all(func(u): return u.kind == kind)
			and spent + model.crystals[1] == Sim.Rules.INITIAL_CRYSTALS + received[0],
			"CPU saves, pays and can field %s through the normal match gate" % profile.id)
		if profile.is_hero():
			_check(arrivals.size() == 1 and model.units.size() == 1,
				"computer cannot duplicate a living hero after the purchase cooldown expires")

func _test_computer_counters() -> void:
	var model := Sim.new()
	for pair in [[Kind.LIGHT_CAVALRY, Kind.SPEARMAN], [Kind.KNIGHT, Kind.CROSSBOWMAN]]:
		var cpu := Sim.Computer.new(1, 0)
		cpu.set_era(Sim.Rules.Age.KNIGHT, model.unit_types)
		cpu.recruited() # First tactical decision slot in the normal lineup.
		var foe := Sim.Unit.new(0, 0, pair[0], model.unit_types[pair[0]], Vector2(800, 550))
		var pick := cpu.choose_recruit(8.1, [foe], func(_kind: int): return true)
		_check(pick == pair[1], "normal CPU selects a counter to the visible %s" % foe.stats.id)
