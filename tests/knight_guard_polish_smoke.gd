extends "res://tests/smoke.gd"

const Actor := preload("res://scripts/visuals/unit_animation.gd")
const Guard := preload("res://scripts/visuals/knight_age/guard_motion.gd")
const Scale := preload("res://resources/visuals/battle_view_scale.tres")
const RoyalCrescent := preload("res://assets/art/vfx/knight_guard/captain_crescent.png")


func _run() -> void:
	for unit: StringName in [&"knight",&"captain"]:
		_review(unit)
	var exposure := RoyalCrescent.get_image()
	_check(exposure.get_size()==Vector2i(768,128) and exposure.detect_alpha()!=Image.ALPHA_NONE,"royal contact strip has six identically registered alpha cells")
	var used: Dictionary={}
	for i in 6:
		var cell:=exposure.get_region(Rect2i(i*128,0,128,128))
		var rect:=cell.get_used_rect()
		_check(rect.has_area() and cell.get_pixel(0,0).a<0.05,"the painted contact cell has a transparent surround")
		used[cell.get_data().hex_encode().sha256_text()]=true
	_check(used.size()==6,"six distinct painted exposures")
	_finish()


func _review(unit:StringName)->void:
	var profile:=Actor.profile_for(unit)
	var stats:Resource=load("res://resources/units/%s.tres" % unit)
	var painter:Script=profile.active_motion()
	var rig:Guard.Rig=painter.Rig
	_check(painter.has_method(&"draw_facing_impact"),"contact can preserve the attacker facing when the sword tip goes past the victim centre")
	var surface:=Guard._topology(rig)
	var shield:int=surface.shield
	var weapon:int=surface.blade
	var src:PackedVector2Array=surface.rest
	var first:=Guard._mesh(rig,&"attack",0)
	var count:=first.surface_get_array_len(0)
	_check(first.get_surface_count()==1 and weapon==shield+4 and count==weapon+4,"body, independent shield and rigid blade share one mesh and texture")
	_check(src[shield]==rig.shield_rect.position and src[shield+2]==rig.shield_rect.end,"equipment render samples whole shield")
	var size:=Vector2(rig.image_size)
	var texels:PackedVector2Array=surface.uv
	var image_size:=Vector2(2*size.x+16,size.y)
	var center:Vector2=(texels[shield]+texels[shield+2])*0.5*image_size
	for tex:Texture2D in [rig.blue_atlas,rig.red_atlas]:
		var img:=tex.get_image()
		_check(img.get_pixelv(Vector2i(center)).a>0.9 and img.has_mipmaps(),"separate painted shield surface included on each kingdom atlas")
	var stable_shield:=true
	var lowest:=-INF
	var aim_matches:=true
	var rect:Rect2=profile.standee_rect()
	for i in 43:
		var phase:=i/6.0
		var pose:=Guard._bones(rig,&"attack",phase)
		var points:PackedVector2Array=Guard._mesh(rig,&"attack",i).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for j in 4:
			stable_shield=stable_shield and points[shield+j].distance_to(pose[5]*src[shield+j])<0.001
		var dst:=rect.position+(pose[4]*rig.blade_tip)*(rect.size.y/size.y)
		lowest=maxf(lowest,dst.y)
		for j in 4:
			aim_matches=aim_matches and points[weapon+j].distance_to(pose[4]*src[weapon+j])<0.001
		aim_matches=aim_matches and profile.motion_preview_bounds.has_point(dst)
	_check(stable_shield,"all four shield corners follow one rigid transform throughout the 43 sampled poses")
	_check(aim_matches,"the physical swing's painted blade stays aligned including its preview extent")
	_check(lowest<0.0,"blade tip remains above the footline for the complete swing")
	var hit:float=stats.attack_timing.hit_ratio
	var finish:float=stats.attack_timing.follow_through_end_ratio
	var stroke:=Guard._bones(rig,&"attack",4.0)
	var contact:=rect.position+(stroke[4]*rig.blade_tip)*(rect.size.y/size.y)
	_check(Actor.weapon_point(profile,0.0,hit,hit,finish).distance_to(contact)<0.001,"F5 asks this actual animated blade for its contact point")
	if unit == &"knight":
		_painted_walk(painter)
	else:
		_captain_walk(rig, profile, stats)
	var brace:=Guard._bones(rig,&"attack",2.0)
	var sweep:=absf((brace[4].basis_xform(rig.blade_tip-rig.wrist)).angle_to(stroke[4].basis_xform(rig.blade_tip-rig.wrist)))
	_check(sweep>deg_to_rad(94.0),"distinct anticipation and impact silhouettes")
	print(unit," lowest blade point ",snappedf(lowest,0.01),", shield quad at ",center,", windup-to-impact sweep ",snappedf(sweep*180.0/PI,0.1)," degrees")


