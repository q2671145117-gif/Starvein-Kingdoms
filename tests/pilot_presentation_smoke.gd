extends "res://tests/smoke.gd"
## Drive the presentation with the same simulation steps as the battle controller.
const Animator := preload("res://scripts/visuals/unit_animation.gd")
const Figures := preload("res://scripts/combat/battle_figures.gd")
const U := BattleModel.Unit
const K := BattleModel.Stats.Kind
const DT := 1.0 / 60.0
# Each combat-ready unit must resolve its production artwork, including all ten Legendary-age units.
const ANIMATED_ROSTER: Array[StringName] = [
	&"archer", &"captain", &"catapult", &"crossbowman", &"knight", &"light_cavalry",
	&"mage", &"sharpshooter", &"spearman", &"swordsman", &"wuji_sword_immortal",
	&"magic_swordsman", &"golem", &"frost_mage", &"griffin", &"priest", &"fire_spirit",
	&"archmage", &"elf_queen",
	&"templar", &"frost_giant", &"wyvern", &"sky_warrior", &"thunder_giant", &"phoenix",
	&"star_cannon", &"dragon_king", &"star_queen",
]


func _run() -> void:
	var rules := BattleModel.Rules.new()
	rules.preparation_seconds = 0
	rules.castle_defense_enabled = false
	var model := BattleModel.new(rules)
	var figures := Figures.new()
	root.add_child(figures)
	figures.bind(model)
	_check_contact_direction(model, figures)
	var pilots: Array[StringName] = []
	for stats in model.unit_types:
		var profile := Animator.profile_for(stats.id)
		if profile.active_motion():
			pilots.append(stats.id)
			_check(profile.standee_for(0) != null and profile.standee_for(1) != null,
					"%s retains its original still in both kingdoms" % stats.id)
			_check(profile.active_motion().has_method(&"draw_actor") or profile.painted_actions.has(&"attack"), "%s painter loads" % stats.id)
	_check(pilots.size() == ANIMATED_ROSTER.size() and ANIMATED_ROSTER.all(pilots.has),
			"production motions match the formal 28-unit roster across all three ages: %s" % [pilots])

	for team in 2:
		_test_contact(model, figures, team)
		_test_magic(model, figures, team, false)
		_test_magic(model, figures, team, true)
		_test_blade(model, figures, team)
	_test_footfall(model, figures)
	figures.free()
	_finish()


func _pair(model: BattleModel, figures: Figures, team: int, kind: int, distance: float) -> Array[U]:
	model.reset()
	model.auto_enabled.assign([false, false])
	figures.reset_visuals()
	var direction := 1.0 if team == 0 else -1.0
	var actor := U.new(1, team, kind, model.unit_types[kind], Vector2(960, 590))
	var victim := U.new(2, 1 - team, K.GOLEM, model.unit_types[K.GOLEM], actor.position + Vector2.RIGHT * direction * distance)
	model.units.assign([actor, victim])
	return [actor, victim]


func _advance(model: BattleModel, figures: Figures, n: int) -> void:
	for i in n:
		model.step(DT)
		figures.advance_visuals(DT)


func _test_contact(model: BattleModel, figures: Figures, team: int) -> void:
	var pair := _pair(model, figures, team, K.SWORDSMAN, 45.0)
	var actor := pair[0]
	var victim := pair[1]
	var profile := Animator.profile_for(actor.stats.id)
	var timing := actor.stats.attack_timing
	actor.begin_attack(victim, -1, model.normal_attack_cycle(actor.stats))
	_advance(model, figures, 17)
	_check(victim.hp == victim.stats.max_hp and actor.attack_phase == U.AttackPhase.WINDUP
			and Animator.frame_for(profile, &"attack", 0, actor.attack_progress(), timing.hit_ratio, timing.follow_through_end_ratio) < 4,
			"team %d: original illustration precedes impact on step 17" % team)
	var before := figures._clock
	var progress := actor.attack_progress()
	model.paused = true
	_advance(model, figures, 20)
	_check(actor.attack_progress() == progress and figures._clock == before and victim.hp == victim.stats.max_hp,
			"pause freezes windup, HP and artwork")
	model.paused = false
	_advance(model, figures, 1)
	_check(victim.hp == victim.stats.max_hp - 8 and actor.attack_result == U.AttackResult.HIT
			and Animator.frame_for(profile, &"attack", 0, actor.attack_progress(), timing.hit_ratio, timing.follow_through_end_ratio) == 4,
			"team %d: fifth original-art pose and exactly eight HP coincide at step 18" % team)
	_advance(model, figures, 1)
	_check(victim.hp == victim.stats.max_hp - 8, "rendering a follow-through does not repeat damage")


