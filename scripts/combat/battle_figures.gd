extends Node2D
## Presentation layer. Battle rules and damage timing belong to the model.
## All visual clocks advance only when the controller calls advance_visuals().

const CrowdDetail := preload("res://scripts/visuals/magic_age/crowd_detail.gd")
const Simulation := preload("res://scripts/combat/simulation.gd")
const Unit := preload("res://scripts/combat/unit.gd")
const Figure := preload("res://scripts/combat/unit_portrait.gd")
const Animator := preload("res://scripts/visuals/unit_animation.gd")
const SwordView := preload("res://scripts/visuals/wuji_sword_view.gd")
const VIEW_SCALE := preload("res://resources/visuals/battle_view_scale.tres")
const Basin := preload("res://scripts/visuals/battlefield_projection.gd")
const CastleLayout := preload("res://scripts/visuals/castle_visual_layout.gd")
const RecruitArt := preload("res://scripts/ui/recruit_art.gd")
const HeroArrivalArt := preload("res://scripts/visuals/hero_arrival_art.gd")
const HeroStage := preload("res://scripts/visuals/hero_presentation/hero_celestial_stage.gd")
const HeroManifestation := preload("res://scripts/visuals/hero_presentation/hero_manifestation.gd")
const HeroEvents := preload("res://scripts/visuals/hero_presentation/hero_event_art.gd")
const INTERFACE_FONT := preload("res://assets/fonts/interface.otf")
const SPARK := Color("#fff1b8")
const SHADOW := Color("#26253868")
const GATE_EXIT_SECONDS := 0.38
const HERO_ARRIVAL_SECONDS := HeroManifestation.DURATION
const IMPACT_HEIGHT := Vector2(0, 27)
const SWORDSMAN_COMMITTED_TRAVEL := 4.0
const JUDGMENT_DURATION := 0.69
const PIERCING_DURATION := 0.60
const JUDGMENT_POSE_SECONDS := 0.28
const PIERCING_POSE_SECONDS := 0.20

enum Effect { BASH, ARROW, SPELL, SLASH, HEAL, SLAM, DEPARTURE, BOULDER, PIERCING, FROST, FIREBALL, MAGIC_RING, CHAIN, BREATH, SIEGE, SWORD_ARRAY, SWORD_CONTACT, SWORD_GUARD, SWORD_DEPARTURE, WIND_BREATH, ROYAL_JUDGMENT, KNIGHT_SKILL_CONTACT, HERO_RECIPIENT }

class VisualEffect:
	var type: int
	var side: int
	var start: Vector2
	var end: Vector2
	var duration: float
	var radius := 0.0
	var age := 0.0
	var tint := Color.WHITE
	var ground_depth_scale := 1.0
	var ground_burst := Vector2.INF
	var artwork: Animator.Profile.Clip
	var artwork_transform := Transform2D.IDENTITY
	var casting_unit: Unit
	var rebirth_unit: Unit
	var breath_unit: Unit
	var breath_ray := Vector2.ZERO
	var patient: Unit
	var patient_reborn := false
	var motion: Script
	var skill_key: StringName
	var charged_contact := false
	var contact_facing := 1.0
	var contact_axis := Vector2.RIGHT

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
	var knight_skill: StringName
	var knight_skill_since := -INF
	var knight_skill_facing := 1.0
	var pending_skills: Array[StringName] = []
	var painted_contact_until := 0.0
	var frost_motion: Script
	var blessing_shield_motion: Script
	var stellar_shield_hp := 0.0
	var queen_restored := false
	var release_aim := Vector2.INF
	var aimed_sequence := -1
	var sword_guard_until := 0.0
	var shadow_radius := 17.0
	var last_position := Vector2.ZERO
	var gait_distance := 0.0
	var gait_cycles := 0.0
	var wheel_travel := 0.0
	var last_step_at := -INF
	var walking_facing := 1
	var turn_travel := 0.0
	var recovery_walk_distance := 0.0
	var recoil := Vector2.ZERO
	var contact_time := -INF


class HeroArrival:
	var unit: Unit
	var gate: Vector2
	var start: float
	var duration := HERO_ARRIVAL_SECONDS
	var portrait: Texture2D
	var crop: Rect2
	var tint: Color


var _actors: Dictionary[Unit, ActorState] = {}
var _departing: Dictionary[Unit, float] = {}
var _gate_offsets: Dictionary[Unit, Vector2] = {}
var _gate_start: Dictionary[Unit, float] = {}
var _hero_arrivals: Array[HeroArrival] = [null, null]
var _hero_stages: Dictionary[Unit, HeroStage] = {}
var _manifestations: Dictionary[Unit, HeroManifestation] = {}
var _hero_art := RecruitArt.new()
## Accents only. Body, actual contact and every real sword remain visible at Low.
@export_enum("Low", "Medium", "High") var effect_quality: int = 2

var _model: Simulation
var _clock := 0.0
var _effects: Array[VisualEffect] = []


func _init() -> void:
	# Detailed painted equipment is usually drawn smaller than its imported PNG.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func bind(model: Simulation) -> void:
	if is_instance_valid(_model):
		_model.recruited.disconnect(_on_recruited)
		_model.hero_recruited.disconnect(_on_hero_recruited)
		_model.attacked.disconnect(_on_attacked)
		_model.sword_landed.disconnect(_on_sword_landed)
		_model.skill_effect.disconnect(_on_skill_effect)
		_model.skill_performed.disconnect(_on_skill)
		_model.knight_hero_skill_resolved.disconnect(_on_knight_hero_skill)
		_model.unit_removed.disconnect(_on_removed)
		_model.health_restored.disconnect(_on_health_restored)
		_model.blessing_shield_applied.disconnect(_on_blessing_shield)
		_model.hero_magic_recipient.disconnect(_on_hero_magic_recipient)
		_model.damage_settled.disconnect(_on_hero_shield_hit)
	_model = model
	if is_instance_valid(_model):
		_model.recruited.connect(_on_recruited)
		_model.hero_recruited.connect(_on_hero_recruited)
		_model.attacked.connect(_on_attacked)
		_model.sword_landed.connect(_on_sword_landed)
		_model.skill_effect.connect(_on_skill_effect)
		_model.skill_performed.connect(_on_skill)
		_model.knight_hero_skill_resolved.connect(_on_knight_hero_skill)
		_model.unit_removed.connect(_on_removed)
		_model.health_restored.connect(_on_health_restored)
		_model.blessing_shield_applied.connect(_on_blessing_shield)
		_model.hero_magic_recipient.connect(_on_hero_magic_recipient)
		_model.damage_settled.connect(_on_hero_shield_hit)
	reset_visuals()


func reset_visuals() -> void:
	_clock = 0.0
	_effects.clear()
	_actors.clear()
	_departing.clear()
	_gate_offsets.clear()
	_gate_start.clear()
	clear_hero_arrivals()
	queue_redraw()


## Ambient movement such as orbiting stars continues across changes of body pose.
func presentation_seconds() -> float:
	return _clock


