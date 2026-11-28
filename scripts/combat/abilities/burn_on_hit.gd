class_name StarveinBurnOnHit
extends StarveinAbilityDefinition

@export_range(0.0, 60.0) var burn_duration := 0.0
@export_range(0.1, 60.0) var burn_interval := 1.0
@export_range(0.0, 100.0) var burn_damage := 0.0


func ability_id() -> StringName:
	return &"burn_on_hit"


func apply_to(profile: Resource) -> void:
	super(profile)
	profile.set(&"independent_burn", burn_duration > 0)
