extends RefCounted
## Portrait registration is independent from battlefield sprites and animation.
## Each era supplies a hand-checked filename and local framing per unit ID.
const ROOT := "res://assets/ui/recruit_portraits/"
const CATALOGS := ["knight.json", "magic.json", "legendary.json"]

var _entries: Dictionary = {}
var _loaded: Dictionary[StringName, Texture2D] = {}


func _init() -> void:
	for catalog: String in CATALOGS:
		var path := ROOT + catalog
		if FileAccess.file_exists(path):
			var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if data is Dictionary:
				_entries.merge(data)


func portrait_for(id: StringName) -> Texture2D:
	if _loaded.has(id):
		return _loaded[id]
	var path := ROOT + String(_entries.get(String(id), {}).get("file", ""))
	if ResourceLoader.exists(path, "Texture2D"):
		_loaded[id] = load(path) as Texture2D
		return _loaded[id]
	return null


func focus_for(id: StringName) -> Vector2:
	var focus: Array = _entries.get(String(id), {}).get("focus", [0.5, 0.5])
	return Vector2(focus[0], focus[1])


func zoom_for(id: StringName) -> float:
	return float(_entries.get(String(id), {}).get("zoom", 1.0))