func advance_visuals(delta: float) -> void:
	if not _model or _model.paused or _model.winner != -1 or delta <= 0:
		return
	if _model.units.is_empty() and _effects.is_empty() and _departing.is_empty() and _model.sword_flight.shots.is_empty():
		return
	_clock += delta
	for side in 2:
		var arrival := _hero_arrivals[side]
		if arrival and _clock - arrival.start >= arrival.duration:
			_hero_arrivals[side] = null
	for unit: Unit in _gate_start.keys():
		if _clock - _gate_start[unit] >= GATE_EXIT_SECONDS:
			_gate_start.erase(unit)
			_gate_offsets.erase(unit)
	for unit in _model.units:
		if unit.hp > 0.0 and HeroArrivalArt.STAGED.has(unit.stats.id):
			if not _hero_stages.has(unit):
				_mount_hero_stage(unit, false)
			_hero_stages[unit].sample(_clock, _ground_foot(unit), _accent_quality())
		if unit.hp > 0.0 and HeroArrivalArt.SHEETS.has(unit.stats.id):
			if not _manifestations.has(unit):
				_mount_manifestation(unit, false)
			_manifestations[unit].sample(_clock, _body_foot(unit), unit.facing, _accent_quality())
		var state := _state_for(unit)
		if state.stellar_shield_hp > 0.0 and unit.effects.shield_hp <= 0.0:
			_recipient_effect(unit, &"star_departed", visual_hit_point(unit), 0.37)
			state.stellar_shield_hp = 0.0
			state.blessing_shield_motion = null
		if state.sword_guard_until > _clock and (unit.effects.shield_hp <= 0.0
				or unit.effects.shield_left > state.sword_guard_until - _clock + delta * 1.5):
			state.sword_guard_until = 0.0
		var step_distance := 0.0
		if state.gait_distance > 0.0:
			var velocity := unit.voluntary_velocity
			if unit.moving and not velocity.is_zero_approx():
				var travel := (unit.position - state.last_position).dot(velocity.normalized())
				step_distance = clampf(travel, 0.0, velocity.length() * delta)
				var cycle_step := step_distance / state.gait_distance
				# Ranged units keep facing the threat while stepping backwards.
				if unit.stats.id == &"swordsman":
					if cycle_step > 0.0:
						state.last_step_at = _clock
					if unit.facing == state.walking_facing:
						state.turn_travel = 0.0
					else:
						# A sideways collision or a one-tick retarget cannot flip
						# the illustration. A committed turn needs four units.
						state.turn_travel += maxf(0.0, velocity.normalized().x * unit.facing) * cycle_step * state.gait_distance
						if state.turn_travel >= SWORDSMAN_COMMITTED_TRAVEL:
							state.walking_facing = unit.facing
							state.turn_travel = 0.0
				elif velocity.x * unit.facing < 0:
					cycle_step = -cycle_step
				if unit.stats.id == &"catapult":
					# Keep the spoke orientation when motion gives way to a shot.
					state.wheel_travel += cycle_step * state.gait_distance
				state.gait_cycles = fposmod(state.gait_cycles + cycle_step, 1.0)
			state.last_position = unit.position
		if not state.pending_skills.is_empty() and Animator.action_for(unit) != &"attack" and _clock >= state.skill_until:
			_start_skill(unit, state, state.pending_skills.pop_front())
		var action := Animator.action_for(unit, state.skill if _clock < state.skill_until else &"")
		if unit.stats.id == &"swordsman":
			if action == &"walk" and unit.attack_phase == Unit.AttackPhase.RECOVERY:
				# During recovery, the model may briefly reposition less than
				# one pixel. Wait for a visible step before lifting the feet.
				state.recovery_walk_distance += step_distance
				if state.action != &"walk" and state.recovery_walk_distance < SWORDSMAN_COMMITTED_TRAVEL:
					action = &"idle"
			else:
				state.recovery_walk_distance = 0.0
			if action == &"attack":
				state.walking_facing = unit.attack_facing
				state.turn_travel = 0.0
			elif action == &"idle" and state.action == &"walk" and _clock - state.last_step_at < 0.075:
				action = &"walk"  # Brief separation stops hold the last planted foot.
		if state.action != action:
			state.since = state.skill_since if action in [&"skill", &"cast"] else _clock
			state.action = action
	for unit: Unit in _departing.keys():
		if _clock - _departing[unit] >= Animator.action_duration(&"die", Animator.profile_for(unit.stats.id)):
			_departing.erase(unit)
			_gate_offsets.erase(unit)
	for index in range(_effects.size() - 1, -1, -1):
		var effect := _effects[index]
		if effect.rebirth_unit:
			if effect.rebirth_unit.hp <= 0.0:
				_effects.remove_at(index)
				continue
			var offset := visual_hit_point(effect.rebirth_unit) - effect.end
			effect.start += offset
			effect.end += offset
			effect.artwork_transform.origin += offset
		if effect.breath_unit:
			var source := effect.breath_unit
			if source.hp > 0:
				# A held ordinary wind-up can win the body pose on the same
				# tick. Sample the painted lips after actor states are updated.
				var pose := _state_for(source)
				var profile := Animator.profile_for(source.stats.id)
				var timing := source.stats.attack_timing
				var attachment := _unit_attachment(source)
				if effect.type == Effect.WIND_BREATH:
					# Keep the released jet on the painted moving lips. Its downstream
					# pressure mark stays at the contact actually resolved by the model.
					var mouth: Vector2 = effect.motion.breath_mouth(profile, pose.action, _clock - pose.since,
							source.attack_progress(), timing.hit_ratio, timing.follow_through_end_ratio, pose.release_aim)
					effect.start = attachment * mouth
				else:
					var mouth: Vector2 = effect.motion.breath_mouth(profile, pose.action, _clock - pose.since,
							source.attack_progress(), timing.hit_ratio, timing.follow_through_end_ratio)
					effect.start = attachment * mouth
					effect.end = effect.start + effect.breath_ray
			else:
				# The already emitted plume finishes fading where the bearer fell.
				effect.breath_unit = null
		if effect.patient:
			if effect.patient.hp <= 0.0 or effect.patient.reborn != effect.patient_reborn:
				_effects.remove_at(index)
				continue
			effect.end = visual_hit_point(effect.patient)
		if effect.casting_unit:
			if not effect.casting_unit.sword_art.casting:
				_effects.remove_at(index)
				continue
			effect.age = effect.casting_unit.sword_art.elapsed
		else:
			effect.age += delta
		if effect.age >= effect.duration:
			_effects.remove_at(index)
	queue_redraw()


func _state_for(unit: Unit) -> ActorState:
	if not _actors.has(unit):
		var state := ActorState.new()
		var profile := Animator.profile_for(unit.stats.id)
		state.gait_distance = profile.gait_cycle_distance
		state.walking_facing = unit.facing
		state.last_position = unit.position
		if profile.standee_for(unit.side):
			var span := profile.standee_rect().size.x * profile.scale_factor
			var fraction := 0.17 if unit.stats.layer == Unit.Stats.AIR else 0.24
			state.shadow_radius = clampf(span * fraction, 14.0, 28.0)
		state.since = _clock
		_actors[unit] = state
	return _actors[unit]


func _on_skill(unit: Unit, skill: StringName) -> void:
	var profile := Animator.profile_for(unit.stats.id)
	if _uses_knight_skill_art(profile.active_motion(), skill):
		return
	var state := _state_for(unit)
	if skill in [&"barrier", &"sword_guard", &"rebirth"]:
		state.blessing_shield_motion = null
		state.stellar_shield_hp = 0.0
	if skill == &"rebirth":
		state.pending_skills.clear()
		_start_skill(unit, state, skill)
		return
	if Animator.has_named_pose(profile, skill):
		# Keep the locked ordinary attack's release pose. A dedicated clip gets
		# its own playback time when the body is free; its effect appears now.
		if skill not in state.pending_skills:
			state.pending_skills.append(skill)
	elif state.pending_skills.is_empty() and not (_clock < state.skill_until and Animator.has_named_pose(profile, state.skill)):
		_start_skill(unit, state, skill)


func _start_skill(unit: Unit, state: ActorState, skill: StringName) -> void:
	state.skill = skill
	state.skill_since = _clock
	var profile := Animator.profile_for(unit.stats.id)
	var action := Animator.skill_action(skill)
	state.skill_until = _clock + Animator.action_duration(action, profile, false, skill)
	if state.action == action:
		state.since = _clock


func _on_recruited(side: int) -> void:
	# The signal follows a successful purchase and append. Only the drawing
	# travels from the painted doorway to the existing free spawn position.
	var unit := _model.units.back() as Unit
	_gate_offsets[unit] = CastleLayout.gate_floor(side, _model.ages[side]) - CastleLayout.ground_in_front_of_castles(unit.position)
	_gate_start[unit] = _clock


func _on_hero_recruited(unit: Unit) -> void:
	var arrival := HeroArrival.new()
	var id := unit.stats.id
	arrival.unit = unit
	arrival.gate = CastleLayout.gate_floor(unit.side, _model.ages[unit.side])
	arrival.start = _clock
	if HeroArrivalArt.STAGED.has(id):
		_mount_hero_stage(unit, true)
		arrival.duration = _hero_stages[unit].profile.duration
	elif HeroArrivalArt.SHEETS.has(id):
		_mount_manifestation(unit, true)
	arrival.tint = Figure.GOLD.lerp(Animator.profile_for(id).effect_color, 0.46)
	arrival.portrait = _hero_art.portrait_for(id)
	if arrival.portrait:
		var size := arrival.portrait.get_size()
		var span := minf(size.x, size.y) / maxf(1.8, _hero_art.zoom_for(id) * 0.85)
		var center := _hero_art.focus_for(id) * size
		arrival.crop = Rect2((center - Vector2.ONE * span * 0.5).clamp(Vector2.ZERO, size - Vector2.ONE * span),
				Vector2.ONE * span)
	# Use one gate cue per side; another enlistment replaces it without covering
	# the opposite player's view or stacking effects at the same doorway.
	_hero_arrivals[unit.side] = arrival
	queue_redraw()


