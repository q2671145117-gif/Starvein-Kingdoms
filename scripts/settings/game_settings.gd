extends Node

const Rules := preload("res://scripts/combat/battle_rules.gd")
const Bank := preload("res://scripts/math/question_bank.gd")
const DEFAULT_RULES := preload("res://resources/combat/battle_rules.tres")
const FILE := "user://teacher_settings.cfg"
const AUDIO_SECTION := "audio"
const DEFAULT_AUDIO_VOLUMES := {&"Master": 0.80, &"BGM": 0.35, &"Combat": 0.30, &"UI": 0.65, &"Voice": 0.70}
const PROFILES := {Rules.AssistPreset.STANDARD: "teacher", Rules.AssistPreset.PRESCHOOL: "preschool"}
const RULE_FIELDS := {
	"math_level": "math_level", "question_forms": "question_forms", "ai_level": "ai_level", "army_limit": "army_limit",
	"evolution_enabled": "evolution_enabled", "preparation_seconds": "preparation_seconds",
	"castle_defense_enabled": "castle_defense_enabled", "guide_enabled": "guide_enabled",
	"combat_text_mode": "combat_text_mode", "show_teaching_stats": "show_teaching_stats", "first_error_lock_seconds": "first_error_lock_seconds",
	"answer_reveal_seconds": "answer_reveal_seconds", "collection_seconds": "collection_seconds",
}
var solo := true
var battle_rules: Rules = DEFAULT_RULES.duplicate(true)
# Keep the existing teacher form and the editable match preset on the same values.
var math_level: int:
	get: return battle_rules.math_level
	set(value):
		if value != battle_rules.math_level:
			battle_rules.math_level = value
			battle_rules.question_forms = 0
var ai_level: int:
	get: return battle_rules.ai_level
	set(value): battle_rules.ai_level = value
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
var _audio := default_audio_preferences()
var _saved_profiles: Dictionary = {}
var _regular_preset: int = Rules.AssistPreset.STANDARD


func _ready() -> void:
	load_settings()


func load_settings(path: String = FILE) -> void:
	var config := ConfigFile.new()
	var load_error := config.load(path)
	var saved_audio := default_audio_preferences()
	if load_error == OK:
		for bus: StringName in DEFAULT_AUDIO_VOLUMES:
			var key := String(bus).to_lower()
			saved_audio.volumes[bus] = config.get_value(AUDIO_SECTION, key + "_volume", saved_audio.volumes[bus])
			saved_audio.mutes[bus] = config.get_value(AUDIO_SECTION, key + "_muted", false)
	_audio = _validated_audio(saved_audio)
	preview_audio_preferences(_audio)
	if load_error != OK:
		return
	var regular := _current_regular_preset()
	var selected := _read_preset(config.get_value("teacher", "assist_preset", regular), regular)
	if selected == Rules.AssistPreset.PRESCHOOL:
		var previous := _read_preset(config.get_value("teacher", "regular_assist_preset", regular), regular)
		_regular_preset = regular if previous == Rules.AssistPreset.PRESCHOOL else previous
	else:
		_regular_preset = selected
	for preset: int in PROFILES:
		var values := default_profile_values(preset)
		if preset == Rules.AssistPreset.STANDARD:
			values.auto_summon_default = battle_rules.get(Rules.auto_default_property(_regular_preset))
		for key: String in values:
			values[key] = _validate(key, config.get_value(PROFILES[preset], key, values[key]), values[key])
		values.question_forms &= Bank.available_mask(values.math_level)
		_saved_profiles[preset] = values
	_apply_profile(selected, _saved_profiles[_profile_slot(selected)])


func default_audio_preferences() -> Dictionary:
	var mutes := {}
	for bus: StringName in DEFAULT_AUDIO_VOLUMES:
		mutes[bus] = false
	return {"volumes": DEFAULT_AUDIO_VOLUMES.duplicate(), "mutes": mutes}


func audio_preferences() -> Dictionary:
	return _audio.duplicate(true)


func preview_audio_preferences(preferences: Dictionary) -> void:
	if not is_inside_tree():
		return
	var manager := get_node_or_null("/root/AudioManager")
	if manager:
		manager.apply_settings(preferences.volumes, preferences.mutes)


func _validated_audio(candidate: Dictionary) -> Dictionary:
	var values := default_audio_preferences()
	var volumes: Dictionary = candidate.volumes
	var mutes: Dictionary = candidate.mutes
	for bus: StringName in DEFAULT_AUDIO_VOLUMES:
		var gain: Variant = volumes.get(bus)
		if (gain is float or gain is int) and is_finite(float(gain)):
			values.volumes[bus] = clampf(float(gain), 0.0, 1.0)
		var muted: Variant = mutes.get(bus)
		if muted is bool:
			values.mutes[bus] = muted
	return values


func make_match_rules() -> Rules:
	return battle_rules.duplicate(true) as Rules


func default_profile_values(preset: int) -> Dictionary:
	var values := _values_from_rules(DEFAULT_RULES, true, false)
	if preset == Rules.AssistPreset.PRESCHOOL:
		values.auto_summon_default = DEFAULT_RULES.preschool_auto_default
		values.guide_enabled = true
	else:
		values.auto_summon_default = DEFAULT_RULES.get(Rules.auto_default_property(_current_regular_preset()))
	return values


