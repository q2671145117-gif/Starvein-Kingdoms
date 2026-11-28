class_name StarveinBarrier
extends StarveinAbilityDefinition

@export_range(0.0, 120.0) var barrier_cooldown := 0.0
@export_range(0.0, 60.0) var barrier_duration := 0.0
@export_range(0.0, 500.0) var barrier_hp := 0.0
@export_range(0.0, 1.0) var barrier_threshold := 0.0


func ability_id() -> StringName:
	return &"barrier"
