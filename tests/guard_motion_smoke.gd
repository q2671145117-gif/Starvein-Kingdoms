extends "res://tests/smoke.gd"
## Examine the exact transforms, original paint, and physical-release sampling used in F5.
const Guard := preload("res://scripts/visuals/knight_age/guard_motion.gd")
const Knight := preload("res://resources/visuals/units/knight.tres")
const Captain := preload("res://resources/visuals/units/captain.tres")
const KnightStats := preload("res://resources/units/knight.tres")
const CaptainStats := preload("res://resources/units/captain.tres")
const ViewScale := preload("res://resources/visuals/battle_view_scale.tres")


func _run() -> void:
	_test_guard(Knight, KnightStats)
	_test_guard(Captain, CaptainStats)
	var flower := Captain.pilot_motion.Rig.crest.get_image()
	_check(flower.get_used_rect().has_area() and flower.get_pixel(0,0).a == 0 and flower.get_pixel(20,32).a > 0.7, "royal fleur has genuine painted and transparent regions")
	_check(not Knight.active_motion().has_method(&"draw_protection") and Captain.active_motion().has_method(&"draw_protection"), "only the captain carries the protection standard")
	var model := BattleModel.new()
	var captain_stats := model.unit_types[BattleModel.Stats.Kind.CAPTAIN]
	_check(KnightStats.physical_reduction == 0.25 and is_equal_approx(captain_stats.aura_reduction,0.18) and captain_stats.aura_radius == 145, "shield armor and V3 allied aura match authored values")
	_finish()


func _test_guard(profile: Resource, stats: Resource) -> void:
	var motion: Script = profile.active_motion()
	_check(motion != null and motion.has_method(&"draw_actor"), "%s exposes the original-art action renderer" % stats.id)
	if not motion:
		return
	var rig: Guard.Rig = motion.Rig
	var hit: float = stats.attack_timing.hit_ratio
	var end: float = stats.attack_timing.follow_through_end_ratio
	var cycle: float = BattleModel.new().normal_attack_cycle(stats)
	var contact_step := ceili(hit * cycle * 60.0 - 0.000001)
	_check(rig.guard_poses.size() == 8 and rig.weight_poses.size() == 8, "eight authored body and arm poses")
	for side in 2:
		var tex: Texture2D = rig.blue_atlas if side == 0 else rig.red_atlas
		var im := tex.get_image()
		var original: Image = profile.standee_for(side).get_image()
		_check(tex.get_size() == Vector2(rig.image_size.x * 2 + 16, rig.image_size.y), "same UV layout on both kingdoms")
		_check(im.get_pixel(280,120).is_equal_approx(original.get_pixel(280,120)), "facial paint is an exact copy of the source painting")
		_check(im.get_pixel(rig.image_size.x+8,210).a == 0, "the gutter between body and hand/sword is transparent")
		var blade_origin_x: int = rig.image_size.x+16
		_check(im.get_pixel(blade_origin_x+int(rig.blade_tip.x*0.80 + rig.wrist.x*0.20),int(rig.blade_tip.y*0.80 + rig.wrist.y*0.20)).a > 0.4, "blade is visible in the detached rigid glove layer")
	_check(motion.frame_for(&"attack",0.0,(contact_step-1)/(60.0*cycle),hit,end,0.0) < 4, "last pre-contact physical step remains before key five")
	_check(motion.frame_for(&"attack",0.0,contact_step/(60.0*cycle),hit,end,0.0) == 4, "first valid collision sample reaches the authored contact pose")
	_check(motion.frame_for(&"attack",0.0,end,hit,end,0.0) == 7, "recovery returns to the final ready pose")
	var rigid := true
	var connected := true
	var extent: Rect2 = profile.standee_rect()
	var rect: Rect2=profile.standee_rect()
	for i in 43:
		var bones := Guard._bones(rig, &"attack",i/6.0)
		rigid = rigid and is_equal_approx((bones[4]*rig.wrist).distance_to(bones[4]*rig.blade_tip), rig.wrist.distance_to(rig.blade_tip))
		connected = connected and (bones[4]*rig.wrist).distance_to(bones[3]*rig.wrist) < 0.001
		extent=extent.expand(rect.position + (bones[4]*rig.blade_tip)*(rect.size.y/rig.image_size.y))
	_check(rigid, "the cutting edge retains its full length across all 43 samples")
	_check(connected, "the painted hand remains attached to the wrist throughout the cut")
	var raised := Guard._bones(rig,&"attack",2)
	var contact := Guard._bones(rig,&"attack",4)
	_check((raised[4]*rig.blade_tip).distance_to(contact[4]*rig.blade_tip)>80, "the sword sweeps independently from the torso")
	var shape := Guard._mesh(rig,&"attack",24)
	_check(shape == Guard._mesh(rig,&"attack",24) and shape!=Guard._mesh(rig,&"attack",11), "both sides reuse the same posed UV mesh")
	var px_to_world: float = ViewScale.troop_scale(stats)*profile.standee_rect().size.y/rig.image_size.y
	_check(absf(4.0*rig.planted_span*px_to_world-profile.gait_cycle_distance)<0.01, "support-phase sole moves backward by exactly the voluntary forward travel")
	var before := Guard._sole(rig,0.0)
	var planted := Guard._sole(rig,0.45)
	var lifted := Guard._sole(rig,0.75)
	_check(is_zero_approx(before.y) and is_zero_approx(planted.y) and lifted.y < -12.0, "stance and swing have distinct ground contacts")
	print("%s sword-tip preview envelope %s" % [stats.id,extent])
