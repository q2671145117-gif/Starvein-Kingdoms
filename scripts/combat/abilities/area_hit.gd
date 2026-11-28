class_name StarveinAreaHit
extends StarveinAbilityDefinition

@export_range(0, 200) var splash: float = 0.0


func ability_id() -> StringName:
	return &"area_hit"
