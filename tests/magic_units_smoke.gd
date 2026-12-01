extends "res://tests/smoke.gd"
## Real 60 Hz battles. Stationary fixtures use separate resources and keep their ordinary actions
## on cooldown unless the case explicitly exercises their movement or attacks.

const Sim := preload("res://scripts/combat/simulation.gd")
const U := Sim.Unit
const K := Sim.Stats.Kind
const GROUND := Sim.Stats.GROUND
const AIR := Sim.Stats.AIR
const DT := 1.0 / 60.0
const MAGIC := Sim.Rules.Age.MAGIC
const NEW_ROSTER := [K.MAGIC_SWORDSMAN, K.FROST_MAGE, K.GRIFFIN, K.FIRE_SPIRIT, K.ARCHMAGE, K.ELF_QUEEN]


func _run() -> void:
	_test_recruitment()
	_test_sword()
	_test_frost()
	_test_flight()
	_test_fire()
	_test_storm_and_barrier()
	_test_blessing_and_ward()
	_test_castle_and_lifecycle()
	_test_computer_tactics()
	_test_queen_march()
	_test_effect_clocks()
	_finish()


func _battle(defenders := false) -> Sim:
	var rules := Sim.Rules.new()
	rules.preparation_seconds = 0
	rules.castle_defense_enabled = defenders
	rules.reminders_enabled = false
	return Sim.new(rules)


func _place(m: Sim, side: int, kind: int, x: float, y := 585.0) -> U:
	var profile := m.unit_types[kind].duplicate() as Sim.Stats
	var unit := U.new(m.units.size(), side, kind, profile, Vector2(x, y))
	unit.stats.speed = 0
	unit.cooldown = 300.0
	m.units.append(unit)
	return unit


func _act(m: Sim, caster: U) -> void:
	# Stationary ability fixtures explicitly ready one ordinary attack; sample its actual release.
	caster.cooldown = 0
	m.step(DT)
	m.step(_windup_seconds(m, caster))


func _test_recruitment() -> void:
	var prices := [2, 3, 4, 5, 0, 0]
	var populations := [1, 2, 3, 3, 6, 6]
	var cooldowns := [6.0, 8.0, 12.0, 10.0, 40.0, 40.0]
	var health := [85, 75, 110, 85, 235, 260]
	var attacks := [14, 13, 18, 17, 30, 18]
	var intervals := [1.2, 1.8, 1.5, 1.8, 1.8, 1.8]
	for i in NEW_ROSTER.size():
		var kind: int = NEW_ROSTER[i]
		var m := _battle()
		var stats := m.unit_types[kind]
		_check(not m.summon(0, kind) and m.units.is_empty(),
			"%s belongs exclusively to the magic roster" % stats.id)
		m._gain_experience(0, m.rules.magic_experience, &"math")
		var short_stock := maxi(0, prices[i] - 1)
		m.crystals[0] = short_stock
		m.hero_progress[0] = Sim.Rules.HERO_PROGRESS_LIMIT - 1
		_check(not m.summon(0, kind) and m.crystals[0] == short_stock and is_zero_approx(m.cooldown_left(0, kind)),
			"%s needs its full price or a complete hero opportunity" % stats.id)
		m.crystals[0] = prices[i]
		m.hero_progress[0] = Sim.Rules.HERO_PROGRESS_LIMIT
		m.rules.population_limits_by_age[MAGIC] = populations[i] - 1
		_check(not m.summon(0, kind) and m.crystals[0] == prices[i] and m.units.is_empty()
				and m.hero_progress[0] == Sim.Rules.HERO_PROGRESS_LIMIT, "%s needs its whole population weight" % stats.id)
		m.rules.population_limits_by_age[MAGIC] = populations[i]
		_check(m.summon(0, kind) and stats.cost == prices[i] and m.crystals[0] == 0
			and m.population_used(0) == populations[i] and m.population_used(1) == 0
			and m.cooldown_left(0, kind) == cooldowns[i] and m.units[0].hp == health[i]
			and stats.damage == attacks[i] and is_equal_approx(stats.interval, intervals[i]), "paid %s uses its authored battle and summon stats" % stats.id)
		if stats.is_hero():
			m.hero_progress[0] = Sim.Rules.HERO_PROGRESS_LIMIT
			m.rules.population_limits_by_age[MAGIC] = 2 * populations[i]
			m.preparation_left = 100
			m.step(41.0)
			_check(not m.summon(0, kind) and m.crystals[0] == 0 and m.hero_progress[0] == Sim.Rules.HERO_PROGRESS_LIMIT
					and not m.is_auto_eligible(0, kind), "a living %s cannot be bought twice or used for auto-recruitment" % stats.id)


