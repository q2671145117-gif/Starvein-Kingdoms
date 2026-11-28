class_name StarveinSecondaryHit
extends StarveinAbilityDefinition

@export_range(0, 20) var cleave_after := 0
@export_range(0.0, 500.0) var secondary_radius := 0.0
@export_range(0.0, 100.0) var secondary_damage := 0.0
@export_range(0, 20) var secondary_limit := 0


func ability_id() -> StringName:
	return &"secondary_hit"
