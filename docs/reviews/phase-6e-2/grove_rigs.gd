extends SceneTree
## F6-style, fixed magnification. argv[0] is an existing output folder.
const Animator := preload("res://scripts/visuals/unit_animation.gd")
const Priest := preload("res://resources/visuals/units/priest.tres")
const Queen := preload("res://resources/visuals/units/elf_queen.tres")
const Stats := preload("res://scripts/combat/unit_stats.gd")

class Board extends Node2D:
	var hero := false
	func _draw() -> void:
		draw_rect(Rect2(0,0,1440,972),Color("#52705a"))
		var profile = Queen if hero else Priest
		var kind := Stats.Kind.ELF_QUEEN if hero else Stats.Kind.PRIEST
		var names := ["正式原稿","待机","行进 A","行进 B","蓄势","接触时刻","收势","祝福" if hero else "治疗抬杖","庇护" if hero else "受击","温和退场","红方释放","红方定稿"]
		var actions := [&"ref",&"idle",&"walk",&"walk",&"attack",&"attack",&"attack",&"cast" if hero else &"attack",&"cast" if hero else &"hit",&"die",&"attack",&"ref"]
		var elapsed := [0.,0.68,0.21,0.71,0.,0.,0.,0.25,0.24 if hero else 0.06,0.35,0.,0.]
		var hit := 0.25 if hero else 0.30
		var end := 0.55
		var progress := [0.,0.,0.,0.,0.54*hit,hit,lerpf(hit,end,0.6),0.9*hit,0.,0.,hit,0.]
		for i in names.size():
			var foot := Vector2(143+(i%4)*360,267+floori(i/4.0)*323)
			var red := i>=10
			if red:
				foot.x += 45
			var zoom:=3.1 if hero else 4.1
			draw_set_transform(foot,0,Vector2(zoom*(-1 if red else 1),zoom))
			if actions[i] == &"ref":
				draw_texture_rect(profile.standee_for(int(red)),profile.standee_rect(),false)
			else:
				var skill: StringName = &"blessing" if hero and i==7 else (&"ward" if hero and i==8 else &"")
				Animator.draw_actor(self,profile,kind,int(red),actions[i],elapsed[i],progress[i],hit,end,0,false,skill)
			draw_set_transform(Vector2.ZERO)
			draw_string(ThemeDB.fallback_font,Vector2(26+(i%4)*360,302+floori(i/4.0)*323),names[i],HORIZONTAL_ALIGNMENT_LEFT,-1,21,Color.WHITE)

func _initialize() -> void:
	_capture.call_deferred()

func _capture() -> void:
	var output := OS.get_cmdline_user_args()[0]
	for hero in [false,true]:
		var viewport := SubViewport.new()
		viewport.size = Vector2i(1440,972)
		root.add_child(viewport)
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var board := Board.new()
		board.hero = hero
		viewport.add_child(board)
		await process_frame
		await RenderingServer.frame_post_draw
		var path := output.path_join("elf_queen-rig.webp" if hero else "priest-rig.webp")
		if viewport.get_texture().get_image().save_webp(path,false) != OK:
			quit(1)
			return
		viewport.free()
	quit(0)
