extends SceneTree
## Read-only extractor for the 97b682f archive. Run with -- --output=/tmp/parameters.json.
## The string representation carries the full double bits. JSON parser precision cannot
## turn two distinct floating-point values into an apparent match.
const Sim := preload("res://scripts/combat/simulation.gd")
const Timing := preload("res://scripts/combat/attack_timing.gd")


static func scalar(value: Variant) -> String:
	if typeof(value) == TYPE_FLOAT:
		var bytes := PackedByteArray()
		bytes.resize(8)
		bytes.encode_double(0, value)
		return "%s [%s]" % [str(value), bytes.hex_encode()]
	if typeof(value) == TYPE_PACKED_FLOAT32_ARRAY:
		return "%s [%s]" % [str(value), value.to_byte_array().hex_encode()]
	return var_to_str(value)


static func _exported(object: Resource, prefix: String, dest: Dictionary) -> void:
	for field in object.get_property_list():
		var usage: int = field.usage
		if (usage & PROPERTY_USAGE_SCRIPT_VARIABLE) and (usage & PROPERTY_USAGE_STORAGE):
			var key := String(field.name)
			if key not in ["attack_timing", "abilities"]:
				dest[prefix + key] = scalar(object.get(key))


static func parameters(profile: Resource) -> Dictionary:
	var result := {"attack_timing.present": str(profile.attack_timing != null)}
	_exported(profile, "", result)
	_exported(profile.attack_timing if profile.attack_timing else Timing.new(), "attack_timing.", result)
	return result


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not args[0].begins_with("--output="):
		quit(1)
		return
	var path := args[0].trim_prefix("--output=").simplify_path()
	var project_path := ProjectSettings.globalize_path("res://").replace("\\", "/").trim_suffix("/") + "/"
	if not path.is_absolute_path() or path.contains("://") or path.to_lower().begins_with(project_path.to_lower()):
		quit(1)
		return
	var model := Sim.new()
	if "abilities" in model.unit_types[0]:
		printerr("Extract historical fields from the clean 97b682f project archive.")
		quit(1)
		return
	var defaults := parameters(Sim.Stats.new())
	var units := []
	for profile in model.unit_types:
		var changes := {}
		var actual := parameters(profile)
		for key in defaults:
			if defaults[key] != actual[key]:
				changes[key] = actual[key]
		units.append(changes)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		quit(1)
		return
	file.store_string(JSON.stringify({"revision":"97b682fb7d9253acd90542d3712c104b3e6ad369", "defaults":defaults, "units":units}, "\t") + "\n")
	file.close()
	quit(0)
