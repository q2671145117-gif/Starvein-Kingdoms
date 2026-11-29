extends SceneTree
## Native same-scale samples from the battle painter and original portraits.
const Painter := preload("res://scripts/visuals/unit_animation.gd")
const FontFace := preload("res://assets/fonts/interface.otf")
const OUTPUT := "res://docs/reviews/phase-6e-1/polearm-rig.webp"
const SIZE := Vector2i(1600, 1000)

class Board extends Node2D:
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, SIZE), Color("#35453f"))
		for u in 2:
			var mounted := u == 1
			var id := &"light_cavalry" if mounted else &"spearman"
			var title := "轻骑兵" if mounted else "长枪兵"
			var profile := Painter.profile_for(id)
			var hit := 0.18 if mounted else 0.22
			var poses := [
				["蓝方定稿", &"original", 0, 0.0],
				["分蹄奔跑 A" if mounted else "迈步 A", &"walk", 0, 0.11],
				["分蹄奔跑 B" if mounted else "迈步 B", &"walk", 0, 0.61],
				["真实冲锋动作" if mounted else "后撤蓄枪", &"charge" if mounted else &"attack", 0, 0.36 if mounted else hit*0.65],
				["刺入接触", &"attack", 0, hit],
				["受击收身", &"hit", 0, 0.105],
				["放低枪身退场", &"die", 0, 0.285],
				["红方镜像出枪", &"attack", 1, hit]]
			for i in poses.size():
				var pos := Vector2((i % 4)*400, (floori(i/4.0) + u*2)*250)
				var entry: Array = poses[i]
				var side: int = entry[2]
				var t: float = entry[3]
				var z := 2.65 if mounted else 2.95
				draw_set_transform(Vector2.ZERO)
				draw_rect(Rect2(pos+Vector2(6,6),Vector2(388,236)),Color("#768a78"))
				var origin := pos+Vector2(153 if not side else 247,204)
				draw_set_transform(origin, 0, Vector2(-z if side else z, z))
				if entry[1] == &"original":
					draw_texture_rect(profile.standee_for(side), profile.standee_rect(), false)
				else:
					Painter.draw_actor(self, profile, 0, side, entry[1], t, t, hit, 0.48, 0.72)
				draw_set_transform(Vector2.ZERO)
				draw_string(FontFace,pos+Vector2(12,232),title+"　"+entry[0],HORIZONTAL_ALIGNMENT_CENTER,376,16,Color("#f8f1d7"))


func _initialize() -> void:
	sample.call_deferred()


func sample() -> void:
	root.size = SIZE
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.add_child(Board.new())
	await process_frame
	await RenderingServer.frame_post_draw
	var native_image := root.get_texture().get_image()
	if native_image.get_size() != SIZE or native_image.save_webp(OUTPUT,false,0.96) != OK:
		push_error("Could not save native polearm contact board.")
		quit(1)
	else:
		quit(0)
