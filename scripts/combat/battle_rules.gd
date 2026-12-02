extends Resource
## Per-match teacher settings. Unit resources supply the baseline cooldowns.

enum AssistPreset { BEGINNER, STANDARD, CHALLENGE, PRESCHOOL }
enum Age { KNIGHT, MAGIC, LEGENDARY }
enum CombatTextMode { OFF, SIMPLE, FULL }

const INITIAL_CRYSTALS := 4
const CRYSTAL_LIMIT := 10
const PASSIVE_CRYSTAL_SECONDS := 10.0
const FIRST_ANSWER_CRYSTALS := 2
const FIRST_ANSWER_EXPERIENCE := 10
const RETRY_ANSWER_CRYSTALS := 1
const RETRY_ANSWER_EXPERIENCE := 5
const HERO_PROGRESS_LIMIT := 6
const DEFAULT_COLLECTION_SECONDS := 5.0
const MIN_COLLECTION_SECONDS := 1.0
const MAX_COLLECTION_SECONDS := 120.0
const DEFAULT_ERROR_LOCK := 5.0
const MAX_ERROR_LOCK := 60.0
const DEFAULT_ANSWER_REVEAL := 1.2
const MIN_ANSWER_REVEAL := 0.2
const MAX_ANSWER_REVEAL := 5.0

@export_range(1.0, 120.0, 0.1) var collection_seconds: float = DEFAULT_COLLECTION_SECONDS:
	set(value): collection_seconds = safe_duration(value, DEFAULT_COLLECTION_SECONDS, MIN_COLLECTION_SECONDS, MAX_COLLECTION_SECONDS)
@export_range(0.0, 60.0, 0.1) var first_error_lock_seconds: float = DEFAULT_ERROR_LOCK:
	set(value): first_error_lock_seconds = safe_duration(value, DEFAULT_ERROR_LOCK, 0.0, MAX_ERROR_LOCK)
@export_range(0.2, 5.0, 0.1) var answer_reveal_seconds: float = DEFAULT_ANSWER_REVEAL:
	set(value): answer_reveal_seconds = safe_duration(value, DEFAULT_ANSWER_REVEAL, MIN_ANSWER_REVEAL, MAX_ANSWER_REVEAL)
@export_range(1, 10000) var castle_health: int = 300
@export_range(0.1, 3.0, 0.05) var movement_scale: float = 0.8
@export_range(0.1, 5.0, 0.05) var attack_interval_scale: float = 1.25
@export_range(0.0, 120.0, 1.0) var preparation_seconds: float = 30.0
@export_range(1, 120) var army_limit: int = 30
@export var assist_preset: AssistPreset = AssistPreset.STANDARD
@export var beginner_auto_default := true
@export var standard_auto_default := false
@export var challenge_auto_default := false
@export var preschool_auto_default := true
@export var guide_enabled := false
@export var show_teaching_stats := false
@export var combat_text_mode := CombatTextMode.SIMPLE
@export var reminders_enabled := true
@export_range(0, 2) var math_level: int = 1
@export_range(0, 2) var ai_level: int = 1
@export_range(0.0, 120.0, 0.5) var ai_easy_recruit_delay: float = 20.0
## Zero follows the class's weighted defaults. Stored bits keep their legacy IDs.
@export_flags("Add result:1", "Subtract result:2", "Add first:4", "Add second:8", "Subtract second:16", "Subtract first:32",
	"Count:64", "Match number:128", "Compare numbers:256", "Sequence:512", "Combine objects:1024", "Number to group:2048",
	"Match shape:4096", "Pattern:8192", "Remove objects:32768", "Part and whole:65536", "Neighbors:131072",
	"Extended arithmetic to 20:524288") var question_forms: int = 0
@export var summon_cooldown_overrides: Dictionary = {}
## Reserve roster entries by resource id for later unlock mechanics.
@export var locked_unit_ids: Array[StringName] = []

@export_range(0.0, 0.95, 0.01) var physical_reduction_cap := 0.65

@export_group("Castle archers")
@export var castle_defense_enabled := true
## Damage for Knight, Magic and Legendary ages. The latter two use magic arrows.
@export var castle_arrow_damage := Vector3i(5, 6, 7)
@export_range(0.1, 20.0) var castle_arrow_interval := 1.5
@export_range(40.0, 600.0) var castle_arrow_range := 250.0

@export_group("Kingdom progression")
@export var evolution_enabled := true
## An absent entry inherits the existing army limit; modifiable per era without touching units.
@export var population_limits_by_age: Dictionary[int, int] = {}
## Preferred ordinary replacement when an age makes the previous card unavailable.
@export var auto_successors: Dictionary[StringName, StringName] = {
	&"swordsman": &"golem", &"knight": &"golem", &"spearman": &"golem",
	&"light_cavalry": &"golem", &"archer": &"mage", &"crossbowman": &"mage", &"catapult": &"golem",
	&"magic_swordsman": &"templar", &"golem": &"frost_giant", &"mage": &"thunder_giant",
	&"frost_mage": &"sky_warrior", &"griffin": &"wyvern", &"fire_spirit": &"phoenix",
	&"priest": &"sky_warrior",
}
@export_range(0, 100) var ordinary_summon_experience := 1
@export_range(0, 100) var hero_summon_experience := 3
@export_range(0, 100) var hero_defeat_experience := 5
@export_range(0, 100) var ordinary_defeat_experience := 1
@export_range(0, 100) var heavy_defeat_experience := 2
@export_range(1, 10000) var magic_experience := 70
@export_range(2, 10000) var legendary_experience := 150
## Components are easy, normal and hard, respectively.
@export var ai_study_seconds := Vector3(14.0, 10.0, 7.0)


func experience_for_age(age: Age) -> int:
	match age:
		Age.MAGIC: return maxi(1, magic_experience)
		Age.LEGENDARY: return maxi(experience_for_age(Age.MAGIC) + 1, legendary_experience)
		_: return 0


func auto_default() -> bool:
	return get(auto_default_property(assist_preset))


static func auto_default_property(preset: int) -> StringName:
	match preset:
		AssistPreset.BEGINNER: return &"beginner_auto_default"
		AssistPreset.CHALLENGE: return &"challenge_auto_default"
		AssistPreset.PRESCHOOL: return &"preschool_auto_default"
		_: return &"standard_auto_default"


func is_preschool() -> bool:
	return assist_preset == AssistPreset.PRESCHOOL


static func safe_duration(value: Variant, fallback: float, lower: float, upper: float) -> float:
	if not (value is float or value is int) or not is_finite(float(value)):
		return fallback
	return clampf(float(value), lower, upper)
