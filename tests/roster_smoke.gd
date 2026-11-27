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
	model.crystals.assign([budget, budget])
	for side in 2:
		var group: Array = [blue, red][side]
		for age in Sim.Rules.Age.values():
			for kind: int in group:
				if model.unit_types[kind].minimum_age != age:
					continue
				if age != model.ages[side]:
					model._gain_experience(side, rules.experience_for_age(age) - model.experience[side], &"math")
				model.step(model.cooldown_left(side, kind))
				if not model.summon(side, kind):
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
	_check(shield.hp == 86 and ground.hp == 16 and air.hp == 30,
		"magic bypasses physical reduction and splashes only eligible targets")
	model = _match([Kind.ARCHER, Kind.SWORDSMAN], [Kind.SWORDSMAN], 4)
	var flyer := model.units[2]
	flyer.stats = flyer.stats.duplicate()
	flyer.stats.layer = Sim.Stats.AIR
	model.units[0].position = Vector2(730, 580)
	model.units[1].position = Vector2(845, 580)
	flyer.position = Vector2(880, 580)
	model.step(TICK)
	model.step(_windup_seconds(model, model.units[0]))
	_check(flyer.hp == 20 and model.units[1].cooldown == 0, "bow can target air, ground melee cannot")
	_check(model.unit_types[Kind.KNIGHT].physical_reduction == 0.25, "shield has exactly 25 percent physical reduction")


func _test_healing() -> void:
	var model := _match([Kind.PRIEST, Kind.KNIGHT, Kind.GOLEM], [Kind.KNIGHT], 10)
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
	model = _match([Kind.PRIEST, Kind.GOLEM], [], 8)
	var origin := model.units[0].position
	model.step(4)
	_check(model.units[0].position.x > origin.x and model.units[0].position.x < model.units[1].position.x,
		"an idle priest follows its advancing ally")
	model = _match([Kind.PRIEST], [], 3)
	model.units[0].position = Vector2(1680, 600)
	model.units[0].hp = 30
	model.step(5)
	_check(model.units[0].hp == 30 and model.castle_hp == [300, 300], "a lone priest never heals itself or attacks a castle")


func _test_siege() -> void:
	var model := _match([Kind.GOLEM], [Kind.SWORDSMAN], 4)
	var giant := model.units[0]
	var foe := model.units[1]
	giant.position = Vector2(1630, 600)
	foe.position = Vector2(1674, 600)
	model.step(TICK)
	model.step(_windup_seconds(model, giant))
	_check(foe.hp == 12 and model.castle_hp[1] == 300, "golem hits the defending soldier for normal damage")
	model.step(2.5)
	_check(not model.units.has(foe), "defeated defender leaves the target list")
	model.step(3.0)
	_check(model.castle_hp[1] == 273, "golem deals 27 siege damage after clearing the defender")


func _test_equal_budgets() -> void:
	var swords := [Kind.SWORDSMAN, Kind.SWORDSMAN, Kind.SWORDSMAN, Kind.SWORDSMAN, Kind.SWORDSMAN, Kind.SWORDSMAN, Kind.SWORDSMAN, Kind.SWORDSMAN]
	var bows := [Kind.ARCHER, Kind.ARCHER, Kind.ARCHER, Kind.ARCHER]
	var casters := [Kind.MAGE, Kind.MAGE, Kind.MAGE, Kind.SWORDSMAN, Kind.SWORDSMAN]
	var protected_bows := [Kind.KNIGHT, Kind.ARCHER, Kind.ARCHER, Kind.ARCHER]
	var protected_mages := [Kind.KNIGHT, Kind.MAGE, Kind.MAGE, Kind.MAGE]
	var all_mages := [Kind.MAGE, Kind.MAGE, Kind.MAGE, Kind.MAGE]
	var ranged_screen := [Kind.CROSSBOWMAN, Kind.CROSSBOWMAN, Kind.SWORDSMAN, Kind.SWORDSMAN]
	var cavalry_screen := [Kind.LIGHT_CAVALRY, Kind.LIGHT_CAVALRY, Kind.SWORDSMAN, Kind.SWORDSMAN]
	# Each pair places the measured winner first and then repeats with the colors reversed.
	# In both colors the mages' windup lets the swords strike twice. Two spells then lose
	# their original targets, leaving the two crossbows alive to take the castle.
	for matchup in [[swords, bows], [bows, casters], [casters, swords], [protected_mages, protected_bows],
			[ranged_screen, all_mages], [cavalry_screen, all_mages]]:
		for winning_side in 2:
			var model := _match(matchup[winning_side], matchup[1 - winning_side], 8)
			_check(model.crystals == [0, 0], "both formations spend exactly eight")
			model.step(240.0)
			_check(model.winner == winning_side, "equal-cost counter holds on side %d: %s" % [winning_side, str(matchup)])


