extends "res://docs/reviews/phase-6e-3/stress.gd"
## A separate render of the same deployment. Window readback stays outside timings.
func _stress() -> void:
	_reset(2)
	var casters: Array[Unit] = []
	for side in 2:
		for i in 60:
			var at := Vector2(862 - floori(i / 6.0) * 42, 489 + (i % 6) * 41)
			if side == 1:
				at.x = 1920 - at.x
			# stress.gd assigns the roster by this unit's slot on its side.
			var u := _unit(&"mage", side, at)
			if u.sword_art:
				casters.append(u)
	for i in 12:
		arena._physics_process(DT)
		await RenderingServer.frame_post_draw
	for u in casters:
		u.sword_art.intent = u.stats.intent_limit
	arena._physics_process(DT)
	await RenderingServer.frame_post_draw
	var view := root.get_texture().get_image()
	_check(view.get_size() in [Vector2i(1920,1080),Vector2i(1280,720)], "full native duel viewport")
	_check(model.population_used(0) == 60 and model.population_used(1) == 60, "both kingdoms at cap")
	_check(casters.size() == 2 and casters.all(func(u: Unit): return u.sword_art.casting), "two real formations")
	_check(model.sword_flight.shots.size() == 8, "the native step contains eight independent blades")
	_check(view.save_webp(output.path_join("crowd-%d.webp" % view.get_height()), false, 0.96) == OK, "native battlefield snapshot")
	print("CROWD blue=%d red=%d deployment_step=13 measured_step=1 live_blades=%d window=%s" % [
		model.population_used(0), model.population_used(1), model.sword_flight.shots.size(), view.get_size()])
