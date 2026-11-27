extends Node2D
## Presentation layer. Battle rules and damage timing belong to the model.
## All visual clocks advance only when the controller calls advance_visuals().

const Simulation := preload("res://scripts/combat/simulation.gd")
const Unit := preload("res://scripts/combat/unit.gd")
const Figure := preload("res://scripts/combat/unit_portrait.gd")
const Animator := preload("res://scripts/visuals/unit_animation.gd")
const SPARK := Color("#fff1b8")
const SHADOW := Color("#26253868")
const IMPACT_HEIGHT := Vector2(0, 27)

enum Effect { BASH, ARROW, SPELL, SLASH, HEAL, SLAM, DEPARTURE, BOULDER, PIERCING, FROST, FIREBALL, MAGIC_RING, CHAIN, BREATH, SIEGE }

class VisualEffect:
	var type: int
	var side: int
	var start: Vector2
	var end: Vector2
	var duration: float
	var radius := 0.0
	var age := 0.0
	var tint := Color.WHITE

	func _init(which: int, team: int, origin: Vector2, target: Vector2, seconds: float) -> void:
		type = which
		side = team
		start = origin
		end = target
		duration = seconds


class ActorState:
	var action: StringName = &"idle"
	var since := 0.0
	var skill: StringName
	var skill_since := 0.0
	var skill_until := 0.0


var _actors: Dictionary[Unit, ActorState] = {}
var _departing: Dictionary[Unit, float] = {}
var _model: Simulation
var _clock := 0.0
var _effects: Array[VisualEffect] = []


func bind(model: Simulation) -> void:
	if is_instance_valid(_model):
		_model.attacked.disconnect(_on_attacked)
		_model.magic_cast.disconnect(_on_cast)
		_model.spell_path.disconnect(_on_spell_path)
		_model.piercing_fired.disconnect(_on_piercing)
		_model.defeated.disconnect(_on_defeated)
		_model.skill_performed.disconnect(_on_skill)
		_model.unit_removed.disconnect(_on_removed)
		_model.health_restored.disconnect(_on_health_restored)
	_model = model
	if is_instance_valid(_model):
		_model.attacked.connect(_on_attacked)
		_model.magic_cast.connect(_on_cast)
		_model.spell_path.connect(_on_spell_path)
		_model.piercing_fired.connect(_on_piercing)
		_model.defeated.connect(_on_defeated)
		_model.skill_performed.connect(_on_skill)
		_model.unit_removed.connect(_on_removed)
		_model.health_restored.connect(_on_health_restored)
	reset_visuals()


func reset_visuals() -> void:
	_clock = 0.0
	_effects.clear()
	_actors.clear()
	_departing.clear()
	queue_redraw()


func advance_visuals(delta: float) -> void:
	if not _model or _model.paused or _model.winner != -1 or delta <= 0:
		return
	if _model.units.is_empty() and _effects.is_empty() and _departing.is_empty():
		return
	_clock += delta
	for unit in _model.units:
		var state := _state_for(unit)
		var action := Animator.action_for(unit, state.skill if _clock < state.skill_until else &"")
		if state.action != action:
			state.since = state.skill_since if action in [&"skill", &"cast"] else _clock
			state.action = action
	for unit: Unit in _departing.keys():
		if _clock - _departing[unit] >= Animator.action_duration(&"die", Animator.profile_for(unit.stats.id)):
			_departing.erase(unit)
	for index in range(_effects.size() - 1, -1, -1):
		var effect := _effects[index]
		effect.age += delta
		if effect.age >= effect.duration:
			_effects.remove_at(index)
	queue_redraw()


func _state_for(unit: Unit) -> ActorState:
	if not _actors.has(unit):
		var state := ActorState.new()
		state.since = _clock
		_actors[unit] = state
	return _actors[unit]


func _on_skill(unit: Unit, skill: StringName) -> void:
	var state := _state_for(unit)
	state.skill = skill
	state.skill_since = _clock
	var profile := Animator.profile_for(unit.stats.id)
	var action := Animator.skill_action(skill)
	state.skill_until = _clock + Animator.action_duration(action, profile)
	if state.action == action:
		state.since = _clock


func _on_removed(unit: Unit) -> void:
	_actors.erase(unit)
	_departing[unit] = _clock
	queue_redraw()


func _on_health_restored(patient: Unit, _amount: float) -> void:
	var at := patient.visual_position() - IMPACT_HEIGHT
	_effects.append(VisualEffect.new(Effect.HEAL, patient.side, at, at, 0.55))
	queue_redraw()


