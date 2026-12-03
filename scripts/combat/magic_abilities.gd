extends RefCounted

const Unit := preload("res://scripts/combat/unit.gd")
const Stats := preload("res://scripts/combat/unit_stats.gd")


## Returns living units by distance from the impact, with a stable tie-break for capped spells.
static func nearby(center: Vector2, army: Array, radius: float, mask: int, exclude: Unit = null) -> Array[Unit]:
	var found: Array[Unit] = []
	for other: Unit in army:
		if other != exclude and other.hp > 0 and (other.stats.layer & mask) != 0 and center.distance_squared_to(other.position) <= radius * radius:
			found.append(other)
	found.sort_custom(func(a: Unit, b: Unit) -> bool:
		var da := center.distance_squared_to(a.position)
		var db := center.distance_squared_to(b.position)
		return a.serial < b.serial if da == db else da < db)
	return found


static func on_attack(unit: Unit, target: Unit, enemies: Array, hits: Dictionary[Unit, float], cast: Callable, performed: Signal) -> void:
	var s := unit.stats
	if s.cleave_after > 0:
		if unit.effects.sword_hits < s.cleave_after:
			unit.effects.sword_hits += 1
			return
		unit.effects.sword_hits = 0
	if not target:
		return
	if s.frost_duration > 0:
		target.effects.chill(s.frost_duration, s.frost_speed_factor, s.frost_interval_factor)
	if s.burn_duration > 0:
		target.effects.ignite(unit, s.burn_duration, s.burn_interval, s.burn_damage)
	if s.secondary_limit <= 0:
		return
	var others := nearby(target.position, enemies, s.secondary_radius, Stats.GROUND, target)
	for i in mini(others.size(), s.secondary_limit):
		var other := others[i]
		hits[other] = hits.get(other, 0.0) + s.secondary_damage
		if s.burn_duration > 0:
			other.effects.ignite(unit, s.burn_duration, s.burn_interval, s.burn_damage)
	if s.cleave_after > 0:
		performed.emit(unit, &"cleave")
		cast.call(unit, &"cleave", target.visual_position(), s.secondary_radius)


static func arcane(unit: Unit, nearest: Unit, enemies: Array, hits: Dictionary[Unit, float], cast: Callable, performed: Signal, note_hit := Callable()) -> void:
	var s := unit.stats
	var e := unit.effects
	var in_reach := nearest != null and unit.position.distance_squared_to(nearest.position) <= s.reach * s.reach
	if e.barrier_left <= 0.000001 and unit.hp < s.max_hp * s.barrier_threshold:
		var threatened := e.threat_left > 0
		for enemy: Unit in enemies:
			if enemy.hp > 0 and enemy.stats.damage > 0 and enemy.stats.can_target(s.layer):
				if unit.position.distance_squared_to(enemy.position) <= maxf(s.reach, enemy.stats.reach) ** 2:
					threatened = true
					break
		if threatened and e.shield(s.barrier_hp, s.barrier_duration):
			e.barrier_left = s.barrier_cooldown
			performed.emit(unit, &"barrier")
			cast.call(unit, &"barrier", unit.visual_position(), 34.0)
	if s.storm_cooldown <= 0 or not in_reach or e.storm_left > 0.000001:
		return
	var aims := nearby(unit.position, enemies, s.reach, s.target_mask)
	var victims: Array[Unit] = []
	var center: Unit
	for aim in aims:
		var group := nearby(aim.position, enemies, s.storm_radius, s.target_mask)
		if group.size() > victims.size():
			center = aim
			victims = group
		if victims.size() >= s.storm_limit:
			break
	if victims.is_empty() or victims.size() < s.storm_min_targets:
		return
	for i in mini(s.storm_limit, victims.size()):
		hits[victims[i]] = hits.get(victims[i], 0.0) + s.storm_damage
		if note_hit.is_valid():
			note_hit.call(victims[i], s.storm_damage)
	e.storm_left = s.storm_cooldown
	performed.emit(unit, &"storm")
	cast.call(unit, &"storm", center.visual_position(), s.storm_radius)


