extends "res://tests/smoke.gd"

const Sim := preload("res://scripts/combat/simulation.gd")
const AGE := Sim.Rules.Age
const K := Sim.Stats.Kind
const FRAME := 1.0 / 60


func _run() -> void:
	_test_side_transition()
	_test_configured_cap()
	_test_population()
	_test_paid_transition()
	_test_computer_transition()
	_test_flight()
	_finish()


func _test_side_transition() -> void:
	var m := Sim.new()
	var transitions: Array = []
	m.age_advanced.connect(func(side, before, after): transitions.append([side, before, after]))
	var red_question := m.begin_question(1)
	m.castle_hp[0] = 241
	m.summon(0, K.KNIGHT)
	var guard := m.units[0]
	var old_ready := m.cooldown_left(0, K.KNIGHT)
	m.set_auto_enabled(0, true)
	m._gain_experience(0, 48, &"growth")
	var q := m.begin_question(0)
	var stock := m.crystals.duplicate()
	_check(m.ages == [AGE.KNIGHT, AGE.KNIGHT] and m.experience == [49, 0], "49 XP buys from the knight roster")
	m.answer_question(0, q.token, q.correct)
	_check(m.crystals[0] == stock[0] + 1 and m.experience[0] == 52 and m.ages == [AGE.MAGIC, AGE.KNIGHT], "one correct answer pays one crystal and 3 XP; only the answering side evolves")
	_check(m.units == [guard] and m.castle_hp == [241, 300] and m.cooldown_left(0, K.KNIGHT) == old_ready, "transition retains the old living unit, cooldown and castle damage")
	_check(m.auto_kind[0] == K.GOLEM and m.auto_enabled[0] and m.auto_kind[1] == K.KNIGHT, "selected shield maps to the magic front line")
	_check(m.active_questions[1].token == red_question.token and not m.paused, "opponent's question stays playable")
	m._gain_experience(0, 200, &"combat")
	_check(m.experience[0] == 252 and m.ages[0] == AGE.MAGIC and transitions == [[0, AGE.KNIGHT, AGE.MAGIC]], "150+ XP is retained without another transition or an empty page")
	m.crystals[0] = 12
	_check(not m.summon(0, K.SWORDSMAN) and m.summon(0, K.PRIEST) and m.units.has(guard), "the current and veteran armies coexist without buying from the old roster")
	m.set_auto_enabled(0, false)
	m.step(m.preparation_left + 1)
	_check(guard.position.x > 300 and guard.hp > 0 and m.population_used(0) == 2, "the veteran continues moving and counting after evolution")
	m.summon(1, K.SWORDSMAN)
	var enemy := m.units.back() as Sim.Unit
	enemy.position = guard.position + Vector2(35, 0)
	m.step(FRAME)
	_check(enemy.hp == enemy.stats.max_hp - guard.stats.damage and guard.hp < guard.stats.max_hp,
		"old-era troops still attack and take damage after switching rosters")
	m._gain_experience(1, 51, &"growth")
	_check(not m.auto_enabled[1] and m.auto_kind[1] == K.GOLEM and m.ages[1] == AGE.MAGIC, "the second player advances later and retains the off switch")
	m.reset()
	_check(m.ages == [0, 0] and m.experience == [0, 0] and m.units.is_empty() and m.auto_kind == [K.KNIGHT,K.KNIGHT], "restart clears transitions, armies, and remapped auto targets")


func _test_configured_cap() -> void:
	var r := Sim.Rules.new()
	r.maximum_age = AGE.LEGENDARY
	var m := Sim.new(r)
	# Simulate a future authored roster without adding a Legendary game unit.
	var prototype := m.unit_types[K.PRIEST].duplicate() as Sim.Stats
	prototype.minimum_age = AGE.LEGENDARY
	m.unit_types[K.PRIEST] = prototype
	var events: Array = []
	m.age_advanced.connect(func(side, before, after): events.append([side,before,after]))
	m._gain_experience(0, 151, &"combat")
	m._gain_experience(0, 10, &"combat")
	_check(events == [[0,0,1],[0,1,2]] and m.ages == [2,0] and m.experience == [161,0], "future release cap allows crossing both thresholds exactly once")
	_check(m.is_unlocked(0, K.PRIEST) and not m.is_unlocked(0, K.KNIGHT) and not m.is_unlocked(0, K.GOLEM), "future released age opens its own roster exclusively")
	m.rules.maximum_age = AGE.MAGIC
	m._gain_experience(0, 1, &"combat")
	_check(m.ages[0] == AGE.LEGENDARY, "an existing age never moves backwards")


