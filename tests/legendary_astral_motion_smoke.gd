extends "res://tests/roster_timing_smoke.gd"
## Inspect the actual registered source pigments, firing hand/aperture, workbench
## clock and the two hero-specific feedback paths. No model numeric tuning here.
const Crown := preload("res://scripts/visuals/legendary_age/astral_queen.gd")
const Cannon := preload("res://scripts/visuals/legendary_age/astral_cannon.gd")
const View := preload("res://scripts/combat/battle_figures.gd")
const Astral := preload("res://scripts/visuals/legendary_age/astral_canvas.gd")
const STATS := [K.STAR_QUEEN,K.STAR_CANNON]


func _run() -> void:
	var model := _battle()
	for kind: int in STATS:
		var stats := model.unit_types[kind]
		var profile := Animator.profile_for(stats.id)
		var royal := kind==K.STAR_QUEEN
		var artist: Script = Crown if royal else Cannon
		var art: Resource = artist.Art
		var reference := profile.standee_for(0).get_image()
		_check(profile.active_motion()==artist and art.source_size==Vector2(reference.get_size()), "%s registers the complete approved canvas" % stats.id)
		_check(profile.hover_height > 0 and stats.layer==Sim.Stats.GROUND and stats.can_target(Sim.Stats.AIR)==royal,
				"%s remains a hovering ground subject with its authored target eligibility" % stats.id)
		var sample := _reseat(reference,art)
		_check(sample.x>1080 and sample.y==0,"%s has %d solid samples with matching material on a registered source plane" % [stats.id,sample.x])
		_check(profile.standee_for(0)==profile.standee_for(1),"%s keeps the actual common source selected by its two team profiles" % stats.id)
		var contact := ceili(model.normal_attack_cycle(stats) * stats.attack_timing.hit_ratio / DT - 0.00001)
		var cycle := model.normal_attack_cycle(stats)
		var hit := stats.attack_timing.hit_ratio
		var end := stats.attack_timing.follow_through_end_ratio
		var before := (contact-1)*DT/cycle
		var at := contact*DT/cycle
		_check(Animator.frame_for(profile,&"attack",0,before,hit,end)<artist.CONTACT,"%s does not show release before physical step %d" % [stats.id,contact])
		_check(Animator.frame_for(profile,&"attack",0,at,hit,end)==artist.CONTACT,"%s contact occurs at physical step %d" % [stats.id,contact])
		_check(Animator.frame_for(profile,&"attack",0,1,hit,end)==artist.END,"%s recovers on the original clock" % stats.id)
		_check(artist.shot_origin(profile).is_equal_approx(artist.weapon_point(profile,&"attack",0,artist.SEPARATE,1,2)),
				"%s has a world-independent socket exactly where the painted ordinary shot detaches" % stats.id)
		var state := Vector2i(1, artist.CONTACT)
		var pose: Vector4 = artist.joints(state)
		var full := Astral.body_mesh(art,state,royal,false,pose)
		var dense := Astral.body_mesh(art,state,royal,true,pose)
		_check(full==Astral.body_mesh(art,state,royal,false,pose) and dense==Astral.body_mesh(art,state,royal,true,pose),
				"%s caches both topologies rather than re-baking per side or actor" % stats.id)
		_check(dense.surface_get_array_len(0)<full.surface_get_array_len(0)*0.55,"%s keeps fewer than 55 percent of body vertices in a 120-unit crowd" % stats.id)
		var dynamic: Script = artist
		_check(dynamic.has_method(&"draw_impact") and dynamic.has_method(&"draw_skill_effect") and dynamic.has_method(&"draw_named_actor"),
				"%s registers separate ordinary, named action and named effects" % stats.id)
	for tile: StringName in [&"zodiac",&"foot_ring"]:
		_check(_turns(Crown.Art.plates[tile]),"star queen's %s arc circulates its painted pigment" % tile)
	for tile: StringName in [&"crown_coil_turn",&"throat_coil_turn"]:
		_check(_turns(Cannon.Art.plates[tile]),"cannon %s bevel has its own 24-phase highlight pass" % tile)
	_check(Crown.orbit(true,0)==Vector2.ZERO and Crown.orbit(false,0)==Vector2.ZERO,"both satellites register to their approved neutral locations")
	var west := Crown.orbit(true,1.1)
	var east := Crown.orbit(false,1.1)
	_check(west.dot(east)<0 and absf(west.cross(Crown.orbit(true,2.4)))>6 and absf(east.cross(Crown.orbit(false,2.4)))>6,
			"the two planets travel on distinct curved paths around the queen")
	var q_profile := Animator.profile_for(&"star_queen")
	var cell := Crown.BlessedPose.cell_size()
	var palm := Vector2i((cell * Crown.BlessedPose.release_uvs[0]).round())
	var ink := Crown.BlessedPose.texture.get_image().get_pixelv(palm)
	_check(Animator.skill_release_point(q_profile,&"blessing").is_equal_approx(Crown.BlessedPose.release_point(0))
			and ink.a > 0.9 and ink.b > ink.r, "the recorded blessing starts in the violet planet of the dedicated raised-hand painting")
	var charge := Cannon.muzzle_joint(Vector2i(1,14))
	var kick := Cannon.muzzle_joint(Vector2i(1,Cannon.CONTACT))
	_check(is_equal_approx(charge.determinant(),1.0) and is_equal_approx(kick.determinant(),1.0)
			and (kick*Cannon.TIP).x-(charge*Cannon.TIP).x>20, "the rigid cannon aperture opens without stretching its artwork")
	_check(Astral.LANCE.get_width() > 4*Astral.LANCE.get_height() and Astral.CORONA.get_width()>250
			and Astral.GALAXY!=Astral.CORONA and Astral.IMPACT!=Astral.LANCE, "the long lance, open star shield, galaxy and shards use separate transparent textures")
	for side in 2:
		_settled_shield(side)
	_finish()