func _test_crowd() -> void:
	var rules := Sim.Rules.new()
	rules.preparation_seconds = 30
	rules.army_limit = 60
	rules.ordinary_summon_experience = 0
	for profile in Sim.new().unit_types:
		rules.summon_cooldown_overrides[profile.id] = 0.5
	var model := Sim.new(rules)
	var basic := [Kind.KNIGHT, Kind.SWORDSMAN, Kind.ARCHER, Kind.SWORDSMAN, Kind.ARCHER]
	var advanced := [Kind.PRIEST, Kind.MAGE, Kind.GOLEM]
	model.crystals.assign([500, 500])
	for ranks: Array in [basic, advanced]:
		if ranks == advanced:
			for side in 2:
				model._gain_experience(side, rules.magic_experience, &"math")
		for i in 5 * ranks.size():
			for side in 2:
				var kind: int = ranks[(i + side) % ranks.size()]
				model.step(model.cooldown_left(side, kind))
				model.summon(side, kind)
	_check(model.units.size() == 80, "both crowded gates accept forty recruits")
	model.step(model.preparation_left)
	var formation := model.units.duplicate()
	var removals := {}
	var combat_rewards := [0, 0]
	model.unit_removed.connect(func(unit: Sim.Unit): removals[unit.serial] = removals.get(unit.serial, 0) + 1)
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
	# In this fixed formation blue defenders kill the last red archer; no survivor can
	# break a castle. Keep the original 150-second observation budget, checking the
	# final damage step before watching the empty field and buying reinforcements.
	var deadline := model.match_time + 150.0
	for frame in 150 * 60:
		if model.units.is_empty() or model.winner != -1:
			break
		var last: Sim.Unit = model.units[0]
		var before_hp := last.hp
		var before_defense := model.defense_damage[Sim.BLUE]
		model.step(TICK)
		if model.units.is_empty():
			_check(last.side == Sim.RED and last.kind == Kind.ARCHER and before_hp > 0
				and is_equal_approx(model.defense_damage[Sim.BLUE] - before_defense, before_hp),
				"blue castle arrows settle the last red archer's remaining health")
	if not _check(model.units.is_empty() and model.winner == -1 and model.castle_hp == [140, 300],
			"an empty field with both castles standing keeps this match active"):
		return
	_check(formation.all(func(u: Sim.Unit):
		return u.hp == 0 and not u.is_attacking() and u.attack_target == null and u.attack_castle_side == -1),
		"all original units are dead and hold no pending attack or castle target")
	_check(removals.size() == 80 and formation.all(func(u: Sim.Unit): return removals.get(u.serial) == 1)
		and combat_rewards == [40, 40], "all eighty deaths settle exactly once for the opposing side")
	_check(model.population_used(Sim.BLUE) == 0 and model.population_used(Sim.RED) == 0,
		"both kingdoms regain all mobile population after the defenders clear the field")

	var impacts: Array[Sim.Unit] = []
	model.attack_impact.connect(func(u: Sim.Unit, _sequence, _hit): impacts.append(u))
	var actions_at_clear := actions.duplicate()
	var damage_at_clear := model.defense_damage.duplicate()
	model.step(deadline - model.match_time)
	_check(is_equal_approx(model.match_time, deadline) and model.winner == -1 and model.units.is_empty(),
		"the clock advances through the original observation window while waiting for recruitment")
	_check(model.castle_hp == [140, 300] and model.defense_damage == damage_at_clear
		and model.defense.arrows.is_empty() and impacts.is_empty() and actions == actions_at_clear,
		"no orphan projectile, attack release or damage after the last death")
	_check(combat_rewards == [40, 40] and removals.values().all(func(count): return count == 1),
		"waiting on an empty field never settles an old defeat twice")
	_test_crowd_reinforcements(model, impacts)


