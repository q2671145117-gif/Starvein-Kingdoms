extends "res://tests/smoke.gd"
## Registered full-body cels, material contacts and the unmodified combat clock.
const Sheet := preload("res://scripts/visuals/registered_pose_sheet.gd")
const Sparks := preload("res://scripts/visuals/legendary_age/titan_effects.gd")
const Actor := preload("res://scripts/visuals/unit_animation.gd")


func _run() -> void:
	var model:=BattleModel.new()
	var templar:BattleModel.Stats=model.unit_types[BattleModel.Stats.Kind.TEMPLAR]
	var frost:BattleModel.Stats=model.unit_types[BattleModel.Stats.Kind.FROST_GIANT]
	var thunder:BattleModel.Stats=model.unit_types[BattleModel.Stats.Kind.THUNDER_GIANT]
	_examine(templar,17)
	_examine(frost,44)
	_examine(thunder,40)
	_check(templar.barrier_hp==16 and templar.barrier_duration==3 and templar.barrier_cooldown==12 and templar.barrier_threshold==0.5,"winged shield uses real ward")
	_check(frost.splash==0 and frost.frost_duration==2.0 and frost.frost_speed_factor==0.75 and is_equal_approx(frost.frost_interval_factor,1.1),"ice crystals mark one struck target and the actual slow")
	_check(thunder.chain_radius==85 and thunder.chain_cooldown==6 and thunder.chain_damage==PackedFloat32Array([9,6]),"painted branches do not add a third hop")
	_check(Actor.profile_for(templar.id).active_motion().has_method(&"draw_barrier_status") and Actor.profile_for(frost.id).active_motion().has_method(&"draw_frost_status"),"continuous wards and slow have their dedicated source artists")
	for pair in [[Vector2(71,10),Vector2(30,22)],[Vector2(19,4),Vector2(19,4.4)],[Vector2(-71,-20),Vector2(51,42)]]:
		var a:Vector2=pair[0]
		var b:Vector2=pair[1]
		for fork in [false,true]:
			var mat:=Sparks.bolt_matrix(a,b,fork)
			var start:=Vector2(8,169) if fork else Vector2(10,107)
			var stop:=Vector2(311,163) if fork else Vector2(370,106)
			_check((mat*start).distance_to(a)<0.001 and (mat*stop).distance_to(b)<0.001,"electric texture terminates at actual contact sockets on both sides")
	for texture in [Sparks.SHELTER,Sparks.BLADE,Sparks.STAR,Sparks.ICE,Sparks.BOLT,Sparks.FORK]:
		var pic:Image=texture.get_image()
		_check(pic.has_mipmaps() and pic.detect_alpha()!=Image.ALPHA_NONE and pic.get_pixel(0,0).a<0.05,"painted effect has transparent surround and downsample levels")
	_finish()


func _examine(stats: BattleModel.Stats, expected_step: int) -> void:
	var profile := Actor.profile_for(stats.id)
	var painter := profile.active_motion()
	var strike: Sheet = profile.painted_actions[&"attack"]
	var gait: Sheet = profile.painted_actions[&"walk"]
	var special: Sheet = profile.painted_actions[&"cast" if stats.id == &"templar" else &"skill"]
	_check(strike.release_uvs.size() == strike.frame_count and strike.contact_frame == 3, "%s independent strike registration" % stats.id)
	var hit := stats.attack_timing.hit_ratio
	var finish := stats.attack_timing.follow_through_end_ratio
	var period := stats.interval * 1.25
	_check(painter.frame_for(&"attack", 0, (expected_step - 1) / (60 * period), hit, finish) < strike.contact_frame, "no anticipatory contact")
	_check(painter.frame_for(&"attack", 0, expected_step / (60 * period), hit, finish) == strike.contact_frame, "impact on original physics step %d" % expected_step)
	_check(painter.frame_for(&"attack", 0, finish, hit, finish) == strike.frame_count - 1, "actual follow-through ends at the ready cel")
	var contact := strike.release_point(strike.contact_frame)
	_check(painter.weapon_point(profile, &"attack", 0, hit, hit, finish).distance_to(contact) < 0.001, "painted knuckle or blade meets the registered release socket")
	_check(strike.release_point(2).distance_to(contact) > 12.0, "active hand travels between raised pose and contact")
	_check(gait.frame_count == 8 and gait == profile.painted_actions[&"charge"] and profile.gait_cycle_distance > 0, "walk and charge follow actual ground distance")
	_check(gait.frame_for(&"walk", 0.5, 0, 0, 1) == 4 and gait.frame_for(&"walk", 1.0, 0, 0, 1) == 0, "alternate half followed by loop seam")
	_check(special.frame_count == 4 and special.texture != strike.texture, "independently painted special posture")
	for action: StringName in [&"idle", &"walk", &"attack", &"hit", &"die"]:
		var sheet: Sheet = profile.painted_actions[action]
		var pic := sheet.texture.get_image()
		var cell := Vector2i(sheet.cell_size())
		var unique := {}
		for i in sheet.frame_count:
			@warning_ignore("integer_division")
			var region := Rect2i(Vector2i(i % sheet.columns, i / sheet.columns) * cell, cell)
			var frame := pic.get_region(region)
			var ink := frame.get_used_rect()
			_check(ink.has_area() and ink.position.x > 0 and ink.position.y > 0 and ink.end.x < cell.x and ink.end.y < cell.y, "%s %s %d silhouette fits its cell" % [stats.id, action, i])
			unique[hash(frame.get_data())] = true
		# Attack closes in the same drawn ready pose.
		_check(unique.size() >= sheet.frame_count - (1 if action == &"attack" else 0), "genuine separate %s poses" % action)