func _mount_manifestation(unit: Unit, entering: bool) -> void:
	var layer := HeroManifestation.new()
	layer.configure(unit.stats.id, _clock if entering else _clock-HeroManifestation.DURATION)
	add_child(layer)
	_manifestations[unit] = layer
	layer.sample(_clock, _body_foot(unit), unit.facing, _accent_quality())


func _mount_hero_stage(unit: Unit, entering: bool) -> void:
	var stage := HeroStage.new()
	var spec: HeroStage.Profile = HeroArrivalArt.STAGED[unit.stats.id]
	stage.configure(spec, 1.0 if unit.side == Simulation.BLUE else -1.0,
			_clock if entering else _clock - spec.duration)
	add_child(stage)
	_hero_stages[unit] = stage
	stage.sample(_clock, _ground_foot(unit), _accent_quality())


func hero_presentation(unit: Unit) -> HeroStage:
	return _hero_stages.get(unit)


func clear_hero_arrivals() -> void:
	for layer: HeroManifestation in _manifestations.values():
		layer.hide()
		layer.queue_free()
	_manifestations.clear()
	for stage: HeroStage in _hero_stages.values():
		stage.hide()
		stage.queue_free()
	_hero_stages.clear()
	_hero_arrivals.fill(null)
	queue_redraw()


func hero_arrival_progress(side: int) -> float:
	var arrival := _hero_arrivals[side]
	if not arrival or not is_instance_valid(_model) or _model.winner != -1 or arrival.unit.hp <= 0:
		return -1.0
	return clampf((_clock - arrival.start) / arrival.duration, 0.0, 1.0)


func hero_arrival_unit(side: int) -> Unit:
	return _hero_arrivals[side].unit if hero_arrival_progress(side) >= 0.0 else null


func _gate_offset(unit: Unit) -> Vector2:
	if not _gate_offsets.has(unit):
		return Vector2.ZERO
	if not _gate_start.has(unit):
		return _gate_offsets[unit] # A fallen unit fades in place.
	var progress := smoothstep(0.0, GATE_EXIT_SECONDS, _clock - _gate_start[unit])
	return _gate_offsets[unit] * (1.0 - progress)


func _ground_foot(unit: Unit) -> Vector2:
	return CastleLayout.ground_in_front_of_castles(unit.position) + _gate_offset(unit)


func _body_foot(unit: Unit) -> Vector2:
	var stage := hero_presentation(unit)
	var descent := Vector2.UP * stage.body_lift if stage else Vector2.ZERO
	return _ground_foot(unit) + (unit.visual_position() - unit.position) + descent


func _recoil_offset(unit: Unit, state: ActorState) -> Vector2:
	var age := _clock - state.contact_time
	if age >= 0.16 or unit.hurt_flash <= 0.0 or unit.is_attacking():
		return Vector2.ZERO
	# Short yield, slower recovery. The planted shadow and the world-space
	# contact point stay fixed even when the painted figure yields to a blow.
	return state.recoil * smoothstep(0.0, 0.035, age) * (1.0 - smoothstep(0.035, 0.16, age))


func _remember_contact(victim: Unit, origin: Vector2) -> void:
	if victim.stats.id not in [&"swordsman", &"mage", &"wyvern"]:
		return
	var direction := origin.direction_to(victim.visual_position())
	var state := _state_for(victim)
	state.recoil = direction * Vector2(4.0, 2.5)
	state.contact_time = _clock


func _on_removed(unit: Unit) -> void:
	if _manifestations.has(unit):
		_manifestations[unit].hide()
		_manifestations[unit].queue_free()
		_manifestations.erase(unit)
	var stage := hero_presentation(unit)
	if stage:
		stage.hide()
		stage.queue_free()
		_hero_stages.erase(unit)
	var arrival := _hero_arrivals[unit.side]
	if arrival and arrival.unit == unit:
		_hero_arrivals[unit.side] = null
	if _gate_start.has(unit):
		_gate_offsets[unit] = _gate_offset(unit)
		_gate_start.erase(unit)
	if stage and stage.body_lift > 0.0:
		_gate_offsets[unit] = _gate_offset(unit) + Vector2.UP * stage.body_lift
	_actors.erase(unit)
	_departing[unit] = _clock
	var at := visual_hit_point(unit)
	var profile := Animator.profile_for(unit.stats.id)
	if unit.sword_art:
		_effects.append(VisualEffect.new(Effect.SWORD_DEPARTURE, unit.side, at, at, 0.63))
	elif not profile.active_motion():
		_effects.append(VisualEffect.new(Effect.DEPARTURE, unit.side, at, at, 0.63))
	queue_redraw()


func _on_health_restored(patient: Unit, amount: float) -> void:
	if amount <= 0.0 or patient.hp <= 0.0:
		return
	# The model merges restoration by patient and emits the actual capped gain.
	# A clustered heal produces one recipient bloom per life that gained health.
	var at := visual_hit_point(patient)
	var effect := VisualEffect.new(Effect.HEAL, patient.side, at, at, 0.55)
	effect.patient = patient
	effect.patient_reborn = patient.reborn
	var state := _state_for(patient)
	if state.queen_restored:
		state.queen_restored = false
		effect.type = Effect.HERO_RECIPIENT
		effect.skill_key = &"queen_restored"
	else:
		effect.motion = Animator.profile_for(&"priest").active_motion()
	_effects.append(effect)
	queue_redraw()


## A concurrent regular attack retains its body pose even when a ward has been
## accepted. Send the gift from the hand that is actually visible this tick.
func _blessing_origin(unit: Unit) -> Vector2:
	var profile := Animator.profile_for(unit.stats.id)
	var body := _unit_attachment(unit)
	var timing := unit.stats.attack_timing
	if timing and unit.attack_phase in [Unit.AttackPhase.WINDUP, Unit.AttackPhase.FOLLOW_THROUGH]:
		return body * Animator.weapon_point(profile, 0.0, unit.attack_progress(), timing.hit_ratio, timing.follow_through_end_ratio)
	return body * Animator.skill_release_point(profile, &"blessing")


func _on_blessing_shield(caster: Unit, recipient: Unit) -> void:
	var state := _state_for(recipient)
	state.sword_guard_until = 0.0
	state.blessing_shield_motion = Animator.profile_for(caster.stats.id).active_motion()
	if caster.stats.dome_shield > 0.0:
		state.stellar_shield_hp = recipient.effects.shield_hp
		var socket := _blessing_origin(caster)
		_recipient_effect(recipient, &"star_arrived", socket, 0.46)
	queue_redraw()


func _on_hero_shield_hit(recipient: Unit, _lost: float, _kind: StringName, blocked: bool) -> void:
	if not blocked or not _actors.has(recipient):
		return
	var state := _actors[recipient]
	if state.stellar_shield_hp <= recipient.effects.shield_hp:
		return
	state.stellar_shield_hp = recipient.effects.shield_hp
	_recipient_effect(recipient, &"star_blocked", visual_hit_point(recipient), 0.31)
	if state.stellar_shield_hp <= 0.0:
		state.blessing_shield_motion = null


func _on_hero_magic_recipient(caster: Unit, skill: StringName, recipient: Unit) -> void:
	if skill == &"queen_restored":
		_state_for(recipient).queen_restored = true
	else:
		var contact := &"storm_contact" if skill == &"storm" else &"breath_contact"
		_recipient_effect(recipient, contact, visual_hit_point(caster), 0.47)


func _recipient_effect(recipient: Unit, skill: StringName, from: Vector2, duration: float) -> void:
	var effect := VisualEffect.new(Effect.HERO_RECIPIENT, recipient.side, from, visual_hit_point(recipient), duration)
	effect.skill_key = skill
	# A settled offensive hit stays visible even if this contact was lethal.
	if skill in [&"star_arrived", &"star_blocked", &"star_departed"]:
		effect.patient = recipient
		effect.patient_reborn = recipient.reborn
	_effects.append(effect)
	queue_redraw()