# Position the four secondary ground troops on a semicircle. All fit inside 45 pixels
# of the primary target without overlapping one another or becoming the nearest target.
func _cluster(m: Sim, primary: U) -> Array[U]:
	var others: Array[U] = []
	for degrees in [-90, -30, 30, 90]:
		var p := primary.position + Vector2.from_angle(deg_to_rad(degrees)) * 43.0
		others.append(_place(m, primary.side, K.KNIGHT, p.x, p.y))
	return others


func _test_sword() -> void:
	var m := _battle()
	var sword := _place(m, 0, K.MAGIC_SWORDSMAN, 805)
	var main := _place(m, 1, K.KNIGHT, 850)
	var neighbors := _cluster(m, main)
	var friendly := _place(m, 0, K.KNIGHT, 824, 557)
	var flyer := _place(m, 1, K.GRIFFIN, 860)
	for i in 3:
		_act(m, sword)
	_check(main.hp == 68 and neighbors.all(func(u): return u.hp == 110), "three normal sword hits bypass armor and do not activate the cleave early")
	_act(m, sword)
	_check(main.hp == 54 and neighbors.filter(func(u): return u.hp == 98).size() == 3
		and neighbors.filter(func(u): return u.hp == 110).size() == 1, "the fourth hit cleaves three distinct other ground troops exactly once")
	_check(friendly.hp == 110 and flyer.hp == 110, "sword wave ignores friendlies and air")
	_act(m, sword)
	_check(main.hp == 40 and neighbors.filter(func(u): return u.hp == 98).size() == 3, "the fifth hit starts a new charge cycle")


func _test_frost() -> void:
	var m := _battle()
	var frost := _place(m, 0, K.FROST_MAGE, 760)
	var second := _place(m, 0, K.FROST_MAGE, 760, 625)
	var horse := _place(m, 1, K.LIGHT_CAVALRY, 900)
	_act(m, frost)
	_check(horse.hp == 72 and horse.effects.frost_left > 2.95, "frost deals thirteen magic damage and applies the three-second slow")
	m.step(0.5)
	_act(m, second)
	_check(horse.hp == 59 and horse.effects.frost_left > 2.95, "a second frost caster refreshes the same effect")
	frost.cooldown = 300
	second.cooldown = 300
	m.units.erase(frost)
	m.units.erase(second)
	horse.stats.speed = m.unit_types[K.LIGHT_CAVALRY].speed
	horse.cooldown = 10.0
	var x := horse.position.x
	m.step(1.0)
	var normal_speed := horse.stats.speed * m.rules.movement_scale
	_check(absf(x - horse.position.x - normal_speed * 0.75) < 0.015 and absf(10 - horse.cooldown - 1.0 / 1.20) < 0.003,
		"overlapping frost slows actual travel and attack recovery exactly once")
	m.step(2.02)
	x = horse.position.x
	var cooldown := horse.cooldown
	m.step(0.5)
	_check(is_zero_approx(horse.effects.frost_left) and absf(x - horse.position.x - normal_speed * 0.5) < 0.03
		and is_equal_approx(cooldown - horse.cooldown, 0.5), "speed and attack recovery return to normal when frost expires")


func _test_flight() -> void:
	var m := _battle()
	var griffin := _place(m, 1, K.GRIFFIN, 840)
	var far := _place(m, 0, K.KNIGHT, 1360)
	_check(m._nearest_enemy(griffin, [far]) == null, "a flyer need not turn back across the battlefield for a distant enemy")
	m.units.erase(far)
	for kind in [K.SWORDSMAN, K.KNIGHT, K.SPEARMAN, K.LIGHT_CAVALRY, K.CATAPULT, K.MAGIC_SWORDSMAN, K.FIRE_SPIRIT]:
		var ground := _place(m, 0, kind, 830)
		_check(m._nearest_enemy(ground, [griffin]) == null, "%s cannot target the griffin" % ground.stats.id)
		m.units.erase(ground)
	for kind in [K.ARCHER, K.CROSSBOWMAN, K.SHARPSHOOTER, K.FROST_MAGE, K.ARCHMAGE, K.ELF_QUEEN]:
		var flak := _place(m, 0, kind, 725)
		griffin.hp = 100
		_act(m, flak)
		_check(griffin.hp < 100, "%s hits the flying unit in the actual damage step" % flak.stats.id)
		m.units.erase(flak)
	var sky := _place(m, 0, K.GRIFFIN, 808)
	var foot := _place(m, 0, K.KNIGHT, 840)
	var old := foot.position
	m._separate_bodies()
	_check(foot.position == old and sky.position.distance_to(griffin.position) >= U.BODY_DIAMETER - 0.01
		and griffin.visual_position().y < griffin.position.y, "air bodies separate from each other and can overlap the ground projection")
	_act(m, griffin)
	_check(foot.hp == 96.5, "griffin prefers the close enemy over the castle and attacks from the air")
	m.units.erase(foot)
	_act(m, griffin)
	_check(sky.hp == 92, "a griffin can strike another airborne opponent")
	m = _battle(true)
	griffin = _place(m, 1, K.GRIFFIN, 270)
	_act(m, griffin)
	m.step(2.0)
	_check(m.castle_hp[0] == 264 and griffin.hp < griffin.stats.max_hp, "a flying raid can attack a castle and take damage from its garrison")


