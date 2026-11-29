extends SceneTree
## Pixel comparison of the same F5 drawings at their game size. A transparent
## SubViewport isolates every fine feather, cuff and muzzle from the background.
const Animator := preload("res://scripts/visuals/unit_animation.gd")
const Scale := preload("res://resources/visuals/battle_view_scale.tres")
const Detail := preload("res://scripts/visuals/magic_age/crowd_detail.gd")
const Stats := preload("res://scripts/combat/unit_stats.gd")
const IDS := [&"magic_swordsman", &"golem", &"frost_mage", &"griffin", &"priest", &"fire_spirit", &"archmage", &"elf_queen"]
const ACTIONS := [&"walk", &"attack", &"attack", &"die"]


class Board extends Node2D:
	var pass_id := 0
	var actors := PackedStringArray(IDS)

	func _draw() -> void:
		for row in ACTIONS.size():
			for column in actors.size():
				var stats := load("res://resources/units/%s.tres" % actors[column]) as Stats
				var profile := Animator.profile_for(actors[column])
				var side := (pass_id + column) % 2
				var action: StringName = ACTIONS[row]
				if row == 0 and stats.layer == Stats.AIR:
					action = &"fly"
				var foot := Vector2((column + 0.5) * (1920.0 / actors.size()), row * 270 + 210)
				var zoom := Scale.troop_scale(stats)
				var hit := stats.attack_timing.hit_ratio
				var end := stats.attack_timing.follow_through_end_ratio
				var progress := hit * (0.67 + 0.15 * pass_id) if row == 1 else hit
				var time := 0.0
				if row == 0:
					time = 0.15 + 0.25 * pass_id
				elif row == 3:
					time = 0.18 + 0.20 * pass_id
				draw_set_transform(foot, 0, Vector2(-zoom if side else zoom, zoom))
				Animator.draw_actor(self, profile, 0, side, action, time, progress, hit, end)
				draw_set_transform(Vector2.ZERO)


func _initialize() -> void:
	_write.call_deferred()


func _write() -> void:
	var output := OS.get_environment("SV_REVIEW_OUT")
	if output.is_empty() or DirAccess.make_dir_recursive_absolute(output) != OK:
		push_error("Set SV_REVIEW_OUT to a writable directory.")
		quit(1)
		return
	root.size = Vector2i(400,220)
	var viewport := SubViewport.new()
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var board := Board.new()
	viewport.add_child(board)
	var selection := OS.get_environment("SV_REVIEW_MESH_IDS")
	if not selection.is_empty():
		board.actors = selection.split(",",false)
		if board.actors.is_empty() or board.actors.size()>8:
			push_error("Select between one and eight actors.")
			quit(1)
			return
	for size in [Vector2i(1920,1080), Vector2i(1280,720)]:
		viewport.size = size
		board.scale = Vector2.ONE * float(viewport.size.x) / 1920.0
		for crowd in [false, true]:
			Detail.update(board, 120 if crowd else 0)
			for pass_id in 2:
				board.pass_id = pass_id
				board.queue_redraw()
				await process_frame
				await RenderingServer.frame_post_draw
				var image := viewport.get_texture().get_image()
				var name := "%d-%d-%d.png" % [viewport.size.y, int(crowd), pass_id]
				if image.get_pixel(0,0).a > 0.001 or image.save_png(output.path_join(name)) != OK:
					push_error("Failed to write transparent native capture " + name)
					quit(1)
					return
	quit()
