class_name StarveinRoyalJudgment
extends StarveinAbilityDefinition

@export_range(0.1, 120.0) var judgment_cooldown := 12.0
@export_range(0.0, 500.0) var judgment_radius := 85.0
@export_range(1, 20) var judgment_limit := 3
@export_range(0.0, 100.0) var judgment_damage := 30.0


func ability_id() -> StringName:
	return &"royal_judgment"
