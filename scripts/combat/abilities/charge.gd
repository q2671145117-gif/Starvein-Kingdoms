class_name StarveinCharge
extends StarveinAbilityDefinition

@export_range(0.0, 600.0) var charge_distance := 0.0
@export_range(1.0, 5.0) var charge_multiplier := 1.0
@export_range(0.0, 60.0) var charge_cooldown := 0.0


func ability_id() -> StringName:
	return &"charge"
