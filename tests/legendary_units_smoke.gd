extends "res://tests/magic_units_smoke.gd"
## Skill contracts are exercised through the same fixed-step model used by the arena.

func _run() -> void:
	_all_recruitment()
	_cpu_decisions()
	_templar_and_giant()
	_overlapping_shields()
	_wyvern_and_sky_warrior()
	_lightning()
	_rebirth()
	_rebirth_with_castle_arrows()
	_siege()
	_breath()
	_star_blessing()
	_finish()


func _templar_and_giant() -> void:
	var m := _battle()
	var guard := _place(m, 0, K.TEMPLAR, 700)
	guard.hp = 30
	m.step(DT)
	_check(guard.effects.shield_hp == 0, "a wounded but safe templar keeps its shield ready")
	var giant := _place(m, 1, K.FROST_GIANT, 750)
	giant.cooldown = 0
	m.step(DT)
	_check(guard.effects.shield_hp == 16 and guard.effects.barrier_left == 12 and guard.hp == 30,
		"meeting a live threat raises the complete shield before the giant's impact")
	var windup := _windup_seconds(m, giant)
	m.step(windup)
	_check(guard.hp == 30 and guard.effects.shield_hp == 6 and is_equal_approx(guard.effects.barrier_left, 12 - windup),
		"templar blocks the first ten damage of the encounter with a single 16-point shield")
	_check(guard.effects.frost_left == 2 and guard.effects.frost_speed == 0.75 and is_equal_approx(guard.effects.frost_interval, 1.1),
		"the giant's actual hit chills its target for two battle seconds")
	_act(m, guard)
	_check(is_equal_approx(giant.hp, 132 - 7 * 0.85), "giant mitigates physical hits by 15 percent")
	guard.effects.chill(3, 0.75, 1.2)
	_act(m, giant)
	_check(is_equal_approx(guard.effects.frost_interval, 1.2) and guard.hp == 26, "weaker chill cannot replace stronger magic-age frost and shield does not stack")
	m.paused = true
	var remaining := guard.effects.barrier_left
	m.step(14)
	_check(guard.effects.barrier_left == remaining and guard.hp == 26, "pause freezes the legendary barrier clock")


func _wyvern_and_sky_warrior() -> void:
	var m := _battle()
	var wyvern := _place(m, 0, K.WYVERN, 600)
	wyvern.stats.speed = m.unit_types[K.WYVERN].speed
	wyvern.cooldown = 0
	var target := _place(m, 1, K.SWORDSMAN, 790)
	var flyer := _place(m, 1, K.GRIFFIN, 660)
	# The original two seconds bound contact; allow only the authored windup beyond that.
	for frame in 120 + ceili(_windup_seconds(m, wyvern) / DT):
		m.step(DT)
		if target.hp < target.stats.max_hp:
			break
	_check(target.hp == 12 and wyvern.charge_left > 5 and flyer.hp == flyer.stats.max_hp, "actual wyvern forward flight primes one 18-damage dive and skips hostile air")
	var healer := _place(m, 1, K.PRIEST, wyvern.position.x + 96)
	_check(m._nearest_enemy(wyvern, [target, flyer, healer]) == healer, "wyvern can select an exposed rear support over a closer ground fighter")
	m = _battle()
	var sky := _place(m, 0, K.SKY_WARRIOR, 700)
	var ground := _place(m, 1, K.SWORDSMAN, 780)
	flyer = _place(m, 1, K.PHOENIX, 865)
	_act(m, sky)
	_check(flyer.hp == 37 and ground.hp == 30, "sky warrior prioritizes air already in range and hits it for 15")
	flyer.position.x = 980
	_act(m, sky)
	_check(ground.hp == 20 and flyer.hp == 37, "out-of-range air does not displace a reachable ground target")