func _reseat(original: Image,art: Resource) -> Vector2i:
	var ink := {}
	for key: StringName in art.plates:
		if key in [&"zodiac",&"foot_ring",&"crown_coil_turn",&"throat_coil_turn"]:
			continue
		ink[key]=art.plates[key].get_image()
	var count:=Vector2i.ZERO
	for y in range(2,original.get_height(),7):
		for x in range(2,original.get_width(),7):
			var color:=original.get_pixel(x,y)
			if color.a<0.9: continue
			count.x+=1
			var matched := false
			for key: StringName in ink:
				var image:Image=ink[key]
				var local:=Vector2i(x,y)-Vector2i(art.origins[key])
				if Rect2i(Vector2i.ZERO,image.get_size()).has_point(local) and color.is_equal_approx(image.get_pixelv(local)):
					matched=true
					break
			if not matched: count.y+=1
	return count


func _turns(material: Texture2D) -> bool:
	var image:=material.get_image()
	var size:=Vector2i(image.get_width()/6,image.get_height()/4)
	var first:=image.get_region(Rect2i(Vector2i.ZERO,size))
	var opposite:=image.get_region(Rect2i(Vector2i(0,2)*size,size))
	return first.get_used_rect().has_area() and not first.get_data()==opposite.get_data()


func _settled_shield(side: int) -> void:
	var model:=_battle()
	var view:=View.new()
	root.add_child(view)
	view.bind(model)
	var queen:=_place(model,K.STAR_QUEEN,side,Vector2(900,620))
	var patient:=_place(model,K.KNIGHT,side,Vector2(935,620))
	patient.hp=40
	patient.effects.shield(65,5)
	queen.effects.dome_left=0
	model.step(DT)
	_check(patient.hp==40 and patient.effects.shield_hp==65 and view._state_for(patient).blessing_shield_motion==null,
			"side %d: a stronger shield keeps its original material and the ally receives no healing" % side)
	patient.hp=40
	patient.effects.advance(5.1)
	queen.effects.dome_left=0
	model.step(DT)
	_check(patient.hp==40 and patient.effects.shield_hp==55 and patient.effects.shield_left==6 and view._state_for(patient).blessing_shield_motion==Crown,
			"side %d: an accepted 55-point shield alone gets the diadem material" % side)
	var start:=view.presentation_seconds()
	model.paused=true
	view.advance_visuals(0.41)
	_check(view.presentation_seconds()==start,"side %d: model pause freezes both independent orbit layers" % side)
	model.paused=false
	view.advance_visuals(DT)
	_check(view.presentation_seconds()>start,"side %d: star clocks advance only after resume" % side)
	view.free()
