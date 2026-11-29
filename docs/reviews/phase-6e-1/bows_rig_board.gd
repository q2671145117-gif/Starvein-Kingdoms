extends SceneTree
## Run with a Godot window. Writes one magnified, original-aspect review board per archer.
const Animator := preload("res://scripts/visuals/unit_animation.gd")
const Stats := preload("res://scripts/combat/unit_stats.gd")

class Board extends Node2D:
	var profile: Resource
	var kind: int
	var hit: float
	var end: float
	func _draw() -> void:
		draw_rect(Rect2(0,0,1240,752),Color("#729065"))
		var names := ["Original","Nock","Full draw","Loose","Walk L","Walk R","Hit","Departure"]
		var actions := [&"idle",&"attack",&"attack",&"attack",&"walk",&"walk",&"hit",&"die"]
		var times := [0.0,0.0,0.0,0.0,0.07,0.57,0.045,0.26]
		var ts := [0.0,0.025,hit-0.002,hit,0.0,0.0,0.0,0.0]
		for i in names.size():
			var foot := Vector2(108+(i%4)*306,290+floori(i/4.0)*365)
			draw_set_transform(foot,0,Vector2.ONE*(3.4 if kind==Stats.Kind.SHARPSHOOTER else 4.0))
			if i==0:
				draw_texture_rect(profile.standee_for(0),profile.standee_rect(),false)
			else:
				Animator.draw_actor(self,profile,kind,0,actions[i],times[i],ts[i],hit,end)
			draw_set_transform(Vector2.ZERO)
			draw_string(ThemeDB.fallback_font,foot+Vector2(-64,25),names[i],HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color.WHITE)

func _initialize() -> void:
	call_deferred(&"_capture")

func _capture() -> void:
	var viewport:=SubViewport.new()
	viewport.size=Vector2i(1240,752)
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var out:=OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() else "user://"
	for id in ["archer","sharpshooter"]:
		var stats=load("res://resources/units/%s.tres"%id)
		var board:=Board.new()
		board.profile=Animator.profile_for(id)
		board.kind=Stats.Kind.SHARPSHOOTER if id=="sharpshooter" else Stats.Kind.ARCHER
		board.hit=stats.attack_timing.hit_ratio
		board.end=stats.attack_timing.follow_through_end_ratio
		viewport.add_child(board)
		await process_frame
		await RenderingServer.frame_post_draw
		if viewport.get_texture().get_image().save_webp(out.path_join(id+"-rig.webp"),false)!=OK:
			quit(1)
			return
		viewport.remove_child(board)
		board.free()
	quit()
