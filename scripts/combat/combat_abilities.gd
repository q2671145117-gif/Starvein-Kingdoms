extends RefCounted
## Stateless queries on the living battlefield. Auras and projectile intersections need no cleanup.
const Unit := preload("res://scripts/combat/unit.gd")
const Stats := preload("res://scripts/combat/unit_stats.gd")


static func damage_to(target: Unit, base: float, type: int, penetration: float,
		units: Array[Unit], physical_cap: float) -> float:
	if type != Stats.Damage.PHYSICAL:
		return base
	var aura := 0.0
	for source in units:
		if source.side != target.side or source == target or source.hp <= 0.0 or source.stats.aura_reduction <= aura:
			continue
		if source.position.distance_squared_to(target.position) <= source.stats.aura_radius ** 2:
			aura = source.stats.aura_reduction
	var resistance := clampf(target.stats.physical_reduction + aura, 0.0, physical_cap)
	return base * (1.0 - resistance * (1.0 - penetration))


## First contacts along a finite straight projectile, including the target's body radius.
## Sorting by entry into the body makes the hit order independent of recruitment order.
static func piercing_victims(archer: Unit, aim: Unit, enemies: Array, left_gate: float, right_gate: float) -> Array[Unit]:
	var result: Array[Unit] = []
	var origin := archer.position
	var dir := origin.direction_to(aim.position)
	if dir.is_zero_approx():
		return result
	var length := archer.stats.reach
	if not is_zero_approx(dir.x):
		var boundary := right_gate if dir.x > 0 else left_gate
		length = minf(length, (boundary - origin.x) / dir.x)
	var contacts: Array[Unit] = []
	var entries: Dictionary[Unit, float] = {}
	var radius_squared := (Unit.BODY_DIAMETER * 0.5) ** 2
	for enemy: Unit in enemies:
		if enemy.hp <= 0.0 or enemy.side == archer.side or not archer.stats.can_target(enemy.stats.layer):
			continue
		if enemy.position.x < left_gate or enemy.position.x > right_gate:
			continue
		var offset := enemy.position - origin
		var along := offset.dot(dir)
		var lateral_squared := offset.cross(dir) ** 2
		if along <= 0.0 or lateral_squared > radius_squared:
			continue
		var entry := maxf(0.0, along - sqrt(radius_squared - lateral_squared))
		if entry <= length and not entries.has(enemy):
			entries[enemy] = entry
			contacts.append(enemy)
	contacts.sort_custom(func(a: Unit, b: Unit) -> bool:
		return a.serial < b.serial if entries[a] == entries[b] else entries[a] < entries[b])
	for i in mini(contacts.size(), archer.stats.piercing_targets):
		result.append(contacts[i])
	return result