func _overlapping_shields() -> void:
	var m := _battle()
	var guard := _place(m, 0, K.TEMPLAR, 700)
	guard.hp = 5
	_place(m, 0, K.STAR_QUEEN, 650)
	m.step(DT)
	var events := [0, 0]
	m.skill_performed.connect(func(_actor, ability):
		if ability == &"barrier": events[0] += 1)
	m.magic_cast.connect(func(_side, ability, _at, _radius):
		if ability == &"barrier": events[1] += 1)
	var foe := _place(m, 1, K.SWORDSMAN, 746)
	m.step(0.25)
	_check(guard.hp == 31 and guard.effects.shield_hp == 20 and guard.effects.barrier_left == 0
		and events == [0, 0], "a stronger queen shield preserves the ready self-shield without either cast signal")
	_act(m, foe)
	_check(guard.effects.shield_hp == 12 and guard.effects.barrier_left == 0,
		"an incoming strike reduces the existing shield before the next decision")
	m.step(DT)
	_check(guard.effects.shield_hp == 16 and guard.effects.barrier_left == 12 and events == [1, 1],
		"as soon as protection would improve, the templar casts its shield and starts its cooldown once")
	m.step(1)
	_check(events == [1, 1], "the successful shield cannot fire again during cooldown")

	m = _battle()
	var archmage := _place(m, 0, K.ARCHMAGE, 740)
	archmage.hp = 50
	_place(m, 1, K.SWORDSMAN, 810)
	var queen := _place(m, 0, K.STAR_QUEEN, 645)
	m.step(DT)
	_check(archmage.effects.shield_hp == 60 and archmage.hp == 76 and queen.blessings_remaining == 5
		and queen.effects.blessing_left == 7.5, "a real blessing heals and spends a charge even when the archmage keeps its stronger shield")


func _lightning() -> void:
	var m := _battle()
	var giant := _place(m, 0, K.THUNDER_GIANT, 700)
	var primary := _place(m, 1, K.KNIGHT, 800)
	_act(m, giant)
	_check(primary.hp == 87 and giant.effects.chain_left == 0, "single-target lightning ignores armor and saves the chain")
	var second := _place(m, 1, K.GRIFFIN, 880)
	var third := _place(m, 1, K.SWORDSMAN, 958)
	var fourth := _place(m, 1, K.PHOENIX, 1020)
	var friendly := _place(m, 0, K.WYVERN, 840)
	var hops := []
	m.spell_path.connect(func(_side, spell, a, b, _angle):
		if spell == &"chain":
			hops.append([a, b]))
	_act(m, giant)
	_check(primary.hp == 74 and second.hp == 91 and third.hp == 24 and fourth.hp == 52 and friendly.hp == 69,
		"lightning jumps through air to ground for 9 then 6, without repeats, friendly fire or a third hop")
	_check(hops == [[primary.visual_position(), second.visual_position()], [second.visual_position(), third.visual_position()]],
		"rendered chain follows the actual two successive impact points")
	_check(is_equal_approx(giant.effects.chain_left, 6.0), "the successful chain starts its full six-second clock on impact")
	_act(m, giant)
	_check(primary.hp == 61 and second.hp == 91 and is_equal_approx(giant.effects.chain_left, 6.0 - DT - _windup_seconds(m, giant)),
		"the next basic impact neither fires another chain nor resets the independent six-second clock")


func _rebirth() -> void:
	var m := _battle()
	var phoenix := _place(m, 0, K.PHOENIX, 800)
	var enemy := _place(m, 1, K.SHARPSHOOTER, 910)
	var departures := []
	m.defeated.connect(func(side, _at): departures.append(side))
	phoenix.hp = 1
	phoenix.effects.chill(3, 0.75, 1.2)
	_act(m, enemy)
	_check(phoenix.reborn and phoenix.hp == 18 and m.units.has(phoenix) and m.population_used(0) == m.unit_types[K.PHOENIX].population_cost,
		"phoenix revives once as the same paid unit with 18 HP")
	_check(departures.is_empty() and m.experience[1] == 0 and phoenix.effects.frost_left == 0 and phoenix.cooldown > 2,
		"first lethal hit grants no kill XP, clears prior statuses and resets the attack interval")
	_act(m, enemy)
	_check(departures == [0] and m.population_used(0) == 0 and not m.units.has(phoenix) and m.experience[1] == 1,
		"second lethal hit finalizes exactly one death and releases population")


