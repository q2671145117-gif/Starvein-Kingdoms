extends Node

const Rules := preload("res://scripts/combat/battle_rules.gd")
const DEFAULT_RULES := preload("res://resources/combat/battle_rules.tres")
const FILE := "user://teacher_settings.cfg"
var solo := true
var battle_rules: Rules = DEFAULT_RULES.duplicate(true)
# Keep the existing teacher form and the editable match preset on the same values.
var math_level: int:
	get: return battle_rules.math_level
	set(value): battle_rules.math_level = value
var ai_level: int:
	get: return battle_rules.ai_level
	set(value): battle_rules.ai_level = value
var starting_crystals: int:
	get: return battle_rules.initial_crystals
	set(value): battle_rules.initial_crystals = value
var correct_answer_reward: int:
	get: return battle_rules.correct_answer_reward
	set(value): battle_rules.correct_answer_reward = value
var spring_enabled: bool:
	get: return battle_rules.spring_enabled
	set(value): battle_rules.spring_enabled = value
var evolution_enabled: bool:
	get: return battle_rules.evolution_enabled
	set(value): battle_rules.evolution_enabled = value
var preparation_seconds: int:
	get: return roundi(battle_rules.preparation_seconds)
	set(value): battle_rules.preparation_seconds = clampi(value, 0, 120)
var castle_defense_enabled: bool:
	get: return battle_rules.castle_defense_enabled
	set(value): battle_rules.castle_defense_enabled = value
var hints_enabled := true
var voice_enabled := false


func _ready() -> void:
	load_settings()


func load_settings(path: String = FILE) -> void:
	var config := ConfigFile.new()
	if config.load(path) == OK:
		math_level = _integer(config, "math_level", DEFAULT_RULES.math_level, 2)
		ai_level = _integer(config, "ai_level", DEFAULT_RULES.ai_level, 2)
		starting_crystals = _integer(config, "starting_crystals", DEFAULT_RULES.initial_crystals, 10)
		var reward = config.get_value("teacher", "correct_answer_reward", DEFAULT_RULES.correct_answer_reward)
		correct_answer_reward = reward if reward is int and reward >= 1 and reward <= 100 else DEFAULT_RULES.correct_answer_reward
		var spring = config.get_value("teacher", "spring_enabled", DEFAULT_RULES.spring_enabled)
		spring_enabled = spring if spring is bool else DEFAULT_RULES.spring_enabled
		var evolution = config.get_value("teacher", "evolution_enabled", DEFAULT_RULES.evolution_enabled)
		evolution_enabled = evolution if evolution is bool else DEFAULT_RULES.evolution_enabled
		preparation_seconds = _integer(config, "preparation_seconds", roundi(DEFAULT_RULES.preparation_seconds), 120)
		var defense = config.get_value("teacher", "castle_defense_enabled", DEFAULT_RULES.castle_defense_enabled)
		castle_defense_enabled = defense if defense is bool else DEFAULT_RULES.castle_defense_enabled
		var hints = config.get_value("teacher", "hints_enabled", true)
		var voice = config.get_value("teacher", "voice_enabled", false)
		hints_enabled = hints if hints is bool else true
		voice_enabled = voice if voice is bool else false


func make_match_rules() -> Rules:
	return battle_rules.duplicate(true) as Rules


func _integer(config: ConfigFile, key: String, fallback: int, maximum: int) -> int:
	var value = config.get_value("teacher", key, fallback)
	return clampi(value, 0, maximum) if value is int else fallback


func save_settings(changes: Dictionary, path: String = FILE) -> Error:
	var config := ConfigFile.new()
	for key in ["math_level", "ai_level", "starting_crystals", "correct_answer_reward", "hints_enabled",
			"voice_enabled", "spring_enabled", "evolution_enabled", "preparation_seconds", "castle_defense_enabled"]:
		var value = changes.get(key, get(key))
		if key == "preparation_seconds":
			value = clampi(value, 0, 120) if value is int else roundi(DEFAULT_RULES.preparation_seconds)
		elif key == "castle_defense_enabled" and not value is bool:
			value = DEFAULT_RULES.castle_defense_enabled
		config.set_value("teacher", key, value)
	var error := config.save(path)
	if error == OK:
		for key in config.get_section_keys("teacher"):
			set(key, config.get_value("teacher", key))
	return error
