extends "res://tests/smoke.gd"

const Sim := preload("res://scripts/combat/simulation.gd")
const Unit := Sim.Unit
const Stats := Sim.Stats
const K := Stats.Kind
const TICK := 1.0 / 60.0


func _run() -> void:
	_test_roster()
	_test_conditional_hits()
	_test_charge()
	_test_heroes()
	_test_aura()
	_test_arrow()
	_finish()


func _match() -> Sim:
	var rules := Sim.Rules.new()
	rules.preparation_seconds = 0
	rules.castle_defense_enabled = false
	rules.reminders_enabled = false
	var model := Sim.new(rules)
	model.crystals.assign([10, 10])
	return model


func _place(model: Sim, side: int, kind: int, point: Vector2) -> Unit:
	var unit := Unit.new(100 + model.units.size(), side, kind, model.unit_types[kind].duplicate(), point)
	model.units.append(unit)
	unit.stats.speed = 0
	unit.cooldown = 100.0
	return unit


func _test_roster() -> void:
	var model := _match()
	var prices := [2, 3, 3, 3, 4, 5, 6, 0, 0]
	var kinds := [K.SWORDSMAN, K.KNIGHT, K.ARCHER, K.SPEARMAN, K.LIGHT_CAVALRY, K.CROSSBOWMAN, K.CATAPULT, K.CAPTAIN, K.SHARPSHOOTER]
	for i in kinds.size():
		var kind: int = kinds[i]
		model.crystals[0] = 10
		model.hero_progress[0] = Sim.Rules.HERO_PROGRESS_LIMIT
		var before := model.crystals[0]
		_check(model.summon(0, kind) and model.units.back().kind == kind and before - model.crystals[0] == prices[i],
			"knight age unit %s is summoned for exactly %d" % [model.unit_types[kind].id, prices[i]])
		_check(model.cooldown_left(0, kind) == model.unit_types[kind].summon_cooldown, "independent authored cooldown")
	_check(model.unit_types[K.MAGE].cost == 3 and model.unit_types[K.GOLEM].cost == 5 and model.unit_types[K.PRIEST].cost == 4,
		"implemented magic units follow the common era price ladder")
	_check(model.unit_types[K.SHARPSHOOTER].reach > model.unit_types[K.CROSSBOWMAN].reach
		and model.unit_types[K.CROSSBOWMAN].reach > model.unit_types[K.ARCHER].reach, "ranged unit reaches are distinct")
	_check(model.unit_types[K.CROSSBOWMAN].can_target(Stats.AIR) and model.unit_types[K.SHARPSHOOTER].can_target(Stats.AIR)
		and not model.unit_types[K.CATAPULT].can_target(Stats.AIR), "missile target layers are configured separately")


func _test_conditional_hits() -> void:
	for kind in [K.LIGHT_CAVALRY, K.GOLEM, K.SWORDSMAN]:
		var model := _match()
		var spear := _place(model, 0, K.SPEARMAN, Vector2(700, 580))
		var victim := _place(model, 1, kind, Vector2(763, 580))
		spear.cooldown = 0
		var before := victim.hp
		model.step(TICK)
		model.step(_windup_seconds(model, spear))
		_check(is_equal_approx(before - victim.hp, 10.0 if kind == K.SWORDSMAN else 15.0), "spear real damage versus %s" % victim.stats.id)
		if kind == K.LIGHT_CAVALRY:
			victim.stats.tags |= Stats.Tag.LARGE
			before = victim.hp
			model.step(spear.cooldown)
			model.step(_windup_seconds(model, spear))
			_check(is_equal_approx(before - victim.hp, 15.0), "cavalry plus large gets one counter multiplier")
	var model := _match()
	var gunner := _place(model, 0, K.CROSSBOWMAN, Vector2(700,580))
	var shield := _place(model, 1, K.KNIGHT, Vector2(920,580))
	gunner.cooldown = 0
	model.step(TICK)
	model.step(_windup_seconds(model, gunner))
	_check(is_equal_approx(shield.hp, 110 - 22 * (1.0 - 0.25 * 0.5)), "heavy crossbow ignores half the actual physical reduction")
	shield.stats.physical_reduction = 0.0
	var before := shield.hp
	model.step(gunner.cooldown)
	model.step(_windup_seconds(model, gunner))
	_check(is_equal_approx(before - shield.hp, 22.0), "penetration does not grant bonus damage to bare targets")
	model = _match()
	var catapult := _place(model, 0, K.CATAPULT, Vector2(1420,600))
	catapult.cooldown = 0
	var air := _place(model, 1, K.SWORDSMAN, Vector2(1490,600))
	air.stats.layer = Stats.AIR
	model.step(TICK)
	model.step(_windup_seconds(model, catapult))
	_check(model.castle_hp[1] == 264 and air.hp == 44, "catapult strikes the building for 36 and cannot target a flier")


