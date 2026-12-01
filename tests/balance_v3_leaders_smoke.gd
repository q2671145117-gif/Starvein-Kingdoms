extends "res://tests/smoke.gd"
## Damage is measured on real simulation steps, with ordinary swings held back.
const U := BattleModel.Unit
const K := BattleModel.Stats.Kind
const DT := 1.0 / 60.0


func _run() -> void:
	for side in 2:
		_judgment(side)
		_arrow(side)
		_breath(side)
		_castle(side)
	_aura()
	_finish()


func _match() -> BattleModel:
	var rules := BattleModel.Rules.new()
	rules.preparation_seconds = 0
	rules.castle_defense_enabled = false
	return BattleModel.new(rules)


func _place(m: BattleModel, side: int, kind: int, p: Vector2) -> U:
	var stats := m.unit_types[kind].duplicate() as BattleModel.Stats
	stats.speed = 0
	var unit := U.new(m.units.size() + 1, side, kind, stats, p)
	unit.cooldown = 100.0
	m.units.append(unit)
	return unit


func _judgment(side: int) -> void:
	var m := _match()
	var p := Vector2(940,600)
	var captain := _place(m, side, K.CAPTAIN, p)
	var positions := [Vector2(36,0), Vector2(-49,0), Vector2(0,62), Vector2(0,-76), Vector2(99,0)]
	var guards: Array[U] = []
	for offset: Vector2 in positions:
		guards.append(_place(m, 1 - side, K.KNIGHT, p + offset))
	var flier := _place(m, 1-side, K.GRIFFIN, p + Vector2(0,30))
	m.step(DT)
	for i in guards.size():
		var expected := 30.0 * (1.0 - guards[i].stats.physical_reduction) if i < 3 else 0.0
		_check(is_equal_approx(guards[i].stats.max_hp - guards[i].hp, expected), "judgment closest three, armor and 85 radius %d/%d" % [side,i])
	_check(flier.hp == flier.stats.max_hp and captain.hp == captain.stats.max_hp, "judgment ground targets only")
	_check(captain.effects.judgment_left == 12 and captain.stats.judgment_radius == 85, "judgment starts its 12s clock")
	for tick in 719:
		m.step(DT)
	_check(is_equal_approx(guards[0].stats.max_hp - guards[0].hp, 22.5), "judgment cannot refire early")
	m.step(DT)
	_check(is_equal_approx(guards[0].stats.max_hp - guards[0].hp, 45), "judgment refires after 12 seconds")


func _arrow(side: int) -> void:
	var m := _match()
	var p := Vector2(950,570)
	var shooter := _place(m, side, K.SHARPSHOOTER, p)
	var line: Array[U] = []
	var dx := 1 if side == 0 else -1
	for i in 5:
		var kind := K.GRIFFIN if i % 2 else K.GOLEM
		line.append(_place(m, 1-side, kind, p + Vector2(dx*(55 + i*43),0)))
	var off := _place(m, 1-side, K.GOLEM, p + Vector2(dx*100,65))
	shooter.skill_left = 0
	m.step(DT)
	for i in line.size():
		var loss := line[i].stats.max_hp - line[i].hp
		_check(is_equal_approx(loss, 32.0 if i < 4 else 0.0), "piercing damage, cap, ground/air, aim direction %d/%d" % [side,i])
	_check(off.hp == off.stats.max_hp and shooter.skill_left == 9, "off-axis target excluded and nine second cooldown")
	var repeated := BattleModel.Abilities.piercing_victims(shooter,line[0],[line[0],line[1],line[0]],230,1690)
	_check(repeated == [line[0],line[1]], "body repeated in query still receives one arrow contact")
	m.step(DT)
	_check(line[0].hp == line[0].stats.max_hp - 32, "arrow does not repeat on following tick")


func _breath(side: int) -> void:
	var m := _match()
	var p := Vector2(960,545 if side == 0 else 635)
	var dragon := _place(m, side, K.DRAGON_KING, p)
	var forward := Vector2(0.6,0.8) if side == 0 else Vector2(-0.6,-0.8)
	var victims: Array[U] = []
	for polar: Vector2 in [Vector2(50,0),Vector2(83,-23),Vector2(85,23),Vector2(116,0),Vector2(133,-26),Vector2(147,27)]:
		var kind := K.GRIFFIN if victims.size() % 2 else K.GOLEM
		victims.append(_place(m,1-side,kind,p + forward.rotated(deg_to_rad(polar.y))*polar.x))
	var flank := _place(m,1-side,K.GOLEM,p+forward.rotated(deg_to_rad(50))*112)
	var remote := _place(m,1-side,K.GOLEM,p+forward*161)
	m.step(DT)
	for i in victims.size():
		_check(victims[i].stats.max_hp - victims[i].hp == (45 if i < 5 else 0), "aimed dragon cone caps five targets %d/%d" % [side,i])
	_check(flank.hp == flank.stats.max_hp and remote.hp == remote.stats.max_hp and dragon.effects.breath_left == 11, "35 degree half angle, 150 radius and 11s clock")
	m.step(DT)
	_check(victims[0].hp == victims[0].stats.max_hp - 45, "dragon cannot fire a second breath immediately")


func _castle(side: int) -> void:
	for kind: int in [K.CAPTAIN,K.SHARPSHOOTER,K.DRAGON_KING]:
		var m := _match()
		var unit := _place(m,side,kind,Vector2(1650 if side == 0 else 270,600))
		unit.skill_left = 0
		m.step(DT)
		_check(m.castle_hp[1-side] == 300 and unit.skill_left == 0 and unit.effects.judgment_left == 0 and unit.effects.breath_left == 0, "no special hits or cooldown against a lone castle: %d" % kind)


func _aura() -> void:
	var m := _match()
	var ally := _place(m,0,K.KNIGHT,Vector2(930,600))
	var source := _place(m,1,K.SWORDSMAN,Vector2(1500,610))
	var first := _place(m,0,K.CAPTAIN,Vector2(800,600))
	var second := _place(m,0,K.CAPTAIN,Vector2(1075,600))
	ally.effects.ignite(source,1,DT,10)
	m.step(DT)
	_check(is_equal_approx(ally.hp,ally.stats.max_hp-8.2), "two overlapping auras reduce a real magical burn exactly once")
	_check(BattleModel.Abilities.aura_source(ally,[second]) == second, "exact 145 range includes the boundary")
	first.hp = 0
	second.position.x += 1
	m.step(DT)
	_check(is_equal_approx(ally.hp,ally.stats.max_hp-18.2), "expired coverage cannot reduce the next burn")
