extends "res://tests/smoke.gd"
## Production-model checks for crystal income, hero opportunities and weighted recruitment.

const Sim := preload("res://scripts/combat/simulation.gd")
const K := Sim.Stats.Kind
const AGE := Sim.Rules.Age
const DT := 1.0 / 60.0
const RETURN_SECONDS := 1.5
# Each entry gives crystal price, population, max HP, base damage and base attack interval.
const ROSTER := {
	&"swordsman": [2, 1, 44, 8, 0.8],
	&"knight": [3, 2, 110, 6, 1.2],
	&"archer": [3, 2, 40, 10, 1.2],
	&"spearman": [3, 2, 65, 10, 1.1],
	&"light_cavalry": [4, 3, 85, 13, 1.2],
	&"crossbowman": [5, 3, 55, 22, 2.0],
	&"catapult": [6, 4, 75, 24, 3.0],
	&"captain": [0, 5, 260, 22, 1.2],
	&"sharpshooter": [0, 5, 155, 24, 1.1],
	&"magic_swordsman": [2, 1, 85, 14, 1.2],
	&"golem": [5, 4, 180, 18, 2.0],
	&"mage": [3, 2, 55, 15, 2.0],
	&"frost_mage": [3, 2, 75, 13, 1.8],
	&"griffin": [4, 3, 110, 18, 1.5],
	&"priest": [4, 2, 65, 0, 1.5],
	&"fire_spirit": [5, 3, 85, 17, 1.8],
	&"archmage": [0, 6, 235, 30, 1.8],
	&"elf_queen": [0, 6, 260, 18, 1.8],
	&"templar": [2, 1, 100, 12, 1.1],
	&"frost_giant": [5, 4, 230, 18, 1.8],
	&"wyvern": [4, 3, 125, 18, 1.4],
	&"sky_warrior": [3, 2, 100, 15, 1.25],
	&"thunder_giant": [5, 4, 185, 19, 1.9],
	&"phoenix": [5, 4, 100, 17, 1.7],
	&"star_cannon": [6, 4, 90, 23, 2.8],
	&"dragon_king": [0, 7, 300, 30, 2.0],
	&"star_queen": [0, 7, 290, 24, 1.7],
	&"wuji_sword_immortal": [0, 7, 300, 28, 1.2],
}


func _run() -> void:
	_test_catalog()
	_test_learning_and_ages()
	_test_corrections()
	_test_passive_clock()
	_test_ordinary_recruitment()
	_test_hero_opportunities()
	_test_hero_roster()
	_test_hero_death()
	_test_settlement()
	_test_ai_economy()
	_finish()


func _ready_question(m: Sim, side: int) -> Dictionary:
	if m.collection_phase(side) == &"returning":
		m.step(RETURN_SECONDS * (1.0 - m.collection_phase_progress(side)))
	if m.collection_phase(side) == &"reveal":
		m.step(m.answer_reveal_left(side))
	if m.begin_question(side).is_empty():
		m.step(m.rules.collection_seconds * (1.0 - m.collection_progress(side)))
	return m.begin_question(side)


func _correct(m: Sim, side: int, count := 1) -> void:
	for i in count:
		var q := _ready_question(m, side)
		if not q.has("ore_id"):
			_check(false, "setup question must be backed by a real delivered ore")
			return
		var result := m.answer_question(side, q.token, q.correct, q.ore_id)
		if result != &"correct":
			_check(false, "first-try setup answer must succeed")
			return
		m.step(RETURN_SECONDS)


func _wrong(q: Dictionary) -> int:
	return q.answers[(q.answers.find(q.correct) + 1) % 3]


func _test_catalog() -> void:
	var m := Sim.new()
	var ids := {}
	for unit in m.unit_types:
		var values := [unit.cost, unit.population_cost, unit.max_hp, unit.damage, unit.interval]
		_check(not ids.has(unit.id) and ROSTER.get(unit.id) == values
			and unit.is_hero() == (unit.cost == 0), "compiled balance and hero status for %s" % unit.id)
		ids[unit.id] = true
	_check(ids.size() == 28 and ids.size() == ROSTER.size(), "all 28 entries have independent expected data")
	_check(m.crystals == [4, 4] and m.experience == [0, 0] and m.hero_progress == [0, 0],
		"both kingdoms start with four crystals and empty XP and hero meters")
	for side in 2:
		_check(m.population_limit(side) == 30 and m.population_used(side) == 0,
			"two human kingdoms each start with 30 available population")


