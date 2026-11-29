extends SceneTree
## Development detail board rendered by Godot. Run with a graphical display:
## godot --path . --script res://docs/reviews/phase-6e-0/mage_rig.gd -- /tmp/mage-rig.webp
const Animator := preload("res://scripts/visuals/unit_animation.gd")
const PROFILE := preload("res://resources/visuals/units/mage.tres")
const MAGE := preload("res://scripts/combat/unit_stats.gd").Kind.MAGE

class Board extends Node2D:
	func _draw() -> void:
		draw_rect(Rect2(0, 0, 1320, 790), Color("#7f9e6d"))
		var names := ["Neutral", "Draw and charge", "Release", "Recovery", "Stride L", "Stride R", "Hit", "Departure"]
		var actions := [&"idle", &"attack", &"attack", &"attack", &"walk", &"walk", &"hit", &"die"]
		var elapsed := [0.0, 0.0, 0.0, 0.0, 0.25, 0.75, 0.0, 0.36]
		var progress := [0.0, 0.15, 0.28, 0.46, 0.0, 0.0, 0.0, 0.0]
		for i in 8:
			var foot := Vector2(83 + (i % 4) * 325, 315 + floorf(i / 4.0) * 407)
			draw_set_transform(foot, 0, Vector2.ONE * 4.1)
			Animator.draw_actor(self, PROFILE, MAGE, 0, actions[i], elapsed[i], progress[i], 0.28, 0.58)
			draw_set_transform(Vector2.ZERO)
			draw_string(ThemeDB.fallback_font, foot + Vector2(-50, 35), names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)


func _initialize() -> void:
	_capture.call_deferred()


func _capture() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1320, 790)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	viewport.add_child(Board.new())
	await process_frame
	await RenderingServer.frame_post_draw
	var args := OS.get_cmdline_user_args()
	var path := args[0] if not args.is_empty() else "user://mage-rig.webp"
	var error := viewport.get_texture().get_image().save_webp(path, false)
	quit(0 if error == OK else 1)