func _rebirth_with_castle_arrows() -> void:
	var m := _battle(true)
	# Shorten the interval in this fixture so multiple real arrows are in flight to each gate.
	m.rules.castle_arrow_interval = 0.20
	m.defense = Sim.Defense.new(m.rules)
	var phoenix := _place(m, 1, K.PHOENIX, 435)
	var other := _place(m, 0, K.PHOENIX, 1485)
	phoenix.hp = 30
	m.step(0.25)
	var first_impact := INF
	for arrow in m.defense.arrows:
		if arrow.target == phoenix:
			first_impact = minf(first_impact, arrow.duration - arrow.elapsed)
	if not _check(first_impact < INF, "blue castle launched at the first phoenix life"):
		return
	m.step((ceili(first_impact / DT - 0.000001) - 1) * DT)
	var old_shots := m.defense.arrows.filter(func(arrow): return arrow.target == phoenix)
	var other_shot = m.defense.arrows.filter(func(arrow): return arrow.target == other).back()
	_check(old_shots.size() >= 2 and other_shot != null, "old-life shots and an unrelated castle projectile coexist")
	# Neither the ready dragon breath (26) nor one knight-age arrow (5) is lethal alone.
	_place(m, 0, K.DRAGON_KING, 370)
	m.step(DT)
	_check(phoenix.reborn and phoenix.hp == 18 and m.defense_damage[0] > 0 and m.experience[0] == 0,
		"same-step castle and troop impacts still combine against the former life in one settlement")
	_check(m.defense.arrows.all(func(arrow): return arrow.target != phoenix) and m.defense.arrows.has(other_shot),
		"rebirth clears every remaining old-life shot immediately and preserves other targets' arrows")
	var rebirth_time := m.match_time
	var first_life_damage := m.defense_damage[0]
	m.paused = true
	m.step(2)
	m.paused = false
	_check(m.match_time == rebirth_time and phoenix.hp == 18, "pause preserves the new life and the other gate's arrows")
	m.step(0.25)
	_check(phoenix.hp == 18 and m.defense_damage[0] == first_life_damage and other.hp < 52,
		"discarded shots do no later damage, while the unrelated gate continues hitting")
	_check(m.defense.arrows.any(func(arrow): return arrow.target == phoenix), "the castle acquires the new life normally")
	m.step(1.0)
	_check(not m.units.has(phoenix) and m.population_used(1) == 0 and m.experience[0] == 1,
		"new-life arrows can finish the phoenix for one final defeat")


func _siege() -> void:
	var m := _battle()
	var cannon := _place(m, 0, K.STAR_CANNON, 1510)
	var defender := _place(m, 1, K.KNIGHT, 1630)
	_act(m, cannon)
	_check(m.castle_hp[1] == 272 and defender.hp == 100, "in siege range the cannon targets the gate for 28 instead of a distant escort")
	cannon.cooldown = 300
	m.step(8)
	defender.position.x = 1570
	_act(m, cannon)
	_check(defender.hp == 88 and cannon.effects.siege_left == 0 and m.castle_hp[1] == 272,
		"nearby ground defenders draw a physical shot and do not consume the siege charge")
	defender.position.x = 1640
	_act(m, cannon)
	_check(m.castle_hp[1] == 228 and cannon.effects.siege_left == 8, "a charged castle hit deals 44 and restarts its eight-second clock")
	_act(m, cannon)
	_check(m.castle_hp[1] == 200, "the following shot has no extra siege damage")


