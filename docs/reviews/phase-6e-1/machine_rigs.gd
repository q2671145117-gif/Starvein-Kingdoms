extends SceneTree
## Inspect the registered components at the same magnification, including the untouched reference.
const Animator := preload("res://scripts/visuals/unit_animation.gd")
const Stats := preload("res://scripts/combat/unit_stats.gd")
const Crossbow := preload("res://resources/visuals/units/crossbowman.tres")
const CART := preload("res://resources/visuals/units/catapult.tres")

class Board extends Node2D:
	var cart: bool
	func _draw() -> void:
		var art = CART if cart else Crossbow
		var kind := Stats.Kind.CATAPULT if cart else Stats.Kind.CROSSBOWMAN
		draw_rect(Rect2(0,0,1500,950),Color("#718569"))
		var hit := 0.34 if cart else 0.24
		var end := 0.68 if cart else 0.62
		var actions := [&"ref",&"idle",&"walk",&"walk",&"attack",&"attack",&"attack",&"attack",&"hit",&"die",&"attack",&"ref"]
		var clocks := [0.,0.45,0.21,0.70,0.,0.,0.,0.,0.,0.31,0.,0.]
		var fractions := [0.,0.,0.,0.,hit*0.36,hit*0.69,hit,lerpf(hit,end,0.60),0.,0.,hit*0.75,0.]
		var labels := ["正式定稿","待机","行进 A","行进 B","蓄势","弹体脱离","模型命中","重置与补弹","受击","温和退场","红方发射","红方原图"]
		for i in actions.size():
			var foot := Vector2(155+(i%4)*375,260+floori(i/4.0)*312)
			var red := i >= 10
			if red:
				foot.x += 37
			var zoom := 2.8 if cart else 3.7
			draw_set_transform(foot,0,Vector2(-zoom if red else zoom,zoom))
			if actions[i]==&"ref":
				draw_texture_rect(art.standee_for(1 if red else 0),art.standee_rect(),false)
			else:
				Animator.draw_actor(self,art,kind,1 if red else 0,actions[i],clocks[i],fractions[i],hit,end)
			draw_set_transform(Vector2.ZERO)
			draw_string(ThemeDB.fallback_font,Vector2(28+(i%4)*375,296+floori(i/4.0)*312),labels[i],HORIZONTAL_ALIGNMENT_LEFT,-1,20,Color.WHITE)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var dir := OS.get_cmdline_user_args()[0]
	for cart in [false,true]:
		var vp := SubViewport.new()
		vp.size=Vector2i(1500,950)
		root.add_child(vp)
		vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		var board:=Board.new()
		board.cart=cart
		vp.add_child(board)
		await process_frame
		await RenderingServer.frame_post_draw
		var err:=vp.get_texture().get_image().save_webp(dir.path_join("catapult-rig.webp" if cart else "crossbowman-rig.webp"),false)
		if err!=OK:
			quit(1)
			return
		vp.free()
	quit(0)
