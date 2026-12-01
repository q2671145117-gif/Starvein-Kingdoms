extends RefCounted
## Flights belong to the battle. A released blade survives its owner, matching castle arrows.
## Ordinary blades fly to a locked unit or gate. Each formation wave locks its own enemies.

const Unit := preload("res://scripts/combat/unit.gd")
const Magic := preload("res://scripts/combat/magic_abilities.gd")
const EPSILON := 0.000001

class Shot:
	var source: Unit
	var side: int
	var facing: int
	var target: Unit
	var castle_side := -1
	var sequence: int
	var wave: int
	var damage: float
	var start: Vector2
	var goal: Vector2
	var elapsed := 0.0
	var duration: float

	func progress() -> float:
		return clampf(elapsed / duration, 0.0, 1.0)

	func tip() -> Vector2:
		return start.lerp(target.visual_position() if target else goal, progress())


var shots: Array[Shot] = []


func launch(caster: Unit, enemy: Unit, gate: int, from: Vector2, to: Vector2, damage: float, wave := 0) -> void:
	var shot := Shot.new()
	shot.source = caster
	shot.side = caster.side
	shot.facing = caster.attack_facing if wave == 0 else caster.facing
	shot.sequence = caster.attack_sequence
	shot.wave = wave
	shot.target = enemy
	shot.castle_side = gate
	shot.start = from
	shot.goal = to
	shot.damage = damage
	shot.duration = maxf(0.12, from.distance_to(to) / caster.stats.sword_speed)
	shots.append(shot)


## Advance only previously released blades. Remove before reporting so a flight resolves once.
func advance(delta: float, teams: Array[Array], castles: Array[int], settle: Callable) -> void:
	for index in range(shots.size() - 1, -1, -1):
		var shot := shots[index]
		var ground_blade := not shot.target and shot.castle_side < 0
		var valid := ground_blade
		if shot.target:
			valid = shot.target.hp > 0 and teams[1 - shot.side].has(shot.target) and shot.source.stats.can_target(shot.target.stats.layer)
		elif shot.castle_side >= 0:
			valid = castles[shot.castle_side] > 0
		shot.elapsed += delta
		if valid and shot.elapsed + EPSILON < shot.duration:
			continue
		shots.remove_at(index)
		if not ground_blade:
			settle.call(shot, valid)


## In particular, a reborn phoenix is a new combat life even though its Unit object survives.
func discard_target(target: Unit, missed: Callable) -> void:
	for index in range(shots.size() - 1, -1, -1):
		var shot := shots[index]
		if shot.target == target:
			shots.remove_at(index)
			missed.call(shot)


func advance_formation(caster: Unit, primary: Unit, enemies: Array, delta: float, performed: Signal, effect: Signal) -> void:
	var state := caster.sword_art
	var stats := caster.stats
	if stats.volley_waves <= 0 or stats.intent_limit <= 0:
		return
	if not state.casting:
		state.cooldown_left = maxf(0.0, state.cooldown_left - delta)
		if state.cooldown_left > EPSILON or state.intent < stats.intent_limit:
			return
		if not primary or primary.hp <= 0 or caster.position.distance_squared_to(primary.position) > (stats.reach + 0.5) ** 2:
			return
		state.casting = true
		state.blades_assigned.clear()
		state.center = primary.position
		state.elapsed = 0.0
		state.waves_released = 0
		performed.emit(caster, &"sword_array")
		effect.emit(caster, &"sword_array", caster.visual_position(), state.center, stats.volley_radius)
	else:
		state.elapsed += delta
	# The first wave leaves on cast, with two later waves and a final recovery.
	var spacing := stats.volley_duration / stats.volley_waves
	while state.waves_released < stats.volley_waves and state.elapsed + EPSILON >= state.waves_released * spacing:
		_release_wave(caster, enemies, state.waves_released)
		state.waves_released += 1
	if state.elapsed + EPSILON >= stats.volley_duration:
		state.casting = false
		state.blades_assigned.clear()
		state.elapsed = 0.0
		state.intent = 0
		state.cooldown_left = stats.volley_cooldown


func _release_wave(caster: Unit, enemies: Array, wave_index: int) -> void:
	var state := caster.sword_art
	var stats := caster.stats
	var choices := Magic.nearby(state.center, enemies, stats.volley_radius, stats.target_mask)
	for blade in stats.volley_per_wave:
		var ordinal := wave_index * stats.volley_per_wave + blade
		# Count at launch so outstanding flights cannot overbook an enemy. Break ties
		# by the distance/serial order supplied by nearby().
		var target: Unit
		var fewest := stats.volley_target_limit
		for candidate in choices:
			var assigned: int = state.blades_assigned.get(candidate.serial, 0)
			if assigned < fewest:
				target = candidate
				fewest = assigned
				if assigned == 0:
					break
		if target:
			state.blades_assigned[target.serial] = fewest + 1
		var angle := TAU * ordinal / (stats.volley_per_wave * stats.volley_waves)
		var offset := Vector2(cos(angle) * 0.75, sin(angle) * 0.32 - 0.62) * stats.volley_radius
		# An emptied area still receives the four visible blades. Unassigned blades
		# land on the ground and cannot acquire a new arrival or damage the castle.
		var endpoint := target.visual_position() if target else state.center + Vector2(cos(angle), sin(angle)) * stats.volley_radius * 0.2
		launch(caster, target, -1, state.center + offset, endpoint, stats.volley_damage, wave_index + 1)
