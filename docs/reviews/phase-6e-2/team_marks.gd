extends "res://docs/reviews/phase-6e-0/capture.gd"
## Native framebuffer readback from the regular two-player battle scene.
## Set SV_REVIEW_OUT and run at 1920x1080 on a real display driver.
const Figure := preload("res://scripts/combat/unit_portrait.gd")
const BATCH := [&"magic_swordsman", &"golem", &"frost_mage", &"griffin",
		&"priest", &"fire_spirit", &"archmage", &"elf_queen"]


func _run() -> void:
	var settings := root.get_node("GameSettings")
	settings.solo = false
	settings.voice_enabled = false
	settings.preparation_seconds = 0
	change_scene_to_file(ARENA)
	if not await _expect_scene(ARENA):
		_finish()
		return
	arena = current_scene
	arena.set_physics_process(false)
	model = arena.model
	figures = arena.get_node("BattleView/Figures")
	for k in model.unit_types.size():
		kinds[model.unit_types[k].id] = k
	_reset(1)
	DirAccess.make_dir_recursive_absolute(output)
	var table := FileAccess.open(output.path_join("team-marks.tsv"), FileAccess.WRITE)
	if not _check(table != null, "framebuffer evidence directory can be written"):
		_finish()
		return
	table.store_line("unit\tteam\tvisible_team_ink_pixels")
	for id: StringName in BATCH:
		var actors := [_unit(id, 0, Vector2(660, 665)), _unit(id, 1, Vector2(1260, 665))]
		arena._physics_process(DT)
		figures.queue_redraw()
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		for actor: Unit in actors:
			var pixels := _stripe_count(image, actor)
			table.store_line("%s\t%d\t%d" % [id, actor.side, pixels])
			_check(pixels > 0, "%s/%d visible team ink at the projected shadow in the duel scene" % [id, actor.side])
		model.units.clear()
		figures.reset_visuals()
	table.close()
	_finish()


func _stripe_count(image: Image, actor: Unit) -> int:
	# Sample only the horizontal strip of the first foot mark. The ground texture,
	# armour and flying elements above the feet are excluded.
	var zoom: float = figures.battle_zoom(actor.stats)
	var ground: Vector2 = figures._ground_foot(actor)
	var centre: Vector2 = ground + Vector2(0, 13.0 * 0.30 * zoom * figures.body_height_scale())
	var left := Vector2i((figures.get_global_transform_with_canvas() * (centre - Vector2(10 * zoom, 0))).round())
	var right := Vector2i((figures.get_global_transform_with_canvas() * (centre + Vector2(10 * zoom, 0))).round())
	var colour := Figure.team_color(actor.side).lightened(0.26)
	var found := 0
	for y in range(left.y - 2, left.y + 3):
		for x in range(left.x, right.x + 1):
			var sample := image.get_pixel(x, y)
			if maxf(absf(sample.r - colour.r), maxf(absf(sample.g - colour.g), absf(sample.b - colour.b))) <= 0.10:
				found += 1
	return found