func _test_population() -> void:
	var r := Sim.Rules.new()
	r.army_limit = 3
	r.population_limits_by_age[AGE.MAGIC] = 4
	var m := Sim.new(r)
	var heavy := m.unit_types[K.CAPTAIN].duplicate() as Sim.Stats
	heavy.population_cost = 2
	m.unit_types[K.CAPTAIN] = heavy
	m.crystals.assign([30, 30])
	_check(m.population_limit(0) == 3 and m.population_used(0) == 0, "garrison is free of population")
	m.summon(0,K.CAPTAIN)
	m.summon(0,K.SWORDSMAN)
	var credit := m.crystals[0]
	m.set_auto_enabled(0,true)
	m.step(FRAME)
	_check(m.population_used(0) == 3 and m.population_used(1) == 0 and not m.summon(0,K.ARCHER)
		and m.crystals[0] == credit and m.cooldown_left(0,K.ARCHER) == 0, "full population blocks manual and automatic purchases without side effects")
	m._gain_experience(0, 50, &"combat")
	_check(m.population_limit(0) == 4 and m.population_used(0) == 3 and m.population_limit(1) == 3, "per-era capacity preserves old occupied slots")
	m.step(FRAME)
	_check(m.population_used(0) == 4 and m.units.back().kind == K.GOLEM and m.crystals[0] == credit - 2, "mapped auto purchase pays normally and uses exactly the newly available space")
	m.set_auto_enabled(0,false)
	m.summon(1,K.ARCHER)
	var victim := m.units[0]
	victim.hp = 1
	m.preparation_left = 0
	victim.position = Vector2(800,550)
	m.units.back().position = Vector2(930,550)
	m.step(FRAME)
	_check(not m.units.has(victim) and m.population_used(0) == 2 and m.population_used(1) == 1, "killing a two-population veteran frees exactly its weight")
	m.paused = true
	m.step(10)
	_check(m.population_used(0) == 2, "no repeated release on later ticks or pause")
	m.reset()
	_check(m.population_limit(0) == 3 and m.population_used(0) == 0, "restart drops temporary population and magic capacity")
	var cpu := Sim.new(r, true)
	var cpu_heavy := cpu.unit_types[K.KNIGHT].duplicate() as Sim.Stats
	cpu_heavy.population_cost = 4
	cpu.unit_types[K.KNIGHT] = cpu_heavy
	_check(not cpu._computer_candidate(K.KNIGHT) and not cpu._pay_and_spawn(1, K.KNIGHT)
		and cpu.crystals[1] == r.initial_crystals, "AI respects weight before selecting or paying")


func _test_paid_transition() -> void:
	var m := Sim.new()
	m.crystals[0] = 10
	m._gain_experience(0, 49, &"study")
	m.set_auto_enabled(0, true)
	m.step(FRAME)
	_check(m.units.size() == 1 and m.units[0].kind == K.KNIGHT and m.auto_kind[0] == K.GOLEM
		and m.crystals[0] == 8, "summon XP can trigger instant evolution without a second purchase in the same tick")
	m.step(FRAME)
	_check(m.units.size() == 2 and m.crystals[0] == 6 and m.cooldown_left(0,K.GOLEM) > 0, "the next auto tick uses the new paid card and its own cooldown")
	m.rules = m.rules.duplicate(true)
	for profile in m.unit_types:
		if profile.minimum_age == AGE.MAGIC:
			m.rules.locked_unit_ids.append(profile.id)
	m.reset()
	m.set_auto_enabled(0,true)
	m._gain_experience(0, 50, &"growth")
	_check(not m.auto_enabled[0] and m.auto_kind[0] == -1, "locking all successor troops safely stops automation")


func _test_computer_transition() -> void:
	var rules := Sim.Rules.new()
	rules.preparation_seconds = 120
	rules.ai_study_experience = Vector3i.ZERO
	rules.ai_income_seconds = Vector3(600, 600, 600)
	var model := Sim.new(rules, true)
	model.crystals[1] = 10
	model._gain_experience(1, 49, &"study")
	model.step(8.1)
	_check(model.ages == [AGE.KNIGHT, AGE.MAGIC] and model.units.size() == 1
		and model.units[0].kind == K.KNIGHT and model.crystals[1] == 8,
		"the CPU's final knight recruit spends its own crystals and earns the transition")
	model.step(8.1)
	_check(model.units.size() == 2 and model.units[1].kind == K.MAGE and model.crystals[1] == 6,
		"a purchase that levels the CPU preserves the opening decision of the new roster")
	model.crystals[1] = 2
	model.step(8.1)
	_check(model.units.size() == 3 and model.units[2].kind == K.GOLEM and model.crystals[1] == 0,
		"with two crystals the CPU selects an affordable frontline partner instead of the planned three-crystal healer")


func _test_flight() -> void:
	var m := Sim.new()
	m.preparation_left = 0
	var flyer := m.unit_types[K.ARCHER].duplicate() as Sim.Stats
	flyer.layer = Sim.Stats.AIR
	var u := Sim.Unit.new(11,1,K.ARCHER,flyer,Vector2(755,580))
	var ground := Sim.Unit.new(12,0,K.SWORDSMAN,m.unit_types[K.SWORDSMAN],Vector2(750,580))
	var bow := Sim.Unit.new(13,0,K.ARCHER,m.unit_types[K.ARCHER],Vector2(650,580))
	m.units.assign([u,ground,bow])
	_check(m._nearest_enemy(ground,[u]) == null and m._nearest_enemy(bow,[u]) == u, "ground-only attackers ignore flight and an anti-air archer acquires it")
	var g := ground.position
	m._separate_bodies()
	_check(ground.position == g and u.visual_position().y < u.position.y, "air and ground can cross in projection with visibly distinct heights")
	_check(m._nearest_enemy(u,[ground,bow]) == ground, "a flying attacker with a ground mask can select nearby land troops")
	m.step(FRAME)
	_check(u.hp < flyer.max_hp and ground.hp < ground.stats.max_hp, "ground-to-air and air-to-ground attacks both deal real damage")
