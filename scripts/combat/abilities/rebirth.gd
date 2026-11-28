class_name StarveinRebirth
extends StarveinAbilityDefinition

@export_range(0.0, 1.0) var rebirth_ratio := 0.0


func ability_id() -> StringName:
	return &"rebirth"