func _painted_walk(painter: Script) -> void:
	var blue: Image = painter.WALK_ATLASES[0].get_image()
	var red: Image = painter.WALK_ATLASES[1].get_image()
	var size := Vector2i(painter.WALK_CELL)
	_check(blue.get_size() == Vector2i(size.x * 8, size.y) and red.get_size() == blue.get_size(),
			"both painted walks have eight identically registered full-body exposures")
	var poses: Dictionary = {}
	var start := 0.0
	for frame in 8:
		var region := Rect2i(frame * size.x, 0, size.x, size.y)
		var drawing := blue.get_region(region)
		var variant := red.get_region(region)
		poses[drawing.get_data().hex_encode().sha256_text()] = true
		var same_alpha := true
		var bottom := -1
		for y in range(231, size.y):
			for x in size.x:
				var alpha := drawing.get_pixel(x, y).a8
				same_alpha = same_alpha and alpha == variant.get_pixel(x, y).a8
				if alpha >= 150:
					bottom = y
		var phase: float = (start + painter.WALK_EXPOSURE_ENDS[frame]) * 0.5
		_check(absf(bottom - painter.WALK_ANCHOR.y) <= 1.0 and same_alpha,
				"painted pose %d keeps sole registration and mirrored-team ground contacts" % frame)
		_check(painter.frame_for(&"walk", phase, 0, 0.3, 0.7) == frame
				and painter.walk_frame(phase + 3.0) == frame, "travel selects and loops painted pose %d" % frame)
		start = painter.WALK_EXPOSURE_ENDS[frame]
	_check(poses.size() == 8, "every finished shield walk exposure is a distinct full drawing")


func _captain_walk(rig: Guard.Rig, profile: Actor.Profile, stats: Resource) -> void:
	var loading:=Guard._bones(rig,&"walk",0.12)
	var foot_a:=Guard._bones(rig,&"walk",0.20)
	var foot_b:=Guard._bones(rig,&"walk",0.30)
	var shoe:=Vector2(185,464)
	var world_px:float=Scale.troop_scale(stats)*profile.standee_rect().size.y/rig.image_size.y
	var point_a:Vector2=foot_a[7]*shoe
	var point_b:Vector2=foot_b[7]*shoe
	_check(absf((point_b.x-point_a.x)*world_px+profile.gait_cycle_distance*0.10)<0.01 and absf(point_a.y-point_b.y)<0.01,"plant cancels forward distance without vertical shoe travel")
	_check(absf(foot_b[10].get_rotation()-foot_a[10].get_rotation())>0.025,"support shin articulates separately from planted outsole")
	var upper := rig.rear_leg[1]-rig.rear_leg[0]
	var lower := rig.rear_leg[2]-rig.rear_leg[1]
	var bent := absf(loading[9].basis_xform(upper).angle_to(loading[10].basis_xform(lower)))
	var extended := absf(foot_b[9].basis_xform(upper).angle_to(foot_b[10].basis_xform(lower)))
	_check(bent>deg_to_rad(48) and extended<deg_to_rad(8),"knee flexes to catch the weight and extends as the pelvis passes the planted boot")
	_check((foot_a[5]*rig.shield_grip).distance_to(foot_b[5]*rig.shield_grip)>1.0,"shield counterbalances torso through the gait")