func _test_learning_and_ages() -> void:
	var rules := Sim.Rules.new()
	rules.preparation_seconds = 120 # Isolate the economy of fifteen consecutive real ores.
	var m := Sim.new(rules)
	var overflow := Sim.new()
	overflow.crystals[0] = 9
	_correct(overflow, 0)
	_check(overflow.crystals == [10, 4] and overflow.experience == [10, 0] and overflow.hero_progress == [1, 0],
		"an answer at nine crystals discards only the excess crystal")
	var q := _ready_question(m, 0)
	_check(m.answer_question(0, q.token, q.correct) == &"correct" and m.crystals == [4, 4]
		and m.experience == [0, 0] and m.hero_progress == [0, 0], "one answer launches cargo without settling any reward")
	m.step(RETURN_SECONDS)
	_check(m.crystals == [6, 4] and m.experience == [10, 0] and m.hero_progress == [1, 0],
		"one real return settles the three independent rewards")
	_check(m.answer_question(0, q.token, q.correct) == &"invalid" and m.crystals[0] == 6
		and m.experience[0] == 10 and m.hero_progress[0] == 1, "the same answer token cannot pay twice")
	_correct(m, 0, 2)
	_check(m.crystals[0] == 10 and m.experience[0] == 30 and m.hero_progress[0] == 3,
		"three first answers fill the crystal wallet")
	_correct(m, 0, 3)
	_check(m.crystals[0] == 10 and m.hero_progress[0] == 6 and m.ages[0] == AGE.KNIGHT,
		"six returned ores fill the hero meter even at full stock, before the magic age")
	_correct(m, 0)
	_check(m.experience[0] == 70 and m.hero_progress[0] == 6 and m.ages[0] == AGE.MAGIC,
		"seven deliveries reach 70 XP with no milestone bonus or second saved opportunity")
	_correct(m, 0, 7)
	_check(m.experience[0] == 140 and m.ages[0] == AGE.MAGIC, "fourteen answers stay below legendary age")
	_correct(m, 0)
	_check(m.experience == [150, 0] and m.ages == [AGE.LEGENDARY, AGE.KNIGHT]
		and m.hero_progress == [6, 0] and m.crystals == [10, 4], "legendary age and capped meter carry independently")
	_correct(m, 1)
	_check(m.experience == [150, 10] and m.crystals == [10, 6] and m.hero_progress == [6, 1],
		"the other player can continue answering independently")


func _test_corrections() -> void:
	var m := Sim.new()
	var q := _ready_question(m, 0)
	_check(m.answer_question(0, q.token, _wrong(q)) == &"wrong" and m.question_lock_left(0) > 0.0
		and m.crystals == [4, 4] and m.hero_progress == [0, 0] and m.experience == [0, 0],
		"first mistake starts correction without paying or charging anything")
	_check(m.answer_question(0, q.token, q.correct) == &"locked", "the existing correction window is enforced")
	_correct(m, 1)
	m.step(m.question_lock_left(0))
	_check(m.answer_question(0, q.token, q.correct) == &"corrected" and m.crystals == [4, 6]
		and m.experience == [0, 10] and m.hero_progress == [0, 1], "a correction loads cargo before granting any rewards")
	m.step(RETURN_SECONDS)
	_check(m.crystals == [5, 6] and m.experience == [5, 10] and m.hero_progress == [0, 1],
		"returned correction awards one crystal and five XP without charging a hero")
	_check(m.answer_question(0, q.token, q.correct) == &"invalid" and m.experience[0] == 5,
		"corrected answers retire their reward token")
	q = _ready_question(m, 0)
	m.answer_question(0, q.token, _wrong(q))
	m.step(m.question_lock_left(0))
	_check(m.answer_question(0, q.token, _wrong(q)) == &"missed" and m.crystals[0] == 5
		and m.hero_progress[0] == 0 and m.experience[0] == 5, "two misses have zero economic effect")
	_check(m.begin_question(0).is_empty(), "second miss shows its brief teaching feedback")
	m.step(m.rules.answer_reveal_seconds)
	_check(m.begin_question(0).is_empty(), "the end of failed-ore feedback cannot skip mining the next ore")
	_check(_ready_question(m, 0).token != q.token, "the next mined question receives a fresh token after feedback")


