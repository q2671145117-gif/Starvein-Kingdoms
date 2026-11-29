class_name StarveinSwordAegis
extends StarveinAbilityDefinition
## A fresh deployment can gain a single shield on crossing the health threshold.

@export_range(0.01, 1.0) var sword_shield_threshold := 0.3
@export_range(0.01, 1.0) var sword_shield_ratio := 0.25
@export_range(0.05, 60.0) var sword_shield_duration := 3.0


func ability_id() -> StringName:
	return &"sword_aegis"
