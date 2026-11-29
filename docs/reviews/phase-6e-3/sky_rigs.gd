extends SceneTree
## Native close-up from the same actor and effect functions as the duel.
## A separate full-battle film documents the actual event times and health.
const Anim=preload("res://scripts/visuals/unit_animation.gd")
const FontFace=preload("res://assets/fonts/interface.otf")
const SIZE=Vector2i(1600,900)
const OUT="res://docs/reviews/phase-6e-3/sky-rigs.webp"

class Board extends Node2D:
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO,SIZE),Color("#394943"))
		for row in 3:
			var id:StringName=[&"wyvern",&"phoenix",&"dragon_king"][row]
			var profile:=Anim.profile_for(id)
			var m:=profile.active_motion()
			var title:String=["苍穹翼龙","曜日神凰","太古龙神"][row]
			for col in 4:
				draw_set_transform(Vector2.ZERO)
				var corner:=Vector2(400*col,300*row)
				draw_rect(Rect2(corner+Vector2(4,4),Vector2(392,292)),Color("#7f9483"))
				var side:=int(col==3)
				var scale:float=[2.12,2.10,1.68][row]
				var pos:=corner+Vector2((210 if side else 185) if row==2 else 210,227)
				draw_set_transform(pos,0,Vector2(-scale if side else scale,scale))
				var label: String
				if row==0:
					var kinds:= [&"fly",&"fly",&"charge",&"attack"]
					var action: StringName=kinds[col]
					var t:float=[.74,.25,.38,.2][col]
					Anim.draw_actor(self,profile,0,side,action,t*m.DESIGN.period,t,.20,.50)
					if col==3:
						var a:Vector2=m.release_anchor(profile)
						m.draw_charged_impact(self,a,a+Vector2(14,8),.033,.24,0,1.2,2)
					label=["回翼抬尾","双翼下拍","收翼疾冲","红方俯冲命中"][col]
				elif row==1:
					var t:float=[.056,.165,.363,.448][col]
					m.draw_named_actor(self,profile,side,&"rebirth",t,Color.WHITE)
					m.draw_skill_effect(self,&"rebirth",profile.hit_anchor,profile.hit_anchor,32.0,t,.65,side,2)
					label=["聚火收翼","金红羽茧","破茧展翅","日轮与五色尾羽"][col]
				else:
					if col<2:
						Anim.draw_actor(self,profile,0,side,&"fly" if col==0 else &"attack",.30,.28,.28,.60)
						if col==1:
							var a:Vector2=m.release_anchor(profile)
							m.draw_impact(self,a,a+Vector2(37,3),.03,.24,0,1.2,2)
					else:
						var t:float=.054 if col==2 else .18
						m.draw_named_actor(self,profile,side,&"breath",t,Color.WHITE)
						var a:Vector2=m.skill_release_anchor(profile,&"breath")
						m.draw_skill_effect(self,&"breath",a,a+Vector2(68,3),deg_to_rad(35.0),t,.35,side,2)
					label=["重翼扶摇","普通魔法命中","神圣龙息","红方龙息"][col]
				draw_set_transform(Vector2.ZERO)
				draw_string(FontFace,corner+Vector2(12,278),title+"　"+label,HORIZONTAL_ALIGNMENT_CENTER,376,17,Color("#fff5d8"))

func _initialize() -> void:
	shoot.call_deferred()


func shoot() -> void:
	root.size=SIZE
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	root.add_child(Board.new())
	await process_frame
	await RenderingServer.frame_post_draw
	var native := root.get_texture().get_image()
	quit(0 if native.get_size()==SIZE and native.save_webp(OUT,false,.97)==OK else 1)