func _test_passive_clock() -> void:
	var m := Sim.new()
	m.step(m.preparation_left)
	_check(m.crystals == [4, 4] and is_equal_approx(m.crystal_remaining_time(0), 10.0),
		"preparation yields no natural crystals and consumes none of their first period")
	m.step(9.0)
	m.paused = true
	m.step(60)
	_check(m.crystals == [4, 4] and is_equal_approx(m.crystal_remaining_time(1), 1.0),
		"pause preserves fractional natural-income time")
	m.paused = false
	m.step(1.0)
	_check(m.crystals == [5, 5] and m.experience == [0, 0] and m.hero_progress == [0, 0],
		"ten live seconds pay one crystal per side with no XP or hero progress")
	var window_start := m.match_time
	_correct(m, 0, 3)
	m.step(25.0 - (m.match_time - window_start)) # Gathering the third ore uses part of this window.
	_check(m.crystals == [10, 7] and m.experience == [30, 0]
		and is_equal_approx(m.crystal_remaining_time(0), 5.0), "a capped kingdom discards overflows while red keeps receiving income")
	_check(m.summon(0, K.CATAPULT) and m.crystals == [4, 7], "spending breaks the crystal cap without cashing out missed periods")
	m.step(4.9)
	_check(m.crystals == [4, 7], "no stockpiled payout and no immediate recovery after spending")
	m.step(0.1)
	_check(m.crystals == [5, 8] and m.experience == [31, 0], "spending preserves the shared ten-second cadence and its military XP")
	m.winner = Sim.RED
	m.step(40.0)
	_check(m.crystals == [5, 8] and not m.summon(0, K.ARCHER) and m.begin_question(0).is_empty(),
		"settlement freezes income, answers and purchases")
	m.reset()
	_check(m.crystals == [4, 4] and m.experience == [0, 0] and m.hero_progress == [0, 0] and m.units.is_empty()
		and m.preparation_left == m.rules.preparation_seconds and is_equal_approx(m.crystal_remaining_time(0), 10.0),
		"restart clears wallets, natural time, units, hero opportunities, XP and match result")


func _test_ordinary_recruitment() -> void:
	var m := Sim.new()
	m.crystals.assign([8, 6]) # Fund the V3 catapult on both sides.
	# Hold the first real question before deploying. Its return and one full second
	# trip then finish inside the catapult's existing twelve-second cooldown.
	m.step(m.rules.collection_seconds)
	m.set_auto_kind(0, K.CATAPULT)
	m.set_auto_enabled(0, true)
	m.step(DT)
	_check(m.crystals == [2, 6] and m.population_used(0) == 4 and m.experience == [1, 0]
		and m.units.size() == 1 and m.units[0].kind == K.CATAPULT, "auto spends the selected catapult price once")
	_correct(m, 0, 2)
	var cooling := m.cooldown_left(0, K.CATAPULT)
	_check(cooling > 0.0 and not m.summon(0, K.CATAPULT) and is_equal_approx(m.cooldown_left(0, K.CATAPULT), cooling)
		and m.crystals == [6, 6] and m.experience[0] == 21, "manual press during auto cooldown cannot charge, spawn or renew the clock")
	m.set_auto_enabled(0, false)
	_check(m.summon(0, K.CROSSBOWMAN) and m.summon(1, K.CATAPULT) and m.crystals == [1, 0]
		and m.population_used(0) == 7 and m.population_used(1) == 4, "cooldowns, payments and weighted limits belong to each side and kind")
	_check(not m.summon(0, K.KNIGHT) and m.cooldown_left(0, K.KNIGHT) == 0.0 and m.crystals[0] == 1,
		"unaffordable recruits leave both the wallet and the unused card intact")
	var r := Sim.Rules.new()
	r.army_limit = 5
	m = Sim.new(r)
	m.crystals[0] = m.unit_types[K.CATAPULT].cost
	_check(m.summon(0, K.CATAPULT), "a four-population purchase leaves one free place")
	_correct(m, 0, 2)
	m.set_auto_kind(0, K.KNIGHT)
	m.set_auto_enabled(0, true)
	m.step(DT)
	_check(not m.summon(0, K.KNIGHT) and m.crystals[0] == 4 and m.population_used(0) == 4
		and m.cooldown_left(0, K.KNIGHT) == 0, "auto and manual share the weighted population check")
	_check(m.summon(0, K.SWORDSMAN) and not m.summon(0, K.ARCHER) and m.population_used(0) == 5
		and m.crystals[0] == 2, "two presses for the last free place settle exactly one purchase")