func _test_fire() -> void:
	var m := _battle()
	var fire := _place(m, 0, K.FIRE_SPIRIT, 735)
	var main := _place(m, 1, K.KNIGHT, 850)
	var neighbors := _cluster(m, main)
	var ally := _place(m, 0, K.KNIGHT, 812, 570)
	var flyer := _place(m, 1, K.GRIFFIN, 850)
	_act(m, fire)
	fire.cooldown = 300
	_check(main.hp == 93 and neighbors.filter(func(u): return u.hp == 103 and u.effects.burn_left > 0).size() == 3
		and neighbors.filter(func(u): return u.hp == 110 and u.effects.burn_left == 0).size() == 1,
		"fireball hits its primary once, splashes and ignites at most three other ground enemies")
	_check(ally.hp == 110 and flyer.hp == 110 and flyer.effects.burn_left == 0, "fireball and burn never spread to allies or air")
	var fire2 := _place(m, 0, K.FIRE_SPIRIT, 735, 627)
	# Land the refresh 0.8s after the original release, before the first one-second pulse.
	m.step(0.8 - DT - _windup_seconds(m, fire2))
	_act(m, fire2)
	fire2.cooldown = 300
	var direct := main.hp
	m.step(0.2)
	_check(main.hp == direct - 3, "refresh preserves the first pending burn pulse and cannot multiply its damage")
	m.step(2.85)
	_check(main.hp == direct - 9 and is_zero_approx(main.effects.burn_left), "refreshed burn ticks for three damage per second and then expires")
	var hp := main.hp
	m.step(1.1)
	_check(main.hp == hp, "expired fire does not deal delayed damage")
	_act(m, fire)
	fire.hp = 1
	var slayer := _place(m, 1, K.ARCHER, 640)
	_act(m, slayer)
	hp = main.hp
	m.step(1.1)
	_check(not m.units.has(fire) and main.hp == hp, "defeating the source stops its outstanding burn damage")


func _test_storm_and_barrier() -> void:
	var m := _battle()
	var mage := _place(m, 0, K.ARCHMAGE, 700)
	mage.hp = 99
	var ally := _place(m, 0, K.SWORDSMAN, 840, 520)
	var center := _place(m, 1, K.KNIGHT, 835)
	var ring: Array[U] = []
	for i in 6:
		var p := center.position + Vector2.from_angle(TAU * i / 6.0) * 52.0
		ring.append(_place(m, 1, K.GRIFFIN if i == 0 else K.KNIGHT, p.x, p.y))
	var enemy_hp := 0.0
	for u in ring:
		enemy_hp += u.hp
	m.step(DT)
	var damage: float = enemy_hp - ring.reduce(func(total: float, u: U): return total + u.hp, 0.0) + center.stats.max_hp - center.hp
	_check(is_equal_approx(damage, 42.0 * 5) and ally.hp == ally.stats.max_hp, "automatic storm uses five enemy slots and leaves nearby friends safe")
	_check(mage.effects.shield_hp == 65 and mage.effects.storm_left == 14 and mage.effects.barrier_left == 20,
		"threatened hero below half health casts the barrier independently of storm")
	mage.receive_hit(45.0)
	_check(mage.hp == 99 and mage.effects.shield_hp == 20, "barrier absorbs damage before health")
	m.paused = true
	m.step(10.0)
	_check(mage.effects.shield_hp == 20 and mage.effects.shield_left == 6 and mage.effects.storm_left == 14, "pause freezes ability and shield clocks")
	m.paused = false
	mage.receive_hit(22)
	_check(mage.hp == 97 and mage.effects.shield_hp == 0, "a broken barrier passes overflow to health")
	m.step(1.0)
	_check(mage.effects.shield_hp == 0 and center.hp >= 68, "multiple enemies do not bypass storm or barrier cooldowns")
	m.step(19.1)
	_check(mage.effects.shield_hp == 65, "surviving threatened hero can shield again after twenty seconds")
	m.step(6.1)
	_check(mage.effects.shield_hp == 0, "intact shield expires after six seconds")
	var quiet := _battle()
	var lone := _place(quiet, 0, K.ARCHMAGE, 800)
	lone.hp = 99
	quiet.step(DT)
	_check(lone.effects.shield_hp == 0 and lone.effects.storm_left == 0, "hero holds both skills when no enemy threatens")
	var healer := _place(quiet, 1, K.PRIEST, 905)
	quiet.step(DT)
	_check(lone.effects.shield_hp == 0, "an isolated enemy healer cannot threaten the archmage")
	quiet.units.erase(healer)
	_place(quiet, 1, K.GRIFFIN, 905)
	_place(quiet, 1, K.KNIGHT, 940)
	quiet.step(DT)
	_check(lone.effects.storm_left == 14, "storm activates when two enemies share the impact area")