func _test_magic(model: BattleModel, figures: Figures, team: int, misses: bool) -> void:
	var pair := _pair(model, figures, team, K.MAGE, 156.0)
	var mage := pair[0]
	var victim := pair[1]
	var profile := Animator.profile_for(mage.stats.id)
	mage.begin_attack(victim, -1, model.normal_attack_cycle(mage.stats))
	_advance(model, figures, 41)
	_check(victim.hp == victim.stats.max_hp and figures._effects.is_empty()
			and figures._windup_destination(mage).is_equal_approx(figures.visual_hit_point(victim)),
			"team %d: the travelling wisp follows the lock without applying damage" % team)
	if misses:
		model.units.erase(victim)
	_advance(model, figures, 1)
	if misses:
		_check(mage.attack_result == U.AttackResult.MISS and figures._effects.is_empty()
				and not figures._windup_destination(mage).is_finite() and victim.hp == victim.stats.max_hp,
				"lost target dissipates the visual approach without a false bloom")
	else:
		var fx: Figures.VisualEffect = figures._effects.back()
		_check(mage.attack_result == U.AttackResult.HIT and victim.hp == victim.stats.max_hp - mage.stats.damage
				and fx.motion == profile.active_motion() and fx.end == figures.visual_hit_point(victim)
				and fx.radius == mage.stats.splash and fx.ground_burst == figures._ground_foot(victim),
				"step 42 creates one anchored bloom at the same instant as the actual area damage")
		_check(fx.start.distance_to(figures._unit_attachment(mage) * profile.weapon_anchor) > 1.0,
				"the release uses the raised painted staff instead of its resting point")


func _test_blade(model: BattleModel, figures: Figures, team: int) -> void:
	var pair := _pair(model, figures, team, K.WUJI_SWORD_IMMORTAL, 223.0)
	var caster := pair[0]
	var target := pair[1]
	caster.begin_attack(target, -1, model.normal_attack_cycle(caster.stats))
	_advance(model, figures, 23)
	_check(model.sword_flight.shots.size() == 1 and caster.sword_art.intent == 0
			and target.hp == target.stats.max_hp and figures._effects.is_empty(), "release shows a real sword, no premature impact")
	var shot := model.sword_flight.shots[0]
	var travel := shot.elapsed
	model.paused = true
	_advance(model, figures, 5)
	_check(shot.elapsed == travel, "pause freezes the painted sword's real travel")
	model.paused = false
	for i in 60:
		_advance(model, figures, 1)
		if model.sword_flight.shots.is_empty():
			break
	_check(caster.sword_art.intent == 1 and target.hp == target.stats.max_hp - shot.damage
			and figures._effects.size() == 1 and figures._effects[0].type == Figures.Effect.SWORD_CONTACT,
			"team %d: one real arrival lights one inlay and creates one contact stamp" % team)


