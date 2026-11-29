extends RefCounted
## All clocks run on battle time. The simulation pays for each chosen recruit.

const Stats := preload("res://scripts/combat/unit_stats.gd")
const Kind := Stats.Kind
# A full cycle contains both heroes. A planned costly recruit can wait while income accrues.
const LINEUPS := [
	[Kind.SWORDSMAN, Kind.ARCHER, Kind.KNIGHT, Kind.SPEARMAN, Kind.MAGE, Kind.LIGHT_CAVALRY,
		Kind.CROSSBOWMAN, Kind.CATAPULT, Kind.PRIEST, Kind.CAPTAIN, Kind.GOLEM, Kind.SHARPSHOOTER],
	[Kind.KNIGHT, Kind.ARCHER, Kind.LIGHT_CAVALRY, Kind.CATAPULT, Kind.CAPTAIN, Kind.SPEARMAN,
		Kind.MAGE, Kind.CROSSBOWMAN, Kind.PRIEST, Kind.GOLEM, Kind.SHARPSHOOTER, Kind.SWORDSMAN],
	[Kind.KNIGHT, Kind.CROSSBOWMAN, Kind.LIGHT_CAVALRY, Kind.SHARPSHOOTER, Kind.MAGE, Kind.SPEARMAN,
		Kind.CATAPULT, Kind.PRIEST, Kind.GOLEM, Kind.CAPTAIN, Kind.ARCHER, Kind.SWORDSMAN],
]
const DECISION_SECONDS := [11.0, 8.0, 5.5]
const FIELD_LIMIT := [3, 5, 7]

var level: int
var income_interval: float
var _recruit_delay: float
var _income_clock := 0.0
var _study_clock := 0.0
var _decision_clock := 0.0
var _age := Stats.Rules.Age.KNIGHT
var _purchases := 0
var _lineup: Array[int] = []
var _catalog: Array[Stats] = []


func _init(difficulty: int, income_intervals: Vector3, reward: int, easy_delay: float) -> void:
	level = clampi(difficulty, 0, 2)
	_lineup.assign(LINEUPS[level])
	# Match part of the teacher's income change. Easy never speeds up above its base rate.
	var income_scale := lerpf(1.0, reward / 3.0, 0.5)
	if level == 0:
		income_scale = minf(income_scale, 1.0)
	income_interval = maxf(1.0, income_intervals[level] / income_scale)
	_recruit_delay = maxf(0.0, easy_delay) if level == 0 else 0.0


## Keep the difficulty's opening order, and include every recruitable unit of the active age.
func set_era(age: int, catalog: Array[Stats]) -> void:
	_age = age
	_catalog = catalog
	_lineup.clear()
	for kind: int in LINEUPS[level]:
		if catalog[kind].recruitable and catalog[kind].minimum_age == age:
			_lineup.append(kind)
	for kind in catalog.size():
		if catalog[kind].recruitable and catalog[kind].minimum_age == age and not _lineup.has(kind):
			_lineup.append(kind)
	_purchases = 0


func income_due(delta: float) -> bool:
	_income_clock += delta
	if _income_clock < income_interval:
		return false
	_income_clock -= income_interval
	return true


func study_due(delta: float, interval: float) -> bool:
	_study_clock += delta
	if _study_clock + 0.000001 < interval:
		return false
	_study_clock = maxf(0.0, _study_clock - interval)
	return true


