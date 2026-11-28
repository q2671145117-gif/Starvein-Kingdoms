extends RefCounted
## Local steering after a fast melee unit repeatedly loses forward progress to an ally.
## The spatial index is shared by the step and populated only if there is actual pressure.

const Unit := preload("res://scripts/combat/unit.gd")
const WIDTH := Unit.BODY_DIAMETER
const CELL := WIDTH * 2.5
const BLOCKED_SECONDS := 0.4


static func can_overtake(unit: Unit) -> bool:
	return unit.stats.role == Unit.Stats.Role.MELEE and (unit.stats.charge_distance > 0.0 or unit.stats.layer == Unit.Stats.AIR)


static func _cell(point: Vector2) -> Vector2i:
	return Vector2i(floori(point.x / CELL), floori(point.y / CELL))


static func _nearby(unit: Unit, army: Array[Unit], cells: Dictionary) -> Array[Unit]:
	if cells.is_empty():
		for other in army:
			var key := _cell(other.position)
			if not cells.has(key):
				cells[key] = []
			cells[key].append(other)
	var origin := _cell(unit.position)
	var nearby: Array[Unit] = []
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var key := origin + Vector2i(dx, dy)
			if cells.has(key):
				for other: Unit in cells[key]:
					if other != unit and other.hp > 0 and (other.stats.layer & unit.stats.layer) != 0:
						nearby.append(other)
	return nearby


static func _blocker(unit: Unit, nearby: Array[Unit], forward: float) -> Unit:
	var nearest: Unit
	var best := INF
	var active := unit.flank_side != 0
	for other in nearby:
		if other.side != unit.side:
			continue
		var offset := other.position - unit.position
		var ahead := offset.x * forward
		if ahead <= 0 or absf(offset.y) >= WIDTH:
			continue
		var distance := offset.length_squared()
		if active:
			if ahead > WIDTH * 2.0:
				continue
		elif distance > (WIDTH + 3.0) ** 2:
			continue
		if distance < best or (distance == best and other.serial < nearest.serial):
			best = distance
			nearest = other
	return nearest


## Check a body-width vertical corridor. Moving away from an existing contact is allowed.
static func _room_on_side(unit: Unit, nearby: Array[Unit], side: int) -> bool:
	var goal_y := unit.position.y + side * WIDTH
	if goal_y < Unit.FIELD_MIN.y or goal_y > Unit.FIELD_MAX.y:
		return false
	for other in nearby:
		var offset := other.position - unit.position
		var along := offset.y * side
		if along <= 0.0:
			continue
		var remaining := maxf(0, along - WIDTH)
		if offset.x * offset.x + remaining * remaining < WIDTH * WIDTH:
			return false
	return true


static func steer(unit: Unit, intended: Vector2, target: Unit, army: Array[Unit], cells: Dictionary, delta: float) -> Vector2:
	var forward := 1.0 if unit.side == 0 else -1.0
	var travel := intended - unit.position
	var lost := (unit.flank_expected_x - unit.position.x) * forward
	unit.flank_expected_x = intended.x
	if travel.x * forward <= 0.0 or unit.attack_phase in [Unit.AttackPhase.WINDUP, Unit.AttackPhase.FOLLOW_THROUGH] or (
			target and unit.position.distance_squared_to(target.position) <= (unit.stats.reach + WIDTH) ** 2):
		unit.flank_blocked_time = 0.0
		unit.flank_side = 0
		return intended
	if unit.flank_side == 0 and (is_nan(lost) or lost <= 0.001):
		unit.flank_blocked_time = 0.0
		return intended
	var nearby := _nearby(unit, army, cells)
	var blocker := _blocker(unit, nearby, forward)
	if not blocker:
		unit.flank_blocked_time = 0.0
		unit.flank_side = 0
		return intended
	unit.flank_blocked_time += delta
	if unit.flank_blocked_time + 0.000001 < BLOCKED_SECONDS:
		return intended
	if unit.flank_side == 0:
		# Move away from the blocking body. With an exactly centered blocker, favor room towards field center.
		var side := int(signf(unit.position.y - blocker.position.y))
		if side == 0:
			side = 1 if unit.position.y <= (Unit.FIELD_MIN.y + Unit.FIELD_MAX.y) * 0.5 else -1
		if _room_on_side(unit, nearby, side):
			unit.flank_side = side
		elif _room_on_side(unit, nearby, -side):
			unit.flank_side = -side
	if unit.flank_side != 0 and _room_on_side(unit, nearby, unit.flank_side):
		unit.flank_expected_x = unit.position.x
		return unit.position + Vector2(0, unit.flank_side * minf(travel.length(), WIDTH))
	# If the chosen corridor closes, wait for safe space before trying another direction.
	unit.flank_side = 0
	unit.flank_blocked_time = 0.0
	return intended
