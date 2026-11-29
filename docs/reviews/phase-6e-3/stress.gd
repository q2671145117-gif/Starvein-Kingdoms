extends "res://docs/reviews/phase-6e-2/stress.gd"
## One of each current hero on each team. All seven regular legendary roles repeat.
const LEGEND := [&"templar", &"frost_giant", &"wyvern", &"sky_warrior", &"thunder_giant", &"phoenix", &"star_cannon"]

func _unit(_id: StringName, side: int, at: Vector2) -> Unit:
	var slot := posmod(serial - 1000,60)
	var id: StringName
	match slot:
		0: id = &"dragon_king"
		1: id = &"star_queen"
		2: id = &"wuji_sword_immortal"
		_: id = LEGEND[(slot - 3) % LEGEND.size()]
	var kind: int = kinds[id]
	var unit := Unit.new(serial, side, kind, model.unit_types[kind], at)
	serial += 1
	model.units.append(unit)
	return unit
