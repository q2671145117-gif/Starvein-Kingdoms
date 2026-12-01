class_name StarveinForestBlessing
extends StarveinAbilityDefinition

@export_range(-1, 32) var blessing_charges: int = -1
@export_range(0.0, 120.0) var blessing_cooldown := 0.0
@export_range(0.0, 100.0) var blessing_heal := 0.0
## Zero uses the unit's shared support limit for legacy profiles.
@export_range(0, 20) var blessing_limit := 0
@export_range(0.0, 1.0) var blessing_threshold := 0.0
@export_range(0.0, 100.0) var blessing_shield := 0.0
@export_range(0.0, 60.0) var blessing_shield_duration := 0.0


func ability_id() -> StringName:
	return &"forest_blessing"


func configuration_errors(profile: Resource) -> PackedStringArray:
	var errors := super(profile)
	if profile.support_radius <= 0 or profile.support_min_allies < 1 or profile.support_limit < 1:
		errors.append("Forest support needs a positive allied search radius, minimum and target limit")
	return errors
