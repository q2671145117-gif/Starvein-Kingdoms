class_name StarveinDragonBreath
extends StarveinAbilityDefinition

@export_range(0.0, 120.0) var breath_cooldown := 0.0
@export_range(0.0, 500.0) var breath_radius := 0.0
@export_range(0.0, 90.0) var breath_half_angle := 0.0
@export_range(0, 20) var breath_limit := 0
@export_range(0.0, 100.0) var breath_damage := 0.0


func ability_id() -> StringName:
	return &"dragon_breath"