func _on_attacked(side: int, kind: int, origin: Vector2, target: Vector2) -> void:
	var type: Effect
	var seconds := 0.24
	match _model.unit_types[kind].id:
		&"knight", &"captain", &"templar": type = Effect.BASH
		&"archer", &"crossbowman", &"sharpshooter", &"sky_warrior":
			type = Effect.ARROW
			seconds = 0.31
		&"catapult", &"star_cannon":
			type = Effect.BOULDER
			seconds = 0.44
		&"frost_mage", &"frost_giant": type = Effect.FROST
		&"fire_spirit", &"phoenix", &"dragon_king": type = Effect.FIREBALL
		&"mage", &"archmage", &"elf_queen", &"star_queen", &"thunder_giant":
			type = Effect.SPELL
			seconds = 0.48
		&"priest": return # Only actual restoration shows a green cross on the patient.
		&"golem":
			type = Effect.SLAM
			seconds = 0.38
		_: type = Effect.SLASH
	var profile := Animator.profile_for(_model.unit_types[kind].id)
	var facing := signf(target.x - origin.x)
	var anchor := origin + (profile.foot_offset + profile.weapon_anchor) * Vector2(facing, 1) * profile.scale_factor
	var effect := VisualEffect.new(type, side, anchor, target - IMPACT_HEIGHT, seconds)
	effect.tint = profile.effect_color
	effect.radius = maxf(12, maxf(_model.unit_types[kind].splash, _model.unit_types[kind].secondary_radius))
	_effects.append(effect)
	queue_redraw()


func _on_cast(side: int, ability: StringName, at: Vector2, radius: float) -> void:
	var ring := VisualEffect.new(Effect.MAGIC_RING, side, at, at, 0.65)
	ring.radius = radius
	match ability:
		&"rebirth": ring.tint = Color("#ffcc74")
		&"storm": ring.tint = Color("#ac8cff")
		&"cleave": ring.tint = Color("#d9c3ff")
		&"barrier": ring.tint = Color("#9adffc")
		&"blessing": ring.tint = Color("#9ee69d")
		&"ward": ring.tint = Color("#71cba8")
	_effects.append(ring)
	queue_redraw()


func _on_spell_path(side: int, spell: StringName, origin: Vector2, target: Vector2, half_angle: float) -> void:
	var type := Effect.CHAIN
	if spell == &"breath":
		type = Effect.BREATH
	elif spell == &"siege":
		type = Effect.SIEGE
	var effect := VisualEffect.new(type, side, origin - IMPACT_HEIGHT, target - IMPACT_HEIGHT, 0.35)
	effect.radius = half_angle
	_effects.append(effect)
	queue_redraw()


func _on_piercing(side: int, origin: Vector2, last_hit: Vector2) -> void:
	_effects.append(VisualEffect.new(Effect.PIERCING, side, origin - IMPACT_HEIGHT, last_hit - IMPACT_HEIGHT, 0.3))
	queue_redraw()


func _on_defeated(side: int, at: Vector2) -> void:
	_effects.append(VisualEffect.new(Effect.DEPARTURE, side, at - IMPACT_HEIGHT, at - IMPACT_HEIGHT, 0.63))
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(_model):
		return
	# Sort a copy to leave simulation order and hit resolution untouched.
	var ordered: Array[Unit] = _model.units.duplicate()
	ordered.sort_custom(_by_depth)
	for unit in ordered:
		_draw_unit(unit)
	for unit: Unit in _departing:
		var profile := Animator.profile_for(unit.stats.id)
		var elapsed := _clock - _departing[unit]
		draw_set_transform_matrix(Animator.actor_transform(profile, unit.visual_position(), unit.facing, 1, &"die", elapsed))
		Animator.draw_actor(self, profile, unit.kind, unit.side, &"die", elapsed, 0, 0.3, 0.65)
	draw_set_transform(Vector2.ZERO)
	for effect in _effects:
		_draw_effect(effect)


func _by_depth(a: Unit, b: Unit) -> bool:
	if a.stats.layer != b.stats.layer:
		return a.stats.layer < b.stats.layer
	if a.position.y == b.position.y:
		return a.serial < b.serial
	return a.position.y < b.position.y


static func sword_pose_for(unit: Unit) -> float:
	if unit.attack_phase == Unit.AttackPhase.IDLE:
		return 0.0
	var timing := unit.stats.attack_timing
	if timing == null or timing.animation_key != &"sword_slash":
		return 0.0
	return Animator.frame_for(Animator.profile_for(unit.stats.id), &"attack", 0, unit.attack_progress(),
		timing.hit_ratio, timing.follow_through_end_ratio, true)


