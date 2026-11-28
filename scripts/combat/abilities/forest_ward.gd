class_name StarveinForestWard
extends StarveinAbilityDefinition

@export_range(0.0, 120.0) var ward_cooldown := 0.0
@export_range(0.0, 60.0) var ward_duration := 0.0
@export_range(0.0, 1.0) var ward_reduction := 0.0


func ability_id() -> StringName:
	return &"forest_ward"


func configuration_errors(profile: Resource) -> PackedStringArray:
	var errors := super(profile)
	if profile.support_radius <= 0 or profile.support_min_allies < 1 or profile.support_limit < 1:
		errors.append("Forest support needs a positive allied search radius, minimum and target limit")
	return errors
