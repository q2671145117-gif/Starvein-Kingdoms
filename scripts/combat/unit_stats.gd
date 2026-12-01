class_name StarveinUnitStats
extends Resource
## One kingdom-neutral roster entry. Target layers are shared by direct and splash hits.

enum Kind { KNIGHT, ARCHER, MAGE, SWORDSMAN, PRIEST, GOLEM, SPEARMAN, LIGHT_CAVALRY, CROSSBOWMAN, CATAPULT, CAPTAIN, SHARPSHOOTER,
	MAGIC_SWORDSMAN, FROST_MAGE, GRIFFIN, FIRE_SPIRIT, ARCHMAGE, ELF_QUEEN,
	TEMPLAR, FROST_GIANT, WYVERN, SKY_WARRIOR, THUNDER_GIANT, PHOENIX, STAR_CANNON, DRAGON_KING, STAR_QUEEN,
	WUJI_SWORD_IMMORTAL }
enum Role { MELEE, GUARD, RANGED, HEALER, SIEGE }
enum Tag { LARGE = 1, CAVALRY = 2, HEAVY_ARMOR = 4, SIEGE = 8, HERO = 16 }
enum Damage { PHYSICAL, MAGIC }
enum ExperienceClass { ORDINARY, HEAVY }
const Rules := preload("res://scripts/combat/battle_rules.gd")
const AttackTiming := preload("res://scripts/combat/attack_timing.gd")
const GROUND := 1
const AIR := 2

@export var id: StringName
@export var display_name: String
## Draft entries can appear in the roster without exposing unapproved combat defaults.
@export var recruitable := true
## Fixed seat among ordinary troops of this era on the summon bench.
@export_range(0, 8) var display_order := 0
@export var role: Role = Role.MELEE
@export_flags("Large", "Cavalry", "Heavy armor", "Siege", "Hero") var tags := 0
@export var damage_type: Damage = Damage.PHYSICAL
@export_flags("Ground", "Air") var layer: int = GROUND
@export_flags("Ground", "Air") var target_mask: int = GROUND
@export_range(1, 500) var max_hp: int = 50
@export_range(0, 100) var damage: int = 10
@export_range(0, 1) var physical_reduction: float = 0.0
## Zero keeps the original battlefield-wide search.
@export_range(0, 1500) var acquisition_radius := 0.0
@export_range(36, 500) var reach: float = 50.0
@export_range(10, 500) var speed: float = 100.0
@export_range(0.1, 10.0) var interval: float = 1.0
## Empty profiles resolve a normal attack immediately when ready.
@export var attack_timing: AttackTiming
## Static, reusable skill definitions applied once when the roster is built.
@export var abilities: Array[StarveinAbilityDefinition] = []
@export_range(1, 120) var population_cost := 1
@export_range(0, 10) var cost: int = 2
@export_range(0.1, 120.0, 0.1) var summon_cooldown: float = 5.0
@export var minimum_age: Rules.Age = Rules.Age.KNIGHT
@export var experience_class: ExperienceClass = ExperienceClass.ORDINARY
## -1 uses the class value in the battle rules.
@export_range(-1, 100) var defeat_experience := -1
@export_storage var splash: float = 0.0
@export_storage var heal_amount: int = 0
@export_range(0, 5) var castle_multiplier: float = 1.0
## Desired minimum distance to an approaching foe, and space behind a friendly guard.
@export_range(0, 300) var retreat_range: float = 0.0
@export_range(0, 200) var escort_gap: float = 0.0

@export_group("Conditional attacks")
@export_flags("Large", "Cavalry", "Heavy armor", "Siege", "Hero") var counter_tags := 0
@export_range(1.0, 5.0) var counter_multiplier := 1.0
@export_range(0.0, 1.0) var armor_penetration := 0.0
@export_storage var charge_distance := 0.0
@export_storage var charge_multiplier := 1.0
@export_storage var charge_cooldown := 0.0

@export_group("Royal protection and judgment")
@export_storage var aura_radius := 0.0
@export_storage var aura_reduction := 0.0
@export_storage var judgment_cooldown := 0.0
@export_storage var judgment_radius := 0.0
@export_storage var judgment_limit := 0
@export_storage var judgment_damage := 0.0

@export_group("Periodic piercing projectile")
@export_storage var piercing_interval := 0.0
@export_storage var piercing_targets := 0
@export_storage var piercing_damage := 0.0

@export_group("Magic secondary hits")
## Zero enables secondary damage on each hit; a positive count charges a cleave.
@export_storage var cleave_after := 0
@export_storage var secondary_radius := 0.0
@export_storage var secondary_damage := 0.0
@export_storage var secondary_limit := 0