func _draw_unit(unit: Unit) -> void:
	var foot: Vector2 = unit.position
	var swing := 0.0
	if unit.moving:
		swing = sin(_clock * 12.0 + float(unit.serial) * 2.4)
	if unit.stats.layer == Unit.Stats.AIR:
		swing = sin(_clock * 5.0 + unit.serial)
	var bob := absf(swing) * 2.6
	draw_set_transform(foot, 0, Vector2(1.0, 0.30))
	draw_circle(Vector2.ZERO, 22 if unit.kind == Unit.Stats.Kind.GOLEM else 17, SHADOW, true, -1, true)
	foot = unit.visual_position()
	var state := _state_for(unit)
	var profile := Animator.profile_for(unit.stats.id)
	var elapsed := _clock - state.since
	var timing := unit.stats.attack_timing
	var hit := timing.hit_ratio if timing else 0.3
	var end := timing.follow_through_end_ratio if timing else 0.65
	var facing := unit.attack_facing if state.action == &"attack" else unit.facing
	draw_set_transform_matrix(Animator.actor_transform(profile, foot - Vector2(0, bob), facing, 1, state.action, elapsed))
	Animator.draw_actor(self, profile, unit.kind, unit.side, state.action, elapsed, unit.attack_progress(), hit, end, swing * 3.5)
	draw_set_transform(foot)
	var effects := unit.effects
	var center := Vector2(0,-28 - bob)
	if effects.shield_hp > 0:
		draw_circle(center, 32.0, Color("#94d9f12b"))
		draw_arc(center, 32, 0, TAU, 32, Color("#a3e5f8"), 2, true)
	if effects.ward_left > 0:
		draw_arc(center, 27, PI * 0.08, PI * 0.92, 20, Color("#73ca97"), 3, true)
	if effects.frost_left > 0:
		for i in 3:
			_draw_spark(Vector2(-12 + 12 * i, -3 - 4 * (i % 2)), 5.0, Color("#9ceefc"))
	if effects.burn_left > 0:
		for i in 2:
			var phase := fposmod(_clock + i * 0.5, 1.0)
			draw_circle(Vector2(11 - 20 * i, -12 - 16 * phase), 3.5 - phase, Color("#ffa65f"), true, -1, true)
	var ratio := clampf(float(unit.hp) / float(_model.unit_types[unit.kind].max_hp), 0.0, 1.0)
	var bar := Rect2(-16, -68 - bob, 32, 5)
	if unit.stats.is_hero():
		bar = Rect2(-22, -72 - bob, 44, 7)
		_draw_spark(Vector2(-28, bar.get_center().y), 6, Figure.GOLD)
		draw_rect(bar.grow(2.8), Figure.GOLD)
	draw_rect(bar.grow(1.2), Figure.INK)
	draw_rect(bar, Color("#3d3f48"))
	if ratio > 0.0:
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * ratio, bar.size.y)), Figure.team_color(unit.side).lightened(0.32))
	if unit.hurt_flash > 0:
		var hit_center := Vector2(-unit.facing * 10, -33 - bob)
		_draw_spark(hit_center, 3.0 + 9.0 * unit.hurt_flash, Color(SPARK, unit.hurt_flash))


func _draw_spark(at: Vector2, radius: float, ink: Color) -> void:
	var points := PackedVector2Array()
	for i in 8:
		var length := radius if i % 2 == 0 else radius * 0.29
		points.append(at + Vector2.UP.rotated(i * TAU / 8.0) * length)
	draw_colored_polygon(points, ink)


