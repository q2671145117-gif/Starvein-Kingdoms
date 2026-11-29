class_name StarveinWujiSwordArt
extends StarveinAbilityDefinition
## Ordinary attacks release a simulated sword. Only an impact builds intent.

@export_range(1.0, 2000.0) var sword_speed := 760.0
@export_range(1, 12) var intent_limit := 6


func ability_id() -> StringName:
	return &"wuji_sword_art"
