extends "res://tests/smoke.gd"
## Inspect the actual production ink, layer UVs, articulation and physical-step sampling.
const Painted := preload("res://scripts/visuals/magic_age/terra_skin.gd")
const Sword := preload("res://resources/visuals/units/magic_swordsman.tres")
const Stone := preload("res://resources/visuals/units/golem.tres")
const SwordStats := preload("res://resources/units/magic_swordsman.tres")
const StoneStats := preload("res://resources/units/golem.tres")
const Scale := preload("res://resources/visuals/battle_view_scale.tres")


func _run() -> void:
	_exam(Sword,SwordStats,22)
	_exam(Stone,StoneStats,51)
	_check(Sword.active_motion().has_method(&"draw_skill_effect") and not Stone.active_motion().has_method(&"draw_skill_effect"),"only the sword has a real active secondary skill")
	_check(StoneStats.splash == 0 and StoneStats.castle_multiplier == 1.5,"stone chips never imply a radial ground attack")
	var model:=BattleModel.new()
	var stats: BattleModel.Stats = model.unit_types[BattleModel.Stats.Kind.MAGIC_SWORDSMAN]
	_check(stats.cleave_after==3 and stats.secondary_limit==3 and stats.secondary_radius==45.0 and stats.secondary_damage==12.0,"the real counted cleave still uses its module")
	_finish()


func _exam(profile: Resource, stats: Resource, step: int)->void:
	var motion: Script=profile.active_motion()
	_check(motion!=null and motion.has_method(&"weapon_point"),"%s exposes a moving contact point" % stats.id)
	if not motion:
		return
	var rig: Painted.Rig=motion.Rig
	var stone:=rig.id==&"golem"
	var atlas:=rig.atlas.get_image()
	_check(Vector2(atlas.get_size())==2.0*rig.size+Vector2(16,16),"registered panels have room for transparent gutters")
	for side in 2:
		var src: Image=profile.standee_for(side).get_image()
		var face:=Vector2i(286,148) if stone else Vector2i(225,128)
		_check(src.get_pixelv(face).a>0.95 and src.get_pixelv(face).is_equal_approx(atlas.get_pixelv(face)),"both kingdoms retain exact face paint")
	var panel1:=Vector2i(rig.size.x+16,0)
	var panel2:=Vector2i(0,rig.size.y+16)
	var source: Image=profile.standee_for(0).get_image()
	var first:=Vector2i(101,300) if stone else Vector2i(384,279)
	_check(source.get_pixelv(first).a>0.85 and atlas.get_pixelv(first+panel1).is_equal_approx(source.get_pixelv(first)),"rigid gear comes directly from formal artwork")
	if stone:
		var other:=Vector2i(440,298)
		_check(atlas.get_pixelv(other+panel2).is_equal_approx(source.get_pixelv(other)) and source.get_pixelv(other).a>0.9,"second fist references its own opposite hand")
	else:
		_check(atlas.get_pixelv(first).a<0.05,"raised blade leaves no second sword in the underpainting")
	_check(atlas.get_pixel(rig.size.x+7,100).a==0 and rig.contact.get_image().get_pixel(0,0).a<0.05,"gutter and effect surround are transparent")
	var hit: float=stats.attack_timing.hit_ratio
	var end: float=stats.attack_timing.follow_through_end_ratio
	var cycle: float=stats.interval*1.25
	_check(motion.frame_for(&"attack",0.0,(step-1)/(60.0*cycle),hit,end,0.0)<4,"last pre-hit physical step does not show key five")
	_check(motion.frame_for(&"attack",0.0,step/(60.0*cycle),hit,end,0.0)==4,"actual impact reaches key five")
	_check(motion.frame_for(&"attack",0.0,end,hit,end,0.0)==7,"recovery reaches ready")
	var connected:=true
	var rigid:=true
	var reach:=profile.standee_rect() as Rect2
	for ix in 43:
		var bones:=Painted.bones(rig,&"attack",ix/42.0)
		connected=connected and (bones[3]*rig.elbow).distance_to(bones[2]*rig.elbow)<0.001
		rigid=rigid and absf((bones[4]*rig.wrist).distance_to(bones[4]*rig.tip)-rig.wrist.distance_to(rig.tip))<0.001
		var at:=Painted.C.fit(profile,rig.size)*(bones[4]*rig.tip)
		reach=reach.expand(at)
	_check(connected and rigid,"hand, cutting edge or stone knuckles stay connected with constant length across 43 poses")
	var raised:=Painted.bones(rig,&"attack",3.0/7)
	var strike:=Painted.bones(rig,&"attack",4.0/7)
	_check((raised[4]*rig.tip).distance_to(strike[4]*rig.tip)>103,"lift and hit occupy genuinely different points in space")
	_check(motion.weapon_point(profile,&"attack",0.0,hit,hit,end).distance_to(Painted.C.fit(profile,rig.size)*(strike[4]*rig.tip))<0.001,"attack feedback samples the painted tip at real contact")
	_check(Painted.mesh_for(rig,&"attack",24)==Painted.mesh_for(rig,&"attack",24) and Painted.mesh_for(rig,&"attack",24)!=Painted.mesh_for(rig,&"attack",17),"units share immutable pose meshes and change silhouette across attack samples")
	var scale_:float=Scale.troop_scale(stats)*profile.standee_rect().size.y/rig.size.y
	_check(absf(4*rig.footprint*scale_-profile.gait_cycle_distance)<0.01,"supporting sole offsets forward movement on each world-distance cycle")
	_check(is_zero_approx(Painted.sole(rig,0.36).y) and Painted.sole(rig,.86).y < -12.0,"foot rests on the ground during stance and lifts on swing")
	print("%s contact envelope %s" % [rig.id,reach])
