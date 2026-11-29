extends "res://tests/smoke.gd"
## Actual paint, skeletal sockets and the original combat timeline on both factions.
const Painted := preload("res://scripts/visuals/legendary_age/titan_motion.gd")
const Sparks := preload("res://scripts/visuals/legendary_age/titan_effects.gd")
const Actor := preload("res://scripts/visuals/unit_animation.gd")
const Scale := preload("res://resources/visuals/battle_view_scale.tres")


func _run() -> void:
	var model:=BattleModel.new()
	var templar:BattleModel.Stats=model.unit_types[BattleModel.Stats.Kind.TEMPLAR]
	var frost:BattleModel.Stats=model.unit_types[BattleModel.Stats.Kind.FROST_GIANT]
	var thunder:BattleModel.Stats=model.unit_types[BattleModel.Stats.Kind.THUNDER_GIANT]
	_examine(templar,17,Vector2i(275,157),Vector2i(120,435))
	_examine(frost,44,Vector2i(324,137),Vector2i(96,345),Vector2i(449,385))
	_examine(thunder,40,Vector2i(241,105),Vector2i(79,345),Vector2i(375,316))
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


func _examine(stats:BattleModel.Stats,step:int,face:Vector2i,primary:Vector2i,secondary:=Vector2i.ZERO)->void:
	var profile:=Actor.profile_for(stats.id)
	var painter:Script=profile.active_motion()
	_check(painter!=null and painter.has_method(&"weapon_point"),"%s uses an animated painted socket" % stats.id)
	if not painter:return
	var rig:Painted.Rig=painter.Rig
	var atlas:=rig.atlas.get_image()
	var knight:=stats.id==&"templar"
	var size:=Vector2i(rig.size)
	var atlas_size:=Vector2i(size.x*2+16,size.y if knight else size.y*2+16)
	_check(atlas.get_size()==atlas_size and atlas.has_mipmaps(),"native source size, whole articulated panels and separated gutters")
	for side in 2:
		var source:Image=profile.standee_for(side).get_image()
		_check(source.get_pixelv(face).a>0.9 and source.get_pixelv(face).is_equal_approx(atlas.get_pixelv(face)),"faction mirror preserves original face")
		_check(source.get_pixelv(primary).a>0.9 and source.get_pixelv(primary).is_equal_approx(atlas.get_pixelv(primary+Vector2i(size.x+16,0))),"original sword/gauntlet ink preserved")
		if not knight:
			_check(source.get_pixelv(secondary).a>0.9 and source.get_pixelv(secondary).is_equal_approx(atlas.get_pixelv(secondary+Vector2i(0,size.y+16))),"opposite gauntlet is its own registered paint")
	var hit:=stats.attack_timing.hit_ratio
	var finish:=stats.attack_timing.follow_through_end_ratio
	var period:=stats.interval*1.25
	_check(painter.frame_for(&"attack",0.0,(step-1)/(60*period),hit,finish)<4,"%s has no anticipatory contact"%stats.id)
	_check(painter.frame_for(&"attack",0.0,step/(60*period),hit,finish)==4,"%s reaches its painted impact at physical step %d"%[stats.id,step])
	_check(painter.frame_for(&"attack",0.0,finish,hit,finish)==7,"follow-through ends in ready position")
	var joined:=true
	var rigid:=true
	for i in 43:
		var joints:=Painted.bones(rig,&"attack",i)
		joined = joined and (joints[2]*rig.elbow).distance_to(joints[3]*rig.elbow)<0.001
		joined = joined and (joints[3]*rig.wrist).distance_to(joints[4]*rig.wrist)<0.001
		rigid = rigid and absf((joints[4]*rig.tip).distance_to(joints[4]*rig.wrist)-rig.tip.distance_to(rig.wrist))<0.001
	_check(joined and rigid,"43 samples retain joined wrist/elbow and undeformed blade or knuckle length")
	var lift:=Painted.bones(rig,&"attack",18)
	var impact:=Painted.bones(rig,&"attack",24)
	var travel:float=(lift[4]*rig.tip).distance_to(impact[4]*rig.tip)
	print("%s raised-to-contact %.2f source pixels, %.3fs interval" % [rig.id,travel,period])
	_check(travel>32.0,"active hand travels between anticipation and contact")
	var painted_tip:Vector2=Painted.Canvas.fit(profile,rig.size)*(impact[4]*rig.tip)
	_check(painter.weapon_point(profile,&"attack",0.0,hit,hit,finish).distance_to(painted_tip)<0.001,"target effect samples contact on the actual painted weapon")
	var normal:=Painted.mesh_for(rig,&"attack",24,false)
	var crowded:=Painted.mesh_for(rig,&"attack",24,true)
	_check(normal==Painted.mesh_for(rig,&"attack",24,false) and normal!=crowded,"same actor and factions reuse a posed mesh; crowd has its own detail cache")
	_check(normal.surface_get_array_len(0)>crowded.surface_get_array_len(0),"dense battlefield reduces only internal vertices")
	var zoom:float=Scale.troop_scale(stats)*profile.standee_rect().size.y/rig.size.y
	_check(is_equal_approx(4*rig.step_span*zoom,profile.gait_cycle_distance),"supporting foot counter-translates the correct world distance")
	_check(is_zero_approx(Painted.foot(rig,0.29).y) and Painted.foot(rig,0.79).y < -14,"the two feet bear weight on alternate halves")
	_check(painter.frame_for(&"hit",0.11,0,hit,finish)>0 and painter.frame_for(&"die",0.4,0,hit,finish)>0,"recoil and departure sample their own sequence")
