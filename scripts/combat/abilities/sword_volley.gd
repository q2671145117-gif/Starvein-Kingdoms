class_name StarveinSwordVolley
extends StarveinAbilityDefinition
## A full intent meter can release several waves over one fixed target area.

@export_range(1, 12) var volley_waves := 3
@export_range(1, 12) var volley_per_wave := 4
@export_range(1, 12) var volley_target_limit := 3
@export_range(1.0, 500.0) var volley_radius := 150.0
@export_range(0.05, 10.0) var volley_duration := 1.8
@export_range(0.1, 100.0) var volley_damage := 20.0
@export_range(0.1, 120.0) var volley_cooldown := 14.0


func ability_id() -> StringName:
	return &"sword_volley"
