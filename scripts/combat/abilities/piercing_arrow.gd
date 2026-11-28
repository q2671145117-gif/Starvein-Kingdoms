class_name StarveinPiercingArrow
extends StarveinAbilityDefinition

@export_range(0.0, 60.0) var piercing_interval := 0.0
@export_range(0, 10) var piercing_targets := 0
@export_range(0.0, 100.0) var piercing_damage := 0.0


func ability_id() -> StringName:
	return &"piercing_arrow"