func _breath() -> void:
	var m := _battle()
	var dragon := _place(m, 0, K.DRAGON_KING, 700)
	var friend := _place(m, 0, K.WYVERN, 782, 567)
	var first := _place(m, 1, K.KNIGHT, 762)
	var air := _place(m, 1, K.GRIFFIN, 794, 575)
	var third := _place(m, 1, K.KNIGHT, 804, 611)
	var fourth := _place(m, 1, K.KNIGHT, 806, 552)
	var fifth := _place(m, 1, K.GRIFFIN, 834)
	var outside := _place(m, 1, K.KNIGHT, 700, 695)
	m.step(DT)
	_check(first.hp == 74 and air.hp == 74 and third.hp == 74 and fourth.hp == 74 and fifth.hp == 100,
		"dragon breath hits up to four nearby ground or flying targets in its forward cone")
	_check(friend.hp == 69 and outside.hp == 100 and dragon.effects.breath_left == 10, "flanks and allies remain safe from breath")
	m.paused = true
	m.step(12)
	m.paused = false
	m.step(DT)
	_check(first.hp == 74 and dragon.effects.breath_left > 9.9, "breath cannot be recast through pause")
	m = _battle()
	dragon = _place(m, 0, K.DRAGON_KING, 1640)
	_act(m, dragon)
	_check(m.castle_hp[1] == 272 and dragon.effects.breath_left == 0, "dragon's regular siege hit is 28 and the castle cannot trigger soldier-only breath")


func _star_blessing() -> void:
	var m := _battle()
	var queen := _place(m, 0, K.STAR_QUEEN, 800)
	queen.hp = 70
	var patients: Array[U] = []
	for i in 4:
		var patient := _place(m, 0, K.KNIGHT, 850 + 37 * (i % 2), 550 + 45 * floori(i / 2.0))
		patient.hp = 10 * (i + 1)
		patients.append(patient)
	var hostile := _place(m, 1, K.GRIFFIN, 830)
	hostile.hp = 45
	m.castle_hp[0] = 220
	m.step(DT)
	_check(patients[0].hp == 36 and patients[1].hp == 46 and patients[2].hp == 56 and patients[3].hp == 40,
		"blessing heals exactly the three lowest-health ratios for 26 each")
	_check(patients[0].effects.shield_hp == 20 and patients[0].effects.shield_left == 4 and patients[1].effects.shield_hp == 0,
		"only the most wounded receives a four-second 20-point shield")
	m.step(1)
	_check(queen.hp == 70 and hostile.hp == 45 and m.castle_hp[0] == 220 and patients[0].hp == 36 and queen.effects.blessing_left > 6.4,
		"the queen cannot heal herself, enemies or castles, or repeat the heal before its 7.5-second cooldown")

	m = _battle()
	queen = _place(m, 0, K.STAR_QUEEN, 800)
	var guard := _place(m, 0, K.KNIGHT, 860)
	guard.hp = 99
	m.step(DT)
	_check(guard.hp == 99 and queen.effects.blessing_left == 0, "a scratch alone does not spend the queen's group blessing")
	guard.hp = 80
	m.step(DT)
	_check(guard.hp == 100 and guard.effects.shield_hp == 20 and queen.effects.blessing_left == 7.5,
		"the blessing triggers at 80 percent and cannot exceed the patient's maximum health")

	_check(queen.blessings_remaining == 5, "one effective blessing spends exactly one charge")
	for i in 5:
		guard.hp = 50
		m.step(7.5)
		_check(guard.hp == 76 and queen.blessings_remaining == 4 - i, "each later blessing respects cooldown and spends one charge")
	guard.hp = 50
	var foe := _place(m, 1, K.GRIFFIN, 940)
	_act(m, queen)
	m.step(16)
	_check(guard.hp == 50 and queen.blessings_remaining == 0 and foe.hp < foe.stats.max_hp,
		"after six blessings the queen keeps fighting without further healing or shields")
	m.reset()
	m._gain_experience(0, 150, &"study")
	m.hero_progress[0] = Sim.Rules.HERO_PROGRESS_LIMIT
	_check(m.summon(0, K.STAR_QUEEN) and m.units[0].blessings_remaining == 6, "a new paid hero after restart receives its own six charges")


