extends "res://tests/roster_timing_smoke.gd"
## Exercise the two registered paintings and their painted Nature effects.
## The normal roster test and magic_feedback_smoke additionally settle both actors
## with a real patient, airborne allies, expired wards and simultaneous hero actions.
const Priest := preload("res://scripts/visuals/magic_age/grove_priest.gd")
const Queen := preload("res://scripts/visuals/magic_age/grove_queen.gd")
const GroveMesh := preload("res://scripts/visuals/magic_age/grove_skin.gd")


func _run() -> void:
	_source_registration(K.PRIEST, Priest)
	_source_registration(K.ELF_QUEEN, Queen)
	_grips_and_gown()
	_forest_effects()
	_finish()


func _source_registration(kind: int, motion: Script) -> void:
	var model := _battle()
	var stats := model.unit_types[kind]
	var visual := Animator.profile_for(stats.id)
	var art: Resource = motion.Art
	_check(visual.active_motion() == motion and art.size == visual.standee_for(0).get_size(),
			"%s uses its own approved source canvas and rig" % stats.id)
	for side in 2:
		var formal := visual.standee_for(side).get_image()
		var body: Image = art.body.get_image()
		var part: Image = art.articulated.get_image()
		var origin := Vector2i(art.articulated_origin)
		var solid := 0
		var missing := 0
		for y in range(3, formal.get_height(), 8):
			for x in range(3, formal.get_width(), 8):
				var pixel := formal.get_pixel(x, y)
				if pixel.a < 0.9:
					continue
				solid += 1
				var pos := Vector2i(x,y) - origin
				if body.get_pixel(x,y).is_equal_approx(pixel):
					continue
				if not Rect2i(Vector2i.ZERO, part.get_size()).has_point(pos) or not part.get_pixelv(pos).is_equal_approx(pixel):
					missing += 1
		_check(solid > 1200 and missing == 0,
				"%s/%d retains all %d sampled solid source colours on its registered layers" % [stats.id, side, solid])
	var timing := stats.attack_timing
	var hit_step := 27 if kind==K.PRIEST else 34
	var cycle := model.normal_attack_cycle(stats)
	var before := (hit_step-1)*DT/cycle
	var at := hit_step*DT/cycle
	_check(motion.frame_for(&"attack",0,before,timing.hit_ratio,timing.follow_through_end_ratio) < motion.CONTACT,
			"%s remains in preparation on its last pre-contact step" % stats.id)
	_check(motion.frame_for(&"attack",0,at,timing.hit_ratio,timing.follow_through_end_ratio) == motion.CONTACT,
			"%s reaches its contact drawing on step %d" % [stats.id,hit_step])
	_check(motion.frame_for(&"attack",0,1,timing.hit_ratio,timing.follow_through_end_ratio) == motion.END,
			"%s completes the configured recovery" % stats.id)


func _grips_and_gown() -> void:
	var top_grip := Vector2(304,274)
	var low_grip := Vector2(255,339)
	for sample in [0,8,Priest.CONTACT,24,Priest.END]:
		var state := Vector2i(1,sample)
		var pose := Priest._joints(state)
		var staff := Priest._branch(pose)
		_check(is_equal_approx(staff.determinant(),1.0)
				and is_equal_approx((staff*top_grip).distance_to(staff*low_grip),top_grip.distance_to(low_grip)),
				"staff and its two source-painted grips remain a single rigid part at frame %d" % sample)
		var mesh := GroveMesh.priest(Priest.Art,state,pose,staff)
		_check(mesh == GroveMesh.priest(Priest.Art,state,pose,staff), "healers on either team reuse the same cooked source mesh")
	var prep := Priest._branch(Priest._joints(Vector2i(1,8))) * Priest.Art.pivots[&"charm"]
	var hit := Priest._branch(Priest._joints(Vector2i(1,Priest.CONTACT))) * Priest.Art.pivots[&"charm"]
	_check(hit.distance_to(prep) > 63, "the flower and upper staff have a visible sweep independent of the grounded feet")
	var planted := GroveMesh.foot(0.25,28,18)
	var lifted := GroveMesh.foot(0.75,28,18)
	_check(planted.y == 0 and lifted.y == -18, "one priest sole stays planted when the opposite foot swings")
	var queen_profile := Animator.profile_for(&"elf_queen")
	var release := Queen.staff_anchor(queen_profile,&"attack",0,Queen.SEND,1.0,2.0)
	_check(Queen.shot_origin(queen_profile).is_equal_approx(release),
			"queen projectile starts at her real seed socket on the frame it separates")
	var bless := Queen._joints(Vector2i(5,15))
	var ward := Queen._joints(Vector2i(6,11))
	_check(bless.x < 0 and bless.y > 0 and ward.x > 0 and ward.y < 0,
			"blessing opens and ward gathers her sleeves using two independent poses")
	var opened := GroveMesh.limb(Queen.Art.pivots[&"open_shoulder"],bless.y,Vector2(0,bless.w))
	var first := GroveMesh.queen(Queen.Art,Vector2i(5,15),bless,Queen._wrist(bless),opened)
	var enclosed := GroveMesh.limb(Queen.Art.pivots[&"open_shoulder"],ward.y,Vector2(0,ward.w))
	var second := GroveMesh.queen(Queen.Art,Vector2i(6,11),ward,Queen._wrist(ward),enclosed)
	_check(first != second and first == GroveMesh.queen(Queen.Art,Vector2i(5,15),bless,Queen._wrist(bless),opened),
			"hero skills have their own cached silhouettes shared across actors")
	var glow := Vector2i(Queen.Art.pivots[&"seed"])
	var raised: Image = Queen.Art.articulated.get_image()
	var body: Image = Queen.Art.body.get_image()
	_check(body.get_pixelv(glow).a < 0.02 and raised.get_pixelv(glow - Vector2i(Queen.Art.articulated_origin)).a > 0.6,
			"queen releases her original isolated seed without leaving a second seed on the gown")


func _forest_effects() -> void:
	var seen := {}
	for key in Queen.Art.prints:
		var texture: Texture2D = Queen.Art.prints[key]
		var image := texture.get_image()
		_check(not seen.has(texture) and image.get_used_rect().size.x > 40 and image.get_used_rect().size.y > 45
				and image.get_pixel(0,0).a < 0.1,
				"%s has independent painted, transparent UV artwork" % key)
		seen[texture] = true
	_check(Priest.Art.prints[&"restorative_anemone"] == Queen.Art.prints[&"restorative_anemone"],
			"healer and blessing reuse the same material for a settled HP gain")
	var healer: Script = Priest
	var royal: Script = Queen
	_check(healer.has_method(&"draw_restored") and not healer.has_method(&"draw_impact")
			and not healer.has_method(&"draw_approach"),"the healer emits no hostile bullet or damage burst")
	_check(royal.has_method(&"draw_approach") and royal.has_method(&"draw_impact")
			and royal.has_method(&"draw_ward") and royal.has_method(&"draw_named_actor"),
			"queen skill, ordinary damage and actual protection can be sampled separately")
