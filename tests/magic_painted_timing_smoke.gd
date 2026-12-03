extends "res://tests/roster_timing_smoke.gd"
## Run the original combat fixture against the *actual* selected painting on both sides.
const Figures := preload("res://scripts/combat/battle_figures.gd")
const PAINTED_MAGIC := [K.MAGIC_SWORDSMAN, K.GOLEM, K.FROST_MAGE, K.GRIFFIN,
		K.PRIEST, K.FIRE_SPIRIT, K.ARCHMAGE, K.ELF_QUEEN]


func _run() -> void:
	var painters := {}
	for kind: int in PAINTED_MAGIC:
		var profile := Animator.profile_for(_battle().unit_types[kind].id)
		var motion := profile.active_motion()
		if not _check(motion != null and (motion.has_method(&"frame_for") or profile.painted_actions.has(&"attack")),
				"%s registers a painted attack sampler" % profile.resource_path):
			continue
		_check(not painters.has(motion), "%s has its own production painter" % profile.resource_path)
		painters[motion] = true
		for side in 2:
			_measure_painting(kind, side, false)
			_measure_painting(kind, side, true)
	_finish()


func _advance_art(model: Sim, figures: Figures, ticks: int) -> void:
	for tick in ticks:
		model.step(DT)
		figures.advance_visuals(DT)


func _measure_painting(kind: int, side: int, removed: bool) -> void:
	var model := _battle()
	var pair := _fixture(model, kind, side)
	var actor := pair[0]
	var recipient := pair[1]
	var figures := Figures.new()
	root.add_child(figures)
	figures.bind(model)
	var stats := actor.stats
	var timing := stats.attack_timing
	var profile := Animator.profile_for(stats.id)
	var spent := model.normal_attack_cycle(stats)
	var contact_step := _steps(spent * timing.hit_ratio)
	var release_pose := Animator.frame_for(profile, &"attack", 0.0, timing.hit_ratio,
			timing.hit_ratio, timing.follow_through_end_ratio)
	var pose := func() -> float:
		return Animator.frame_for(profile, Animator.action_for(actor), 0.0, actor.attack_progress(),
				timing.hit_ratio, timing.follow_through_end_ratio)
	var impacts: Array[bool] = []
	var real_events: Array[Vector2] = []
	var restores: Array[float] = []
	model.attack_impact.connect(func(source: U, _sequence: int, valid: bool):
		if source == actor: impacts.append(valid))
	model.attacked.connect(func(team: int, unit_kind: int, _source: Vector2, point: Vector2):
		if team == side and kind == unit_kind: real_events.append(point))
	model.health_restored.connect(func(patient: U, amount: float):
		if patient == recipient: restores.append(amount))
	var healing := stats.role == Sim.Stats.Role.HEALER
	var hp := recipient.hp
	var change := stats.heal_amount if healing else -stats.damage
	var label := "%s/%d/missing=%s/step=%d" % [stats.id, side, removed, contact_step]
	actor.begin_attack(recipient, -1, spent)
	_advance_art(model, figures, contact_step - 1)
	var before: float = pose.call()
	_check(actor.attack_phase == U.AttackPhase.WINDUP and before < release_pose and recipient.hp == hp
			and real_events.is_empty() and impacts.is_empty() and restores.is_empty(),
			label + ": last pre-release physics step retains both charge-up pose and HP")
	var elapsed := actor.attack_progress()
	var clock := figures._clock
	model.paused = true
	_advance_art(model, figures, 12)
	_check(pose.call() == before and actor.attack_progress() == elapsed and figures._clock == clock
			and recipient.hp == hp and impacts.is_empty(), label + ": pause freezes painting and combat clock")
	model.paused = false
	if removed:
		model.units.erase(recipient)
	_advance_art(model, figures, 1)
	var expected_hp := hp if removed else hp + change
	var count := 0 if removed else 1
	var result := U.AttackResult.MISS if removed else U.AttackResult.HIT
	_check(actor.attack_result == result and impacts == [not removed] and recipient.hp == expected_hp
			and real_events.size() == count, label + ": genuine hit, heal or target loss settles once")
	_check(Animator.action_for(actor) == &"attack" and pose.call() >= release_pose
			and actor.attack_facing == (1 if side == Sim.BLUE else -1),
			label + ": mirrored release pose crosses contact even on a miss")
	_check(restores == ([float(stats.heal_amount)] if healing and not removed else []),
			label + ": only a genuine direct heal reports restored HP")
	_advance_art(model, figures, 1)
	_check(impacts.size() == 1 and real_events.size() == count and recipient.hp == expected_hp,
			label + ": advancing the follow-through never repeats a regular attack or heal")
	figures.free()