func _test_charge() -> void:
	var model := _match()
	var rider := _place(model, 0, K.LIGHT_CAVALRY, Vector2(640,590))
	var target := _place(model, 1, K.SWORDSMAN, Vector2(975,590))
	target.hp = 300
	rider.stats.speed = 171
	rider.cooldown = 0
	model.step(2.5)
	_check(target.hp == 280.5 and rider.charge_left > 0, "continuous advance charges the first valid hit")
	model.step(1.5)
	_check(target.hp == 267.5 and rider.charge_run == 0, "stationary combat cannot repeatedly charge")
	model.paused = true
	var left := rider.charge_left
	model.step(8)
	_check(rider.charge_left == left, "pause freezes the ability clock")
	model.paused = false
	model.step(5.0)
	target.position.x += 200
	var before := target.hp
	model.step(1.6)
	model.step(_windup_seconds(model, rider))
	_check(before - target.hp == 19.5, "a fresh run after recovery can charge again")
	var blocked := Unit.new(0, 0, K.LIGHT_CAVALRY, model.unit_types[K.LIGHT_CAVALRY], Vector2(640,590))
	for change in 600:
		var start := blocked.position
		# Reproduce collision pushes and successive short moves in opposite directions.
		blocked.move_to(start + Vector2(1,0))
		blocked.position = start
		blocked.update_charge()
		blocked.move_to(start + Vector2(-1,0))
		blocked.update_charge()
		blocked.move_to(start)
		blocked.update_charge()
	_check(blocked.attack_multiplier() == 1.0, "collision corrections and tiny back-and-forth motion cannot farm charges")


func _test_heroes() -> void:
	var model := _match()
	model.rules.army_limit = 10
	model.hero_progress.assign([Sim.Rules.HERO_PROGRESS_LIMIT, Sim.Rules.HERO_PROGRESS_LIMIT])
	model.preparation_left = 32.0
	model.summon(0, K.CAPTAIN)
	model.hero_progress[0] = Sim.Rules.HERO_PROGRESS_LIMIT
	model.summon(0, K.SHARPSHOOTER)
	var captain := model.units[0]
	_check(model.hero_alive(0, K.CAPTAIN) and model.hero_alive(0, K.SHARPSHOOTER), "two different living heroes are allowed")
	_check(not model.summon(0, K.SPEARMAN), "heroes count towards the army cap")
	model.rules.army_limit = 15
	model.hero_progress[0] = Sim.Rules.HERO_PROGRESS_LIMIT
	_check(model.summon(1, K.CAPTAIN), "hero uniqueness is independent for each kingdom")
	model.set_auto_kind(0, K.SHARPSHOOTER)
	_check(model.auto_kind[0] == K.KNIGHT and not model.is_auto_eligible(0, K.CAPTAIN), "automatic summoning excludes heroes")
	model.step(32)
	var stock := model.crystals[0]
	_check(model.cooldown_left(0, K.CAPTAIN) == 0 and not model.summon(0, K.CAPTAIN)
		and model.crystals[0] == stock and model.cooldown_left(0, K.CAPTAIN) == 0, "living hero blocks a second purchase after its purchase cooldown")
	captain.position = Vector2(900,580)
	captain.hp = 1
	var opponent := model.units[2]
	opponent.position = Vector2(946,580)
	# The newly in-range enemy captain can execute Royal Judgment immediately.
	model.step(TICK)
	_check(not model.hero_alive(0, K.CAPTAIN) and model.cooldown_left(0, K.CAPTAIN) == 30.0,
		"hero falls in combat and restarts its full cooldown")
	model.paused = true
	model.step(50)
	_check(model.cooldown_left(0, K.CAPTAIN) == 30, "hero respawn timer freezes during pause")
	model.paused = false
	model.step(29.9)
	_check(not model.summon(0, K.CAPTAIN) and model.crystals[0] == stock, "early hero re-summon neither pays nor refreshes the timer")
	model.step(0.1)
	_check(model.summon(0, K.CAPTAIN) and model.crystals[0] == stock and model.hero_progress[0] == 0, "fallen hero can be summoned after the full recovery")
	model.reset()
	_check(not model.hero_alive(0, K.CAPTAIN) and model.cooldown_left(0, K.CAPTAIN) == 0, "restart clears all hero availability state")