func _on_attacked(side: int, kind: int, origin: Vector2, target: Vector2) -> void:
	var type: Effect
	var seconds := 0.24
	match _model.unit_types[kind].id:
		&"wyvern":
			type = Effect.WIND_BREATH
			seconds = 0.36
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
		&"wuji_sword_immortal": return # Real flight and arrival have their own rendering path.
		&"priest": return # Only actual restoration shows a green cross on the patient.
		&"golem":
			type = Effect.SLAM
			seconds = 0.38
		_: type = Effect.SLASH
	var stats := _model.unit_types[kind]
	var profile := Animator.profile_for(stats.id)
	var source := _at_position(origin, side, kind)
	var facing := 1.0 if target.x > origin.x or (target.x == origin.x and side == Simulation.BLUE) else -1.0
	var body := _unit_attachment(source) if source else _attachment_transform(stats, CastleLayout.ground_in_front_of_castles(origin), facing)
	var contact := _target_contact(target, 1 - side, type == Effect.SLAM)
	var weapon_point := profile.weapon_anchor
	var motion := profile.active_motion()
	if motion and stats.attack_timing:
		var timing := stats.attack_timing
		var local_aim := Vector2.INF
		if source and motion.has_method(&"weapon_point_aimed"):
			local_aim = body.affine_inverse() * contact
			var state := _state_for(source)
			state.release_aim = local_aim
			state.aimed_sequence = source.attack_sequence
		weapon_point = Animator.weapon_point(profile, 0.0, timing.hit_ratio, timing.hit_ratio, timing.follow_through_end_ratio, local_aim)
	var anchor := body * weapon_point
	var victim := _at_position(target, 1 - side)
	if victim:
		_remember_contact(victim, origin)
		if motion:
			_state_for(victim).painted_contact_until = _clock + Animator.action_duration(&"hit")
		# An unsuccessful weaker chill does not replace the paint on an existing slow.
		if stats.frost_duration > 0 and is_equal_approx(victim.effects.frost_left, stats.frost_duration) and is_equal_approx(victim.effects.frost_interval, stats.frost_interval_factor):
			_state_for(victim).frost_motion = motion
	var effect := VisualEffect.new(type, side, anchor, contact, seconds)
	if type == Effect.WIND_BREATH:
		effect.breath_unit = source
	effect.motion = motion
	effect.contact_facing = signf(body.x.x)
	# A successful charge has just consumed its stored distance and started its
	# own cooldown before the model emits attacked. A later ordinary thrust has not.
	effect.charged_contact = (source != null and stats.charge_cooldown > 0.0
			and is_equal_approx(source.charge_left, stats.charge_cooldown))
	effect.tint = profile.effect_color
	# A counted cleave already has its own skill event; the charging hits are single target.
	var area_radius := stats.splash if stats.cleave_after > 0 else maxf(stats.splash, stats.secondary_radius)
	effect.radius = maxf(12, area_radius)
	if area_radius > 0 and victim:
		effect.ground_burst = _ground_foot(victim)
		effect.radius = area_radius
	_effects.append(effect)
	queue_redraw()


func _on_sword_landed(shot: Simulation.SwordFlight.Shot) -> void:
	var point := _sword_destination(shot)
	if shot.target:
		_remember_contact(shot.target, shot.start)
		_state_for(shot.target).painted_contact_until = _clock + Animator.action_duration(&"hit")
	_effects.append(VisualEffect.new(Effect.SWORD_CONTACT, shot.side, point, point, 0.19))
	queue_redraw()


func _sword_destination(shot: Simulation.SwordFlight.Shot) -> Vector2:
	if shot.target:
		return visual_hit_point(shot.target)
	return CastleLayout.gate_impact(shot.castle_side, shot.goal, _model.ages[shot.castle_side]) if shot.castle_side >= 0 else CastleLayout.ground_in_front_of_castles(shot.goal)


func _sword_origin(shot: Simulation.SwordFlight.Shot) -> Vector2:
	var start := CastleLayout.ground_in_front_of_castles(shot.start)
	if shot.wave == 0:
		var profile := Animator.profile_for(shot.source.stats.id)
		# The shooter can move or die during flight. Sample its original release
		# time and stored foot/facing; only the destination follows a live body.
		var release_lift := profile.hover_lift(_clock - shot.elapsed, shot.source.serial)
		var lift := release_lift * profile.scale_factor * battle_zoom(shot.source.stats) * body_height_scale()
		start = _attachment_transform(shot.source.stats, start - Vector2(0, lift), shot.facing) * profile.weapon_anchor
	return start


func _draw_sword(shot: Simulation.SwordFlight.Shot) -> void:
	var start := _sword_origin(shot)
	var end := _sword_destination(shot)
	var tip := start.lerp(end, shot.progress())
	SwordView.draw_sword(self, tip, end - start, shot.side, shot.wave > 0, _accent_quality())


static func _uses_knight_skill_art(motion: Script, skill: StringName) -> bool:
	if not motion:
		return false
	return (skill == &"royal_judgment" and motion.has_method(&"draw_judgment_release")) \
			or (skill == &"piercing" and motion.has_method(&"draw_skill_contact"))


func _on_knight_hero_skill(unit: Unit, skill: StringName, victims: Array[Unit]) -> void:
	var profile := Animator.profile_for(unit.stats.id)
	var motion := profile.active_motion()
	if victims.is_empty() or not _uses_knight_skill_art(motion, skill):
		return
	var judgment := skill == &"royal_judgment"
	var toward := signf(victims[0].position.x - unit.position.x)
	var facing := float(unit.facing) if is_zero_approx(toward) else toward
	var state := _state_for(unit)
	state.knight_skill = skill
	state.knight_skill_since = _clock
	state.knight_skill_facing = facing
	var caster_foot := _body_foot(unit) - Vector2(0, _bob(unit, profile, _swing(unit), battle_zoom(unit.stats) * body_height_scale()))
	var body := _attachment_transform(unit.stats, caster_foot, facing)
	var local_anchor: Vector2 = motion.judgment_tip(profile, 0.0) if judgment else motion.piercing_point(profile)
	var start := body * local_anchor
	var end := _ground_foot(unit) if judgment else visual_hit_point(victims.back())
	var lifetime := JUDGMENT_DURATION if judgment else PIERCING_DURATION
	var cast := VisualEffect.new(Effect.ROYAL_JUDGMENT if judgment else Effect.PIERCING, unit.side, start, end, lifetime)
	cast.motion = motion
	cast.skill_key = skill
	cast.contact_facing = facing
	_effects.append(cast)
	var axis := Vector2(facing, 0) if judgment or start.is_equal_approx(end) else start.direction_to(end)
	for victim in victims:
		var point := visual_hit_point(victim)
		var burst := VisualEffect.new(Effect.KNIGHT_SKILL_CONTACT, unit.side, start, point, lifetime)
		burst.motion = motion
		burst.skill_key = skill
		burst.contact_facing = facing
		burst.contact_axis = axis
		_effects.append(burst)
	queue_redraw()


func _on_skill_effect(unit: Unit, skill: StringName, origin: Vector2, target: Vector2, extent: float) -> void:
	var profile := Animator.profile_for(unit.stats.id)
	if _uses_knight_skill_art(profile.active_motion(), skill):
		return # Handled once per cast from the authoritative victim list.
	var body := _unit_attachment(unit)
	var start := CastleLayout.ground_in_front_of_castles(origin)
	var end := CastleLayout.ground_in_front_of_castles(target)
	match skill:
		&"sword_array":
			start = end
		&"ward", &"blessing":
			start = _ground_foot(unit)
			end = start
			var motion := profile.active_motion()
			if skill == &"blessing" and motion and motion.has_method(&"skill_release_anchor"):
				start = _blessing_origin(unit)
		&"storm", &"cleave":
			start = _target_contact(target, 1 - unit.side, true)
			end = start
		&"royal_judgment":
			start = body * profile.weapon_anchor
			end = _target_contact(target, 1 - unit.side)
		&"piercing", &"siege":
			var timing := unit.stats.attack_timing
			var anchor := profile.weapon_anchor
			var motion := profile.active_motion()
			if skill == &"piercing" and motion and motion.has_method(&"piercing_point"):
				anchor = motion.piercing_point(profile)
			elif timing and (unit.stats.piercing_targets > 0 or unit.stats.siege_charge_cooldown > 0):
				anchor = Animator.weapon_point(profile, 0, timing.hit_ratio, timing.hit_ratio, timing.follow_through_end_ratio)
			start = body * anchor
			end = _target_contact(target, 1 - unit.side)
		&"chain":
			# Both endpoints of a lightning jump are victims of an already resolved hit.
			start = _target_contact(origin, 1 - unit.side)
			end = _target_contact(target, 1 - unit.side)
		&"breath":
			start = body * Animator.skill_release_point(profile, skill)
			end = start + Basin.ground(target) - Basin.ground(origin)
		&"barrier", &"rebirth", &"sword_guard":
			start = visual_hit_point(unit)
			end = start
			if skill == &"sword_guard":
				extent = 32.0 * body.x.length()
	# Area spells retain their ground center and radius. Paths and authored
	# effects share exactly the same visible endpoints and original event time.
	var facing := signf(body.x.x)
	var caster_scale := Vector2(body.x.length(), body.y.length())
	var effect := make_skill_effect(profile, skill, unit.side, start, end, extent, facing, false, body.origin, Vector2.ZERO, caster_scale)
	if skill in [&"sword_array", &"storm", &"cleave", &"ward", &"blessing", &"breath"]:
		effect.ground_depth_scale = Basin.DEPTH_SCALE
	if skill == &"sword_guard" and effect.type == Effect.SWORD_GUARD and not effect.artwork:
		_state_for(unit).sword_guard_until = _clock + unit.effects.shield_left
		# The live shield is attached to its bearer until consumed or expired.
		return
	if skill == &"sword_array":
		effect.casting_unit = unit
		effect.duration = unit.stats.volley_duration
	elif skill == &"rebirth":
		effect.rebirth_unit = unit
	elif skill == &"breath" and not effect.artwork and effect.motion and effect.motion.has_method(&"breath_mouth"):
		effect.breath_unit = unit
		effect.breath_ray = end - start
	_effects.append(effect)
	queue_redraw()