func profile_values(preset: int) -> Dictionary:
	if preset == _profile_slot(battle_rules.assist_preset):
		return _values_from_rules(battle_rules, hints_enabled, voice_enabled)
	var saved: Dictionary = _saved_profiles.get(preset, default_profile_values(preset))
	return saved.duplicate()


func _values_from_rules(rules: Rules, hints: bool, voice: bool) -> Dictionary:
	var values := {"hints_enabled": hints, "voice_enabled": voice, "auto_summon_default": rules.auto_default()}
	for key: String in RULE_FIELDS:
		values[key] = rules.get(RULE_FIELDS[key])
	values.preparation_seconds = roundi(values.preparation_seconds)
	return values


func _read_preset(value: Variant, fallback: int) -> int:
	return value if value is int and value in Rules.AssistPreset.values() else fallback


func _profile_slot(preset: int) -> int:
	return Rules.AssistPreset.PRESCHOOL if preset == Rules.AssistPreset.PRESCHOOL else Rules.AssistPreset.STANDARD


func _current_regular_preset() -> int:
	return _regular_preset if battle_rules.is_preschool() else battle_rules.assist_preset


func _apply_profile(preset: int, values: Dictionary) -> void:
	battle_rules.assist_preset = preset as Rules.AssistPreset
	for key: String in RULE_FIELDS:
		battle_rules.set(RULE_FIELDS[key], values[key])
	battle_rules.set(Rules.auto_default_property(preset), values.auto_summon_default)
	hints_enabled = values.hints_enabled
	voice_enabled = values.voice_enabled


func _validate(key: String, value: Variant, fallback: Variant) -> Variant:
	match key:
		"first_error_lock_seconds":
			return Rules.safe_duration(value, fallback, 0.0, Rules.MAX_ERROR_LOCK)
		"collection_seconds":
			return Rules.safe_duration(value, fallback, Rules.MIN_COLLECTION_SECONDS, Rules.MAX_COLLECTION_SECONDS)
		"answer_reveal_seconds":
			return Rules.safe_duration(value, fallback, Rules.MIN_ANSWER_REVEAL, Rules.MAX_ANSWER_REVEAL)
		"combat_text_mode": return value if value is int and value in Rules.CombatTextMode.values() else fallback
		"math_level", "ai_level": return clampi(value, 0, 2) if value is int else fallback
		"question_forms": return value if value is int and value >= 0 else fallback
		"army_limit": return clampi(value, 1, 120) if value is int else fallback
		"preparation_seconds": return clampi(value, 0, 120) if value is int else fallback
		_: return value if value is bool else fallback


func save_settings(changes: Dictionary, path: String = FILE) -> Error:
	var preset := _read_preset(changes.get("assist_preset", battle_rules.assist_preset), battle_rules.assist_preset)
	return save_profiles(preset, {_profile_slot(preset): changes}, path)


## Only saving commits the drafts. The standard profile keeps the legacy section name.
func save_profiles(selected: int, changes: Dictionary, path: String = FILE, audio: Dictionary = {}) -> Error:
	var slot := _profile_slot(selected)
	var regular := _current_regular_preset()
	if selected in [Rules.AssistPreset.BEGINNER, Rules.AssistPreset.CHALLENGE]:
		regular = selected
	var preset := Rules.AssistPreset.PRESCHOOL if slot == Rules.AssistPreset.PRESCHOOL else regular
	var config := ConfigFile.new()
	var load_error := config.load(path)
	if load_error != OK and load_error != ERR_FILE_NOT_FOUND:
		return load_error
	var profiles := {}
	for mode: int in PROFILES:
		var current := profile_values(mode)
		var updates: Dictionary = changes.get(mode, {})
		if updates.has("math_level") and current.math_level != updates.math_level:
			current.question_forms = 0
		current.merge(updates, true)
		var defaults := default_profile_values(mode)
		var values := {}
		for key: String in defaults:
			values[key] = _validate(key, current[key], defaults[key])
		values.question_forms &= Bank.available_mask(values.math_level)
		for key: String in values:
			config.set_value(PROFILES[mode], key, values[key])
		# Remove settings retired by the economy and battlefield revisions on the next save.
		for retired_key in ["spring_enabled", "starting_crystals", "correct_answer_reward"]:
			if config.has_section_key(PROFILES[mode], retired_key):
				config.erase_section_key(PROFILES[mode], retired_key)
		profiles[mode] = values
	config.set_value("teacher", "assist_preset", preset)
	config.set_value("teacher", "regular_assist_preset", regular)
	var preferences := _audio if audio.is_empty() else _validated_audio(audio)
	for bus: StringName in DEFAULT_AUDIO_VOLUMES:
		var key := String(bus).to_lower()
		config.set_value(AUDIO_SECTION, key + "_volume", preferences.volumes[bus])
		config.set_value(AUDIO_SECTION, key + "_muted", preferences.mutes[bus])
	var error := config.save(path)
	if error == OK:
		_saved_profiles = profiles
		_regular_preset = regular
		_apply_profile(preset, profiles[slot])
		_audio = preferences
		preview_audio_preferences(_audio)
	return error
