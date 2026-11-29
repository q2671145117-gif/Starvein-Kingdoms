extends RefCounted

const SwordState := preload("res://scripts/combat/wuji_sword_state.gd")
const Effects := preload("res://scripts/combat/unit_effects.gd")
const Stats = preload("res://scripts/combat/unit_stats.gd")
const BODY_DIAMETER := 36.0
const AIR_HEIGHT := 45.0
const FIELD_MIN := Vector2(225, 465)
const FIELD_MAX := Vector2(1695, 715)

enum AttackPhase { IDLE, WINDUP, FOLLOW_THROUGH, RECOVERY }
enum AttackResult { PENDING, HIT, MISS }

var attack_phase := AttackPhase.IDLE
var attack_result := AttackResult.PENDING
var attack_sequence := 0
var attack_cycle := 0.0
# Weak ownership lets opposing units lock each other without keeping either alive.
var attack_target: WeakRef
var attack_castle_side := -1
var attack_facing := 1

var effects := Effects.new()
var sword_art: SwordState
var serial: int
var side: int
var kind: int
var stats: Stats
var position: Vector2
var hp: float
var cooldown := 0.0
var hurt_flash := 0.0
var skill_left := 0.0
var charge_left := 0.0
var charge_run := 0.0
## Planned X before body separation, duration of lost progress, and committed passing side.
var flank_expected_x := NAN
var flank_blocked_time := 0.0
var flank_side := 0
## Time already spent yielding to cover on this approach.
var cover_wait := 0.0
var reborn := false
var blessings_remaining: int
var _start_x := 0.0
var _intended_forward := 0.0
## Last movement step in field coordinates, excluding displacement from body separation.
var voluntary_velocity := Vector2.ZERO
var moving := false
var facing: int


func _init(number: int, team: int, unit_kind: int, profile: Stats, spawn: Vector2) -> void:
	serial = number
	side = team
	kind = unit_kind
	stats = profile.resolved_profile()
	if stats.sword_speed > 0 or stats.sword_shield_ratio > 0:
		sword_art = SwordState.new()
	position = spawn
	hp = stats.max_hp
	blessings_remaining = stats.blessing_charges
	skill_left = stats.piercing_interval
	effects.siege_left = stats.siege_charge_cooldown
	facing = 1 if team == 0 else -1
	if stats.heal_amount > 0:
		cooldown = stats.interval
		# Include the first cast's windup inside the healer's existing initial wait.
		if stats.attack_timing:
			cooldown *= 1.0 - stats.attack_timing.hit_ratio


## The model targets the projected ground position; visuals share a raised anchor for flying units.
func visual_position() -> Vector2:
	return position + Vector2.UP * AIR_HEIGHT if stats.layer == Stats.AIR else position


func is_attacking() -> bool:
	return attack_phase != AttackPhase.IDLE


func attack_progress() -> float:
	if not is_attacking():
		return 0.0
	return clampf(1.0 - cooldown / attack_cycle, 0.0, 1.0)


func begin_attack(target: RefCounted, castle_side: int, cycle: float) -> void:
	attack_facing = facing
	if target and absf(target.position.x - position.x) > 0.1:
		attack_facing = 1 if target.position.x > position.x else -1
	elif castle_side >= 0:
		attack_facing = 1 if castle_side == 1 else -1
	attack_sequence += 1
	attack_cycle = cycle
	cooldown = cycle
	attack_target = weakref(target) if target else null
	attack_castle_side = castle_side
	attack_result = AttackResult.PENDING
	attack_phase = AttackPhase.WINDUP


func clear_attack() -> void:
	attack_phase = AttackPhase.IDLE
	attack_result = AttackResult.PENDING
	attack_target = null
	attack_castle_side = -1
	attack_cycle = 0.0
	cooldown = 0.0


func intended_step(goal: Vector2, stop_distance: float, retreat: float, delta: float, speed_scale := 1.0) -> Vector2:
	cooldown = maxf(0.0, cooldown - delta / effects.frost_interval)
	skill_left = maxf(0.0, skill_left - delta)
	charge_left = maxf(0.0, charge_left - delta)
	hurt_flash = maxf(0.0, hurt_flash - delta * 3.5)
	# Keep ticking frost-adjusted cooldown and effects while the feet and facing are held.
	if (attack_phase == AttackPhase.WINDUP or attack_phase == AttackPhase.FOLLOW_THROUGH) and not stats.attack_timing.move_during_swing:
		return position
	var distance := position.distance_to(goal)
	var direction := position.direction_to(goal)
	if absf(direction.x) > 0.1:
		facing = 1 if direction.x > 0.0 else -1
	var velocity := stats.speed * speed_scale * effects.frost_speed
	var travel := minf(velocity * delta, maxf(0.0, distance - stop_distance))
	if distance < retreat:
		travel = -minf(velocity * delta * 0.4, retreat - distance)
	return (position + direction * travel).clamp(FIELD_MIN, FIELD_MAX)


func move_to(next: Vector2) -> void:
	moving = position.distance_squared_to(next) > 0.002
	if stats.charge_distance > 0.0:
		_start_x = position.x
		_intended_forward = (next.x - position.x) * (1.0 if side == 0 else -1.0)
	position = next


func update_charge() -> void:
	if stats.charge_distance <= 0.0 or charge_left > 0.0 or charge_run >= stats.charge_distance:
		return
	# Only credit travel towards the enemy actually achieved by the unit's own movement.
	# Movement from collision separation, spawn placement and sideways shuffling never builds charge.
	var forward := (position.x - _start_x) * (1.0 if side == 0 else -1.0)
	var travel := minf(forward, _intended_forward)
	if travel > 0.001:
		charge_run = minf(stats.charge_distance, charge_run + travel)
	else:
		charge_run = 0.0


func attack_multiplier() -> float:
	if stats.charge_distance <= 0.0:
		return 1.0
	var ready := charge_run >= stats.charge_distance and charge_left <= 0.0
	charge_run = 0.0
	if ready:
		charge_left = stats.charge_cooldown
		return stats.charge_multiplier
	return 1.0


func receive_hit(total_damage: float) -> void:
	hp = maxf(0.0, hp - effects.health_damage(total_damage))
	effects.threat_left = 2.0
	hurt_flash = 1.0


## Lethal damage can consume this unit's one rebirth before final defeat is settled.
func try_rebirth(attack_scale: float) -> bool:
	if hp > 0.0 or reborn or stats.rebirth_ratio <= 0.0:
		return false
	reborn = true
	flank_expected_x = NAN
	flank_blocked_time = 0.0
	flank_side = 0
	cover_wait = 0.0
	hp = maxi(1, roundi(stats.max_hp * stats.rebirth_ratio))
	effects = Effects.new()
	cooldown = stats.interval * attack_scale
	return true