static func make_skill_effect(profile: Animator.Profile, skill: StringName, side: int, origin: Vector2,
		target: Vector2, extent: float, facing: float, force_vector := false, caster := Vector2.INF,
		path_lift := IMPACT_HEIGHT, caster_scale := Vector2.ONE) -> VisualEffect:
	var type := Effect.MAGIC_RING
	match skill:
		&"sword_array": type = Effect.SWORD_ARRAY
		&"sword_guard": type = Effect.MAGIC_RING if force_vector else Effect.SWORD_GUARD
		&"chain": type = Effect.CHAIN
		&"breath": type = Effect.BREATH
		&"siege": type = Effect.SIEGE
		&"piercing": type = Effect.PIERCING
		&"royal_judgment": type = Effect.SLASH
	var effect: VisualEffect
	if type in [Effect.MAGIC_RING, Effect.SWORD_ARRAY, Effect.SWORD_GUARD]:
		effect = VisualEffect.new(type, side, origin, target, 0.65)
	else:
		effect = VisualEffect.new(type, side, origin - path_lift, target - path_lift,
				0.3 if type == Effect.PIERCING else 0.35)
	effect.radius = extent
	effect.skill_key = skill
	if not force_vector and profile:
		var motion := profile.active_motion()
		if motion and (motion.has_method(&"draw_skill_effect") or (type == Effect.SLASH and motion.has_method(&"draw_impact"))):
			effect.motion = motion
	match skill:
		&"rebirth": effect.tint = Color("#ffcc74")
		&"storm": effect.tint = Color("#ac8cff")
		&"cleave": effect.tint = Color("#d9c3ff")
		&"sword_guard": effect.tint = SwordView.JADE
		&"barrier": effect.tint = Color("#9adffc")
		&"blessing": effect.tint = Color("#9ee69d")
		&"ward": effect.tint = Color("#71cba8")
	var visual := profile.skill_visual(skill) if profile and not force_vector else null
	if visual and visual.effect_clip and visual.effect_clip.is_valid_for(false):
		effect.artwork = visual.effect_clip
		effect.duration = effect.artwork.duration()
		effect.artwork_transform = visual.effect_transform(origin if caster == Vector2.INF else caster, origin, target, facing, caster_scale)
	return effect


func _attachment_transform(stats: Unit.Stats, foot: Vector2, facing: float) -> Transform2D:
	var profile := Animator.profile_for(stats.id)
	var zoom := battle_zoom(stats) * profile.scale_factor
	return Transform2D(Vector2(facing * zoom, 0), Vector2(0, zoom * body_height_scale()), foot).translated_local(profile.foot_offset)


func _unit_attachment(unit: Unit) -> Transform2D:
	var profile := Animator.profile_for(unit.stats.id)
	var lift := _bob(unit, profile, _swing(unit), battle_zoom(unit.stats) * body_height_scale())
	var swinging := unit.attack_phase in [Unit.AttackPhase.WINDUP, Unit.AttackPhase.FOLLOW_THROUGH]
	return _attachment_transform(unit.stats, _body_foot(unit) - Vector2(0, lift), unit.attack_facing if swinging else unit.facing)


func visual_hit_point(unit: Unit) -> Vector2:
	return _unit_attachment(unit) * Animator.profile_for(unit.stats.id).hit_anchor


## Align floating settlements above the same health strip drawn for this figure,
## including a flying unit's altitude and its current animation offset.
func visual_caption_anchor(unit: Unit) -> Vector2:
	var profile := Animator.profile_for(unit.stats.id)
	var zoom := battle_zoom(unit.stats)
	var depth_scale := body_height_scale()
	var bob := _bob(unit, profile, _swing(unit), zoom * depth_scale)
	var bar := health_bar_rect(profile, unit.side, unit.stats.is_hero(), bob, depth_scale, zoom)
	return _body_foot(unit) + Vector2(bar.get_center().x, bar.position.y)


## Match only the exact position supplied by an existing model event.
func _at_position(at: Vector2, side: int, kind := -1) -> Unit:
	for unit in _model.units:
		if unit.side == side and (kind == -1 or unit.kind == kind) and unit.visual_position() == at:
			return unit
	return null


func _target_contact(at: Vector2, side: int, on_ground := false) -> Vector2:
	var unit := _at_position(at, side)
	if unit:
		return _ground_foot(unit) if on_ground else visual_hit_point(unit)
	if at == _model._castle_edge(side, at.y):
		return CastleLayout.gate_impact(side, at, _model.ages[side])
	var ground := CastleLayout.ground_in_front_of_castles(at)
	return ground if on_ground else ground - IMPACT_HEIGHT


func _draw() -> void:
	if not is_instance_valid(_model):
		return
	for effect in _effects:
		if effect.type == Effect.SWORD_ARRAY and effect.casting_unit.sword_art.casting:
			draw_skill_effect(self, effect, Transform2D.IDENTITY, _accent_quality())
		if effect.type == Effect.ROYAL_JUDGMENT:
			effect.motion.draw_judgment_ground(self, effect.end, effect.contact_facing, effect.age, _accent_quality())
		if effect.ground_burst.is_finite():
			_draw_ground_burst(effect)
	var ordered := _drawing_order()
	CrowdDetail.update(self, ordered.size())
	# Draw all ground contact marks below all bodies, including aerial shadows.
	for unit in ordered:
		if not _departing.has(unit):
			_draw_shadow(unit)
	draw_set_transform(Vector2.ZERO)
	_draw_protection_marks()
	for unit in ordered:
		if _departing.has(unit):
			var profile := Animator.profile_for(unit.stats.id)
			var elapsed := _clock - _departing[unit]
			var zoom := battle_zoom(unit.stats)
			var lift := profile.hover_lift(_departing[unit], unit.serial) * profile.scale_factor * zoom * body_height_scale()
			var foot := _body_foot(unit) - Vector2(0, lift)
			draw_set_transform_matrix(battle_body_transform(profile, foot, unit.facing, zoom, &"die", elapsed))
			Animator.draw_actor(self, profile, unit.kind, unit.side, &"die", elapsed, 0, 0.3, 0.65)
		else:
			_draw_unit(unit)
	draw_set_transform(Vector2.ZERO)
	for shot in _model.sword_flight.shots:
		_draw_sword(shot)
	for effect in _effects:
		if effect.type != Effect.SWORD_ARRAY:
			_draw_effect(effect)
	_draw_hero_arrival_badges()


func _draw_hero_arrival_badges() -> void:
	for side in 2:
		var progress := hero_arrival_progress(side)
		if progress < 0.0:
			continue
		var arrival := _hero_arrivals[side]
		# The staged cue follows the character throughout the entrance.
		if _hero_stages.has(arrival.unit):
			continue
		var alpha := smoothstep(0.0, 0.12, progress) * (1.0 - smoothstep(0.55, 1.0, progress))
		if alpha <= 0.0:
			continue
		_draw_hero_arrival_badge(arrival, alpha, progress)


