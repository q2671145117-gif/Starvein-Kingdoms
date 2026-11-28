class_name StarveinFrostOnHit
extends StarveinAbilityDefinition

@export_range(0.0, 60.0) var frost_duration := 0.0
@export_range(0.05, 1.0) var frost_speed_factor := 1.0
@export_range(1.0, 5.0) var frost_interval_factor := 1.0


func ability_id() -> StringName:
	return &"frost_on_hit"