func _test_hero_opportunities() -> void:
	var r := Sim.Rules.new()
	r.preparation_seconds = 120 # Real collections, hero cooldowns and recruitment run during preparation.
	r.evolution_enabled = false # Keep both knight-era heroes selectable after repeated shipments.
	var m := Sim.new(r)
	var heroes: Array[Sim.Unit] = []
	m.hero_recruited.connect(func(u: Sim.Unit): heroes.append(u))
	_correct(m, 0, 5)
	_check(not m.summon(0, K.CAPTAIN) and m.cooldown_left(0, K.CAPTAIN) == 0 and m.crystals[0] == 10
		and m.hero_progress[0] == 5 and heroes.is_empty(), "ten crystals cannot fund a hero before the sixth successful shipment")
	_correct(m, 0)
	m.set_auto_kind(0, K.CAPTAIN)
	_check(not m.is_auto_eligible(0, K.CAPTAIN) and m.auto_kind[0] == K.KNIGHT, "the automatic picker refuses a ready hero")
	m.set_auto_enabled(0, true)
	m.step(DT)
	m.set_auto_enabled(0, false)
	_check(m.hero_progress[0] == 6 and heroes.is_empty() and m.units.size() == 1,
		"ordinary auto recruitment never spends a human hero opportunity")
	_check(not m.summon(0, K.ARCHMAGE) and m.hero_progress[0] == 6, "clicking a future-age hero preserves readiness")
	m.crystals[0] = 0 # A ready hero must still be deployable with an empty wallet.
	m.paused = true
	_check(not m.summon(0, K.CAPTAIN) and m.hero_progress[0] == 6, "a paused hero press preserves the opportunity")
	m.paused = false
	var prior_xp := m.experience[0]
	_check(m.summon(0, K.CAPTAIN) and not m.summon(0, K.SHARPSHOOTER) and heroes.size() == 1
		and heroes[0] == m.units.back() and m.crystals[0] == 0 and m.hero_progress[0] == 0
		and m.experience[0] == prior_xp + 3, "same-frame presses consume one opportunity and settle one hero at zero crystals")
	_correct(m, 0, 6)
	_correct(m, 1, 6)
	m.step(m.cooldown_left(0, K.CAPTAIN))
	_check(not m.summon(0, K.CAPTAIN) and m.cooldown_left(0, K.CAPTAIN) == 0 and m.hero_progress == [6, 6],
		"living-hero uniqueness preserves a renewed opportunity after the initial cooldown")
	_check(m.summon(0, K.SHARPSHOOTER) and m.summon(1, K.CAPTAIN) and heroes.size() == 3
		and m.hero_progress == [0, 0] and m.population_used(0) == 12 and m.population_used(1) == 5,
		"different heroes may coexist and mirrored kingdoms may field the same hero")
	m.reset()
	_correct(m, 0, 6)
	# A controlled pre-filled army puts this purchase precisely on either side of 30.
	for i in 6:
		m.units.append(Sim.Unit.new(i + 100, 0, K.CATAPULT, m.unit_types[K.CATAPULT], Vector2(300, 500 + 36 * i)))
	var guard := Sim.Unit.new(106, 0, K.KNIGHT, m.unit_types[K.KNIGHT], Vector2(345, 600))
	m.units.append(guard)
	_check(m.population_used(0) == 26 and not m.summon(0, K.CAPTAIN) and m.hero_progress[0] == 6
		and m.crystals[0] == 10 and m.cooldown_left(0, K.CAPTAIN) == 0 and heroes.size() == 3,
		"twenty-six occupied places refuse a hero without a debit, cue or cooldown")
	m.units.erase(guard)
	m.summon(0, K.SWORDSMAN)
	_check(m.population_used(0) == 25 and m.summon(0, K.CAPTAIN) and m.population_used(0) == 30
		and m.crystals[0] == 8 and m.hero_progress[0] == 0 and heroes.size() == 4,
		"a hero can fill exactly the last five available places")


func _test_hero_roster() -> void:
	var catalog := Sim.new().unit_types
	for kind in catalog.size():
		var profile := catalog[kind]
		if not profile.is_hero():
			continue
		var rules := Sim.Rules.new()
		rules.preparation_seconds = 120
		var m := Sim.new(rules)
		_correct(m, 0, [6, 7, 15][profile.minimum_age])
		var xp := m.experience[0]
		m.crystals[0] = 0
		_check(m.ages[0] == profile.minimum_age and m.summon(0, kind)
			and m.units.size() == 1 and m.units[0].kind == kind and m.crystals == [0, 4]
			and m.experience[0] == xp + 3 and m.hero_progress == [0, 0] and m.population_used(0) == profile.population_cost,
			"%s fields in its own era for one opportunity and zero crystals" % profile.id)


