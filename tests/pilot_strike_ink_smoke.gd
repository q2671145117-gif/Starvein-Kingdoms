extends "res://tests/smoke.gd"
## Exercise the real normal-attack resolution and its existing view connection
## for the three pilots. A visual shape is never used as a damage condition.
const Figures := preload("res://scripts/combat/battle_figures.gd")
const Ink := preload("res://scripts/visuals/pilots/painted_strikes.gd")
const Animator := preload("res://scripts/visuals/unit_animation.gd")
const K := BattleModel.Stats.Kind
const U := BattleModel.Unit


func _run() -> void:
	var atlas := Ink.ATLAS.get_image()
	_check(atlas.get_size() == Vector2i(Ink.CELLS, Ink.Plate.size()) * Ink.CELL,
			"all nine paintings have an eight-frame strip")
	for row: int in Ink.Plate.values():
		var first := atlas.get_region(Rect2i(0, row * Ink.CELL, Ink.CELL, Ink.CELL))
		var last := atlas.get_region(Rect2i(7 * Ink.CELL, row * Ink.CELL, Ink.CELL, Ink.CELL))
		_check(first.detect_alpha() == Image.ALPHA_BLEND and first.get_used_rect().has_area()
				and last.get_used_rect().has_area() and first.get_data() != last.get_data(),
				"painting %d has real paint, fractional edges and a distinct dissipating phase" % row)
	for side in 2:
		for kind: int in [K.SWORDSMAN, K.MAGE, K.WYVERN]:
			_contact(kind, side)
	_finish()


func _contact(kind: int, side: int) -> void:
	var model := BattleModel.new()
	model.reset()
	var figures := Figures.new()
	root.add_child(figures)
	figures.bind(model)
	var source := U.new(1, side, kind, model.unit_types[kind], Vector2(910, 460))
	var facing := 1.0 if side == 0 else -1.0
	var victim := U.new(2, 1 - side, K.SWORDSMAN, model.unit_types[K.SWORDSMAN],
			source.position + Vector2(38 * facing, 0))
	var nearby := U.new(3, 1 - side, K.SWORDSMAN, victim.stats, victim.position + Vector2(0, 15))
	var teams: Array[Array] = [[], []]
	teams[side].assign([source])
	teams[1-side].assign([victim, nearby])
	model.units.assign([source, victim, nearby])
	var hits: Dictionary[U, float] = {}
	var heals: Dictionary[U, float] = {}
	model._resolve_normal_attack(source, victim, victim.position, teams, hits, heals)
	_check(hits.has(victim) and figures._effects.size() == 1, "one genuine contact produces one visual")
	if figures._effects.is_empty():
		figures.free()
		return
	var first: Figures.VisualEffect = figures._effects[0]
	_check(first.motion == Animator.profile_for(source.stats.id).active_motion()
			and first.end.is_equal_approx(figures.visual_hit_point(victim)), "contact anchors to the actual recipient")
	if kind == K.MAGE:
		_check(hits.has(nearby) and first.ground_burst.is_finite()
				and first.radius == source.stats.splash, "painted footprint comes from the resolved splash")
	else:
		_check(not hits.has(nearby) and not first.ground_burst.is_finite(), "direct hit has no AoE circle")
	if kind == K.WYVERN:
		_check(not first.charged_contact and first.type == Figures.Effect.WIND_BREATH,
				"an ordinary breath uses the wind effect without the legendary charge wake")
		source.charge_run = source.stats.charge_distance
		hits.clear()
		model._resolve_normal_attack(source, victim, victim.position, teams, hits, heals)
		_check(figures._effects.back().charged_contact and is_equal_approx(hits[victim],
				source.stats.damage * source.stats.charge_multiplier), "the longer wake matches actual charge damage")
	model.paused = true
	figures.advance_visuals(0.2)
	_check(is_zero_approx(first.age), "pause freezes the painted contact")
	model.paused = false
	figures.advance_visuals(first.duration + 0.05)
	_check(figures._effects.is_empty(), "afterglow expires without a second resolution")
	figures.free()