static func forest(unit: Unit, allies: Array, heals: Dictionary[Unit, float], cast: Callable, performed: Signal,
		shield_applied := Signal(), queen_patients: Dictionary[Unit, Unit] = {}) -> void:
	var s := unit.stats
	var e := unit.effects
	var can_bless := unit.blessings_remaining != 0 and e.blessing_left <= 0.000001
	if not can_bless and (s.ward_cooldown <= 0 or e.shelter_left > 0.000001):
		return
	var group := nearby(unit.position, allies, s.support_radius, Stats.GROUND | Stats.AIR, unit)
	if group.size() < s.support_min_allies:
		return
	var wounded: Array[Unit] = []
	var obvious := 0
	var engaged: Array[Unit] = []
	var reserves: Array[Unit] = []
	for ally in group:
		if ally.hp < ally.stats.max_hp:
			wounded.append(ally)
			if ally.hp <= ally.stats.max_hp * s.blessing_threshold:
				obvious += 1
		if ally.effects.engaged_left > 0 or ally.effects.threat_left > 0:
			engaged.append(ally)
		else:
			reserves.append(ally)
	if can_bless and obvious >= s.support_min_allies:
		wounded.sort_custom(func(a: Unit, b: Unit) -> bool:
			var a_ratio := a.hp / a.stats.max_hp
			var b_ratio := b.hp / b.stats.max_hp
			return a.serial < b.serial if a_ratio == b_ratio else a_ratio < b_ratio)
		var limit := s.blessing_limit if s.blessing_limit > 0 else s.support_limit
		for i in mini(limit, wounded.size()):
			heals[wounded[i]] = heals.get(wounded[i], 0.0) + s.blessing_heal
			queen_patients[wounded[i]] = unit
		if s.blessing_shield > 0 and wounded[0].effects.shield(s.blessing_shield, s.blessing_shield_duration):
			if not shield_applied.is_null():
				shield_applied.emit(unit, wounded[0])
		if unit.blessings_remaining > 0:
			unit.blessings_remaining -= 1
		e.blessing_left = s.blessing_cooldown
		performed.emit(unit, &"blessing")
		cast.call(unit, &"blessing", unit.visual_position(), s.support_radius)
	if s.ward_cooldown > 0 and e.shelter_left <= 0.000001 and engaged.size() >= s.support_min_allies:
		engaged.append_array(reserves)
		for i in mini(s.support_limit, engaged.size()):
			engaged[i].effects.protect(s.ward_reduction, s.ward_duration)
		e.shelter_left = s.ward_cooldown
		performed.emit(unit, &"ward")
		cast.call(unit, &"ward", unit.visual_position(), s.support_radius)


static func star_dome(unit: Unit, allies: Array, cast: Callable, performed: Signal, shield_applied: Signal) -> void:
	if unit.effects.dome_left > 0.000001:
		return
	var s := unit.stats
	var frontline: Array[Unit] = []
	var reserves: Array[Unit] = []
	for ally in nearby(unit.position, allies, s.support_radius, Stats.GROUND | Stats.AIR, unit):
		if ally.hp < ally.stats.max_hp or ally.effects.engaged_left > 0 or ally.effects.threat_left > 0:
			frontline.append(ally)
		else:
			reserves.append(ally)
	frontline.append_array(reserves)
	var protected_count := 0
	for ally in frontline:
		if ally.effects.shield(s.dome_shield, s.dome_duration):
			shield_applied.emit(unit, ally)
			protected_count += 1
			if protected_count == s.support_limit:
				break
	if protected_count > 0:
		unit.effects.dome_left = s.dome_cooldown
		# The existing celestial animation and sound both use this presentation key.
		performed.emit(unit, &"blessing")
		cast.call(unit, &"blessing", unit.visual_position(), s.support_radius)


static func is_frontliner(ally: Unit, supporter: Unit) -> bool:
	return ally.stats.role in [Stats.Role.MELEE, Stats.Role.GUARD, Stats.Role.SIEGE] and ally.stats.reach < supporter.stats.reach


static func escort_target(queen: Unit, allies: Array) -> Unit:
	var companion: Unit
	var nearest := INF
	var attending := false
	for ally: Unit in allies:
		if ally == queen or ally.hp <= 0:
			continue
		var wounded := queen.blessings_remaining != 0 and ally.stats.damage > 0 and ally.stats.support_radius == 0 and ally.hp <= ally.stats.max_hp * queen.stats.blessing_threshold
		if not wounded and (attending or not is_frontliner(ally, queen)):
			continue
		var distance := queen.position.distance_squared_to(ally.position)
		if (wounded and not attending) or distance < nearest:
			attending = wounded
			nearest = distance
			companion = ally
	return companion