func _draw_effect(effect: VisualEffect) -> void:
	var t := clampf(effect.age / effect.duration, 0.0, 1.0)
	var tint := Figure.team_color(effect.side).lightened(0.4)
	match effect.type:
		Effect.CHAIN:
			var offset := (effect.end - effect.start).normalized().orthogonal() * 5.0
			var points := PackedVector2Array([effect.start, effect.start.lerp(effect.end, 0.4) + offset,
				effect.start.lerp(effect.end, 0.62) - offset, effect.end])
			draw_polyline(points, Color(Color("#b3e7fa"), 1.0 - t), 3.0, true)
		Effect.SIEGE:
			draw_line(effect.start, effect.end, Color(SPARK, 0.6 * (1.0 - t)), 4.0, true)
			_draw_spark(effect.end, 8.0 * (1.0 - t), SPARK)
		Effect.BREATH:
			var direction := effect.end - effect.start
			var length := direction.length()
			var angle := direction.angle()
			var points := PackedVector2Array([effect.start])
			for i in 9:
				var offset := lerpf(-effect.radius, effect.radius, i / 8.0)
				points.append(effect.start + Vector2.from_angle(angle + offset) * length)
			draw_colored_polygon(points, Color(Color("#ffba72"), 0.24 * (1.0 - t)))
			draw_arc(effect.start, length, angle - effect.radius, angle + effect.radius, 16, Color(SPARK, 1.0 - t), 2.0, true)
		Effect.FROST, Effect.FIREBALL:
			var ice := effect.type == Effect.FROST
			var ink := Color("#b4f0ff") if ice else Color("#ffae60")
			var trail := Color("#528cbb") if ice else Color("#ce684d")
			var tail := effect.end - effect.start.direction_to(effect.end) * 20.0
			draw_line(tail, effect.end, Color(trail, 1.0 - t), 3, true)
			draw_arc(effect.end, lerpf(5, 17 if ice else effect.radius, t), 0, TAU, 28, Color(ink, 1-t), 2.5, true)
			_draw_spark(effect.end, 8 * (1-t), Color(ink, 1-t))
		Effect.MAGIC_RING:
			var r := effect.radius * lerpf(0.35, 1, t)
			draw_set_transform(effect.end, 0, Vector2(1, 0.55))
			draw_arc(Vector2.ZERO, r, 0, TAU, 48, Color(effect.tint, 1-t), 3, true)
			for i in 5:
				var point := Vector2.from_angle(TAU * i / 5 + t) * r
				_draw_spark(point, 5.0, Color(effect.tint, 1-t))
			draw_set_transform(Vector2.ZERO)
		Effect.BASH:
			var center := effect.start.lerp(effect.end, 0.8)
			_draw_spark(center, 3.0 + sin(t * PI) * 10.0, Color(SPARK, 1.0 - t))
		Effect.SLASH:
			var center := effect.start.lerp(effect.end, 0.72)
			var angle := (effect.end - effect.start).angle()
			draw_arc(center, 18.0 + t * 9.0, angle - 1.3 + t * 0.5, angle + t + 0.7, 15, Color(SPARK, 1.0 - t), 3, true)
		Effect.ARROW, Effect.PIERCING:
			var heading := effect.start.direction_to(effect.end)
			var tail := effect.start if effect.type == Effect.PIERCING else effect.end - heading * 23.0
			draw_line(tail, effect.end, Color(Figure.GOLD, 1.0 - t), 3, true)
			_draw_spark(effect.end, 6.0 * (1.0 - t), Color(SPARK, 1.0 - t))
		Effect.BOULDER, Effect.SPELL:
			var radius := lerpf(5.0, effect.radius, t)
			draw_circle(effect.end, radius, Color(effect.tint, 0.22 * (1.0 - t)))
			draw_arc(effect.end, radius, 0, TAU, 32, Color(effect.tint, 1.0 - t), 2, true)
			_draw_spark(effect.end, 7.0 * (1.0 - t), Color(SPARK, 1.0 - t))
		Effect.HEAL:
			var center := effect.end - Vector2(0, 13.0 * t)
			var mint := Color(Color("#91efac"), 1.0 - t)
			draw_line(center - Vector2(7, 0), center + Vector2(7, 0), mint, 4, true)
			draw_line(center - Vector2(0, 7), center + Vector2(0, 7), mint, 4, true)
			draw_arc(effect.end, 8.0 + 12.0 * t, 0, TAU, 24, mint, 2, true)
		Effect.SLAM:
			var radius := lerpf(6.0, maxf(25.0, effect.radius), t)
			draw_set_transform(effect.end + IMPACT_HEIGHT, 0, Vector2(1, 0.46))
			draw_arc(Vector2.ZERO, radius, 0, TAU, 32, Color(Color("#f8d78f"), 1.0 - t), 4, true)
			draw_set_transform(Vector2.ZERO)
			for i in 3:
				var dir := Vector2.from_angle(-PI * (i + 1) / 4.0)
				var point := effect.end + dir * 17.0 * t
				draw_circle(point, 3.0 * (1.0 - t), Color("#a1aba1"))
		Effect.DEPARTURE:
			for i in 7:
				var ray := Vector2.from_angle(i * TAU / 7.0 + 0.3)
				var point := effect.start + ray * (5.0 + 26.0 * t) - Vector2(0, 20.0 * t)
				_draw_spark(point, 1.0 + 4.5 * (1.0 - t), Color(SPARK if i % 2 == 0 else tint, 1.0 - t))
