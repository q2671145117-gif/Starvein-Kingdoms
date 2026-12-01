class_name StarveinStarDome
extends StarveinAbilityDefinition

@export_range(0.1, 120.0) var dome_cooldown := 12.0
@export_range(1.0, 200.0) var dome_shield := 55.0
@export_range(0.1, 60.0) var dome_duration := 6.0


func ability_id() -> StringName:
	return &"star_dome"


func configuration_errors(profile: Resource) -> PackedStringArray:
	var errors := super(profile)
	if profile.support_radius <= 0 or profile.support_limit < 1:
		errors.append("Star dome needs a positive allied search radius and target limit")
	return errors
