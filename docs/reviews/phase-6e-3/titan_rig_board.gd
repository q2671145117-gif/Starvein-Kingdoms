extends SceneTree
const Animator := preload("res://scripts/visuals/unit_animation.gd")
const FontFace := preload("res://assets/fonts/interface.otf")
const Stats := preload("res://scripts/combat/unit_stats.gd")
const IDS := [&"templar",&"frost_giant",&"thunder_giant"]
const PAGE := Vector2i(1440,900)

class Board extends Node2D:
	var actor := 0

	func _draw() -> void:
		var id: StringName=IDS[actor]
		var profile:=Animator.profile_for(id)
		var stats:=load("res://resources/units/%s.tres"%id) as Stats
		var hit:=stats.attack_timing.hit_ratio
		var end:=stats.attack_timing.follow_through_end_ratio
		var motion:=profile.active_motion()
		var samples := [
			["蓝方定稿",&"source",0.0,0],["呼吸",&"idle",0.57,0],
			["前脚承重",&"walk",0.06,0],["后脚承重",&"walk",0.56,0],
			["蓄势",&"attack",0.78*hit,0],["命中姿态",&"attack",hit,0],
			["收势",&"attack",lerpf(hit,end,0.61),0],["承击",&"hit",0.06,0],
			["退场",&"die",0.31,0],["红方蓄势",&"attack",0.78*hit,1],
			["红方命中",&"attack",hit,1],["专属纹理",&"effect",0.11,0]]
		draw_rect(Rect2(Vector2.ZERO,PAGE),Color("#172831"))
		draw_string(FontFace,Vector2(24,38),stats.display_name+" · 定稿与原生动作",HORIZONTAL_ALIGNMENT_LEFT,-1,26,Color("#f7e4bf"))
		draw_string(FontFace,Vector2(24,63),"实战绘制器 · 固定足点　／　事件记录与实际战斗见同目录录像",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("#d0d7cd"))
		for i in samples.size():
			var sample:Array=samples[i]
			var cell:=Vector2(15+(i%4)*355,77+floori(i/4.0)*270)
			draw_set_transform(Vector2.ZERO)
			draw_rect(Rect2(cell,Vector2(343,257)),Color("#31474e"))
			var foot:=cell+Vector2(166,205)
			var zoom:=2.40 if actor==0 else 1.76
			draw_set_transform(foot,0,Vector2(-zoom if sample[3] else zoom,zoom))
			match sample[1]:
				&"source": draw_texture_rect(profile.standee_for(sample[3]),profile.standee_rect(),false)
				&"effect":
					draw_set_transform(cell+Vector2(165,118),0,Vector2.ONE*2.0)
					if actor==0:
						motion.draw_barrier_status(self,Vector2.ZERO,32,2.3,2)
						motion.draw_skill_effect(self,&"barrier",Vector2.ZERO,Vector2.ZERO,32,0.12,0.65,0,2)
					elif actor==1:
						motion.draw_impact(self,Vector2(-35,3),Vector2(-17,0),0.04,0.24,0,1,2)
						motion.draw_frost_status(self,Vector2(32,6),20,1.4,2)
					else:
						motion.draw_skill_effect(self,&"chain",Vector2(-65,13),Vector2(-3,-7),0,0.04,0.35,0,2)
						motion.draw_skill_effect(self,&"chain",Vector2(-3,-7),Vector2(66,2),0,0.04,0.35,0,2)
				_:
					var t:float=sample[2]
					Animator.draw_actor(self,profile,0,sample[3],sample[1],t,t,hit,end)
			draw_set_transform(Vector2.ZERO)
			draw_string(FontFace,cell+Vector2(0,243),sample[0],HORIZONTAL_ALIGNMENT_CENTER,343,18,Color("#f1e7cd"))

func _initialize()->void:
	_capture.call_deferred()

func _capture()->void:
	root.size=PAGE
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	var board:=Board.new()
	root.add_child(board)
	for i in IDS.size():
		board.actor=i
		board.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		var image:=root.get_texture().get_image()
		if image.get_size()!=PAGE or image.save_webp("res://docs/reviews/phase-6e-3/%s-rig.webp"%IDS[i],false)!=OK:
			quit(1)
			return
	quit(0)