@export_group("Frost and burn")
@export_storage var frost_duration := 0.0
@export_storage var frost_speed_factor := 1.0
@export_storage var frost_interval_factor := 1.0
## A newly attached burn can trigger independently of secondary hits. Legacy flat
## burn-only resources retain their original dispatch gate.
@export_storage var independent_burn := false
@export_storage var burn_duration := 0.0
@export_storage var burn_interval := 1.0
@export_storage var burn_damage := 0.0

@export_group("Arcane storm and barrier")
@export_storage var storm_cooldown := 0.0
@export_storage var storm_radius := 0.0
@export_storage var storm_damage := 0.0
@export_storage var storm_min_targets := 0
@export_storage var storm_limit := 0
@export_storage var barrier_cooldown := 0.0
@export_storage var barrier_duration := 0.0
@export_storage var barrier_hp := 0.0
@export_storage var barrier_threshold := 0.0

@export_group("Blessing and ward")
@export_range(0.0, 500.0) var support_radius := 0.0
@export_range(0, 20) var support_min_allies := 0
@export_range(0, 20) var support_limit := 0
## A negative count preserves the original Magic-age cooldown-only blessing.
@export_storage var blessing_charges: int = -1
@export_storage var blessing_cooldown := 0.0
@export_storage var blessing_heal := 0.0
@export_storage var blessing_limit := 0
@export_storage var blessing_threshold := 0.0
@export_storage var ward_cooldown := 0.0
@export_storage var ward_duration := 0.0
@export_storage var ward_reduction := 0.0
@export_storage var dome_cooldown := 0.0
@export_storage var dome_shield := 0.0
@export_storage var dome_duration := 0.0

@export_group("Legendary targeting and skills")
@export_range(0.0, 500.0) var backline_priority_radius := 0.0
@export_range(0.0, 500.0) var siege_guard_radius := 0.0
@export var prefer_air := false
@export_range(1.0, 3.0) var air_multiplier := 1.0
@export_storage var chain_cooldown := 0.0
@export_storage var chain_radius := 0.0
## One damage value for each subsequent hop, in order.
@export_storage var chain_damage := PackedFloat32Array()
@export_storage var rebirth_ratio := 0.0
@export_storage var siege_charge_cooldown := 0.0
@export_storage var siege_charge_damage := 0.0
@export_storage var breath_cooldown := 0.0
@export_storage var breath_radius := 0.0
@export_storage var breath_half_angle := 0.0
@export_storage var breath_limit := 0
@export_storage var breath_damage := 0.0
@export_storage var blessing_shield := 0.0
@export_storage var blessing_shield_duration := 0.0

@export_group("Flying sword abilities")
@export_storage var sword_speed := 0.0
@export_storage var intent_limit := 0
@export_storage var volley_waves := 0
@export_storage var volley_per_wave := 0
@export_storage var volley_target_limit := 0
@export_storage var volley_radius := 0.0
@export_storage var volley_duration := 0.0
@export_storage var volley_damage := 0.0
@export_storage var volley_cooldown := 0.0
@export_storage var sword_shield_threshold := 0.0
@export_storage var sword_shield_ratio := 0.0
@export_storage var sword_shield_duration := 0.0


func ability_errors() -> PackedStringArray:
	var errors := PackedStringArray()
	var seen := {}
	var owners := {}
	var prefix := "%s (%s)" % [id, resource_path]
	for definition in abilities:
		if definition == null:
			errors.append("%s: empty ability slot" % prefix)
			continue
		var key := definition.ability_id()
		if key == &"" or seen.has(key):
			errors.append("%s: missing or duplicate ability id '%s'" % [prefix, key])
		seen[key] = true
		for field in definition.parameters():
			if owners.has(field.name):
				errors.append("%s: %s and %s both define %s" % [prefix, owners[field.name], key, field.name])
			owners[field.name] = key
		for error in definition.configuration_errors(self):
			errors.append("%s/%s: %s" % [prefix, key, error])
	return errors


## The roster, AI, renderer and legacy callers all read the same effective parameters.
## No mutable combat state or changes to the authored Resource are involved.
func resolved_profile() -> StarveinUnitStats:
	if abilities.is_empty():
		return self
	var profile := duplicate(false) as StarveinUnitStats
	profile.abilities = []
	var errors := ability_errors()
	if not errors.is_empty():
		push_error("\n".join(errors))
		return profile
	for definition in abilities:
		definition.apply_to(profile)
	return profile


func can_target(other_layer: int) -> bool:
	return (target_mask & other_layer) != 0


func is_hero() -> bool:
	return (tags & Tag.HERO) != 0


func damage_multiplier_against(target_tags: int) -> float:
	return counter_multiplier if (target_tags & counter_tags) != 0 else 1.0
