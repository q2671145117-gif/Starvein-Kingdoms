class_name StarveinSiegeCharge
extends StarveinAbilityDefinition

@export_range(0.0, 120.0) var siege_charge_cooldown := 0.0
@export_range(0.0, 100.0) var siege_charge_damage := 0.0


func ability_id() -> StringName:
	return &"siege_charge"
