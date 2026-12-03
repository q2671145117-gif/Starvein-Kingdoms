extends "res://tests/magic_painted_timing_smoke.gd"
## Drive the same 60 Hz state/event paths used in the battle view.
const WindMotion := preload("res://scripts/visuals/legendary_age/sky_wyvern.gd")
const Wind := preload("res://scripts/visuals/legendary_age/wyvern_wind.gd")

func _run() -> void:
	for side in 2:
		_measure_breath(side, false, false)
		_measure_breath(side, true, false)
		_measure_breath(side, false, true)
	var atlas := Wind.GALE.get_image()
	_check(atlas.get_size() == Vector2i(3072,252), "three painted effects each have sixteen frames")
	for row in 3:
		var fingerprints := {}
		for frame in 16:
			var image := atlas.get_region(Rect2i(frame*192,row*84,192,84))
			fingerprints[hash(image.get_data())] = true
		_check(fingerprints.size() == 16, "each painted row contains distinct source flow stages")
		var mid := atlas.get_region(Rect2i(8*192,row*84,192,84))
		var teal := 0
		var pearl := 0
		for y in mid.get_height():
			for x in mid.get_width():
				var ink := mid.get_pixel(x, y)
				if ink.a > 0.5:
					if ink.g - ink.r > 0.25 and ink.b - ink.r > 0.30:
						teal += 1
					if ink.r > 0.72 and ink.g > 0.82 and ink.b > 0.82:
						pearl += 1
		_check(teal >= 100 and pearl >= 50,
				"track %d retains both turquoise banks and silver crests over pale opponents" % row)
	var flight := WindMotion.Flight
	_check(flight.gape(0) == 0 and flight.gape(8) > 0 and flight.gape(WindMotion.CONTACT) == 1
			and flight.gape(30) == 0, "mouth opens during intake and closes on recovery")
	_finish()


func _measure_breath(side: int, charged: bool, lose_target: bool) -> void:
	var model := _battle()
	var pair := _fixture(model, K.WYVERN, side)
	var source := pair[0]
	var target := pair[1]
	var bystander := _dummy(model, 1-side, target.position + Vector2(0,34))
	var figures := Figures.new()
	root.add_child(figures)
	figures.bind(model)
	var profile := Animator.profile_for(source.stats.id)
	var timing := source.stats.attack_timing
	var hp := target.hp
	var wide_hp := bystander.hp
	if charged:
		source.charge_run = source.stats.charge_distance
	var damage: Array[float] = []
	model.damage_settled.connect(func(unit: U, lost: float, _category: StringName, _blocked: bool):
		if unit == target: damage.append(lost))
	source.begin_attack(target,-1,model.normal_attack_cycle(source.stats))
	var ticks := ceili(source.attack_cycle * timing.hit_ratio / DT - 0.000001)
	_advance_art(model, figures, ticks-1)
	_check(source.stats.reach == 60.0 and source.stats.layer == Sim.Stats.AIR
			and not source.stats.can_target(Sim.Stats.AIR), "60 logical range and flying anti-ground targeting")
	_check(figures._effects.is_empty() and damage.is_empty(), "intake cannot apply damage or contact effects")
	if lose_target:
		model.units.erase(target)
	_advance_art(model, figures, 1)
	if lose_target:
		_check(source.attack_result == U.AttackResult.MISS and not figures._windup_destination(source).is_finite()
				and figures._effects.is_empty() and damage.is_empty(), "lost target cancels stream and impact")
		figures.free()
		return
	if not _check(figures._effects.size() == 1, "one ordinary strike creates one wind presentation"):
		figures.free()
		return
	var fx: Figures.VisualEffect = figures._effects[0]
	var amount := 27.0 if charged else 18.0
	_check(fx.type == Figures.Effect.WIND_BREATH and fx.charged_contact == charged
			and damage == [amount] and target.hp == hp - amount, "one correctly weighted resolved contact")
	_check(fx.breath_unit == source and fx.end.is_equal_approx(figures.visual_hit_point(target)),
			"the inlet follows its caster and the outlet marks the actual victim")
	var destination := fx.end
	var inlet := fx.start
	var moves := 0
	for tick in 10:
		_advance_art(model, figures, 1)
		var state: Figures.ActorState = figures._state_for(source)
		var mouth := WindMotion.breath_mouth(profile,state.action,figures._clock-state.since,
				source.attack_progress(),timing.hit_ratio,timing.follow_through_end_ratio,state.release_aim)
		var expected := figures._unit_attachment(source) * mouth
		_check(expected.is_equal_approx(fx.start) and fx.end.is_equal_approx(destination),
				"visible mouth registration remains correct across post-contact poses")
		if fx.start.distance_to(inlet) > .25:
			moves += 1
	_check(moves > 0 and damage == [amount] and bystander.hp == wide_hp,
			"moving lips, stable contact, no splash and no repeated damage")
	model.paused = true
	var age := fx.age
	_advance_art(model, figures, 5)
	_check(fx.age == age, "pause freezes breath time")
	model.paused = false
	_advance_art(model, figures, 16)
	_check(figures._effects.is_empty() and damage == [amount], "eddy dissipates within a single strike")
	figures.free()
