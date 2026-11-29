extends "res://tests/magic_painted_timing_smoke.gd"
## Verify both clocks: an ordinary painted release and independently scheduled skills.
const LEGENDARY_PAINT := [K.TEMPLAR, K.FROST_GIANT, K.WYVERN, K.SKY_WARRIOR,
		K.THUNDER_GIANT, K.PHOENIX, K.STAR_CANNON, K.DRAGON_KING, K.STAR_QUEEN]


func _run() -> void:
	var roster := _battle()
	var painters := {}
	for kind: int in LEGENDARY_PAINT:
		var id := roster.unit_types[kind].id
		var motion := Animator.profile_for(id).active_motion()
		if not _check(motion != null and motion.has_method(&"frame_for"),
				"%s registers its actual painted attack sampler" % id):
			continue
		_check(not painters.has(motion), "%s has an individual actor configuration" % id)
		painters[motion] = true
		for side in 2:
			_measure_painting(kind, side, false)
			_measure_painting(kind, side, true)
	for side in 2:
		_armed_contacts(side)
		_gate(side)
		_skill_in_windup(side, K.DRAGON_KING)
		_skill_in_windup(side, K.STAR_QUEEN)
		_skill_in_windup(side, K.TEMPLAR)
		_two_lives(side)
	_finish()


func _to_contact(model: Sim, source: U, target: U, gate := -1) -> void:
	source.begin_attack(target, gate, model.normal_attack_cycle(source.stats))
	for tick in _hit_steps(source) - 1:
		model.step(DT)


func _armed_contacts(side: int) -> void:
	for kind: int in [K.FROST_GIANT, K.WYVERN, K.SKY_WARRIOR, K.THUNDER_GIANT]:
		var model := _battle()
		var pair := _fixture(model, kind, side)
		var source := pair[0]
		var main := pair[1]
		var label := "%s/%d" % [source.stats.id, side]
		var second: U
		var third: U
		var jumps: Array[Vector2] = []
		var casts: Array[StringName] = []
		model.skill_performed.connect(func(unit: U, key: StringName):
			if unit == source: casts.append(key))
		model.skill_effect.connect(func(unit: U, key: StringName, _a: Vector2, b: Vector2, _r: float):
			if unit == source and key == &"chain": jumps.append(b))
		match kind:
			K.WYVERN: source.charge_run = source.stats.charge_distance
			K.SKY_WARRIOR: main.stats.layer = Sim.Stats.AIR
			K.THUNDER_GIANT:
				second = _dummy(model, 1-side, main.position + Vector2(0, 49))
				second.stats.layer = Sim.Stats.AIR
				third = _dummy(model, 1-side, main.position + Vector2(0, 106))
		_to_contact(model, source, main)
		_check(main.hp == 5000 and source.attack_result == U.AttackResult.PENDING
				and casts.is_empty() and jumps.is_empty(), label + ": no bonus or effect during windup")
		model.step(DT)
		match kind:
			K.FROST_GIANT:
				_check(main.hp == 4990 and main.effects.frost_left == 2.0
						and main.effects.frost_speed == 0.75 and is_equal_approx(main.effects.frost_interval, 1.1),
						label + ": the actual physical contact applies the original two-second chill")
			K.WYVERN:
				_check(main.hp == 4982 and source.charge_run == 0.0 and source.charge_left == 6.0,
						label + ": the real dive consumes one banked charge at contact")
			K.SKY_WARRIOR:
				_check(main.hp == 4985 and source.stats.layer == Sim.Stats.GROUND,
						label + ": a grounded attacker deals exactly fifteen to airborne prey")
			K.THUNDER_GIANT:
				_check(main.hp == 4987 and second.hp == 4991 and third.hp == 4994
						and jumps == [second.visual_position(), third.visual_position()]
						and casts == [&"chain"] and source.effects.chain_left == 6.0,
						label + ": exactly two hops settle their own recipients on ordinary release")
		var hp := main.hp
		model.step(DT)
		_check(main.hp == hp and source.attack_result == U.AttackResult.HIT
				and (kind != K.THUNDER_GIANT or jumps.size() == 2), label + ": no repeat in follow-through")


