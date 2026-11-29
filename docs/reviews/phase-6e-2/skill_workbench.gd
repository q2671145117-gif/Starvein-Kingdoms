extends SceneTree
## Capture the ordinary F6 workbench and compare its named-effect layer on/off.
const WorkCanvas := preload("res://scripts/dev/preview_canvas.gd")
const Viewer := preload("res://scripts/dev/unit_animation_preview.gd")
const Scene := preload("res://scenes/dev/unit_animation_preview.tscn")
const SKILLS := {&"magic_swordsman":[&"cleave"], &"archmage":[&"storm", &"barrier"],
		&"elf_queen":[&"blessing", &"ward"]}


func _initialize() -> void:
	_run.call_deferred()


func skill_samples() -> Dictionary:
	return SKILLS


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not DirAccess.dir_exists_absolute(args[0]):
		push_error("Pass an existing output directory")
		quit(1)
		return
	var viewer: Viewer = Scene.instantiate()
	root.add_child(viewer)
	viewer.set_process(false)
	var failures := 0
	var samples := skill_samples()
	for id: StringName in samples:
		var index := 0
		while viewer.roster.unit_types[index].id != id:
			index += 1
		var units: OptionButton = viewer.get_node("%Unit")
		units.select(units.get_item_index(index))
		units.item_selected.emit(units.selected)
		for skill: StringName in samples[id]:
			var actions: OptionButton = viewer.get_node("%Action")
			for j in actions.item_count:
				if actions.get_item_metadata(j) == skill:
					actions.select(j)
					actions.item_selected.emit(j)
					break
			viewer.elapsed = 0.19
			viewer._refresh()
			await process_frame
			await RenderingServer.frame_post_draw
			await process_frame
			await RenderingServer.frame_post_draw
			var with_fx := root.get_texture().get_image()
			var canvas: WorkCanvas = viewer.canvas
			var layer: WorkCanvas.SkillLayer = canvas._skill_layer
			layer.hide()
			await process_frame
			await RenderingServer.frame_post_draw
			var bare := root.get_texture().get_image()
			layer.show()
			var transform: Transform2D = canvas.get_global_transform_with_canvas()
			var rect := Rect2i(transform * Rect2(Vector2.ZERO, canvas.size))
			var changed := 0
			var outside := 0
			for y in range(0, with_fx.get_height(), 2):
				for x in range(0, with_fx.get_width(), 2):
					if with_fx.get_pixel(x, y).to_rgba32() == bare.get_pixel(x, y).to_rgba32():
						continue
					if rect.has_point(Vector2i(x, y)):
						changed += 1
					else:
						outside += 1
			var path: String = args[0].path_join("%s-%s-f6.webp" % [id, skill])
			var saved := with_fx.save_webp(path, false, 0.93)
			print("WORKBENCH\t%s\t%s\t%d\t%d" % [id, skill, changed, outside])
			if saved != OK or changed < 20 or outside > 0 or not layer.sample or layer.sample.skill_key != skill or not layer.sample.motion or not layer.sample.motion.has_method(&"draw_skill_effect"):
				failures += 1
	viewer.free()
	quit(int(failures > 0))
