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
	if profile.painted_actions.has(&"attack"):
		var painted = profile.painted_actions[&"attack"]
		var cell: Vector2 = painted.cell_size()
		var f: int = painted.contact_frame
		var safe := Rect2(Vector2(0.005, 0.005), Vector2(0.99, 0.99))
		for tip: Vector2 in painted.release_uvs:
			_check(safe.has_point(tip), "full sword tip stays inside its frame throughout the cut")
		var local_tip: Vector2 = painted.release_uvs[f] * cell
		var image: Image = painted.texture.get_image()
		var peak_alpha := 0.0
		var origin := Vector2i(f % painted.columns, floori(float(f) / painted.columns)) * Vector2i(cell)
		for y in range(-2,3):
			for x in range(-2,3):
				peak_alpha = maxf(peak_alpha, image.get_pixelv(origin + Vector2i(local_tip) + Vector2i(x,y)).a)
		_check(peak_alpha > 0.2, "registered ordinary blade tip lands on actual painted metal")
		contact = painted.release_point(f)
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


func _captain_walk(_rig: Guard.Rig, profile: Actor.Profile, _stats: Resource) -> void:
	var walk = profile.painted_actions[&"walk"]
	var feet: Dictionary = {}
	var cell := Vector2i(walk.cell_size())
	for i in walk.frame_count:
		var offset := Vector2i(i % walk.columns, floori(float(i) / walk.columns)) * cell
		var shoes: Image = walk.texture.get_image().get_region(Rect2i(offset + Vector2i(0, cell.y - 58), Vector2i(cell.x, 46)))
		feet[shoes.get_data().hex_encode().sha256_text()] = true
		_check(walk.frame_for(&"walk", (i + 0.5) / 8.0, 0, 0.3, 0.7) == i,
				"real travel selects the captain's painted step %d" % i)
	_check(feet.size() == 8, "both of the captain's support halves have individually painted boots")
