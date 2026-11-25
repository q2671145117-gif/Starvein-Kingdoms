extends Resource
## Per-match teacher settings. Unit resources supply the baseline cooldowns.

enum AssistPreset { BEGINNER, STANDARD, CHALLENGE }

@export_range(1, 10) var crystal_limit: int = 10
const INCOME_OPTIONS := [1, 2, 3, 5]

@export_range(0, 10) var initial_crystals: int = 4
@export_range(1, 100) var correct_answer_reward: int = 3
@export_range(0, 100) var retry_correct_reward: int = 1
@export_range(0, 100) var auto_crystal_reserve: int = 2
@export_range(0.0, 60.0, 0.5) var first_error_lock_seconds: float = 5.0
@export_range(1, 10000) var castle_health: int = 300
@export_range(0.1, 3.0, 0.05) var movement_scale: float = 0.8
@export_range(0.1, 5.0, 0.05) var attack_interval_scale: float = 1.25
@export_range(0.0, 120.0, 0.5) var preparation_seconds: float = 15.0
@export_range(1, 120) var army_limit: int = 60
@export var assist_preset: AssistPreset = AssistPreset.STANDARD
@export var standard_auto_default := false
@export var challenge_auto_default := false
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

@export_group("Starwell")
@export var spring_enabled := true
@export_range(24.0, 360.0, 1.0) var spring_radius := 190.0
@export_range(0.1, 120.0, 0.1) var spring_capture_seconds := 3.0
@export_range(0.1, 600.0, 0.1) var spring_income_seconds := 15.0
@export_range(1, 100) var spring_income := 1


func auto_default() -> bool:
	match assist_preset:
		AssistPreset.BEGINNER: return true
		AssistPreset.CHALLENGE: return challenge_auto_default
		_: return standard_auto_default