func _test_footfall(model: BattleModel, figures: Figures) -> void:
	var pair := _pair(model, figures, 0, K.SWORDSMAN, 330.0)
	var actor := pair[0]
	var state := figures._state_for(actor)
	var initial := actor.position
	_advance(model, figures, 10)
	_check(state.gait_cycles > 0 and is_equal_approx(state.gait_cycles, initial.distance_to(actor.position) / state.gait_distance),
			"gait playback advances with the distance actually walked")
	var last := state.gait_cycles
	figures.advance_visuals(DT)
	_check(state.gait_cycles == last, "another redraw at the same foot cannot advance a step")
	actor.voluntary_velocity = Vector2.ZERO
	actor.position.x += 10
	figures.advance_visuals(DT)
	_check(state.gait_cycles == last, "a crowd pushing an idle unit cannot invent a footstep")
	actor.voluntary_velocity = Vector2(-120.0, 0)
	actor.position.x -= 2.0
	figures.advance_visuals(DT)
	_check(is_equal_approx(state.gait_cycles, fposmod(last + 2.0 / state.gait_distance, 1.0)),
			"melee retreat keeps a forward-running stride clock while the painted face stays on its target")
	var phase_held := state.gait_cycles
	actor.moving = false
	actor.facing = -1
	actor.voluntary_velocity = Vector2.ZERO
	figures.advance_visuals(DT)
	_check(state.action == &"walk" and state.walking_facing == 1 and state.gait_cycles == phase_held,
			"a one-tick stop and target flip preserve the planted exposure and travel facing")
	figures.advance_visuals(0.10)
	_check(state.action == &"idle" and state.gait_cycles == phase_held, "a sustained stop reaches idle without resetting locomotion")
	actor.moving = true
	actor.voluntary_velocity = Vector2(-120, 0)
	for i in 3:
		actor.position.x -= 2
		figures.advance_visuals(DT)
	_check(state.walking_facing == -1 and state.action == &"walk" and state.gait_cycles != phase_held,
			"a committed reverse course turns once and continues the same forward cycle")
	actor.begin_attack(pair[1], -1, model.normal_attack_cycle(actor.stats))
	figures.advance_visuals(DT)
	_check(state.action == &"attack" and state.walking_facing == actor.attack_facing,
			"an actual target lock immediately owns weapon facing even directly after a turn")
	actor.attack_phase = U.AttackPhase.RECOVERY
	actor.moving = false
	actor.voluntary_velocity = Vector2.ZERO
	figures.advance_visuals(DT)
	actor.moving = true
	actor.voluntary_velocity = Vector2(-120, 0)
	actor.position.x -= 0.63 # The short reposition at tick 258 of the recorded duel.
	figures.advance_visuals(DT)
	_check(state.action == &"idle", "a fractional recovery correction does not expose a walking cel")
	actor.moving = false
	actor.voluntary_velocity = Vector2.ZERO
	figures.advance_visuals(DT)
	_check(state.action == &"idle", "returning to rest after a tiny correction keeps the neutral pose")
	actor.moving = true
	actor.voluntary_velocity = Vector2(-120, 0)
	for i in 2:
		actor.position.x -= 2.0
		figures.advance_visuals(DT)
	_check(state.action == &"walk", "a committed pursuit resumes walking during recovery")
	figures.reset_visuals()
	_check(figures._actors.is_empty() and figures._effects.is_empty(), "restart discards per-unit motion and pending effects")
func _check_contact_direction(model: BattleModel, figures: Figures) -> void:
	for kind in [K.SWORDSMAN, K.MAGE, K.WYVERN, K.ARCHER]:
		var actor := U.new(87, 0, kind, model.unit_types[kind], Vector2(600, 500))
		model.units.append(actor)
		var rest := figures._body_foot(actor)
		for incoming_x in [-35.0, 35.0]:
			model.attacked.emit(1, K.SWORDSMAN, actor.visual_position() + Vector2(incoming_x, 0), actor.visual_position())
			actor.receive_hit(1)
			figures.advance_visuals(0.035)
			var offset := figures._recoil_offset(actor, figures._state_for(actor))
			if kind == K.ARCHER:
				_check(offset == Vector2.ZERO, "other units retain their existing hit pose")
			else:
				_check(offset.x * incoming_x < 0.0 and absf(offset.x) <= 4.0, "pilot yields away from the incoming contact")
			figures.advance_visuals(0.17)
			_check(figures._recoil_offset(actor, figures._state_for(actor)) == Vector2.ZERO
					and figures._body_foot(actor).is_equal_approx(rest) and actor.position == Vector2(600, 500),
					"recoil recovers without moving the simulation or the contact anchor")
		if kind == K.WYVERN:
			actor.hurt_flash = 0
			_check(Animator.action_for(actor) == &"idle", "stationary wyvern hovers")
			actor.moving = true
			_check(Animator.action_for(actor) == &"fly", "travelling wyvern uses the flight pose")
		model.units.erase(actor)
	figures.reset_visuals()