func _incoming(model: Sim, ally: Unit, amount: float, type: int) -> float:
	return model._protected_damage(ally, model._damage_after_armor(ally, amount, type), model.units)


func _test_aura() -> void:
	var model := _match()
	var leader := _place(model, 0, K.CAPTAIN, Vector2(900,600))
	var ally := _place(model, 0, K.KNIGHT, Vector2(835,600))
	var enemy := _place(model, 1, K.KNIGHT, Vector2(980,600))
	_check(is_equal_approx(_incoming(model, ally, 20, Stats.Damage.PHYSICAL), 12.3), "a nearby shield applies 25% armor then an 18% aura")
	_check(is_equal_approx(_incoming(model, leader, 20, Stats.Damage.PHYSICAL), 16.0), "captain retains its own 20% armor")
	_check(is_equal_approx(_incoming(model, ally, 20, Stats.Damage.MAGIC), 16.4) and _incoming(model, enemy, 20, Stats.Damage.PHYSICAL) == 15,
		"guard aura covers friendly magic damage and excludes the opposing side")
	ally.stats.physical_reduction = 0.64
	_check(is_equal_approx(_incoming(model, ally, 20, Stats.Damage.PHYSICAL), 5.904), "capped innate armor and universal protection resolve separately")
	ally.stats.physical_reduction = 0.25
	ally.position.x = 600
	_check(_incoming(model, ally, 20, Stats.Damage.PHYSICAL) == 15, "leaving the aura removes protection")
	ally.position.x = 835
	enemy.position.x = 945
	enemy.cooldown = 0
	leader.hp = 1
	model.step(TICK)
	model.step(_windup_seconds(model, enemy))
	_check(not model.units.has(leader) and _incoming(model, ally, 20, Stats.Damage.PHYSICAL) == 15,
		"fallen captain immediately stops granting reduction")
	model = _match()
	_place(model, 1, K.CAPTAIN, Vector2(1650,620))
	var siege := _place(model, 0, K.CATAPULT, Vector2(1430,600))
	model.units[0].stats.layer = Stats.AIR
	siege.cooldown = 0
	model.step(TICK)
	model.step(_windup_seconds(model, siege))
	_check(model.castle_hp[1] == 300 - roundi(siege.stats.damage * siege.stats.castle_multiplier), "guard aura never reduces damage dealt to a castle")


func _test_arrow() -> void:
	var model := _match()
	var hero := _place(model, 0, K.SHARPSHOOTER, Vector2(760,590))
	model.step(hero.stats.piercing_interval)
	_check(is_zero_approx(hero.skill_left), "a ready shot is saved while there is no enemy")
	var aligned: Array[Unit] = []
	for x in [840, 888, 945, 995]:
		aligned.append(_place(model, 1, K.SWORDSMAN, Vector2(x,590)))
	aligned[1].stats.layer = Stats.AIR
	var missed := _place(model, 1, K.SWORDSMAN, Vector2(900,630))
	var ally := _place(model, 0, K.SWORDSMAN, Vector2(945,546))
	model.step(TICK)
	_check(aligned[0].hp == 12 and aligned[1].hp == 12 and aligned[2].hp == 12 and aligned[3].hp == 12,
		"periodic projectile hits the nearest four intersections once, including air")
	_check(missed.hp == 44 and ally.hp == 44 and hero.skill_left == 9.0,
		"arrow misses off-line units, ignores friends and starts its own 9 second clock")
	model.step(1)
	_check(aligned[0].hp == 12 and is_equal_approx(hero.skill_left, 8.0), "ordinary attack clock is independent of the special shot")
	model = _match()
	hero = _place(model, 0, K.SHARPSHOOTER, Vector2(1480,600))
	var front := _place(model, 1, K.SWORDSMAN, Vector2(1610,600))
	var behind := _place(model, 1, K.SWORDSMAN, Vector2(1695,600))
	var hits := Sim.Abilities.piercing_victims(hero, front, [front, front, behind], 230, 1690)
	_check(hits == [front], "duplicate identities and enemies behind the castle cannot be hit twice or beyond the gate")
