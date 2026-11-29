extends "res://docs/reviews/phase-6e-1/capture.gd"
## Alternate red-side takes. Actors take genuine fire; HP and combat clocks are
## never patched. Run a trace first to find the short window ending in defeat.
func _film_knight(id: StringName) -> void:
	subject = null
	event_file = null
	_reset(0)
	marks.clear()
	has_mark.clear()
	death_step = -1
	var start := Vector2(1010, 643)
	subject = _unit(id, 1, start)
	recorded = [subject]
	for i in 6:
		var offset := Vector2((i % 2) * 47, floori(i / 2.0) * 41)
		var shooter := _unit(&"crossbowman", 0, Vector2(804, 571) + offset)
		if i == 0: target = shooter
	var folder := output.path_join(id)
	DirAccess.make_dir_recursive_absolute(folder)
	event_file = FileAccess.open(folder.path_join("exit-events.tsv"), FileAccess.WRITE)
	event_file.store_line("step\ttime_s\tevent\tsubject_hp\tred_castle_hp\trun_px\tcharge_cooldown")
	var range_path := folder.path_join("exit-steps.tsv")
	var trace := mode == "trace"
	var expected := 0 if trace else FileAccess.get_file_as_string(range_path).strip_edges().to_int()
	if not trace and not _check(expected > 0, "read the observed death from trace before capture"):
		return
	var frames := 0
	var prior := subject.hp
	for i in 900:
		tick = i + 1
		arena._physics_process(DT)
		if subject.hp != prior:
			_record("post-injury")
			prior = subject.hp
		if not trace and tick >= expected - 29 and tick <= expected + 37 and (tick - expected + 29) % 2 == 0:
			figures.queue_redraw()
			await RenderingServer.frame_post_draw
			var screen := root.get_texture().get_image()
			var foot: Vector2 = figures.get_global_transform_with_canvas() * figures._body_foot(subject)
			# A fixed size, 1:1 pixel crop tracks the foot throughout this separate take.
			var region := Rect2i(roundi(foot.x)-180,roundi(foot.y)-168,360,190)
			screen.get_region(region).save_jpg(folder.path_join("exit-%03d.jpg" % frames), 0.98)
			frames += 1
		if death_step > 0 and tick == death_step + 37:
			break
	_check(subject.hp <= 0 and not model.units.has(subject) and death_step > 0, "red subject defeated naturally " + String(id))
	if trace:
		var file := FileAccess.open(range_path, FileAccess.WRITE)
		file.store_line(str(death_step))
		file.close()
	else:
		_check(death_step == expected and frames == 34, "fixed sim step across the two renders")
	print("EXIT %s death=%d frames=%d post_release_population=%d" % [id, death_step,frames,model.population_used(1)])
	event_file.close()
	event_file = null
