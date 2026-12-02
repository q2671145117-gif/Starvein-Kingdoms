extends RefCounted

const Unit := preload("res://scripts/combat/unit.gd")
const Magic := preload("res://scripts/combat/magic_abilities.gd")

## The primary attack is already settled. Each jump visits a different living enemy.
static func chain(caster: Unit, primary: Unit, enemies: Array, hits: Dictionary[Unit, float], trace: Callable, performed: Signal) -> void:
	if caster.effects.chain_left > 0.000001:
		return
	var s := caster.stats
	var visited: Array[Unit] = [primary]
	var previous := primary
	for damage in s.chain_damage:
		var next: Unit
		var shortest := s.chain_radius ** 2
		for enemy: Unit in enemies:
			if enemy.hp <= 0 or not s.can_target(enemy.stats.layer) or enemy in visited:
				continue
			var distance := previous.position.distance_squared_to(enemy.position)
			if distance < shortest or (distance == shortest and (not next or enemy.serial < next.serial)):
				shortest = distance
				next = enemy
		if not next:
			break
		hits[next] = hits.get(next, 0.0) + damage
		trace.call(caster, &"chain", previous.visual_position(), next.visual_position(), 0.0)
		visited.append(next)
		previous = next
	if visited.size() > 1:
		caster.effects.chain_left = s.chain_cooldown
		performed.emit(caster, &"chain")


static func breath(caster: Unit, target: Unit, enemies: Array, hits: Dictionary[Unit, float], trace: Callable, performed: Signal, note_hit := Callable()) -> void:
	var s := caster.stats
	if not target or caster.effects.breath_left > 0.000001 or caster.position.distance_squared_to(target.position) > s.breath_radius ** 2:
		return
	var direction := caster.position.direction_to(target.position)
	if direction.is_zero_approx():
		direction = Vector2(caster.facing, 0)
	var threshold := cos(deg_to_rad(s.breath_half_angle))
	var count := 0
	for enemy in Magic.nearby(caster.position, enemies, s.breath_radius, s.target_mask):
		var bearing := caster.position.direction_to(enemy.position)
		if not bearing.is_zero_approx() and bearing.dot(direction) < threshold:
			continue
		hits[enemy] = hits.get(enemy, 0.0) + s.breath_damage
		if note_hit.is_valid():
			note_hit.call(enemy, s.breath_damage)
		count += 1
		if count >= s.breath_limit:
			break
	caster.effects.breath_left = s.breath_cooldown
	var origin := caster.visual_position()
	performed.emit(caster, &"breath")
	trace.call(caster, &"breath", origin, origin + direction * s.breath_radius, deg_to_rad(s.breath_half_angle))