func _test_hero_death() -> void:
	var r := Sim.Rules.new()
	r.evolution_enabled = false
	r.preparation_seconds = 120
	var m := Sim.new(r)
	_correct(m, 0, 6)
	if not _check(m.summon(0, K.CAPTAIN), "hero death fixture uses a real opportunity"):
		return
	var captain := m.units[0]
	_correct(m, 0, 6)
	m.step(m.preparation_left)
	captain.hp = 1
	captain.position = Vector2(1620, 590)
	m.step(1.0)
	if not _check(not m.units.has(captain) and m.population_used(0) == 0 and m.experience[1] == 5,
		"a true combat death refunds five population and awards the opponent hero defeat XP"):
		return
	var remainder := m.cooldown_left(0, K.CAPTAIN)
	_check(remainder > m.cooldown_duration(K.CAPTAIN) - 1.0 and not m.summon(0, K.CAPTAIN)
		and m.hero_progress[0] == 6, "the defeat starts a fresh cooldown without consuming the next opportunity")
	m.step(remainder)
	_check(m.summon(0, K.CAPTAIN) and m.hero_progress[0] == 0 and m.population_used(0) == 5,
		"the hero may be summoned again when its death cooldown expires")


func _test_settlement() -> void:
	var r := Sim.Rules.new()
	r.preparation_seconds = 0
	var m := Sim.new(r)
	_correct(m, 0, 6)
	var q := m.begin_question(1)
	m.summon(0, K.SWORDSMAN)
	m.units[0].position = Vector2(1670, 590)
	m.castle_hp[1] = 1
	m.step(3)
	if not _check(m.winner == Sim.BLUE, "a real castle hit completes the economy settlement fixture"):
		return
	var stock := m.crystals.duplicate()
	var xp := m.experience.duplicate()
	var left := m.crystal_remaining_time(0)
	m.step(90)
	_check(not m.summon(0, K.CAPTAIN) and m.hero_progress == [6, 0]
		and m.answer_question(1, q.token, q.correct) == &"invalid" and m.crystals == stock and m.experience == xp
		and is_equal_approx(m.crystal_remaining_time(0), left), "victory freezes all economic clocks, answer tokens and a ready hero")
	m.reset()
	_check(m.winner == -1 and m.hero_progress == [0, 0] and m.population_used(0) == 0
		and m.castle_hp == [300, 300] and m.crystals == [4, 4] and m.experience == [0, 0]
		and m.answer_question(1, q.token, q.correct) == &"invalid", "rematch clears settlement and rejects the old answer")


func _test_ai_economy() -> void:
	for difficulty in 3:
		var r := Sim.Rules.new()
		r.ai_level = difficulty
		r.ai_study_seconds = Vector3(8, 8, 8) # Six complete trips finish within preparation, before any passive income.
		r.evolution_enabled = false
		r.preparation_seconds = 120
		var m := Sim.new(r, true)
		# Isolate the existing virtual-study clock and a real CPU hero purchase.
		for profile in m.unit_types:
			if profile.id != &"captain":
				r.locked_unit_ids.append(profile.id)
		var recruited_heroes: Array[Sim.Unit] = []
		m.hero_recruited.connect(func(u: Sim.Unit): recruited_heroes.append(u))
		_check(m.population_limit(1) == [3, 5, 7][difficulty] and m.population_limit(0) == 30,
			"CPU side alone uses its difficulty's weighted cap %d" % difficulty)
		var trip := r.collection_seconds + r.ai_study_seconds[difficulty] + RETURN_SECONDS
		m.step(trip - DT) # AI earns nothing even after selecting the correct answer, until arrival.
		_check(m.crystals == [4, 4] and m.experience == [0, 0] and m.hero_progress == [0, 0],
			"no independent legacy CPU income before the first virtual answer")
		m.step(DT)
		_check(m.crystals == [4, 6] and m.experience == [0, 10] and m.hero_progress == [0, 1],
			"one simulated first answer awards the same crystals, XP and progress on the CPU side")
		m.step(trip * 5 - DT)
		_check(recruited_heroes.is_empty() and m.hero_progress[1] == 5 and m.experience[1] == 50
			and m.crystals == [4, 10], "the sixth loaded trip still cannot fund a hero before arriving")
		m.step(12.0)
		var fits := difficulty > 0
		_check(recruited_heroes.size() == int(fits) and m.population_used(1) == (5 if fits else 0)
			and m.hero_progress[1] == (0 if fits else 6) and m.experience[1] == (63 if fits else 60)
			and m.crystals[1] == 10, "CPU spends the opportunity only if five weighted places fit")
		m.paused = true
		var meter := m.hero_progress.duplicate()
		m.step(120)
		_check(m.hero_progress == meter and recruited_heroes.size() == int(fits), "pause halts CPU learning and purchases")
		m.reset()
		_check(m.crystals == [4, 4] and m.hero_progress == [0, 0] and m.experience == [0, 0],
			"restart clears CPU virtual learning and opportunities")