func choose_recruit(delta: float, units: Array, available: Callable, crystals: int = 2147483647) -> int:
	if _recruit_delay > 0.0:
		_recruit_delay = maxf(0.0, _recruit_delay - delta)
		if _recruit_delay > 0.000001:
			return -1
		_recruit_delay = 0.0
		_decision_clock = DECISION_SECONDS[level]
	else:
		_decision_clock += delta
	if _decision_clock < DECISION_SECONDS[level]:
		return -1
	_decision_clock -= DECISION_SECONDS[level]
	var allies := 0
	var fielded := {}
	var cavalry := 0
	var armor := 0
	var enemies := 0
	var airborne := false
	var has_air_cover := false
	var wounded := 0
	var frontline := false
	var fast_charge := false
	var enemy_air_cover := false
	var pushing := false
	var foes: Array[Vector2] = []
	for unit in units:
		if unit.hp <= 0:
			continue
		if unit.side == 1:
			allies += 1
			fielded[unit.kind] = true
			pushing = pushing or unit.position.x < 960.0
			frontline = frontline or unit.stats.role in [Stats.Role.GUARD, Stats.Role.MELEE] or unit.kind == Kind.GOLEM
			has_air_cover = has_air_cover or (unit.stats.damage > 0 and unit.stats.can_target(Stats.AIR))
			if unit.hp < unit.stats.max_hp:
				wounded += 1
		else:
			enemies += 1
			foes.append(unit.position)
			enemy_air_cover = enemy_air_cover or (unit.stats.damage > 0 and unit.stats.can_target(Stats.AIR))
			fast_charge = fast_charge or unit.stats.charge_distance > 0
			airborne = airborne or (unit.stats.layer & Stats.AIR) != 0
			if unit.stats.tags & (Stats.Tag.CAVALRY | Stats.Tag.LARGE):
				cavalry += 1
			if unit.stats.tags & Stats.Tag.HEAVY_ARMOR:
				armor += 1
	if allies >= FIELD_LIMIT[level] or _lineup.is_empty():
		return -1
	var lineup := _lineup
	var picks: Array = []
	# Tactical slots react to visible units. Other slots keep the army mixed and save for heroes.
	var planned := lineup[_purchases % lineup.size()]
	var saving_for_hero := not _catalog.is_empty() and _catalog[planned].is_hero()
	var saving_for_siege := not _catalog.is_empty() and (_catalog[planned].tags & Stats.Tag.SIEGE) != 0
	if (saving_for_hero or saving_for_siege) and available.call(planned) and _catalog[planned].cost > crystals:
		return -1
	if _age == Stats.Rules.Age.LEGENDARY and _purchases % 4 != 3:
		if airborne and not has_air_cover:
			picks.append_array([Kind.SKY_WARRIOR, Kind.THUNDER_GIANT])
		if wounded > 0 and not fielded.has(Kind.STAR_QUEEN):
			picks.append(Kind.STAR_QUEEN)
		if _clustered(foes):
			picks.append_array([Kind.DRAGON_KING, Kind.THUNDER_GIANT, Kind.PHOENIX])
		if not frontline or fast_charge:
			picks.append_array([Kind.FROST_GIANT, Kind.TEMPLAR])
		if pushing and enemies <= 2 and not fielded.has(Kind.STAR_CANNON):
			picks.append(Kind.STAR_CANNON)
		if enemies > 0 and not enemy_air_cover:
			picks.append_array([Kind.WYVERN, Kind.PHOENIX])
		if not has_air_cover:
			picks.append(Kind.SKY_WARRIOR)
	elif _age == Stats.Rules.Age.MAGIC and not saving_for_hero and _purchases % 4 == 1:
		if airborne and not has_air_cover:
			picks.append_array([Kind.FROST_MAGE, Kind.GRIFFIN, Kind.ARCHMAGE])
		if wounded >= 2:
			picks.append_array([Kind.ELF_QUEEN, Kind.PRIEST])
		if fast_charge and not fielded.has(Kind.FROST_MAGE):
			picks.append(Kind.FROST_MAGE)
		if _clustered(foes):
			picks.append_array([Kind.ARCHMAGE, Kind.FIRE_SPIRIT, Kind.MAGE])
		if not frontline:
			picks.append_array([Kind.GOLEM, Kind.MAGIC_SWORDSMAN])
	elif _age == Stats.Rules.Age.KNIGHT and level > 0 and _purchases % 3 == 1 and not saving_for_hero:
		if airborne and not has_air_cover:
			for kind in lineup:
				if not _catalog.is_empty() and _catalog[kind].damage > 0 and _catalog[kind].can_target(Stats.AIR):
					picks.append(kind)
		if cavalry > 0 and not fielded.has(Kind.SPEARMAN):
			picks.append(Kind.SPEARMAN)
		if armor > 0 and not fielded.has(Kind.CROSSBOWMAN):
			picks.append(Kind.CROSSBOWMAN)
		if level == 2 and enemies >= 3 and not fielded.has(Kind.MAGE):
			picks.append(Kind.MAGE)
		if wounded >= 2 and not fielded.has(Kind.PRIEST):
			picks.append(Kind.PRIEST)
	for kind: int in picks:
		if available.call(kind) and (_catalog.is_empty() or _catalog[kind].cost <= crystals):
			return kind
	for offset in lineup.size():
		var kind := lineup[(_purchases + offset) % lineup.size()]
		if available.call(kind) and (_catalog.is_empty() or _catalog[kind].cost <= crystals):
			return kind
	return -1


## Three nearby enemies can be covered by the ground mages' area attacks.
func _clustered(positions: Array[Vector2]) -> bool:
	if positions.size() < 3:
		return false
	var radius := _catalog[Kind.MAGE].splash
	for center in positions:
		var count := 0
		for at in positions:
			if center.distance_squared_to(at) <= radius * radius:
				count += 1
				if count >= 3:
					return true
	return false


func recruited() -> void:
	_purchases += 1
