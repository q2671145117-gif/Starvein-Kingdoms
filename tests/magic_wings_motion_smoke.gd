extends "res://tests/smoke.gd"
## Isolate actual art surfaces and cycle boundaries. magic_units_smoke separately
## exercises the same units' damage, target eligibility, splash cap and DoT ticks.
const Motion = preload("res://scripts/visuals/magic_age/wing_motion.gd")
const Griffin = preload("res://scripts/visuals/magic_age/wing_griffin.gd")
const Dragon = preload("res://scripts/visuals/magic_age/wing_fire_spirit.gd")
const Rig = preload("res://scripts/visuals/magic_age/wing_rig.gd")
const Anim = preload("res://scripts/visuals/unit_animation.gd")
const Sim = preload("res://scripts/combat/simulation.gd")


func _run() -> void:
	var sim := Sim.new()
	for id in [&"griffin",&"fire_spirit"]:
		var grounded: bool = id == &"fire_spirit"
		var motion: Script = Dragon if grounded else Griffin
		var rig: Rig = motion.DESIGN
		var stats := sim.unit_types[Sim.Stats.Kind.FIRE_SPIRIT if grounded else Sim.Stats.Kind.GRIFFIN]
		var profile := Anim.profile_for(id)
		_check(profile.active_motion()==motion and motion.has_method(&"frame_for"),"%s publishes its registered actor and contact sampler" % id)
		_check(stats.layer == (Sim.Stats.GROUND if grounded else Sim.Stats.AIR)
				and stats.can_target(Sim.Stats.GROUND) and stats.can_target(Sim.Stats.AIR) != grounded,
				"%s painted wings retain the assigned collision and target layers" % id)
		_check(stats.attack_timing.move_during_swing != grounded, "%s preserves the authored movement permission" % id)
		var hit: float = stats.attack_timing.hit_ratio
		var end: float = stats.attack_timing.follow_through_end_ratio
		var dt: float = 1.0/(60.0*stats.interval*sim.rules.attack_interval_scale)
		var step := 30 if grounded else 25
		var painted := profile.painted_actions[&"attack"] as Anim.Profile.RegisteredPoseSheet
		_check(painted != null and painted.frame_count == painted.release_uvs.size(),
				"%s records a painted mouth or talon on every release cel" % id)
		if not painted:
			continue
		_check(Anim.frame_for(profile,&"attack",0,(step-1)*dt,hit,end) < painted.contact_frame,
				"%s pre-release pose never shows contact one tick early" % id)
		_check(Anim.frame_for(profile,&"attack",0,step*dt,hit,end) == painted.contact_frame,
				"%s release/contact on physics step %d" % [id,step])
		_check(Anim.frame_for(profile,&"attack",0,1,hit,end) == painted.frame_count - 1,
				"%s finishes its drawn recovery" % id)
		_check(Anim.weapon_point(profile,0,step*dt,hit,end).is_equal_approx(painted.release_point(painted.contact_frame)),
				"%s contact uses the actual drawn release landmark" % id)
		for team in 2:
			var atlas := painted.red_texture if team and painted.red_texture else painted.texture
			var art := atlas.get_image()
			var cell := Vector2i(painted.cell_size())
			for frame in painted.frame_count:
				var sampled := Vector2i(painted.release_uvs[frame] * Vector2(cell))
				sampled += Vector2i((frame % painted.columns) * cell.x, floori(float(frame) / painted.columns) * cell.y)
				_check(art.get_pixelv(sampled).a > 0.5,
						"%s side %d frame %d socket touches the painted weapon" % [id, team, frame])
		for side in 2:
			var atlas := (rig.red_atlas if side else rig.blue_atlas).get_image()
			var img := profile.standee_for(side).get_image()
			var size := img.get_size()
			_check(size==Vector2i(rig.canvas_size) and atlas.get_size()==Vector2i(3*size.x,size.y),"%s side %d has three lossless registered planes" % [id,side])
			var samples := _registration_samples(img,atlas)
			_check(samples.x>1950 and samples.y==0, "%s side %d: every sampled solid source pigment is preserved on at least one plane (%s)" % [id,side,samples])
			var cheek := Vector2i(437,189) if grounded else Vector2i(311,170)
			_check(img.get_pixelv(cheek).a>0.98 and img.get_pixelv(cheek).is_equal_approx(atlas.get_pixelv(cheek+Vector2i(2*size.x,0))), "%s side %d keeps facial paint on the body" % [id,side])
			if grounded:
				var fist := Vector2i(422,334)
				_check(atlas.get_pixelv(fist).a<.001 and img.get_pixelv(fist).is_equal_approx(atlas.get_pixelv(fist+Vector2i(2*size.x,0))),"dragon far wing doesn't steal the visible paw")
		_check(grounded == (rig.blue_atlas==rig.red_atlas),"%s preserves the source's actual team texture availability" % id)
		var action: StringName = &"walk" if grounded else &"fly"
		var down := Motion._pose(rig, action,8)
		var up := Motion._pose(rig,action,24)
		for far in [false,true]:
			var root := rig.far_root if far else rig.near_root
			var tip := rig.far_tip if far else rig.near_tip
			_check(Motion.wing_point(rig,root,far,down).is_equal_approx(Motion.body_point(rig,root,down))
					and Motion.wing_point(rig,root,far,up).is_equal_approx(Motion.body_point(rig,root,up)),"%s %s shoulder stays attached on the up- and downstroke" % [id,far])
			_check(Motion.wing_point(rig,tip,far,down).distance_to(Motion.wing_point(rig,tip,far,up)) > (14 if grounded else 59),"%s %s wing tip articulates independently" % [id,far])
		if grounded:
			var min_clear := INF
			var max_clear := -INF
			var rect := profile.standee_rect()
			# Source landmarks are the bottom of each actual toe, relative to
			# the unchanged shadow anchor. Both must clear it on every flap.
			for f in Motion.LOOP:
				var beat := Motion._pose(rig,action,f)
				for toe in [Vector2(267,494),Vector2(347,490)]:
					var toe_position := Motion.body_point(rig,toe,beat)*rect.size/rig.canvas_size+rect.position
					min_clear = minf(min_clear,-toe_position.y)
					max_clear = maxf(max_clear,-toe_position.y)
			_check(min_clear>1.5 and max_clear<4.3,"dragon both relaxed feet skim 1.5–4.3 local pixels above the ground pivot for its whole movement cycle")
			var lips := Motion.body_point(rig,rig.contact_point,Motion._pose(rig,&"attack",Motion.CONTACT))
			_check((rect.position+lips*rect.size/rig.canvas_size).is_equal_approx(motion.release_anchor(profile)),"dragon's released flame uses the elevated lip coordinates")
		var a := Motion.pose_mesh(rig,action,8)
		_check(a==Motion.pose_mesh(rig,action,8) and a!=Motion.pose_mesh(rig,action,24),"%s caches the same sampled mesh for every actor and team" % id)
	var fire_skin: Script = Dragon
	var griffin_skin: Script = Griffin
	_check(fire_skin.has_method(&"draw_burn_status") and fire_skin.has_method(&"draw_ground")
			and not griffin_skin.has_method(&"draw_burn_status") and not griffin_skin.has_method(&"draw_ground"), "the primary fire burst and real burn-state stamp only belong to the dragon")
	for texture in [Dragon.JET, Dragon.BLOOM, Motion.EMBER, Motion.PINION, Dragon.STATUS_FLAME]:
		var img: Image = texture.get_image()
		var bounds := img.get_used_rect()
		_check(bounds.size.x>80 and bounds.size.y>50 and img.get_pixel(0,0).a < 0.1, "%s is an independent alpha-painted texture" % texture.resource_path)
	_finish()


func _registration_samples(img: Image, atlas: Image) -> Vector2i:
	var w := img.get_width()
	var counts := Vector2i.ZERO
	for y in range(3,img.get_height(),7):
		for x in range(3,w,7):
			var ink := img.get_pixel(x,y)
			if ink.a<0.90: continue
			counts.x += 1
			var exact := false
			for i in 3:
				if ink.is_equal_approx(atlas.get_pixel(x+i*w,y)): exact=true
			if not exact: counts.y+=1
	return counts
