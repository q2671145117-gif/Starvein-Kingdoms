class_name StarveinArcaneStorm
extends StarveinAbilityDefinition

@export_range(0.0, 120.0) var storm_cooldown := 0.0
@export_range(0.0, 500.0) var storm_radius := 0.0
@export_range(0.0, 100.0) var storm_damage := 0.0
@export_range(0, 20) var storm_min_targets := 0
@export_range(0, 20) var storm_limit := 0


func ability_id() -> StringName:
	return &"arcane_storm"
