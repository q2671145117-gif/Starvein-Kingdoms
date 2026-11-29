extends SceneTree
## Native enlarged review boards. Each cell samples the same actor adapter as F5.
const Animator = preload("res://scripts/visuals/unit_animation.gd")
const Knight = preload("res://resources/visuals/units/knight.tres")
const Captain = preload("res://resources/visuals/units/captain.tres")
const FontFace = preload("res://assets/fonts/interface.otf")
const RES := Vector2i(1440, 900)

class Board extends Node2D:
	var hero := false

	func _draw() -> void:
		var profile: Resource = Captain if hero else Knight
		var hit := 0.24 if hero else 0.20
		var finish := 0.52 if hero else 0.50
		var pts := [
			["蓝方定稿", &"source", 0.0, 0],["待机与盾势", &"idle", 0.32, 0],
			["前靴支撑", &"walk", 0.04, 0],["后靴支撑", &"walk", 0.54, 0],
			["举剑", &"attack", hit * 0.62, 0],["真实命中姿态", &"attack", hit, 0],
			["收势", &"attack", lerpf(hit,finish,0.75), 0],["举盾承击", &"hit", 0.06, 0],
			["温和退场", &"die", 0.22, 0],["红方定稿", &"source", 0.0, 1],
			["红方举剑", &"attack", hit * 0.62, 1],["红方接触", &"attack", hit, 1]]
		draw_set_transform(Vector2.ZERO)
		draw_rect(Rect2(Vector2.ZERO,RES),Color("#19292e"))
		var title := "皇家骑士长 · 领队长剑与百合盾" if hero else "盾骑士 · 护身重盾与单手斩"
		draw_string(FontFace,Vector2(24,35),title,HORIZONTAL_ALIGNMENT_LEFT,-1,25,Color("#f4dfbf"))
		draw_string(FontFace,Vector2(24,60),"原画与原生动作采样　·　同一足点、等比绘制　·　实战结算见同目录录像",HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("#bccbbf"))
		for i in pts.size():
			var row: Array = pts[i]
			var cell := Vector2(15 + (i%4)*355, 77 + floori(i/4.0)*270)
			draw_set_transform(Vector2.ZERO)
			draw_rect(Rect2(cell,Vector2(343,257)),Color("#2b4145"))
			var foot := cell + Vector2(170,205)
			var sign_x := 1.0 if row[3]==0 else -1.0
			draw_set_transform(foot,0,Vector2(sign_x*2.93,2.93))
			var act: StringName = row[1]
			if act == &"source":
				draw_texture_rect(profile.standee_for(row[3]),profile.standee_rect(),false)
			else:
				var sample: float=row[2]
				Animator.draw_actor(self,profile,0,row[3],act,sample,sample,hit,finish)
			draw_set_transform(Vector2.ZERO)
			draw_string(FontFace,cell+Vector2(1,242),row[0],HORIZONTAL_ALIGNMENT_CENTER,341,18,Color("#eee3bf"))

func _initialize() -> void:
	_save.call_deferred()

func _save() -> void:
	root.size=RES
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	var board:=Board.new()
	root.add_child(board)
	for file in ["knight","captain"]:
		board.hero = file=="captain"
		board.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image()
		var output := "res://docs/reviews/phase-6e-1/%s-rig.webp" % file
		if im.get_size()!=RES or im.save_webp(output,false)!=OK:
			push_error("Unable to capture " + file)
			quit(1)
			return
	quit(0)
