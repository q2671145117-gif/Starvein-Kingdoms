extends SceneTree
## Native Godot review sheet. Each panel invokes the same texture/pose adapter as
## F5. Samples use explicit simulation progress; live combat is in swordsman.mp4.
const IMAGE_SIZE := Vector2i(1440, 900)
const OUTPUT := "res://docs/reviews/phase-6e-0/swordsman-rig.webp"
const Animator = preload("res://scripts/visuals/unit_animation.gd")
const Profile = preload("res://resources/visuals/units/swordsman.tres")
const FontFace = preload("res://assets/fonts/interface.otf")

class Sheet extends Node2D:
	const ROWS := [
		["蓝方定稿原图", &"source", 0.0, 0],
		["待机 · 呼吸与围巾", &"idle", 0.62, 0],
		["行走 · 前脚支撑", &"walk", 0.25, 0],
		["行走 · 后脚支撑", &"walk", 0.75, 0],
		["准备 · 0.00 秒", &"attack", 0.0, 0],
		["蓄力 · 0.24 秒", &"attack", 0.24, 0],
		["接触 · 0.30 秒", &"attack", 0.30, 0],
		["随势 · 0.40 秒", &"attack", 0.40, 0],
		["受击 · 0.07 秒", &"hit", 0.07, 0],
		["退场 · 0.29 秒", &"die", 0.29, 0],
		["红方定稿 · 朝向左", &"source", 0.0, 1],
		["红方接触 · 0.30 秒", &"attack", 0.30, 1],
	]
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, IMAGE_SIZE), Color("#18232c"))
		draw_string(FontFace, Vector2(24, 36), "剑士　原画关节与动作时序", HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color("#f0e4c7"))
		draw_string(FontFace, Vector2(24, 63), "同一绘制器的定点取样　／　战场里的连续交战见实录　／　各图等比、同一足底基线", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#b5c9ca"))
		for i in ROWS.size():
			var row: Array = ROWS[i]
			var cell := Vector2((i % 4) * 354 + 16, floori(i / 4.0) * 272 + 76)
			draw_set_transform(Vector2.ZERO)
			draw_rect(Rect2(cell, Vector2(344, 263)), Color("#263840"))
			draw_line(cell + Vector2(28, 214), cell + Vector2(318, 214), Color("#506265"))
			var foot := cell + Vector2(155, 213) if row[3] == 0 else cell + Vector2(191, 213)
			var forward := 1.0 if row[3] == 0 else -1.0
			draw_set_transform(foot, 0.0, Vector2(forward * 3.67, 3.67))
			if row[1] == &"source":
				draw_texture_rect(Profile.standee_for(row[3]), Profile.standee_rect(), false)
			else:
				var time: float = row[2]
				Animator.draw_actor(self, Profile, 0, row[3], row[1], time, time, 0.30, 0.65)
			draw_set_transform(Vector2.ZERO)
			draw_string(FontFace, cell + Vector2(10, 245), row[0], HORIZONTAL_ALIGNMENT_CENTER, 324, 19, Color("#f2ede0"))


func _initialize() -> void:
	_save.call_deferred()


func _save() -> void:
	root.size = IMAGE_SIZE
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.add_child(Sheet.new())
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.get_size() != IMAGE_SIZE or image.save_webp(OUTPUT, false) != OK:
		push_error("Unable to save the 1440×900 review sheet.")
		quit(1)
	else:
		quit(0)
