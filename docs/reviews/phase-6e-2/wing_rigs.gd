extends SceneTree
## Registered artwork comparison. This sheet samples the production painter.
## See the separate encounter recordings for the effects driven by actual hits.
const Anim = preload("res://scripts/visuals/unit_animation.gd")
const FontFace = preload("res://assets/fonts/interface.otf")
const OUTPUT := "res://docs/reviews/phase-6e-2/wing-rigs.webp"
const SIZE := Vector2i(1600,1000)

class Board extends Node2D:
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO,SIZE),Color("#35453f"))
		for u in 2:
			var id := &"griffin" if u==0 else &"fire_spirit"
			var title := "狮鹫" if u==0 else "火焰精灵"
			var profile := Anim.profile_for(id)
			var action := &"fly" if u==0 else &"walk"
			var poses := [
				["定稿",&"original",0.0],["下拍" if u==0 else "低掠拍翼",action,0.21],
				["上举" if u==0 else "低掠回翼",action,0.62],["待机",&"idle",0.63],
				["引颈收爪" if u==0 else "吸气聚焰",&"attack",0.158],
				["探爪命中" if u==0 else "张口喷焰",&"attack",0.22],
				["收翼退场" if u==0 else "余火消散",&"die",0.28],
				["红方镜像命中",&"attack",0.22]]
			for i in poses.size():
				var pos := Vector2((i%4)*400,(floori(i/4.0)+u*2)*250)
				var side := 1 if i==7 else 0
				var entry: Array = poses[i]
				var t: float = entry[2]
				var z := 2.4 if u==0 else 3.35
				draw_set_transform(Vector2.ZERO)
				draw_rect(Rect2(pos+Vector2(6,6),Vector2(388,236)),Color("#768a78"))
				draw_set_transform(pos+Vector2(250 if side else 152,184 if u==0 else 199),0,Vector2(-z if side else z,z))
				if entry[1]==&"original":
					draw_texture_rect(profile.standee_for(side),profile.standee_rect(),false)
				else:
					Anim.draw_actor(self,profile,0,side,entry[1],t,t,.22,.52 if u==0 else .5)
					if i==5 or i==7:
						var start := Anim.weapon_point(profile,0,t,.22,.52 if u==0 else .5)
						var end := start+Vector2(14,-1) if u==0 else start+Vector2(39,3)
						profile.active_motion().draw_impact(self,start,end,.028,.3,45.0 if u else 0.0,0.72,2)
				draw_set_transform(Vector2.ZERO)
				draw_string(FontFace,pos+Vector2(12,231),title+"　"+entry[0],HORIZONTAL_ALIGNMENT_CENTER,376,16,Color("#f8f1d7"))


func _initialize() -> void:
	sample.call_deferred()


func sample() -> void:
	root.size=SIZE
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	root.add_child(Board.new())
	await process_frame
	await RenderingServer.frame_post_draw
	var native := root.get_texture().get_image()
	if native.get_size()!=SIZE or native.save_webp(OUTPUT,false,0.96)!=OK:
		push_error("Could not save wing rig board")
		quit(1)
	else:
		quit(0)
