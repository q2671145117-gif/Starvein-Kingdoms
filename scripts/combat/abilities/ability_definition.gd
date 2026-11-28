class_name StarveinAbilityDefinition
extends Resource
## Authoring data. Exported script fields are the parameters consumed at a simulation hook.
## Unit references, cooldowns, stacks and effect timers belong to Unit or UnitEffects.


func ability_id() -> StringName:
	return &""


func parameters() -> Array[Dictionary]:
	var fields: Array[Dictionary] = []
	for field in get_property_list():
		var usage: int = field.usage
		if (usage & PROPERTY_USAGE_SCRIPT_VARIABLE) and (usage & PROPERTY_USAGE_STORAGE):
			fields.append(field)
	return fields


func configuration_errors(profile: Resource) -> PackedStringArray:
	var errors := PackedStringArray()
	for field in parameters():
		var key: StringName = field.name
		if key not in profile:
			errors.append("Unknown combat parameter '%s'" % key)
		elif typeof(profile.get(key)) != field.type:
			errors.append("Unexpected type for combat parameter '%s'" % key)
		elif field.hint == PROPERTY_HINT_RANGE:
			var limits: PackedStringArray = field.hint_string.split(",")
			var value := float(get(key))
			if not is_finite(value) or value < limits[0].to_float() or value > limits[1].to_float():
				errors.append("%s outside [%s, %s]" % [key, limits[0], limits[1]])
	return errors


func apply_to(profile: Resource) -> void:
	for field in parameters():
		var value: Variant = get(field.name)
		# Each compiled roster owns its list of chain-hop damage values.
		profile.set(field.name, value.duplicate() if value is PackedFloat32Array else value)
