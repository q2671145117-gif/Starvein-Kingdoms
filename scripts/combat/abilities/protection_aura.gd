class_name StarveinProtectionAura
extends StarveinAbilityDefinition

@export_range(0.0, 500.0) var aura_radius := 0.0
@export_range(0.0, 1.0) var aura_reduction := 0.0


func ability_id() -> StringName:
	return &"protection_aura"
