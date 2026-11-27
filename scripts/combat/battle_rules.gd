extends Resource
## Per-match teacher settings. Unit resources supply the baseline cooldowns.

enum AssistPreset { BEGINNER, STANDARD, CHALLENGE, PRESCHOOL }
enum Age { KNIGHT, MAGIC, LEGENDARY }

@export_range(1, 10) var crystal_limit: int = 10
const INCOME_OPTIONS := [1, 2, 3, 5]
const DEFAULT_ERROR_LOCK := 5.0
const MAX_ERROR_LOCK := 60.0
const DEFAULT_ANSWER_REVEAL := 1.2
const MIN_ANSWER_REVEAL := 0.2
const MAX_ANSWER_REVEAL := 5.0

@export_range(0, 10) var initial_crystals: int = 4
@export_range(1, 100) var correct_answer_reward: int = 1
@export_range(0, 100) var retry_correct_reward: int = 1
@export_range(0, 100) var auto_crystal_reserve: int = 2
@export_range(0.0, 60.0, 0.1) var first_error_lock_seconds: float = DEFAULT_ERROR_LOCK:
	set(value): first_error_lock_seconds = safe_duration(value, DEFAULT_ERROR_LOCK, 0.0, MAX_ERROR_LOCK)
@export_range(0.2, 5.0, 0.1) var answer_reveal_seconds: float = DEFAULT_ANSWER_REVEAL:
	set(value): answer_reveal_seconds = safe_duration(value, DEFAULT_ANSWER_REVEAL, MIN_ANSWER_REVEAL, MAX_ANSWER_REVEAL)
@export_range(1, 10000) var castle_health: int = 300
@export_range(0.1, 3.0, 0.05) var movement_scale: float = 0.8
@export_range(0.1, 5.0, 0.05) var attack_interval_scale: float = 1.25
@export_range(0.0, 120.0, 1.0) var preparation_seconds: float = 30.0
@export_range(1, 120) var army_limit: int = 60
@export var assist_preset: AssistPreset = AssistPreset.STANDARD
@export var beginner_auto_default := true
@export var standard_auto_default := false
@export var challenge_auto_default := false
@export var preschool_auto_default := true
@export var guide_enabled := false
@export var show_teaching_stats := false
@export var reminders_enabled := true
@export_range(0, 2) var math_level: int = 1
@export_range(0, 2) var ai_level: int = 1
@export var ai_income_seconds: Vector3 = Vector3(12.0, 6.0, 4.0)
@export_range(0.0, 120.0, 0.5) var ai_easy_recruit_delay: float = 20.0
@export_flags("Add result", "Subtract result", "Add first", "Add second", "Subtract second", "Subtract first",
	"Count", "Match", "Compare", "Sequence", "Combine") var question_forms: int = 0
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
@export_range(0, 100) var correct_answer_experience := 3
@export_range(0, 100) var retry_correct_experience := 1
@export_range(1, 100) var learning_bonus_questions := 5
@export_range(0, 100) var learning_bonus_experience := 5
@export_range(0, 100) var ordinary_summon_experience := 1
@export_range(0, 100) var hero_summon_experience := 3
@export_range(0, 100) var hero_defeat_experience := 5
@export_range(0.1, 600.0) var growth_interval := 10.0
@export_range(0, 100) var growth_experience := 2
@export_range(0, 100) var ordinary_defeat_experience := 1
@export_range(0, 100) var heavy_defeat_experience := 2
@export_range(1, 10000) var magic_experience := 50
@export_range(2, 10000) var legendary_experience := 150
## Components are easy, normal and hard, respectively.
@export var ai_study_seconds := Vector3(14.0, 10.0, 7.0)
@export var ai_study_experience := Vector3i(1, 2, 2)

@export_group("Starwell")
@export var spring_enabled := true
@export_range(24.0, 360.0, 1.0) var spring_radius := 190.0
@export_range(0.1, 120.0, 0.1) var spring_capture_seconds := 3.0
@export_range(0.1, 600.0, 0.1) var spring_income_seconds := 10.0
@export_range(0, 100) var spring_income := 1
@export_range(0, 100) var spring_income_experience := 3
@export_range(0, 100) var spring_first_capture_experience := 5
@export_range(0, 100) var spring_recapture_experience := 2
@export_range(0.0, 600.0) var spring_recapture_cooldown := 30.0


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
