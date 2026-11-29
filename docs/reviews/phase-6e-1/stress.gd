extends "res://docs/reviews/phase-6e-0/capture.gd"
## Replay the previous benchmark's timer, double-touch fixture and swords from two
## independent heroes. Change only the deployed roster to exercise the eight new rigs.
const MOBILE_LINEUP := [&"knight", &"archer", &"spearman", &"light_cavalry", &"crossbowman", &"catapult"]

func _unit(id: StringName, side: int, at: Vector2) -> Unit:
	var slot := posmod(serial - 1000, 60)
	match slot:
		0: id = &"captain"
		1: id = &"sharpshooter"
		2: id = &"wuji_sword_immortal"
		_: id = MOBILE_LINEUP[(slot - 3) % MOBILE_LINEUP.size()]
	return super._unit(id, side, at)
