extends "res://tests/smoke.gd"

const Sim := preload("res://scripts/combat/simulation.gd")
const K := Sim.Stats.Kind
const TICK := 1.0 / 60.0


func _run() -> void:
	_learning()
	_military()
	_growth()
	_recapture()
	_defenders()
	_finish()


func _correct(m: Sim, side: int) -> void:
	var q := m.begin_question(side)
	m.answer_question(side, q.token, q.correct)


func _wrong(m: Sim, side: int, q: Dictionary) -> void:
	m.answer_question(side, q.token, q.answers[(q.answers.find(q.correct) + 1) % 3])


func _learning() -> void:
	var m := Sim.new()
	for i in 4:
		_correct(m, 0)
	var q := m.begin_question(0)
	_wrong(m, 0, q)
	_check(m.first_correct_count == [4, 0] and m.experience == [12, 0], "a mistake retains cumulative learning")
	m.step(5)
	m.answer_question(0, q.token, q.correct)
	_check(m.experience == [13, 0] and m.first_correct_count[0] == 4, "a correction earns one XP without a milestone count")
	q = m.begin_question(0)
	_wrong(m, 0, q)
	m.step(5)
	_wrong(m, 0, q)
	m.step(1.2)
	_check(m.crystals == [9, 4] and m.experience == [13, 0], "two misses leave both ledgers intact")
	q = m.begin_question(0)
	m.answer_question(0, q.token, q.correct)
	m.answer_question(0, q.token, q.correct)
	_check(m.experience == [21, 0] and m.crystals == [10, 4], "fifth first-try success pays one crystal and 3+5 XP exactly once")
	for i in 5:
		_correct(m, 0)
	_check(m.experience == [41, 0] and m.first_correct_count == [10, 0], "ten cumulative answers pay two milestones")
	_correct(m, 1)
	_check(m.first_correct_count == [10, 1] and m.experience[1] == 3, "learning progress belongs to each kingdom")
	m.reset()
	_check(m.first_correct_count == [0, 0] and m.experience == [0, 0], "restart clears milestone history")


func _military() -> void:
	var m := Sim.new()
	m.crystals[0] = 12
	_check(m.summon(0, K.SPEARMAN) and m.crystals[0] == 10 and m.experience[0] == 1, "paid ordinary recruit adds one military XP")
	_check(m.summon(0, K.CAPTAIN) and m.crystals[0] == 2 and m.experience[0] == 4, "paid hero adds three military XP")
	_check(not m.summon(0, K.CAPTAIN) and not m.summon(0, K.SPEARMAN) and m.experience[0] == 4,
		"failed purchases leave summon XP unchanged")
	m.set_auto_kind(1, K.ARCHER)
	m.set_auto_enabled(1, true)
	m.step(TICK)
	_check(m.crystals[1] == 2 and m.experience[1] == 1, "automated purchase also credits XP and observes reserve")
	for i in 12:
		_correct(m, 1)
	_check(m.ages[1] == Sim.Rules.Age.KNIGHT, "below threshold during preparation")
	_correct(m, 1)
	_check(m.preparation_left > 0 and m.ages[1] == Sim.Rules.Age.MAGIC, "a prepared kingdom can advance before release")
	m.reset()
	_check(m.units.is_empty() and m.experience == [0, 0], "clearing paid troops gives no military XP")


func _growth() -> void:
	var m := Sim.new()
	_check(m.preparation_left == 30, "default preparation lasts 30s")
	m.step(39.99)
	_check(m.experience == [0, 0], "preparation seconds never count towards the first development payout")
	m.paused = true
	m.step(100)
	_check(m.experience == [0, 0], "pause freezes fractional progress")
	m.paused = false
	m.step(0.01)
	_check(m.experience == [2, 2] and m.crystals == [4, 4], "at ten formal seconds both kingdoms receive only XP")
	m.step(20)
	_check(m.experience == [6, 6], "one long step cannot skip or duplicate formal periods")
	m.winner = Sim.RED
	m.step(40)
	_check(m.experience == [6, 6], "victory stops development")
	m.reset()
	m.step(30)
	_check(m.experience == [0, 0], "restart begins a fresh formal timer")


func _dummy(m: Sim, side: int, kind: int, at: Vector2) -> Sim.Unit:
	var stats := m.unit_types[kind].duplicate() as Sim.Stats
	stats.speed = 0
	stats.damage = 0
	stats.splash = 0
	stats.reach = 20
	var unit := Sim.Unit.new(m.units.size(), side, kind, stats, at)
	m.units.append(unit)
	return unit


func _recapture() -> void:
	var r := Sim.Rules.new()
	r.preparation_seconds = 0
	r.growth_experience = 0
	r.spring_income_seconds = 90
	var m := Sim.new(r)
	var center := Sim.Starwell.CENTER
	var blue := _dummy(m, 0, K.SWORDSMAN, center)
	var red := _dummy(m, 1, K.SWORDSMAN, center + Vector2(250, 0))
	m.step(3)
	_check(m.experience == [5, 0], "neutral to owner gives first claim only")
	for cycle in 2:
		blue.position = center - Vector2(250, 0)
		red.position = center
		m.step(3)
		_check(m.experience[1] == (5 if cycle == 0 else 7), "red first claim and next paid recapture are distinct")
		blue.position = center
		red.position = center + Vector2(250, 0)
		m.step(3)
		_check(m.well.owner == Sim.BLUE and m.experience[0] == 7, "a rapid recapture succeeds but cannot farm XP")
	m.paused = true
	m.step(40)
	m.paused = false
	red.position = center
	blue.position = center - Vector2(250, 0)
	m.step(3)
	_check(m.well.owner == Sim.RED and m.experience[1] == 7, "red's own cooldown does not elapse while paused")
	m.step(30)
	blue.position = center
	red.position = center + Vector2(250, 0)
	m.step(3)
	_check(m.experience == [9, 7] and m.crystals == [4, 4], "later genuine recapture awards only XP")
	m.reset()
	_check(m.well.owner == -1 and m._recapture_ready_at == [0.0, 0.0], "recapture claims and both cooldowns clear on restart")


func _defenders() -> void:
	var r := Sim.Rules.new()
	r.growth_experience = 0
	r.spring_enabled = false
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
	m._gain_experience(0, 50, &"math")
	_check(m.defense._timers == timers and m.castle_hp == [300, 300], "advancing age preserves garrison clocks and castle HP")
	m.step(1.5)
	_check(is_equal_approx(flying.hp, 80.5), "two magic arrows land per 1.5 seconds regardless of soldier attack multiplier")
	m._gain_experience(0, 100, &"math")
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