func _test_blessing_and_ward() -> void:
	var m := _battle()
	var queen := _place(m, 0, K.ELF_QUEEN, 800)
	var friends: Array[U] = []
	for i in 7:
		var p := queen.position + Vector2.from_angle(TAU * i / 7) * 81.0
		var friend := _place(m, 0, K.CROSSBOWMAN, p.x, p.y)
		friend.hp = i + 8
		friends.append(friend)
	var enemy := _place(m, 1, K.GRIFFIN, 890)
	enemy.hp = 80
	var dead := _place(m, 0, K.SWORDSMAN, 770)
	dead.hp = 0
	var far := _place(m, 0, K.ARCHER, 560)
	far.hp = 9
	m.castle_hp[0] = 240
	m.step(DT)
	_check(friends[0].hp == 50 and friends[4].hp == 54 and friends[5].hp == 13 and friends[6].hp == 14, "blessing selects the five lowest ratios")
	_check(dead.hp == 0 and far.hp == 9 and enemy.hp == 80 and m.castle_hp[0] == 240, "healing excludes fallen, distant, enemy and castle targets")
	_check(friends.filter(func(u): return u.effects.ward_left > 0).size() == 6 and queen.effects.ward_left == 0 and enemy.effects.ward_left == 0, "support ward affects at most six nearby teammates")
	var warded: U
	for u in friends:
		if u.effects.ward_left > 0:
			warded = u
			break
	if warded:
		var before := warded.hp
		warded.effects.protect(0.2, 5.0)
		warded.receive_hit(10)
		_check(is_equal_approx(warded.hp, before - 8), "refreshing protection preserves a single 20% reduction")
	m.step(5.1)
	_check(friends.all(func(u): return u.effects.ward_left == 0), "ward expires while its independent skill clock continues")
	_act(m, queen)
	_check(enemy.hp == 62, "queen's ranged basic attack also hits air while her skills recharge")
	for u in friends:
		u.hp = 31
	m.step(7.1)
	_check(friends.filter(func(u): return u.hp == 55).size() == 5, "second blessing waits twelve seconds and clamps HP to maximum")


func _test_castle_and_lifecycle() -> void:
	for kind in [K.MAGIC_SWORDSMAN, K.FROST_MAGE, K.FIRE_SPIRIT, K.ARCHMAGE]:
		var m := _battle()
		var u := _place(m, 0, kind, 1680)
		var left := m.castle_hp[1]
		for i in 4:
			_act(m, u)
		_check(m.castle_hp[1] == left - 4 * u.stats.damage and u.effects.storm_left == 0, "castle receives only ordinary hits from %s" % u.stats.id)
		u.cooldown = 300
		m.step(3.1)
		_check(m.castle_hp[1] == left - 4 * u.stats.damage, "no delayed status damage against castles")
	var m := _battle()
	var frost := _place(m, 0, K.FROST_MAGE, 1535)
	var victim := _place(m, 1, K.MAGIC_SWORDSMAN, 1630)
	_act(m, frost)
	m.castle_hp[1] = 1
	var siege := _place(m, 0, K.GOLEM, 1685)
	victim.position = Vector2(550, 560)
	m.units.erase(victim)
	_act(m, siege)
	var left := frost.cooldown
	m.step(50)
	_check(m.winner == Sim.BLUE and frost.cooldown == left, "castle settlement freezes combat updates")
	m.reset()
	_check(m.units.is_empty() and m.winner == -1 and m.ages == [0,0] and m.crystals == [4,4] and m.castle_hp == [300,300], "restart removes combatants, effects and match state")
	m._gain_experience(0, m.rules.magic_experience, &"math")
	m.summon(0, K.FROST_MAGE)
	_check(m.units[0].effects.frost_left == 0 and m.units[0].effects.burn_left == 0 and m.units[0].effects.ward_left == 0, "recruit in the new game starts without stale statuses")


