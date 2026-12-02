extends "res://tests/smoke.gd"
## Samples the presentation attached by the production recruit signal.
const View := preload("res://scripts/combat/battle_figures.gd")
const Spec := preload("res://resources/visuals/hero_presentation/star_queen.tres")


func _run() -> void:
	var model := BattleModel.new()
	var view := View.new()
	root.add_child(view)
	view.bind(model)
	model.ages.fill(2)
	var kind := BattleModel.Stats.Kind.STAR_QUEEN
	_check(not model.summon(0, kind) and view._hero_stages.is_empty(), "rejected summon creates no stage")
	model.hero_progress.fill(BattleModel.Rules.HERO_PROGRESS_LIMIT)
	_check(model.summon(0, kind) and model.summon(1, kind), "both queens enter through normal legal summons")
	var left := model.units[0]
	var right := model.units[1]
	var sky := view.hero_presentation(left)
	var mirror := view.hero_presentation(right)
	_check(sky and mirror and sky != mirror and sky.profile == mirror.profile, "each bearer has a private clock with shared artwork")
	_check(sky.show_behind_parent and sky.get_parent() == view, "celestial visuals sit behind the living actors")
	_check(sky._flow != mirror._flow and sky._nebula.texture == mirror._nebula.texture, "independent shader playheads share texture memory")
	for path: Texture2D in [Spec.sky, Spec.column, Spec.burst, Spec.satellite, Spec.ribbon, Spec.stardust]:
		var image := path.get_image()
		_check(image and image.detect_alpha() != Image.ALPHA_NONE and image.get_used_rect().has_area(), "painted plate has genuine transparency: %s" % path.resource_path)
	var birth_position := left.position
	var birth_health := left.hp
	advance(view, 0.42)
	_check(sky._nebula.visible and sky._nebula.self_modulate.a > 0.75 and not sky._beam.visible,
			"blue and gold night sky opens before the column")
	advance(view, 1.08)
	_check(sky._ribbons[0].self_modulate.a > 0.80 and sky._ribbons[1].self_modulate.a > 0.80,
			"two painted energy streams gather before descent")
	_check(signf(sky._ribbons[0].position.x) == -signf(mirror._ribbons[0].position.x), "both courts mirror the convergence")
	advance(view, 1.95)
	_check(sky._beam.visible and sky._beam.self_modulate.a > 0.89 and sky.body_lift > 1,
			"a tall lit shaft frames the descending bearer")
	_check(sky._beam.scale.x == sky._beam.scale.y, "column preserves painted proportions")
	advance(view, 2.68)
	_check(sky._nova.visible and sky._nova.self_modulate.a > 0.79 and sky.body_lift < 0.01
			and sky._nova.position.y < -200.0 and sky._nova.position.x > 0.0 and mirror._nova.position.x < 0.0,
			"starburst clears the crown toward the battlefield after the landing")
	var paused_transform := sky._worlds[0].transform
	model.paused = true
	view.advance_visuals(1.0)
	_check(sky._worlds[0].transform == paused_transform and is_equal_approx(sky.time_seconds,2.68), "pause freezes orbits, shader and timeline")
	model.paused = false
	advance(view, 3.42)
	_check(sky._ribbons[0].visible and sky._worlds[1].visible and not sky._beam.visible, "afterglow passes continuously to the two orbiting worlds")
	advance(view, 4.6)
	_check(view.hero_arrival_unit(0) == null and sky.is_visible_in_tree() and sky._nebula.visible
			and not sky._beam.visible and not sky._nova.visible, "only the modest sustained effects survive")
	_check(left.position == birth_position and left.hp == birth_health and left.attack_sequence == 0, "presentation advances no move, attack or damage clock")
	var previous_orbit := sky._worlds[0].position
	var node_count := sky.get_child_count()
	advance(view, 6.1)
	_check(sky._worlds[0].position.distance_to(previous_orbit) > 10 and sky.get_child_count() == node_count,
			"sustained orbit moves through space without spawning new nodes")
	view.effect_quality = 0
	view.advance_visuals(0.01)
	_check(sky._dust.multimesh.visible_instance_count <= 6 and sky._worlds[0].visible, "density cap preserves the visible orbit")
	left.hp = 0.0
	model.unit_removed.emit(left)
	view.advance_visuals(0.01)
	_check(view.hero_presentation(left) == null and view.hero_presentation(right) == mirror, "death removes only the bearer's field")
	view.clear_hero_arrivals()
	_check(view._hero_stages.is_empty() and not sky.visible and not mirror.visible, "settlement clears the sky and all particles immediately")
	view.free()
	_finish()


func advance(view: View, target: float) -> void:
	view.advance_visuals(target - view.presentation_seconds())