func _draw_hero_arrival_badge(arrival: HeroArrival, alpha: float, progress: float) -> void:
	var direction := 1.0 if arrival.unit.side == Simulation.BLUE else -1.0
	var center := arrival.gate + Vector2(direction * 210.0, -221.0 - 9.0 * progress)
	var plaque := Rect2(center - Vector2(98, 28), Vector2(196, 56))
	var border := Color(arrival.tint.lightened(0.25), alpha)
	draw_rect(plaque, Color(Color("#221e37"), 0.87 * alpha))
	draw_rect(plaque, border, false, 2.0)
	var medallion := Rect2(plaque.position + Vector2(5, 5), Vector2(46, 46))
	if arrival.portrait:
		draw_texture_rect_region(arrival.portrait, medallion, arrival.crop, Color(Color.WHITE, alpha))
	else:
		_draw_spark(self, medallion.get_center(), 12.0, border)
	draw_rect(medallion, border, false, 1.25)
	draw_string(INTERFACE_FONT, plaque.position + Vector2(59, 35), arrival.unit.stats.display_name,
			HORIZONTAL_ALIGNMENT_CENTER, 131, 23, Color(SPARK, alpha))


## The captain protects nearby allies from physical hits. Draw the insignia at
## the beneficiary's feet and keep only the strongest applicable source.
func _draw_protection_marks() -> void:
	var bearers: Array[Unit] = []
	for unit in _model.units:
		if unit.stats.aura_reduction > 0.0 and unit.hp > 0.0:
			bearers.append(unit)
	if bearers.is_empty():
		return
	var quality := _accent_quality()
	for bearer in bearers:
		var motion := Animator.profile_for(bearer.stats.id).active_motion()
		if motion and motion.has_method(&"draw_royal_standard"):
			motion.draw_royal_standard(self, _ground_foot(bearer), _clock, quality)
	for ally in _model.units:
		var source := Simulation.Abilities.aura_source(ally, bearers)
		if source:
			var motion := Animator.profile_for(source.stats.id).active_motion()
			if motion and motion.has_method(&"draw_protection"):
				motion.draw_protection(self, _ground_foot(ally), _clock, ally.side, quality)
	draw_set_transform(Vector2.ZERO)


func _drawing_order() -> Array[Unit]:
	# A fading rear soldier stays behind the front row. Never reorder the model.
	var ordered: Array[Unit] = _model.units.duplicate()
	ordered.append_array(_departing.keys())
	var depth_by_unit: Dictionary[Unit, float] = {}
	for unit in ordered:
		depth_by_unit[unit] = _ground_foot(unit).y
	ordered.sort_custom(func(a: Unit, b: Unit) -> bool:
		if a.stats.layer != b.stats.layer:
			return a.stats.layer < b.stats.layer
		var a_y := depth_by_unit[a]
		var b_y := depth_by_unit[b]
		return a.serial < b.serial if a_y == b_y else a_y < b_y)
	return ordered


static func sword_pose_for(unit: Unit) -> float:
	if unit.attack_phase == Unit.AttackPhase.IDLE:
		return 0.0
	var timing := unit.stats.attack_timing
	if timing == null or timing.animation_key != &"sword_slash":
		return 0.0
	return Animator.frame_for(Animator.profile_for(unit.stats.id), &"attack", 0, unit.attack_progress(),
		timing.hit_ratio, timing.follow_through_end_ratio, true)


func _draw_shadow(unit: Unit) -> void:
	var profile := Animator.profile_for(unit.stats.id)
	var zoom := battle_zoom(unit.stats)
	draw_set_transform(_ground_foot(unit), 0, Vector2(zoom, 0.30 * zoom * body_height_scale()))
	var elevated := unit.stats.layer == Unit.Stats.AIR or profile.hover_height > 0.0
	var ink := Color(SHADOW, SHADOW.a * 0.70) if elevated else SHADOW
	var radius := _state_for(unit).shadow_radius
	draw_circle(Vector2.ZERO, radius, ink, true, -1, true)
	if profile.standee_for(unit.side):
		_draw_team_mark(unit.side)
	if unit.stats.is_hero() and unit.hp > 0 and not _hero_stages.has(unit) and not _manifestations.has(unit):
		# The split gold border remains under the feet and never covers the unit.
		var gold := Color(Figure.GOLD, 0.8)
		draw_arc(Vector2.ZERO, radius + 6, PI * 0.18, PI * 0.82, 16, gold, 2.4, true)
		draw_arc(Vector2.ZERO, radius + 6, PI * 1.18, PI * 1.82, 16, gold, 2.4, true)


func _draw_unit(unit: Unit) -> void:
	var foot := _body_foot(unit)
	var state := _state_for(unit)
	var profile := Animator.profile_for(unit.stats.id)
	var zoom := battle_zoom(unit.stats)
	var y_scale := body_height_scale()
	var swing := _swing(unit)
	var bob := _bob(unit, profile, swing, zoom * y_scale)
	var elapsed := _clock - state.since
	var timing := unit.stats.attack_timing
	var hit := timing.hit_ratio if timing else 0.3
	var end := timing.follow_through_end_ratio if timing else 0.65
	if state.action in [&"walk", &"charge"] and state.gait_distance > 0:
		elapsed = state.gait_cycles
	var facing := unit.attack_facing if state.action == &"attack" else unit.facing
	if unit.stats.id == &"swordsman":
		facing = state.walking_facing
	var body_foot := foot - Vector2(0, bob)
	var body := battle_body_transform(profile, body_foot + _recoil_offset(unit, state), facing, zoom, state.action, elapsed, state.skill)
	var stride := state.gait_cycles if timing and timing.move_during_swing and state.gait_distance > 0 else swing * 3.5
	var body_motion := profile.active_motion()
	if unit.stats.id == &"catapult":
		stride = state.wheel_travel
	var local_aim := Vector2.INF
	if state.action == &"attack" and body_motion and (body_motion.has_method(&"draw_aimed_actor") or body_motion.has_method(&"draw_aimed_striding_actor")):
		if body_motion.has_method(&"draw_aimed_striding_actor"):
			stride = state.gait_cycles
		if unit.attack_phase == Unit.AttackPhase.FOLLOW_THROUGH and state.aimed_sequence == unit.attack_sequence:
			local_aim = state.release_aim
		elif unit.attack_phase == Unit.AttackPhase.WINDUP:
			var target := _windup_destination(unit)
			if target.is_finite():
				local_aim = body.affine_inverse() * target
	if not _draw_knight_skill_actor(unit, profile, state, body_motion, body_foot):
		draw_set_transform_matrix(body)
		if unit.sword_art and unit.sword_art.casting and body_motion and body_motion.has_method(&"draw_volley_actor"):
			var phase := unit.sword_art.elapsed / unit.stats.volley_duration
			body_motion.draw_volley_actor(self, unit.side, unit.sword_art.waves_released, phase,
					Animator.standee_tint(&"cast",unit.sword_art.elapsed,unit.hurt_flash))
		else:
			Animator.draw_actor(self, profile, unit.kind, unit.side, state.action, elapsed, unit.attack_progress(), hit, end,
					stride, false, state.skill, unit.hurt_flash, local_aim)
	var attachment := _attachment_transform(unit.stats, body_foot, facing)
	draw_set_transform_matrix(attachment)
	var effects := unit.effects
	var center := profile.hit_anchor
	if unit.sword_art and unit.sword_art.intent > 0 and Animator.uses_standee(profile, state.action, false, state.skill):
		SwordView.draw_intent(self, profile.standee_rect(), profile.standee_charge_blades, unit.sword_art.intent)
	if unit.sword_art and effects.shield_hp > 0 and state.sword_guard_until > _clock:
		var shield_phase := 1.0 - clampf(effects.shield_left / maxf(unit.stats.sword_shield_duration, 0.001), 0, 1)
		SwordView.draw_guard(self, center, 32.0, shield_phase, unit.side)
	elif effects.shield_hp > 0:
		var motion := profile.active_motion()
		if state.blessing_shield_motion and state.blessing_shield_motion.has_method(&"draw_blessing_shield"):
			state.blessing_shield_motion.draw_blessing_shield(self, center, 32.0, effects.shield_left, _accent_quality())
		elif motion and motion.has_method(&"draw_barrier_status"):
			motion.draw_barrier_status(self, center, 32.0, effects.shield_left, _accent_quality())
		else:
			draw_circle(center, 32.0, Color("#94d9f12b"))
			draw_arc(center, 32, 0, TAU, 32, Color("#a3e5f8"), 2, true)
	if effects.ward_left > 0:
		var motion := Animator.profile_for(&"elf_queen").active_motion()
		if motion and motion.has_method(&"draw_ward"):
			motion.draw_ward(self, center, 27.0, effects.ward_left, unit.side, _accent_quality())
		else:
			draw_arc(center, 27, PI * 0.08, PI * 0.92, 20, Color("#73ca97"), 3, true)
	if effects.frost_left > 0:
		if state.frost_motion and state.frost_motion.has_method(&"draw_frost_status"):
			state.frost_motion.draw_frost_status(self, center, 20.0, effects.frost_left, _accent_quality())
		else:
			for i in 3:
				_draw_spark(self, Vector2(-12 + 12 * i, -3 - 4 * (i % 2)), 5.0, Color("#9ceefc"))
	if effects.burn_left > 0:
		var motion := Animator.profile_for(&"fire_spirit").active_motion()
		if motion and motion.has_method(&"draw_burn_status"):
			motion.draw_burn_status(self, center, 17.0, effects.burn_left, _accent_quality())
		else:
			for i in 2:
				var phase := fposmod(_clock + i * 0.5, 1.0)
				draw_circle(Vector2(11 - 20 * i, -12 - 16 * phase), 3.5 - phase, Color("#ffa65f"), true, -1, true)
	if unit.hurt_flash > 0 and not profile.pilot_motion and _clock >= state.painted_contact_until:
		var hit_center := center + Vector2(-10, -6)
		_draw_spark(self, hit_center, 3.0 + 9.0 * unit.hurt_flash, Color(SPARK, unit.hurt_flash))
	if unit.attack_phase == Unit.AttackPhase.WINDUP and profile.pilot_motion and profile.pilot_motion.has_method(&"draw_approach"):
		var destination := _windup_destination(unit)
		if body_motion and destination.is_finite():
			var grip := Animator.weapon_point(profile, elapsed, unit.attack_progress(), hit, end, local_aim)
			if body_motion.has_method(&"shot_origin"):
				grip = body_motion.shot_origin(profile)
			draw_set_transform(Vector2.ZERO)
			body_motion.draw_approach(self, attachment * grip, destination, unit.attack_progress() / hit, _accent_quality())
	draw_set_transform(foot)
	var ratio := clampf(float(unit.hp) / float(_model.unit_types[unit.kind].max_hp), 0.0, 1.0)
	var bar := health_bar_rect(profile, unit.side, unit.stats.is_hero(), bob, y_scale, zoom)
	if unit.stats.is_hero():
		_draw_spark(self, Vector2(bar.position.x - 6, bar.get_center().y), 6, Figure.GOLD)
		draw_rect(bar.grow(2.8), Figure.GOLD)
	draw_rect(bar.grow(1.2), Figure.INK)
	draw_rect(bar, Color("#3d3f48"))
	if ratio > 0.0:
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * ratio, bar.size.y)), Figure.team_color(unit.side).lightened(0.32))


