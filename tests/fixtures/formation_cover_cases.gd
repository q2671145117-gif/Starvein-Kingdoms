extends RefCounted

const Sim := preload("res://scripts/combat/simulation.gd")
const Kind := Sim.Stats.Kind
const DT := 1.0 / 60.0


static func _model() -> Sim:
	var rules := Sim.Rules.new()
	rules.preparation_seconds = 0.0
	return Sim.new(rules)


## x is measured from the blue edge; reversing the side mirrors the entire fixture.
static func _place(m: Sim, side: int, kind: int, x: float, y: float) -> Sim.Unit:
	var point := Vector2(x if side == 0 else 1920.0 - x, y)
	var u := Sim.Unit.new(m.units.size(), side, kind, m.unit_types[kind], point)
	m.units.append(u)
	return u


static func run(check: Callable) -> void:
	for side in 2:
		for kind in [Kind.ARCHER, Kind.MAGE, Kind.CATAPULT, Kind.STAR_CANNON, Kind.ELF_QUEEN, Kind.STAR_QUEEN]:
			_check_cover(check, side, kind)
		_check_support(check, side)
		_check_working_screen(check, side)


static func _check_cover(check: Callable, side: int, kind: int) -> void:
	var m := _model()
	var forward := 1 if side == 0 else -1
	var rear := _place(m, side, kind, 800.0, 585.0)
	var guard := _place(m, side, Kind.KNIGHT, 730.0, 585.0)
	# A shield holding an engagement is unavailable as a moving screen.
	guard.stats = guard.stats.duplicate() as Sim.Stats
	guard.stats.speed = 0.0
	var origin := rear.position.x
	var minimum_progress := INF
	for tick in 240:
		m.step(DT)
		minimum_progress = minf(minimum_progress, forward * (rear.position.x - origin))
	check.call(minimum_progress >= -0.0001, "%s: peaceful rear never marches backward, side %d" % [rear.stats.id, side])
	check.call(forward * (rear.position.x - origin) > Sim.Unit.BODY_DIAMETER, "%s: releases an unavailable screen, side %d" % [rear.stats.id, side])
	# A second encounter, where cover is removed before the waiting budget is spent.
	m = _model()
	rear = _place(m, side, kind, 800.0, 585.0)
	guard = _place(m, side, Kind.KNIGHT, 730.0, 585.0)
	m.step(10 * DT)
	var waited_at := rear.position.x
	m.units.erase(guard)
	m.step(DT)
	check.call(forward * (rear.position.x - waited_at) > 0.0, "%s: immediately independent when its guard leaves, side %d" % [rear.stats.id, side])


static func _check_support(check: Callable, side: int) -> void:
	var paths: Array[PackedVector2Array] = []
	for extra_flyer in [false, true]:
		var m := _model()
		var priest := _place(m, side, Kind.PRIEST, 600.0, 580.0)
		_place(m, side, Kind.KNIGHT, 670.0, 580.0)
		if extra_flyer:
			_place(m, side, Kind.WYVERN, 1150.0, 690.0)
		var path := PackedVector2Array()
		for tick in 60:
			m.step(DT)
			path.append(priest.position)
		paths.append(path)
	check.call(paths[0] == paths[1], "a distant healthy flier cannot displace the local patient's escort on side %d" % side)
	var m := _model()
	var priest := _place(m, side, Kind.PRIEST, 710.0, 590.0)
	var patient := _place(m, side, Kind.KNIGHT, 632.0, 590.0)
	patient.hp -= 15
	var flier := _place(m, side, Kind.WYVERN, 800.0, 630.0)
	flier.hp = 1
	var restored := []
	m.health_restored.connect(func(u, amount): restored.append([u.serial, amount]))
	for tick in 110:
		m.step(DT)
	check.call(restored.size() == 1 and restored[0] == [patient.serial, float(priest.stats.heal_amount)], "existing patient selection, cast clock and net heal on side %d" % side)


static func _check_working_screen(check: Callable, side: int) -> void:
	var m := _model()
	var guard := _place(m, side, Kind.KNIGHT, 715.0, 575.0)
	var bow := _place(m, side, Kind.ARCHER, 680.0, 600.0)
	var foe := _place(m, 1 - side, Kind.SWORDSMAN, 1000.0, 590.0)
	var hit_from_cover := [false]
	m.attack_impact.connect(func(u, _seq, hit):
		if u == bow and hit and (guard.position.x - bow.position.x) * (1 if side == 0 else -1) > Sim.Unit.BODY_DIAMETER:
			hit_from_cover[0] = true)
	for tick in 300:
		m.step(DT)
	check.call(hit_from_cover[0] and foe.hp < foe.stats.max_hp, "a living shield screens real ranged fire on side %d" % side)
