extends "res://tests/smoke.gd"
## Compare the shipped paintings (the production frame sampler) to real HP and
## attack_impact at 60 Hz. Both teams and both outcomes use unmodified attack data.
const Animator := preload("res://scripts/visuals/unit_animation.gd")
const Figures := preload("res://scripts/combat/battle_figures.gd")
const U := BattleModel.Unit
const K := BattleModel.Stats.Kind
const DT := 1.0 / 60.0
const BATCH := [K.KNIGHT, K.ARCHER, K.SPEARMAN, K.LIGHT_CAVALRY, K.CROSSBOWMAN, K.CATAPULT, K.CAPTAIN, K.SHARPSHOOTER]


func _run() -> void:
	for kind: int in BATCH:
		for side in 2:
			_measure(kind, side, false)
			_measure(kind, side, true)
	_finish()


func _painted_frame(unit: U) -> float:
	var timing := unit.stats.attack_timing
	return Animator.frame_for(Animator.profile_for(unit.stats.id), &"attack", 0.0,
			unit.attack_progress(), timing.hit_ratio, timing.follow_through_end_ratio)


func _advance(battle: BattleModel, figures: Figures, ticks: int) -> void:
	for tick in ticks:
		battle.step(DT)
		figures.advance_visuals(DT)


func _measure(kind: int, side: int, remove_target: bool) -> void:
	var rules := BattleModel.Rules.new()
	rules.preparation_seconds = 0.0
	rules.castle_defense_enabled = false
	var battle := BattleModel.new(rules)
	var figures := Figures.new()
	root.add_child(figures)
	figures.bind(battle)
	var actor := U.new(1, side, kind, battle.unit_types[kind], Vector2(960, 590))
	var facing := 1 if side == BattleModel.BLUE else -1
	var distance := maxf(U.BODY_DIAMETER + 1, actor.stats.reach * 0.82)
	var target := U.new(2, 1 - side, K.ARCHER, battle.unit_types[K.ARCHER],
			actor.position + Vector2.RIGHT * facing * distance)
	# Hold the sparring partner still and isolate the ordinary attack from
	# independently timed piercing shots and the captain's royal judgment.
	target.stats = target.stats.duplicate() as BattleModel.Stats
	target.stats.speed = 0
	target.cooldown = 100
	actor.skill_left = 100
	actor.effects.judgment_left = 100
	battle.units.assign([actor, target])
	var profile := Animator.profile_for(actor.stats.id)
	var label := "%s/%d/lost=%s" % [actor.stats.id, side, remove_target]
	if not _check(profile.active_motion() != null, label + ": battle selects the painted rig"):
		figures.free()
		return
	var impacts: Array[bool] = []
	battle.attack_impact.connect(func(unit: U, _sequence: int, valid: bool):
		if unit == actor:
			impacts.append(valid))
	var real_hits: Array[Vector2] = []
	battle.attacked.connect(func(team: int, unit_kind: int, _source: Vector2, goal: Vector2):
		if team == side and unit_kind == kind:
			real_hits.append(goal))
	var cycle := battle.normal_attack_cycle(actor.stats)
	var timing := actor.stats.attack_timing
	var release_step := ceili(cycle * timing.hit_ratio / DT - 1e-8)
	var contact_frame := Animator.frame_for(profile, &"attack", 0.0, timing.hit_ratio,
			timing.hit_ratio, timing.follow_through_end_ratio)
	actor.begin_attack(target, -1, cycle)
	_advance(battle, figures, release_step - 1)
	var before := _painted_frame(actor)
	_check(target.hp == target.stats.max_hp and impacts.is_empty() and real_hits.is_empty()
			and actor.attack_phase == U.AttackPhase.WINDUP and before < contact_frame,
			label + ": penultimate physics step shows windup and retains full HP")
	var progress := actor.attack_progress()
	var clock := figures._clock
	battle.paused = true
	_advance(battle, figures, 12)
	_check(_painted_frame(actor) == before and actor.attack_progress() == progress
			and figures._clock == clock and target.hp == target.stats.max_hp,
			label + ": pausing immediately before release preserves artwork, clock and HP")
	battle.paused = false
	if remove_target:
		battle.units.erase(target)
	_advance(battle, figures, 1)
	var expected_hp := float(target.stats.max_hp) if remove_target else float(target.stats.max_hp - actor.stats.damage)
	var expected_hits := 0 if remove_target else 1
	_check(impacts == [not remove_target] and real_hits.size() == expected_hits and target.hp == expected_hp
			and _painted_frame(actor) >= contact_frame and Animator.action_for(actor) == &"attack"
			and actor.attack_facing == facing,
			label + ": visual release and actual hit or miss share physics step %d" % release_step)
	_advance(battle, figures, 1)
	_check(impacts.size() == 1 and real_hits.size() == expected_hits and target.hp == expected_hp,
			label + ": follow-through cannot deal a second hit")
	figures.free()
