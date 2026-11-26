extends Resource
## One kingdom-neutral roster entry. Target layers are shared by direct and splash hits.

enum Kind { KNIGHT, ARCHER, MAGE, SWORDSMAN, PRIEST, GOLEM, SPEARMAN, LIGHT_CAVALRY, CROSSBOWMAN, CATAPULT, CAPTAIN, SHARPSHOOTER }
enum Role { MELEE, GUARD, RANGED, HEALER, SIEGE }
enum Tag { LARGE = 1, CAVALRY = 2, HEAVY_ARMOR = 4, SIEGE = 8, HERO = 16 }
enum Damage { PHYSICAL, MAGIC }
enum ExperienceClass { ORDINARY, HEAVY }
const Rules := preload("res://scripts/combat/battle_rules.gd")
const GROUND := 1
const AIR := 2

@export var id: StringName
@export var display_name: String
@export var role: Role = Role.MELEE
@export_flags("Large", "Cavalry", "Heavy armor", "Siege", "Hero") var tags := 0
@export var damage_type: Damage = Damage.PHYSICAL
@export_flags("Ground", "Air") var layer: int = GROUND
@export_flags("Ground", "Air") var target_mask: int = GROUND
@export_range(1, 500) var max_hp: int = 50
@export_range(0, 100) var damage: int = 10
@export_range(0, 1) var physical_reduction: float = 0.0
@export_range(36, 500) var reach: float = 50.0
@export_range(10, 500) var speed: float = 100.0
@export_range(0.1, 10.0) var interval: float = 1.0
@export_range(1, 120) var population_cost := 1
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

@export_group("Conditional attacks")
@export_flags("Large", "Cavalry", "Heavy armor", "Siege", "Hero") var counter_tags := 0
@export_range(1.0, 5.0) var counter_multiplier := 1.0
@export_range(0.0, 1.0) var armor_penetration := 0.0
@export_range(0.0, 600.0) var charge_distance := 0.0
@export_range(1.0, 5.0) var charge_multiplier := 1.0
@export_range(0.0, 60.0) var charge_cooldown := 0.0

@export_group("Allied physical protection")
@export_range(0.0, 500.0) var aura_radius := 0.0
@export_range(0.0, 1.0) var aura_reduction := 0.0

@export_group("Periodic piercing projectile")
@export_range(0.0, 60.0) var piercing_interval := 0.0
@export_range(0, 10) var piercing_targets := 0
@export_range(0.0, 100.0) var piercing_damage := 0.0


func can_target(other_layer: int) -> bool:
	return (target_mask & other_layer) != 0


func is_hero() -> bool:
	return (tags & Tag.HERO) != 0


func damage_multiplier_against(target_tags: int) -> float:
	return counter_multiplier if (target_tags & counter_tags) != 0 else 1.0
