class_name StarveinChainLightning
extends StarveinAbilityDefinition

@export_range(0.0, 120.0) var chain_cooldown := 0.0
@export_range(0.0, 500.0) var chain_radius := 0.0
@export var chain_damage := PackedFloat32Array()


func ability_id() -> StringName:
	return &"chain_lightning"


func configuration_errors(profile: Resource) -> PackedStringArray:
	var errors := super(profile)
	for damage in chain_damage:
		if not is_finite(damage) or damage < 0.0:
			errors.append("Each chain hop must have finite, nonnegative damage")
	return errors