## This is the model's existing lock. A lost target only dissipates the travelling
## glint. The impact texture is created separately by the real release event.
func _windup_destination(unit: Unit) -> Vector2:
	var target: Unit = unit.attack_target.get_ref() if unit.attack_target else null
	if target and target.hp > 0:
		return visual_hit_point(target)
	if unit.attack_castle_side >= 0:
		var side := unit.attack_castle_side
		return CastleLayout.gate_impact(side, _model._castle_edge(side, unit.position.y), _model.ages[side])
	return Vector2.INF


func _accent_quality() -> int:
	var active := _effects.size()
	if active >= 36:
		return 0
	return mini(effect_quality, 1) if active >= 18 else effect_quality


func _swing(unit: Unit) -> float:
	if unit.stats.layer == Unit.Stats.AIR:
		return sin(_clock * 5.0 + unit.serial)
	return sin(_clock * 12.0 + unit.serial * 2.4) if unit.moving else 0.0


func _bob(unit: Unit, profile: Animator.Profile, swing: float, vertical_scale: float) -> float:
	if profile.hover_height > 0:
		return profile.hover_lift(_clock, unit.serial) * profile.scale_factor * vertical_scale
	if swing == 0.0 or (unit.stats.layer == Unit.Stats.GROUND and profile.standee_for(unit.side)):
		return 0.0
	return absf(swing) * 2.6 * vertical_scale


# A short stripe at the ground reference preserves the painted elemental colors
# and separates mirrored silhouettes when both kingdoms use the same creature.
func _draw_team_mark(side: int) -> void:
	var hue := Figure.team_color(side).lightened(0.26)
	draw_line(Vector2(-11, 13), Vector2(11, 13), hue, 3, true)
	if side == Simulation.RED:
		draw_line(Vector2(-6, 19), Vector2(6, 19), hue, 2, true)


static func battle_zoom(stats: Unit.Stats) -> float:
	return VIEW_SCALE.troop_scale(stats)


## Measure the real parent projection independently of the zoom at the foot.
func body_height_scale(_profile: Animator.Profile = null) -> float:
	var projection := get_global_transform()
	return projection.x.length() / maxf(projection.y.length(), 0.001)


func battle_body_transform(profile: Animator.Profile, foot: Vector2, facing: float, zoom: float,
		action: StringName, elapsed: float, skill: StringName = &"") -> Transform2D:
	var projected := Transform2D(Vector2.RIGHT, Vector2.DOWN * body_height_scale(), foot)
	return projected * Animator.actor_transform(profile, Vector2.ZERO, facing, zoom, action, elapsed, false, skill)


static func health_bar_rect(profile: Animator.Profile, side: int, hero: bool, bob: float, y_scale := 1.0, zoom := 1.0) -> Rect2:
	var bar := Rect2(-22, -72, 44, 7) if hero else Rect2(-16, -68, 32, 5)
	var top := bar.end.y + 6.0
	if profile.standee_for(side):
		top = profile.standee_top(side)
	var width_scale := minf(zoom, VIEW_SCALE.health_bar_width_scale_limit)
	bar.position.x *= width_scale
	bar.size.x *= width_scale
	bar.position.y = (top * zoom - 6.0) * y_scale - bar.size.y - bob
	return bar


static func _draw_spark(canvas: CanvasItem, at: Vector2, radius: float, ink: Color) -> void:
	# Vanishing sparks with subpixel area can be degenerate in the renderer.
	if radius < 0.2 or ink.a <= 0.001:
		return
	var points := PackedVector2Array()
	for i in 8:
		var length := radius if i % 2 == 0 else radius * 0.29
		points.append(at + Vector2.UP.rotated(i * TAU / 8.0) * length)
	canvas.draw_colored_polygon(points, ink)


func _draw_ground_burst(effect: VisualEffect) -> void:
	# The radius expands on the plane below bodies. A separate small contact
	# spark stays on the actual recipient's painted body.
	var t := clampf(effect.age / effect.duration, 0.0, 1.0)
	if effect.motion and effect.motion.has_method(&"draw_ground"):
		draw_set_transform(Vector2.ZERO)
		effect.motion.draw_ground(self, effect.ground_burst, effect.radius, t, Basin.DEPTH_SCALE, _accent_quality())
		return
	var r := lerpf(5.0, effect.radius, t)
	draw_set_transform(effect.ground_burst, 0.0, Vector2(1.0, Basin.DEPTH_SCALE))
	draw_arc(Vector2.ZERO, r, 0, TAU, 40, Color(effect.tint, 0.72 * (1.0 - t)), 2, true)
	draw_set_transform(Vector2.ZERO)


func _draw_knight_skill_actor(unit: Unit, profile: Animator.Profile, state: ActorState,
		motion: Script, foot: Vector2) -> bool:
	var age := _clock - state.knight_skill_since
	if unit.hp <= 0 or not motion or age >= JUDGMENT_POSE_SECONDS:
		return false
	var tint := Animator.standee_tint(&"skill", age, unit.hurt_flash)
	draw_set_transform_matrix(_attachment_transform(unit.stats, foot, state.knight_skill_facing))
	if state.knight_skill == &"royal_judgment":
		return motion.draw_judgment_actor(self, profile, unit.side, age, tint)
	if state.knight_skill == &"piercing" and age < PIERCING_POSE_SECONDS:
		return motion.draw_named_actor(self, profile, unit.side, &"piercing", age, tint)
	return false


