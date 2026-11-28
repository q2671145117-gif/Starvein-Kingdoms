class_name StarveinHealingAttack
extends StarveinAbilityDefinition

@export_range(0, 100) var heal_amount: int = 0


func ability_id() -> StringName:
	return &"healing_attack"


func configuration_errors(profile: Resource) -> PackedStringArray:
	var errors := super(profile)
	# Healing uses the unit's ally search and the timed attack's patient lock.
	if profile.role != profile.Role.HEALER:
		errors.append("A healing attack requires the healer role")
	if profile.attack_timing and profile.attack_timing.target_rule != profile.attack_timing.TargetRule.PATIENT:
		errors.append("Timed healing requires a patient lock")
	return errors
