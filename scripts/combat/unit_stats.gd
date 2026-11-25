extends Resource
## One kingdom-neutral roster entry. Target layers are shared by direct and splash hits.

enum Kind { KNIGHT, ARCHER, MAGE, SWORDSMAN, PRIEST, GOLEM }
enum Role { MELEE, GUARD, RANGED, HEALER, SIEGE }
enum Damage { PHYSICAL, MAGIC }
enum ExperienceClass { ORDINARY, HEAVY }
const Rules := preload("res://scripts/combat/battle_rules.gd")
const GROUND := 1
const AIR := 2

@export var id: StringName
@export var display_name: String
@export var role: Role = Role.MELEE
@export var damage_type: Damage = Damage.PHYSICAL
@export_flags("Ground", "Air") var layer: int = GROUND
@export_flags("Ground", "Air") var target_mask: int = GROUND
@export_range(1, 500) var max_hp: int = 50
@export_range(0, 100) var damage: int = 10
@export_range(0, 1) var physical_reduction: float = 0.0
@export_range(36, 500) var reach: float = 50.0
@export_range(10, 500) var speed: float = 100.0
@export_range(0.1, 10.0) var interval: float = 1.0
@export_range(1, 10) var cost: int = 2
@export_range(0.1, 120.0, 0.1) var summon_cooldown: float = 5.0
@export var minimum_age: Rules.Age = Rules.Age.KNIGHT
@export var experience_class: ExperienceClass = ExperienceClass.ORDINARY
## -1 uses the class value in the battle rules.
@export_range(-1, 100) var defeat_experience := -1
@export_range(0, 200) var splash: float = 0.0
@export_range(0, 100) var heal_amount: int = 0
@export_range(0, 5) var castle_multiplier: float = 1.0
## Desired minimum distance to an approaching foe, and space behind a friendly guard.
@export_range(0, 300) var retreat_range: float = 0.0
@export_range(0, 200) var escort_gap: float = 0.0


func can_target(other_layer: int) -> bool:
	return (target_mask & other_layer) != 0


func damage_against(physical_resistance: float) -> float:
	if damage_type == Damage.PHYSICAL:
		return damage * (1.0 - physical_resistance)
	return damage