func _gate(side: int) -> void:
	var model := _battle()
	var edge := model._castle_edge(1-side, 600.0)
	var direction := 1.0 if side == Sim.BLUE else -1.0
	var cannon := _place(model, K.STAR_CANNON, side, edge - Vector2(direction*200.0, 0))
	cannon.effects.siege_left = 0.0
	var draws: Array[StringName] = []
	model.skill_performed.connect(func(unit: U, key: StringName):
		if unit == cannon: draws.append(key))
	_to_contact(model, cannon, null, 1-side)
	_check(model.castle_hp[1-side] == 300 and draws.is_empty(), "gate %d retains HP before charged contact" % side)
	model.step(DT)
	_check(model.castle_hp[1-side] == 256 and cannon.effects.siege_left == 8.0 and draws == [&"siege"],
			"gate %d takes the ordinary 28 plus the single ready 16 bonus" % side)
	model.step(DT)
	_check(model.castle_hp[1-side] == 256 and draws.size() == 1, "the painted gate beam cannot repeat its bonus")


func _skill_in_windup(side: int, kind: int) -> void:
	var model := _battle()
	var pair := _fixture(model, kind, side)
	var caster := pair[0]
	var enemy := pair[1]
	var guard: U
	var skill: StringName
	match kind:
		K.DRAGON_KING:
			caster.effects.breath_left = 0
			skill = &"breath"
		K.STAR_QUEEN:
			guard = _place(model, K.KNIGHT, side, caster.position + Vector2(0, 60))
			guard.hp = 40
			guard.cooldown = 2000.0
			skill = &"blessing"
		K.TEMPLAR:
			caster.hp = 30
			enemy.stats.damage = 1  # A credible but resting threat.
			skill = &"barrier"
	var casts: Array[StringName] = []
	model.skill_performed.connect(func(unit: U, key: StringName):
		if unit == caster: casts.append(key))
	caster.begin_attack(enemy, -1, model.normal_attack_cycle(caster.stats))
	model.step(DT)
	var label := "%s/%d" % [caster.stats.id, side]
	_check(casts == [skill] and caster.attack_result == U.AttackResult.PENDING
			and Animator.action_for(caster, skill) == &"attack", label + ": independent cast preserves the pending swing")
	var base_hp := enemy.hp
	match kind:
		K.DRAGON_KING:
			_check(base_hp == 4974 and caster.effects.breath_left == 10, label + ": one real breath before ordinary contact")
		K.STAR_QUEEN:
			_check(guard.hp == 66 and guard.effects.shield_hp == 20 and caster.blessings_remaining == 5
					and caster.effects.blessing_left == 7.5, label + ": the actual recipient gains one heal and one shield")
		K.TEMPLAR:
			_check(caster.hp == 30 and caster.effects.shield_hp == 16 and caster.effects.barrier_left == 12,
					label + ": the independently raised shield applies exactly once")
	model.paused = true
	var progress := caster.attack_progress()
	model.step(9.0)
	_check(caster.attack_progress() == progress and enemy.hp == base_hp and casts == [skill],
			label + ": pausing does not consume the ordinary or skill clock")
	model.paused = false
	for i in _hit_steps(caster)-1:
		model.step(DT)
	_check(enemy.hp == base_hp - caster.stats.damage and casts == [skill] and caster.attack_result == U.AttackResult.HIT,
			label + ": the direct ordinary hit still occurs on its original physics step")


func _two_lives(side: int) -> void:
	var model := _battle()
	var pair := _fixture(model, K.PHOENIX, side)
	var phoenix := pair[0]
	var foe := pair[1]
	var births: Array[U] = []
	var deaths: Array[U] = []
	model.skill_performed.connect(func(unit: U, key: StringName):
		if key == &"rebirth": births.append(unit))
	model.unit_removed.connect(func(unit: U): deaths.append(unit))
	phoenix.hp = 1
	phoenix.begin_attack(foe, -1, model.normal_attack_cycle(phoenix.stats))
	phoenix.effects.ignite(foe, DT, DT, 2.0)
	model.step(DT)
	_check(phoenix.reborn and phoenix.hp == 18 and not phoenix.is_attacking() and births == [phoenix]
			and deaths.is_empty() and model.population_used(side) == 1 and foe.hp == 5000,
			"phoenix %d: first lethal step cancels the wing strike and consumes its only rebirth" % side)
	phoenix.effects.ignite(foe, DT, DT, 20.0)
	model.step(DT)
	_check(births == [phoenix] and deaths == [phoenix] and model.population_used(side) == 0,
			"phoenix %d: second lethal step releases its slot and only the real death fires" % side)
