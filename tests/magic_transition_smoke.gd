extends "res://tests/smoke.gd"

const Sim := preload("res://scripts/combat/simulation.gd")
const AGE := Sim.Rules.Age
const K := Sim.Stats.Kind
const FRAME := 1.0 / 60


func _run() -> void:
	_test_side_transition()
	_test_banked_experience()
	_test_population()
	_test_paid_transition()
	_test_computer_transition()
	_test_flight()
	_finish()


func _test_side_transition() -> void:
	var rules := Sim.Rules.new()
	rules.army_limit = 2 # Keep auto enabled but occupied throughout the delivery.
	var m := Sim.new(rules)
	m.step(rules.collection_seconds)
	var transitions: Array = []
	m.age_advanced.connect(func(side, before, after): transitions.append([side, before, after]))
	var red_question := m.begin_question(1)
	m.castle_hp[0] = 241
	m.summon(0, K.KNIGHT)
	var guard := m.units[0]
	var old_ready := m.cooldown_left(0, K.KNIGHT)
	m.set_auto_enabled(0, true)
	m._gain_experience(0, rules.magic_experience - 2, &"combat")
	var q := m.begin_question(0)
	var stock := m.crystals.duplicate()
	_check(m.ages == [AGE.KNIGHT, AGE.KNIGHT] and m.experience == [rules.magic_experience - 1, 0], "One XP below the threshold buys from the knight roster")
	m.answer_question(0, q.token, q.correct)
	_check(m.ages == [AGE.KNIGHT, AGE.KNIGHT] and m.crystals == stock, "the ore in transit cannot trigger an early evolution")
	m.step(Sim.OreCollection.RETURN_SECONDS)
	_check(m.crystals[0] == stock[0] + 2 and m.experience[0] == rules.magic_experience + 9 and m.ages == [AGE.MAGIC, AGE.KNIGHT], "one first-correct answer pays two crystals and 10 XP; only the answering side evolves")
	_check(m.units == [guard] and m.castle_hp == [241, 300] and is_equal_approx(m.cooldown_left(0, K.KNIGHT), old_ready - Sim.OreCollection.RETURN_SECONDS), "transition retains the old living unit, cooldown and castle damage")
	_check(m.auto_kind[0] == K.GOLEM and m.auto_enabled[0] and m.auto_kind[1] == K.KNIGHT, "selected shield maps to the magic front line")
	_check(m.active_questions[1].token == red_question.token and not m.paused, "opponent's question stays playable")
	rules.army_limit = 30
	m.crystals[0] = 10
	_check(not m.summon(0, K.SWORDSMAN) and m.summon(0, K.PRIEST) and m.units.has(guard), "the current and veteran armies coexist without buying from the old roster")
	m._gain_experience(0, 200, &"combat")
	_check(m.experience[0] == rules.magic_experience + 210 and m.ages[0] == AGE.LEGENDARY and transitions == [[0,0,1], [0,1,2]], "150+ XP unlocks the final roster and retains all earned XP")
	_check(m.summon(0, K.STAR_CANNON) and m.population_used(0) == 8 and m.units[1].kind == K.PRIEST, "deployed troops from all three eras share one battlefield")
	m.set_auto_enabled(0, false)
	m.step(m.preparation_left + 1)
	_check(guard.position.x > 300 and guard.hp > 0 and m.population_used(0) == 8, "the veteran continues moving and counting after evolution")
	m.summon(1, K.SWORDSMAN)
	var enemy := m.units.back() as Sim.Unit
	# Isolate the veteran duel from the newly purchased artillery and allied healer.
	guard.position = Vector2(830, 585)
	guard.cooldown = 0
	enemy.position = guard.position + Vector2(40, 0)
	m.step(FRAME)
	var sword_hit := _windup_seconds(m, enemy)
	var guard_hit := _windup_seconds(m, guard)
	_check(guard.hp == guard.stats.max_hp and enemy.hp == enemy.stats.max_hp - (guard.stats.damage if guard_hit == 0.0 else 0),
		"veterans preserve their authored contact or windup behavior across an age transition")
	var simultaneous := is_equal_approx(sword_hit, guard_hit)
	m.step(minf(sword_hit, guard_hit))
	_check(guard.hp == guard.stats.max_hp - (6 if simultaneous or sword_hit < guard_hit else 0)
		and enemy.hp == enemy.stats.max_hp - (guard.stats.damage if simultaneous or guard_hit < sword_hit else 0),
		"the earlier impact lands without advancing the other unit's hit")
	m.step(absf(sword_hit - guard_hit))
	_check(guard.hp == guard.stats.max_hp - 6 and enemy.hp == enemy.stats.max_hp - guard.stats.damage,
		"veterans exchange the same physical and armored damage at their respective impact points")
	m._gain_experience(1, m.rules.magic_experience, &"combat")
	_check(not m.auto_enabled[1] and m.auto_kind[1] == K.GOLEM and m.ages[1] == AGE.MAGIC, "the second player advances later and retains the off switch")
	m.reset()
	_check(m.ages == [0, 0] and m.experience == [0, 0] and m.units.is_empty() and m.auto_kind == [K.KNIGHT,K.KNIGHT], "restart clears transitions, armies, and remapped auto targets")


