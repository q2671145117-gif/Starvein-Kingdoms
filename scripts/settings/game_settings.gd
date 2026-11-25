extends Node

const FILE := "user://teacher_settings.cfg"
var solo := true
var math_level := 1
var ai_level := 1
var starting_crystals := 2
var hints_enabled := true
var voice_enabled := false
var pause_on_solo_question := false


func _ready() -> void:
	load_settings()


func load_settings(path: String = FILE) -> void:
	var config := ConfigFile.new()
	if config.load(path) == OK:
		math_level = _integer(config, "math_level", 1, 2)
		ai_level = _integer(config, "ai_level", 1, 2)
		starting_crystals = _integer(config, "starting_crystals", 2, 10)
		var hints = config.get_value("teacher", "hints_enabled", true)
		var voice = config.get_value("teacher", "voice_enabled", false)
		hints_enabled = hints if hints is bool else true
		voice_enabled = voice if voice is bool else false
		var quiz_pause = config.get_value("teacher", "pause_on_solo_question", false)
		pause_on_solo_question = quiz_pause if quiz_pause is bool else false


func _integer(config: ConfigFile, key: String, fallback: int, maximum: int) -> int:
	var value = config.get_value("teacher", key, fallback)
	return clampi(value, 0, maximum) if value is int else fallback


func save_settings(changes: Dictionary, path: String = FILE) -> Error:
	var config := ConfigFile.new()
	for key in ["math_level", "ai_level", "starting_crystals", "hints_enabled", "voice_enabled", "pause_on_solo_question"]:
		config.set_value("teacher", key, changes.get(key, get(key)))
	var error := config.save(path)
	if error == OK:
		for key in config.get_section_keys("teacher"):
			set(key, config.get_value("teacher", key))
	return error