func _pick(model: Sim, stock: int, hero_ready := false) -> int:
	var computer := Sim.Computer.new(2, 0)
	computer.set_era(MAGIC, model.unit_types)
	computer.recruited()
	model.hero_progress[1] = Sim.Rules.HERO_PROGRESS_LIMIT if hero_ready else 0
	model.rules.population_limits_by_age[MAGIC] = Sim.Computer.FIELD_LIMIT[2]
	return computer.choose_recruit(8.01, model.units, model._computer_candidate, stock)


func _test_computer_tactics() -> void:
	var m := _battle()
	m._gain_experience(1, m.rules.magic_experience, &"study")
	_check(_pick(m, 5) == K.GOLEM and _pick(m, 2) == K.MAGIC_SWORDSMAN and _pick(m, 1) == -1, "CPU chooses a frontline within its crystal budget")
	_place(m, 0, K.GRIFFIN, 700)
	_check(_pick(m, 3) == K.FROST_MAGE, "CPU responds to air threats with an affordable anti-air mage")
	m.units.clear()
	_place(m, 0, K.LIGHT_CAVALRY, 700)
	_check(_pick(m, 3) == K.FROST_MAGE, "CPU responds to charges with frost control")
	m.units.clear()
	for i in 3:
		_place(m, 0, K.KNIGHT, 700 + i * 36)
	_check(_pick(m, 0, true) == K.ARCHMAGE and _pick(m, 5) == K.FIRE_SPIRIT, "CPU chooses an area caster for a tight cluster with hero or ordinary budgets")
	m.units.back().position.x = 1160
	_check(_pick(m, 5) == K.GOLEM, "three separated enemies are not treated as a cluster")
	m.units.clear()
	_place(m, 1, K.SWORDSMAN, 800).hp = 15
	_place(m, 1, K.MAGIC_SWORDSMAN, 840).hp = 51
	_check(_pick(m, 0, true) == -1 and _pick(m, 4, true) == K.PRIEST, "CPU with two wounded troops lacks six free population and selects an affordable priest")


func _test_queen_march() -> void:
	var m := _battle()
	var queen := _place(m, 0, K.ELF_QUEEN, 500)
	queen.stats.speed = m.unit_types[K.ELF_QUEEN].speed
	var front := _place(m, 0, K.GOLEM, 730)
	m.step(3)
	_check(queen.position.x > 600 and queen.position.x < front.position.x and queen.position.distance_to(front.position) < queen.stats.support_radius,
		"queen travels into support range and stays behind the frontline")


func _test_effect_clocks() -> void:
	var m := _battle()
	var fire := _place(m, 0, K.FIRE_SPIRIT, 747)
	var frost := _place(m, 0, K.FROST_MAGE, 750, 630)
	var victim := _place(m, 1, K.GOLEM, 850)
	fire.cooldown = 0
	_act(m, frost)
	fire.cooldown = 99
	frost.cooldown = 99
	var hp := victim.hp
	var burn := victim.effects.burn_left
	var slow := victim.effects.frost_left
	m.paused = true
	m.step(10)
	_check(victim.hp == hp and victim.effects.burn_left == burn and victim.effects.frost_left == slow, "pause freezes burn damage, its pulse, and frost time")
	m.paused = false
	m.step(1.01)
	_check(victim.hp == hp - 3 and victim.effects.frost_left < slow, "resuming advances exactly one pending burn pulse")
	var attacker := _place(m, 1, K.GRIFFIN, 270)
	m.castle_hp[0] = 1
	_act(m, attacker)
	var remaining := victim.effects.burn_left
	hp = victim.hp
	m.step(5)
	_check(m.winner == Sim.RED and remaining > 0 and victim.effects.burn_left == remaining and victim.hp == hp, "final settlement freezes a live unit's pending status and HP")
	m.reset()
	m.step(5)
	_check(m.units.is_empty() and m.experience == [0,0] and m.castle_hp == [300,300], "reset clears the old burn source and recipient from the running match")