func _test_banked_experience() -> void:
	var m := Sim.new()
	m.step(m.rules.collection_seconds)
	m._gain_experience(0, m.rules.magic_experience, &"study")
	var events: Array = []
	m.age_advanced.connect(func(side, before, after): events.append([side,before,after]))
	m.experience[0] = 193 # A magic kingdom that banked XP under the previous limit.
	var question := m.begin_question(0)
	m.step(FRAME)
	m.step(FRAME)
	_check(events == [[0,1,2]] and m.ages == [2,0] and m.experience == [193,0], "banked XP advances on resume without another reward or repeated transition")
	_check(m.active_questions[0].token == question.token and m.is_unlocked(0, K.STAR_QUEEN), "reconciliation preserves the question and immediately opens legendary recruits")


func _test_population() -> void:
	var r := Sim.Rules.new()
	r.army_limit = 6
	r.population_limits_by_age[AGE.MAGIC] = 10
	var m := Sim.new(r)
	m.hero_progress[0] = Sim.Rules.HERO_PROGRESS_LIMIT
	m.crystals.fill(Sim.Rules.CRYSTAL_LIMIT)
	_check(m.population_limit(0) == 6 and m.population_used(0) == 0, "garrison is free of population")
	m.summon(0,K.CAPTAIN)
	m.summon(0,K.SWORDSMAN)
	var credit := m.crystals[0]
	m.set_auto_enabled(0,true)
	m.step(FRAME)
	_check(m.population_used(0) == 6 and m.population_used(1) == 0 and not m.summon(0,K.ARCHER)
		and m.crystals[0] == credit and m.cooldown_left(0,K.ARCHER) == 0, "full population blocks manual and automatic purchases without side effects")
	m._gain_experience(0, m.rules.magic_experience, &"combat")
	_check(m.population_limit(0) == 10 and m.population_used(0) == 6 and m.population_limit(1) == 6, "per-era capacity preserves old occupied slots")
	m.step(FRAME)
	_check(m.population_used(0) == 10 and m.units.back().kind == K.GOLEM and m.crystals[0] == credit - 2, "mapped auto purchase pays normally and uses exactly the newly available space")
	m.set_auto_enabled(0,false)
	m.summon(1,K.ARCHER)
	var victim := m.units[0]
	victim.hp = 1
	m.preparation_left = 0
	victim.position = Vector2(800,550)
	var archer := m.units.back() as Sim.Unit
	archer.position = Vector2(930,550)
	m.step(FRAME)
	m.step(_windup_seconds(m, archer))
	_check(not m.units.has(victim) and m.population_used(0) == 5 and m.population_used(1) == 1, "killing a five-population veteran frees exactly its weight")
	m.paused = true
	m.step(10)
	_check(m.population_used(0) == 5, "no repeated release on later ticks or pause")
	m.reset()
	_check(m.population_limit(0) == 6 and m.population_used(0) == 0, "restart drops temporary population and magic capacity")
	var cpu := Sim.new(r, true, 0)
	_check(not cpu._computer_candidate(K.CATAPULT) and not cpu._pay_and_spawn(1, K.CATAPULT)
		and cpu.crystals[1] == Sim.Rules.INITIAL_CRYSTALS, "easy AI respects a four-population catapult’s weight before selecting or paying")


func _test_paid_transition() -> void:
	var m := Sim.new()
	m.crystals[0] = 10
	m._gain_experience(0, m.rules.magic_experience - 1, &"study")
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
	m._gain_experience(0, m.rules.magic_experience, &"combat")
	_check(not m.auto_enabled[0] and m.auto_kind[0] == -1, "locking all successor troops safely stops automation")


func _test_computer_transition() -> void:
	var rules := Sim.Rules.new()
	rules.preparation_seconds = 120
	rules.ai_study_seconds = Vector3(600, 600, 600)
	var model := Sim.new(rules, true)
	model.crystals[1] = 10
	model._gain_experience(1, rules.magic_experience - 1, &"study")
	model.step(8.1)
	_check(model.ages == [AGE.KNIGHT, AGE.MAGIC] and model.units.size() == 1
		and model.units[0].kind == K.KNIGHT and model.crystals[1] == 8,
		"the CPU's final knight recruit spends its own crystals and earns the transition")
	model.step(8.1)
	_check(model.units.size() == 2 and model.units[1].kind == K.MAGE and model.crystals[1] == 6,
		"a purchase that levels the CPU preserves the opening decision of the new roster")
	model.crystals[1] = 2
	model.step(8.1)
	_check(model.units.size() == 3 and model.units[2].kind == K.MAGIC_SWORDSMAN and model.crystals[1] == 1
		and model.population_used(1) == 5,
		"with two crystals and one population left, the CPU reinforces its two veterans with the affordable magic swordsman")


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
	m.step(maxf(_windup_seconds(m, bow), _windup_seconds(m, u)))
	_check(u.hp < flyer.max_hp and ground.hp < ground.stats.max_hp, "ground-to-air and air-to-ground attacks both deal real damage")
