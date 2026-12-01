extends "res://tests/smoke.gd"

const Sim := preload("res://scripts/combat/simulation.gd")
const K := Sim.Stats.Kind
const TICK := 1.0 / 60.0


func _run() -> void:
	_learning()
	_military()
	_passive_recovery()
	_defenders()
	_finish()


func _ready_question(m: Sim, side: int) -> Dictionary:
	if m.active_questions[side].is_empty():
		m.step(m.rules.collection_seconds)
	return m.begin_question(side)


func _correct(m: Sim, side: int) -> void:
	var q := _ready_question(m, side)
	m.answer_question(side, q.token, q.correct)
	m.step(Sim.OreCollection.RETURN_SECONDS)


func _wrong(m: Sim, side: int, q: Dictionary) -> void:
	m.answer_question(side, q.token, q.answers[(q.answers.find(q.correct) + 1) % 3])


func _learning() -> void:
	var rules := Sim.Rules.new()
	rules.preparation_seconds = 120.0 # Observe answer income separately from formal passive income.
	var m := Sim.new(rules)
	for i in 4:
		_correct(m, 0)
	var q := _ready_question(m, 0)
	_wrong(m, 0, q)
	_check(m.first_correct_count == [4, 0] and m.experience == [40, 0], "a mistake retains cumulative learning")
	m.step(5)
	m.answer_question(0, q.token, q.correct)
	m.step(Sim.OreCollection.RETURN_SECONDS)
	_check(m.experience == [45, 0] and m.first_correct_count[0] == 4, "a delivered correction earns five XP without a milestone count")
	q = _ready_question(m, 0)
	_wrong(m, 0, q)
	m.step(5)
	_wrong(m, 0, q)
	m.step(1.2)
	_check(m.crystals == [10, 4] and m.experience == [45, 0], "two misses leave both ledgers intact")
	q = _ready_question(m, 0)
	m.answer_question(0, q.token, q.correct)
	m.answer_question(0, q.token, q.correct)
	m.step(Sim.OreCollection.RETURN_SECONDS)
	_check(m.experience == [55, 0] and m.crystals == [10, 4], "fifth first-try answer pays the same ten XP exactly once at the crystal cap")
	for i in 5:
		_correct(m, 0)
	_check(m.experience == [105, 0] and m.first_correct_count == [10, 0] and m.hero_progress == [6, 0], "ten first answers pay ten identical rewards and store only one hero opportunity")
	_correct(m, 1)
	_check(m.first_correct_count == [10, 1] and m.experience[1] == 10, "learning progress belongs to each kingdom")
	m.reset()
	_check(m.first_correct_count == [0, 0] and m.experience == [0, 0], "restart clears milestone history")


func _military() -> void:
	var rules := Sim.Rules.new()
	rules.preparation_seconds = 120.0
	var m := Sim.new(rules)
	m.crystals[0] = 10
	m.hero_progress[0] = Sim.Rules.HERO_PROGRESS_LIMIT
	_check(m.summon(0, K.SPEARMAN) and m.crystals[0] == 8 and m.experience[0] == 1, "paid ordinary recruit adds one military XP")
	_check(m.summon(0, K.CAPTAIN) and m.crystals[0] == 8 and m.hero_progress[0] == 0 and m.experience[0] == 4, "hero opportunity adds three military XP without spending crystals")
	_check(not m.summon(0, K.CAPTAIN) and not m.summon(0, K.SPEARMAN) and m.experience[0] == 4,
		"failed purchases leave summon XP unchanged")
	m.set_auto_kind(1, K.ARCHER)
	m.set_auto_enabled(1, true)
	m.step(TICK)
	_check(m.crystals[1] == 2 and m.experience[1] == 1, "automated purchase pays the ordinary price and also credits XP")
	m.set_auto_enabled(1, false)
	for i in 6:
		_correct(m, 1)
	_check(m.ages[1] == Sim.Rules.Age.KNIGHT, "below threshold during preparation")
	_correct(m, 1)
	_check(m.preparation_left > 0 and m.ages[1] == Sim.Rules.Age.MAGIC, "a prepared kingdom can advance before release")
	m.reset()
	_check(m.units.is_empty() and m.experience == [0, 0], "clearing paid troops gives no military XP")


func _passive_recovery() -> void:
	var m := Sim.new()
	_check(m.preparation_left == 30, "default preparation lasts 30s")
	m.step(39.99)
	_check(m.experience == [0, 0] and m.crystals == [4, 4], "preparation seconds never count towards passive crystals")
	m.paused = true
	m.step(100)
	_check(m.experience == [0, 0] and m.crystals == [4, 4], "pause freezes fractional recovery progress")
	m.paused = false
	m.step(0.01)
	_check(m.experience == [0, 0] and m.crystals == [5, 5], "ten formal seconds give each kingdom one crystal")
	m.step(20)
	_check(m.experience == [0, 0] and m.crystals == [7, 7], "one long step cannot skip or duplicate formal periods")
	m.winner = Sim.RED
	m.step(40)
	_check(m.experience == [0, 0] and m.crystals == [7, 7], "victory freezes passive income")
	m.reset()
	m.step(30)
	_check(m.experience == [0, 0] and m.crystals == [4, 4] and m.crystal_remaining_time(0) == 10, "restart begins a fresh formal timer")