func _draw_effect(effect: VisualEffect) -> void:
	if effect.type == Effect.HERO_RECIPIENT:
		HeroEvents.contact(self, effect.skill_key, effect.start, effect.end, effect.age/effect.duration, _accent_quality())
		return
	if effect.type == Effect.ROYAL_JUDGMENT:
		effect.motion.draw_judgment_release(self, effect.start, effect.contact_facing, effect.age, _accent_quality())
		return
	if effect.type == Effect.KNIGHT_SKILL_CONTACT:
		if effect.skill_key == &"royal_judgment":
			effect.motion.draw_judgment_contact(self, effect.end, effect.contact_facing, effect.age, _accent_quality())
		else:
			effect.motion.draw_skill_contact(self, effect.skill_key, effect.end, effect.contact_axis,
					effect.age, effect.duration, _accent_quality())
		return
	if effect.type in [Effect.SWORD_GUARD, Effect.MAGIC_RING, Effect.CHAIN, Effect.BREATH, Effect.SIEGE, Effect.PIERCING]:
		draw_skill_effect(self, effect, Transform2D.IDENTITY, _accent_quality())
		return
	var t := clampf(effect.age / effect.duration, 0.0, 1.0)
	if effect.type == Effect.HEAL and effect.motion and effect.motion.has_method(&"draw_restored"):
		effect.motion.draw_restored(self, effect.end, effect.age, effect.duration, _accent_quality())
		return
	if effect.charged_contact and effect.motion and effect.motion.has_method(&"draw_charged_impact"):
		effect.motion.draw_charged_impact(self, effect.start, effect.end, effect.age, effect.duration, effect.radius, effect.ground_depth_scale, _accent_quality())
		return
	if effect.type == Effect.BASH and effect.motion and effect.motion.has_method(&"draw_facing_impact"):
		effect.motion.draw_facing_impact(self, effect.start, effect.end, effect.age, effect.duration,
				effect.radius, effect.ground_depth_scale, _accent_quality(), effect.contact_facing)
		return
	if effect.type != Effect.HEAL and effect.motion and effect.motion.has_method(&"draw_impact"):
		effect.motion.draw_impact(self, effect.start, effect.end, effect.age, effect.duration, effect.radius, effect.ground_depth_scale, _accent_quality())
		return
	var tint := Figure.team_color(effect.side).lightened(0.4)
	var contact_radius := 12.0 if effect.ground_burst.is_finite() else effect.radius
	match effect.type:
		Effect.SWORD_CONTACT:
			SwordView.draw_impact(self, effect.end, t, effect.side, _accent_quality())
		Effect.SWORD_DEPARTURE:
			SwordView.draw_departure(self, effect.end, t, effect.side)
		Effect.FROST, Effect.FIREBALL:
			var ice := effect.type == Effect.FROST
			var ink := Color("#b4f0ff") if ice else Color("#ffae60")
			var trail := Color("#528cbb") if ice else Color("#ce684d")
			var tail := effect.end - effect.start.direction_to(effect.end) * 20.0
			draw_line(tail, effect.end, Color(trail, 1.0 - t), 3, true)
			draw_arc(effect.end, lerpf(5, 17 if ice else contact_radius, t), 0, TAU, 28, Color(ink, 1-t), 2.5, true)
			_draw_spark(self, effect.end, 8 * (1-t), Color(ink, 1-t))
		Effect.BASH:
			var center := effect.end
			_draw_spark(self, center, 3.0 + sin(t * PI) * 10.0, Color(SPARK, 1.0 - t))
		Effect.SLASH:
			var center := effect.end - effect.start.direction_to(effect.end) * 16.0
			var angle := (effect.end - effect.start).angle()
			draw_arc(center, 18.0 + t * 9.0, angle - 1.3 + t * 0.5, angle + t + 0.7, 15, Color(SPARK, 1.0 - t), 3, true)
		Effect.ARROW:
			var heading := effect.start.direction_to(effect.end)
			var tail := effect.end - heading * 23.0
			draw_line(tail, effect.end, Color(Figure.GOLD, 1.0 - t), 3, true)
			_draw_spark(self, effect.end, 6.0 * (1.0 - t), Color(SPARK, 1.0 - t))
		Effect.BOULDER, Effect.SPELL:
			var radius := lerpf(5.0, contact_radius, t)
			draw_circle(effect.end, radius, Color(effect.tint, 0.22 * (1.0 - t)))
			draw_arc(effect.end, radius, 0, TAU, 32, Color(effect.tint, 1.0 - t), 2, true)
			_draw_spark(self, effect.end, 7.0 * (1.0 - t), Color(SPARK, 1.0 - t))
		Effect.HEAL:
			var center := effect.end - Vector2(0, 13.0 * t)
			var mint := Color(Color("#91efac"), 1.0 - t)
			draw_line(center - Vector2(7, 0), center + Vector2(7, 0), mint, 4, true)
			draw_line(center - Vector2(0, 7), center + Vector2(0, 7), mint, 4, true)
			draw_arc(effect.end, 8.0 + 12.0 * t, 0, TAU, 24, mint, 2, true)
		Effect.SLAM:
			var radius := lerpf(6.0, maxf(25.0, effect.radius), t)
			draw_set_transform(effect.end, 0, Vector2(1, 0.46))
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
				_draw_spark(self, point, 1.0 + 4.5 * (1.0 - t), Color(SPARK if i % 2 == 0 else tint, 1.0 - t))


static func draw_skill_effect(canvas: CanvasItem, effect: VisualEffect, view := Transform2D.IDENTITY, quality := 2) -> void:
	if effect.artwork:
		var clip := effect.artwork
		var frame := clip.frame_index(effect.age, 0.0, 0.0, 1.0, false)
		var texture := clip.frames.get_frame_texture(clip.animation, frame)
		var size := texture.get_size()
		canvas.draw_set_transform_matrix(view * effect.artwork_transform)
		canvas.draw_texture_rect(texture, Rect2(-size * clip.foot_anchor, size), false)
		canvas.draw_set_transform_matrix(Transform2D.IDENTITY)
		return
	canvas.draw_set_transform_matrix(view)
	if effect.motion and effect.motion.has_method(&"draw_skill_effect"):
		effect.motion.draw_skill_effect(canvas, effect.skill_key, effect.start, effect.end,
				effect.radius, effect.age, effect.duration, effect.side, quality)
		canvas.draw_set_transform_matrix(Transform2D.IDENTITY)
		return
	var t := clampf(effect.age / effect.duration, 0.0, 1.0)
	match effect.type:
		Effect.SWORD_GUARD:
			SwordView.draw_guard(canvas, effect.end, effect.radius, t, effect.side)
		Effect.SWORD_ARRAY:
			canvas.draw_set_transform_matrix(view.translated_local(effect.end).scaled_local(Vector2(1, effect.ground_depth_scale)))
			SwordView.draw_array(canvas, Vector2.ZERO, effect.radius, t, effect.side, quality)
		Effect.CHAIN:
			var offset := (effect.end - effect.start).normalized().orthogonal() * 5.0
			var points := PackedVector2Array([effect.start, effect.start.lerp(effect.end, 0.4) + offset,
				effect.start.lerp(effect.end, 0.62) - offset, effect.end])
			canvas.draw_polyline(points, Color(Color("#b3e7fa"), 1.0 - t), 3.0, true)
		Effect.SIEGE:
			canvas.draw_line(effect.start, effect.end, Color(SPARK, 0.6 * (1.0 - t)), 4.0, true)
			_draw_spark(canvas, effect.end, 8.0 * (1.0 - t), SPARK)
		Effect.BREATH:
			var plane := Vector2(1.0, effect.ground_depth_scale)
			canvas.draw_set_transform_matrix(view.translated_local(effect.start).scaled_local(plane))
			var direction := (effect.end - effect.start) / plane
			var length := direction.length()
			var angle := direction.angle()
			var points := PackedVector2Array([Vector2.ZERO])
			for i in 9:
				var offset := lerpf(-effect.radius, effect.radius, i / 8.0)
				points.append(Vector2.from_angle(angle + offset) * length)
			canvas.draw_colored_polygon(points, Color(Color("#ffba72"), 0.24 * (1.0 - t)))
			canvas.draw_arc(Vector2.ZERO, length, angle - effect.radius, angle + effect.radius, 16, Color(SPARK, 1.0 - t), 2.0, true)
		Effect.MAGIC_RING:
			var r := effect.radius * lerpf(0.35, 1, t)
			var depth := effect.ground_depth_scale if effect.ground_depth_scale != 1.0 else 0.55
			canvas.draw_set_transform_matrix(view.translated_local(effect.end).scaled_local(Vector2(1, depth)))
			canvas.draw_arc(Vector2.ZERO, r, 0, TAU, 48, Color(effect.tint, 1-t), 3, true)
			for i in 5:
				var point := Vector2.from_angle(TAU * i / 5 + t) * r
				_draw_spark(canvas, point, 5.0, Color(effect.tint, 1-t))
		Effect.PIERCING:
			canvas.draw_line(effect.start, effect.end, Color(Figure.GOLD, 1.0 - t), 3, true)
			_draw_spark(canvas, effect.end, 6.0 * (1.0 - t), Color(SPARK, 1.0 - t))
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)
