extends SceneTree
## Run this identical script against either checkout. It prints the unrounded state-stream hash.

const Sim := preload("res://scripts/combat/simulation.gd")
const DT := 1.0 / 60.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var settings = root.get_node("GameSettings")
	settings.solo = false
	settings.preparation_seconds = 0
	settings.battle_rules.guide_enabled = false
	settings.castle_defense_enabled = true
	seed(460001)
	var arena = load("res://scenes/combat/kingdom_battle.tscn").instantiate()
	root.add_child(arena)
	arena.set_physics_process(false)
	arena._restart()
	var model: Sim = arena.model
	model.auto_enabled.assign([false, false])
	var events: Array = []
	model.attack_impact.connect(func(unit: Sim.Unit, sequence: int, valid: bool):
		events.append([&"impact", unit.serial, sequence, valid]))
	model.skill_effect.connect(func(unit: Sim.Unit, key: StringName, start: Vector2, end: Vector2, radius: float):
		events.append([&"effect", unit.serial, key, start, end, radius]))
	model.sword_landed.connect(func(shot):
		events.append([&"sword", shot.side, shot.sequence, shot.wave, shot.goal]))
	model.age_advanced.connect(func(side: int, from_age: int, age: int):
		events.append([&"age", side, from_age, age]))
	model.unit_removed.connect(func(unit: Sim.Unit): events.append([&"removed", unit.serial]))
	model.recruited.connect(func(side: int): events.append([&"paid", side]))

	for index in 60:
		for side in 2:
			var kind := index % model.unit_types.size()
			var x := 810.0 - float(floori(index / 6.0)) * 32
			if index < 6:
				x = 1590.0 + index * 7.0
			var at := Vector2(x if side == 0 else 1920 - x, 468.0 + (index % 6) * 48.0)
			model.units.append(Sim.Unit.new(model._next_serial, side, kind, model.unit_types[kind], at))
			model._next_serial += 1

	var trace := HashingContext.new()
	trace.start(HashingContext.HASH_SHA256)
	var event_count := 0
	var peak_arrows := 0
	var peak_swords := 0
	for tick in 720:
		if tick in [90, 110]:
			arena._toggle_pause()
		if tick in [30, 240, 410, 480]:
			var side := 1 if tick in [240, 480] else 0
			model._gain_experience(side, 50 if tick < 400 else 100, &"math")
		if tick % 240 == 0:
			for side in 2:
				var question := model.begin_question(side)
				if not question.is_empty():
					arena._answer(side, question.token, question.correct)
		arena._physics_process(DT)
		var live := []
		for unit in model.units:
			var target = unit.attack_target.get_ref() if unit.attack_target else null
			live.append([unit.serial, unit.kind, unit.position, unit.hp, unit.attack_phase, unit.attack_sequence,
				unit.cooldown, unit.skill_left, target.serial if target else -1, unit.effects.burn_left,
				unit.effects.frost_left, unit.effects.shield_hp])
		var arrows := []
		for arrow in model.defense.arrows:
			arrows.append([arrow.side, arrow.age, arrow.start, arrow.duration, arrow.elapsed, arrow.target.serial])
		var swords := []
		for sword in model.sword_flight.shots:
			swords.append([sword.side, sword.start, sword.goal, sword.source.serial, sword.sequence, sword.wave, sword.elapsed])
		event_count += events.size()
		peak_arrows = maxi(peak_arrows, arrows.size())
		peak_swords = maxi(peak_swords, swords.size())
		trace.update(var_to_bytes([tick, model.ages, model.crystals, model.experience, model.castle_hp,
			model.winner, model.paused, live, arrows, swords, events]))
		events.clear()
	print("720 steps, %d events, %d arrows / %d swords peak, %d survivors, SHA-256 %s" % [
		event_count, peak_arrows, peak_swords, model.units.size(), trace.finish().hex_encode()])
	arena.free()
	quit()