func _all_recruitment() -> void:
	var roster := _battle().unit_types
	_check(roster.size() == 28, "three age rosters include the new legendary hero entry")
	var counts := [0, 0, 0]
	var heroes := [0, 0, 0]
	for kind in roster.size():
		var stats := roster[kind]
		var age := stats.minimum_age
		counts[age] += 1
		heroes[age] += int(stats.is_hero())
		if not stats.recruitable:
			continue
		var rules := Sim.Rules.new()
		rules.preparation_seconds = 120
		rules.ai_study_seconds = Vector3(600, 600, 600)
		# Isolate each CPU purchase at its normal decision tick. The following test
		# exercises tactical choices with all cards open and actual board positions.
		for other in roster:
			if other.minimum_age == age and other.id != stats.id:
				rules.locked_unit_ids.append(other.id)
		var m := Sim.new(rules, true)
		for side in 2:
			m._gain_experience(side, rules.experience_for_age(age), &"study")
			m.crystals[side] = maxi(0, stats.cost - 1)
			m.hero_progress[side] = Sim.Rules.HERO_PROGRESS_LIMIT - 1
		var short_stock := m.crystals.duplicate()
		m.step(8.1)
		_check(not m.summon(0, kind) and m.units.is_empty() and m.crystals == short_stock, "%s insufficient crystals or hero progress block both inputs" % stats.id)
		m.crystals.assign([stats.cost, stats.cost])
		m.hero_progress.fill(Sim.Rules.HERO_PROGRESS_LIMIT)
		_check(m.summon(0, kind) and not m.summon(0, kind), "%s human purchase succeeds only once" % stats.id)
		m.step(8)
		_check(m.units.size() == 2 and m.units[1].side == 1 and m.units[1].kind == kind
			and m.crystals == [0, 0] and m.population_used(1) == stats.population_cost
			and m.cooldown_left(1, kind) > 0, "%s CPU decision pays full price and starts its own cooldown" % stats.id)
		if stats.is_hero():
			m.hero_progress.fill(Sim.Rules.HERO_PROGRESS_LIMIT)
			m.step(41)
			_check(not m.summon(0, kind) and m.units.size() == 2 and m.crystals == [stats.cost, stats.cost], "%s remains unique on both sides after cooldown" % stats.id)
	_check(counts == [9, 9, 10] and heroes == [2, 2, 3],
			"all ages have seven ordinary units, and the legendary age has a third hero entry")


func _cpu_pick(m: Sim, budget: int, hero_ready := false) -> int:
	var cpu := Sim.Computer.new(2, 0)
	cpu.set_era(Sim.Rules.Age.LEGENDARY, m.unit_types)
	m.hero_progress[1] = Sim.Rules.HERO_PROGRESS_LIMIT if hero_ready else 0
	m.rules.population_limits_by_age[Sim.Rules.Age.LEGENDARY] = Sim.Computer.FIELD_LIMIT[2]
	return cpu.choose_recruit(8, m.units, m._computer_candidate, budget)


func _cpu_decisions() -> void:
	var m := _battle()
	m._gain_experience(1, 150, &"study")
	_check(_cpu_pick(m, 2) == K.FROST_GIANT and _cpu_pick(m, 1) == K.TEMPLAR, "CPU adjusts the frontline purchase to its real budget")
	_place(m, 0, K.WYVERN, 1090)
	_check(_cpu_pick(m, 8) == K.SKY_WARRIOR, "air threat without friendly air cover prompts anti-air")
	m.units.clear()
	var front := _place(m, 1, K.TEMPLAR, 980)
	_place(m, 0, K.SWORDSMAN, 780)
	_check(_cpu_pick(m, 3) == K.WYVERN, "protected army can raid ground troops with no air cover")
	front.position.x = 900
	_check(_cpu_pick(m, 4) == K.STAR_CANNON, "pushing army can acquire siege for a lightly contested approach")
	front.hp = 32
	_check(_cpu_pick(m, 0, true) == K.STAR_QUEEN, "a wounded front invites the support hero")
	front.hp = front.stats.max_hp
	_place(m, 0, K.ARCHER, 810)
	_place(m, 0, K.SPEARMAN, 840)
	_check(_cpu_pick(m, 0, true) == K.DRAGON_KING and _cpu_pick(m, 3) == K.THUNDER_GIANT, "clustered opposition prompts affordable area damage or the dragon hero")