func _test_crowd_reinforcements(model: Sim, impacts: Array[Sim.Unit]) -> void:
	var recruits: Array[Sim.Unit] = []
	for side in 2:
		var balance := model.crystals[side]
		var opposite_balance := model.crystals[1 - side]
		var question := model.begin_question(side)
		if not _check(not question.is_empty(), "side %d can answer after the crowd is cleared" % side):
			return
		_check(model.answer_question(side, question.token, question.correct) == &"correct"
			and model.answer_question(side, question.token, question.correct) == &"invalid"
			and model.crystals[side] == balance + model.rules.correct_answer_reward
			and model.crystals[1 - side] == opposite_balance, "one independent math payout for side %d" % side)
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
		and impacts.all(func(u: Sim.Unit): return u in recruits) and model.castle_hp == [140, 300]
		and model.winner == -1, "only the new units exchange effective attacks in the same ongoing match")


func _test_computer_lineups() -> void:
	var roster := {}
	for difficulty in 3:
		var rules := Sim.Rules.new()
		rules.spring_enabled = false
		rules.evolution_enabled = false
		rules.castle_health = 3000
		rules.ai_level = difficulty
		var model := Sim.new(rules, true)
		var purchases := {}
		var paid := 0
		var within_limit := true
		var seconds := 0
		for second in 360:
			# An opposing player earns reinforcements through the actual quiz economy.
			if second % [24, 17, 12][difficulty] == 0:
				for answer in 2:
					var question := model.begin_question(0)
					model.answer_question(0, question.token, question.correct)
				model.summon(0, Kind.KNIGHT)
			model.step(1.0)
			seconds += 1
			var red_count := 0
			for unit in model.units:
				if unit.side == Sim.RED:
					red_count += 1
					if not purchases.has(unit.serial):
						purchases[unit.serial] = true
						roster[unit.kind] = true
						paid += unit.stats.cost
			within_limit = within_limit and red_count <= Sim.Computer.FIELD_LIMIT[difficulty]
			if model.winner != -1:
				break
		var available := rules.initial_crystals + floori(seconds / rules.ai_income_seconds[difficulty])
		_check(purchases.size() >= Sim.Computer.FIELD_LIMIT[difficulty] and within_limit and model.crystals[Sim.RED] >= 0
			and paid + model.crystals[Sim.RED] <= available, "computer fields a paid and bounded army at level %d" % difficulty)
	_check(roster.size() >= 6 and roster.has(Kind.CATAPULT), "solo matches field varied armies including siege engines")

func _test_computer_roster_access() -> void:
	var catalog := Sim.new().unit_types
	for kind in catalog.size():
		var rules := Sim.Rules.new()
		rules.preparation_seconds = 120.0
		rules.ai_level = 2
		rules.ai_study_experience = Vector3i.ZERO # Keep this per-entry test in the authored era.
		for other in catalog.size():
			if other != kind:
				rules.locked_unit_ids.append(catalog[other].id)
		var model := Sim.new(rules, true)
		model._gain_experience(Sim.RED, rules.experience_for_age(catalog[kind].minimum_age), &"study")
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
			and spent + model.crystals[1] <= rules.initial_crystals + floori(67.0 / rules.ai_income_seconds.z),
			"CPU saves, pays and can field %s through the normal match gate" % profile.id)
		if profile.is_hero():
			_check(arrivals.size() == 1 and model.units.size() == 1,
				"computer cannot duplicate a living hero after the purchase cooldown expires")

func _test_computer_counters() -> void:
	var model := Sim.new()
	for pair in [[Kind.LIGHT_CAVALRY, Kind.SPEARMAN], [Kind.KNIGHT, Kind.CROSSBOWMAN]]:
		var cpu := Sim.Computer.new(1, model.rules.ai_income_seconds, 3, 20)
		cpu.recruited() # First tactical decision slot in the normal lineup.
		var foe := Sim.Unit.new(0, 0, pair[0], model.unit_types[pair[0]], Vector2(800, 550))
		var pick := cpu.choose_recruit(8.1, [foe], func(_kind: int): return true)
		_check(pick == pair[1], "normal CPU selects a counter to the visible %s" % foe.stats.id)
