extends SceneTree
## Isolated, registered samples of the same artist and sampling adapter as F5.
## Run on a real display with -- <output directory>. See capture.gd for combat.
const Model := preload("res://scripts/combat/simulation.gd")
const Animator := preload("res://scripts/visuals/unit_animation.gd")
const FontFace := preload("res://assets/fonts/interface.otf")
const IDS := [&"knight", &"archer", &"spearman", &"light_cavalry", &"crossbowman",
		&"catapult", &"captain", &"sharpshooter"]
const CELL := Vector2i(328, 236)
const GRID := Vector2i(4, 3)
const TOP := 58
const ROWS := ["蓝方定稿", "待机", "行进 A", "行进 B", "起手", "蓄力", "接触或释放",
		"收势", "受击", "退场", "红方定稿", "红方接触或释放"]

class Sample extends Node2D:
	var stats: Model.Stats
	var profile: Animator.Profile
	var kind: int
	var sample: int
	var baseline: Vector2
	var zoom: float
	var period: float

	func _draw() -> void:
		var side := int(sample >= 10)
		var timing := stats.attack_timing
		var elapsed := 0.0
		var progress := 0.0
		var action := &"idle"
		match sample:
			1: elapsed = 0.67
			2, 3:
				if stats.layer == Model.Stats.AIR:
					action = &"fly"
				else:
					action = &"charge" if stats.charge_distance > 0 else &"walk"
				elapsed = 0.18 if sample == 2 else 0.68
			4, 5, 6, 7, 11:
				action = &"attack"
				match sample:
					5: progress = timing.hit_ratio * 0.72
					6, 11: progress = timing.hit_ratio
					7: progress = lerpf(timing.hit_ratio, timing.follow_through_end_ratio, 0.63)
				elapsed = progress * period
			8: action = &"hit"; elapsed = 0.045
			9: action = &"die"; elapsed = 0.30
		draw_set_transform(baseline, 0, Vector2(zoom if side == 0 else -zoom, zoom))
		if sample in [0, 10]:
			draw_texture_rect(profile.standee_for(side), profile.standee_rect(), false)
		else:
			Animator.draw_actor(self, profile, kind, side, action, elapsed, progress,
					timing.hit_ratio, timing.follow_through_end_ratio, fposmod(elapsed / 0.8, 1.0))


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not DirAccess.dir_exists_absolute(args[0]):
		push_error("Pass an existing output directory after --")
		quit(1)
		return
	var selection := OS.get_environment("SV_POSE_UNITS")
	var ids := selection.split(",", false) if not selection.is_empty() else PackedStringArray(IDS)
	var roster := Model.new()
	for kind in roster.unit_types.size():
		var stats := roster.unit_types[kind]
		if String(stats.id) not in ids or (args.size() > 1 and String(stats.id) != args[1]):
			continue
		var profile := Animator.profile_for(stats.id)
		if not profile.active_motion():
			push_error("Missing motion for %s" % stats.id)
			quit(1)
			return
		var board := SubViewport.new()
		board.size = Vector2i(CELL * GRID) + Vector2i(0, TOP)
		board.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(board)
		var background := ColorRect.new()
		background.size = board.size
		background.color = Color("#253d44")
		board.add_child(background)
		add_caption(background, Vector2(11, 4), "%s　原画与动作对照" % stats.display_name, 24)
		add_caption(background, Vector2(11, 34), "同一绘制比例与地面基线　·　红方按游戏朝向镜像　·　实际交战见同目录影片", 14)
		var snapshots: Array[SubViewport] = []
		var rect := profile.preview_body_rect()
		var zoom := minf(202.0 / rect.size.y, 267.0 / rect.size.x)
		for i in ROWS.size():
			var cell := Vector2i((i % GRID.x) * CELL.x, TOP + floori(i / float(GRID.x)) * CELL.y)
			var port := SubViewport.new()
			port.size = Vector2i(CELL.x - 4, CELL.y - 31)
			port.transparent_bg = true
			port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			board.add_child(port)
			var drawing := Sample.new()
			drawing.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			drawing.profile = profile
			drawing.kind = kind
			drawing.stats = stats
			drawing.sample = i
			drawing.zoom = zoom * (0.76 if stats.layer == Model.Stats.AIR else 0.88)
			drawing.period = roster.normal_attack_cycle(stats)
			var sign_x := 1.0 if i < 10 else -1.0
			drawing.baseline = Vector2(port.size.x * 0.5 - sign_x * rect.get_center().x * drawing.zoom,
					port.size.y * 0.5 - rect.get_center().y * drawing.zoom + 2)
			port.add_child(drawing)
			var matte := ColorRect.new()
			matte.position = cell
			matte.size = port.size
			matte.color = Color("#64796d")
			board.add_child(matte)
			var picture := TextureRect.new()
			picture.texture = port.get_texture()
			picture.position = cell
			board.add_child(picture)
			add_caption(board, Vector2(cell) + Vector2(10, port.size.y + 1), ROWS[i], 18)
			snapshots.append(port)
		await process_frame
		await RenderingServer.frame_post_draw
		await process_frame
		await RenderingServer.frame_post_draw
		var bitmap := board.get_texture().get_image()
		var path: String = args[0].path_join("%s-poses.webp" % stats.id)
		if bitmap.save_webp(path, false, 0.94) != OK:
			push_error("Could not write " + path)
			quit(1)
			return
		var masks: Array[Image] = []
		for port in snapshots:
			masks.append(port.get_texture().get_image())
		var identity_dir := OS.get_environment("SV_IDENTITY_RAW")
		if not identity_dir.is_empty():
			var samples := {0:"blue-still", 6:"blue-contact", 10:"red-still", 11:"red-contact"}
			for index: int in samples:
				var raw := identity_dir.path_join("%s-%s.png" % [stats.id, samples[index]])
				if masks[index].save_png(raw) != OK:
					push_error("Could not save registered RGBA layer " + raw)
					quit(1)
					return
		var union_count := 0
		var intersection_count := 0
		var have_contact := 0
		var have_motion := 0
		var clipped := 0
		for picture in masks:
			var ink := picture.get_used_rect()
			if ink.position.x <= 0 or ink.position.y <= 0 or ink.end.x >= picture.get_width() or ink.end.y >= picture.get_height():
				clipped += 1
		for y in masks[0].get_height():
			for x in masks[0].get_width():
				var source := masks[0].get_pixel(x, y)
				var idle := masks[1].get_pixel(x, y)
				if source.a > 0.3 or idle.a > 0.3:
					union_count += 1
				if source.a > 0.3 and idle.a > 0.3:
					intersection_count += 1
				if masks[5].get_pixel(x, y).to_rgba32() != masks[6].get_pixel(x, y).to_rgba32():
					have_contact += 1
				if masks[2].get_pixel(x, y).to_rgba32() != masks[3].get_pixel(x, y).to_rgba32():
					have_motion += 1
		print("POSE\t%s\t%.4f\t%d\t%d\t%d" % [stats.id, float(intersection_count) / maxf(union_count, 1), have_motion, have_contact, clipped])
		board.free()
	quit(0)


func add_caption(parent: Node, at: Vector2, title: String, font_size: int) -> void:
	var caption := Label.new()
	caption.position = at
	caption.add_theme_font_override("font", FontFace)
	caption.add_theme_font_size_override("font_size", font_size)
	caption.text = title
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(caption)