func _dummy(m: Sim, side: int, kind: int, at: Vector2) -> Sim.Unit:
	var stats := m.unit_types[kind].duplicate() as Sim.Stats
	stats.speed = 0
	stats.damage = 0
	stats.splash = 0
	stats.reach = 20
	var unit := Sim.Unit.new(m.units.size(), side, kind, stats, at)
	m.units.append(unit)
	return unit


func _defenders() -> void:
	var r := Sim.Rules.new()
	var m := Sim.new(r)
	_check(m.units.is_empty() and m.defense._timers.size() == 4 and m.experience == [0, 0],
		"two independent defensive posts on each side cost no population, crystals or XP")
	var far := _dummy(m, 1, K.KNIGHT, Vector2(500, 600))
	var friend := _dummy(m, 0, K.KNIGHT, Vector2(285, 590))
	var flying := _dummy(m, 1, K.KNIGHT, Vector2(330, 595))
	flying.stats.layer = Sim.Stats.AIR
	m.step(30)
	_check(m.defense.arrows.is_empty() and flying.hp == 100, "the garrison holds fire during preparation")
	m.step(TICK)
	_check(m.defense.arrows.size() == 1 and m.defense.arrows[0].target == flying, "first post chooses the closest legal enemy including air")
	var age := m.defense.arrows[0].elapsed
	m.paused = true
	m.step(5)
	_check(m.defense.arrows.size() == 1 and m.defense.arrows[0].elapsed == age and flying.hp == 100, "pause freezes the arrow in flight")
	m.paused = false
	m.step(0.7)
	_check(is_equal_approx(flying.hp, 96.25) and far.hp == 100 and friend.hp == 100,
		"knight arrows hit on arrival, respect physical armor, range and allegiance")
	m.step(0.65)
	_check(is_equal_approx(flying.hp, 92.5), "second post fires half an interval later")
	var timers := m.defense._timers.duplicate()
	m._gain_experience(0, m.rules.magic_experience, &"math")
	_check(m.defense._timers == timers and m.castle_hp == [300, 300], "advancing age preserves garrison clocks and castle HP")
	m.step(1.5)
	_check(is_equal_approx(flying.hp, 80.5), "two magic arrows land per 1.5 seconds regardless of soldier attack multiplier")
	m._gain_experience(0, m.rules.legendary_experience - m.experience[0], &"math")
	m.step(1.5)
	_check(is_equal_approx(flying.hp, 66.5) and is_equal_approx(m.defense_damage[0], 33.5), "legendary arrows each deal seven magic damage")
	flying.hp = 1
	var xp := m.experience[0]
	m.step(2)
	_check(not m.units.has(flying) and m.experience[0] == xp + 1 and far.hp == 100, "garrison kill credits one enemy defeat and loses the dead target")
	var hero := _dummy(m, 1, K.CAPTAIN, Vector2(345, 590))
	hero.stats.experience_class = Sim.Stats.ExperienceClass.HEAVY
	hero.hp = 1
	m.step(2)
	_check(not m.units.has(hero) and m.experience[0] == xp + 6, "a heavy hero killed by a post pays only the hero award")
	far.position.x = 385
	m.step(0.5)
	var raider := _dummy(m, 1, K.SWORDSMAN, Vector2(233, 600))
	raider.stats.damage = 350
	raider.stats.target_mask = Sim.Stats.GROUND
	# Remove the friendly obstacle; the raider is free to strike the gate.
	m.units.erase(friend)
	m.step(TICK)
	_check(m.winner == -1 and m.castle_hp[Sim.BLUE] == 300, "the raider raises its sword before breaking the gate")
	m.step(18 * TICK)
	_check(m.winner == Sim.RED and m.castle_hp[Sim.BLUE] == 0, "the sword impact ends the match")
	var dealt := m.defense_damage.duplicate()
	m.step(10)
	_check(m.winner == Sim.RED and m.defense.arrows.is_empty() and m.defense_damage == dealt, "no further projectiles or damage after castle defeat")
	m.reset()
	_check(m.defense.arrows.is_empty() and m.defense_damage == [0.0, 0.0] and m.ages == [0, 0] and m.castle_hp == [300, 300], "restart clears missiles, garrison age and damage")
	r.castle_defense_enabled = false
	r.preparation_seconds = 0
	m.reset()
	var enemy := _dummy(m, 1, K.KNIGHT, Vector2(380, 600))
	m.step(10)
	_check(not m.defense and enemy.hp == 100 and m.defense_damage == [0.0, 0.0], "disabled castle defense never fires")
