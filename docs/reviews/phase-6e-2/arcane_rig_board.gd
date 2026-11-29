extends SceneTree
## Opt-in rendered reference comparisons using production body, effect and target-anchor adapters.
const Animator := preload("res://scripts/visuals/unit_animation.gd")
class Board extends Node2D:
	var profile: Resource
	var stats: Resource

	func _draw() -> void:
		draw_rect(Rect2(0,0,1280,640),Color("#698068"))
		var hero: bool=profile.unit_id==&"archmage"
		var motion: Script=profile.active_motion()
		var hit: float=stats.attack_timing.hit_ratio
		var end: float=stats.attack_timing.follow_through_end_ratio
		var names := ["Approved painting","Cast preparation","Release","Real hit texture",
				"Walking left","Walking right","Barrier" if hero else "Chill","Storm" if hero else "Departure"]
		var actions := [&"idle",&"attack",&"attack",&"idle",&"walk",&"walk",&"cast" if hero else &"idle",&"cast" if hero else &"die"]
		var times := [0.0,0.0,0.0,0.35,0.16,0.66,0.07,0.09 if hero else 0.26]
		var ts := [0.0,hit*0.83,hit,0.0,0.0,0.0,0.0,0.0]
		for i in names.size():
			var foot := Vector2(143+(i%4)*320,252+floori(i/4.0)*313)
			var skill := StringName("")
			if hero and i>=6: skill = &"barrier" if i==6 else &"storm"
			draw_set_transform(foot,0,Vector2.ONE*3.22)
			if i==0:
				draw_texture_rect(profile.standee_for(0),profile.standee_rect(),false)
			else:
				Animator.draw_actor(self,profile,StarveinUnitStats.Kind.ARCHMAGE if hero else StarveinUnitStats.Kind.FROST_MAGE,0,actions[i],times[i],ts[i],hit,end,0,false,skill)
			if i==3: motion.draw_impact(self,Vector2(1,-34),Vector2(30,-27),0.08,0.38,0,1,2)
			if i==6:
				if hero: motion.draw_barrier_status(self,profile.hit_anchor,32,5,2)
				else: motion.draw_frost_status(self,profile.hit_anchor,20,2,2)
			if i==7 and hero: motion.draw_skill_effect(self,&"storm",Vector2(6,-35),Vector2(20,-11),22,0.12,0.55,0,2)
			draw_set_transform(Vector2.ZERO)
			draw_string(ThemeDB.fallback_font,foot+Vector2(-70,28),names[i],HORIZONTAL_ALIGNMENT_LEFT,-1,19,Color.WHITE)
func _initialize() -> void:
	call_deferred(&"_capture")
func _capture() -> void:
	var viewport:=SubViewport.new()
	viewport.size=Vector2i(1280,640)
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var out:=OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() else "user://"
	for id in ["frost_mage","archmage"]:
		var b:=Board.new()
		b.stats=load("res://resources/units/%s.tres"%id)
		b.profile=Animator.profile_for(id)
		viewport.add_child(b)
		await process_frame
		await RenderingServer.frame_post_draw
		if viewport.get_texture().get_image().save_webp(out.path_join(id+"-rig.webp"),false)!=OK:
			quit(1)
			return
		viewport.remove_child(b)
		b.free()
	quit()
