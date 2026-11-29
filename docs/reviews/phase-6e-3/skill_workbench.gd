extends "res://docs/reviews/phase-6e-2/skill_workbench.gd"
## Records the real artist for every named legendary skill newly implemented in 6E-3.
func skill_samples() -> Dictionary:
	return {&"templar": [&"barrier"], &"thunder_giant": [&"chain"],
			&"phoenix": [&"rebirth"], &"star_cannon": [&"siege"],
			&"dragon_king": [&"breath"], &"star_queen": [&"blessing"]}
