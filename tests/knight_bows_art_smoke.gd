extends "res://tests/smoke.gd"
## Verify two distinct bow silhouettes, real painted fibres and foot support.
const Skinner := preload("res://scripts/visuals/knight_age/bows_skin.gd")
const Animator := preload("res://scripts/visuals/unit_animation.gd")
const ViewScale := preload("res://resources/visuals/battle_view_scale.tres")
const Scout := preload("res://resources/visuals/knight_age/bows_archer.tres")
const Royal := preload("res://resources/visuals/knight_age/bows_sharpshooter.tres")
const StarArrow := preload("res://scripts/visuals/knight_age/sharpshooter_piercing.gd")

func _run() -> void:
	for rig in [Scout,Royal]:
		var id := "sharpshooter" if rig.hero else "archer"
		var profile := Animator.profile_for(id)
		var stats := load("res://resources/units/"+id+".tres") as BattleModel.Stats
		var motion := profile.active_motion()
		var timing := stats.attack_timing
		var cycle := stats.interval*1.25
		var before := (ceili(60*cycle*timing.hit_ratio)-1)/(60*cycle)
		_check(motion!=null and motion.has_method(&"weapon_point") and motion.has_method(&"draw_impact"),id+" skin and real-contact adapters")
		_check(motion.has_method(&"draw_skill_effect")==rig.hero,id+" only the royal bow supplies piercing")
		_check(profile.gait_cycle_distance>35 and profile.gait_cycle_distance<55,id+" actual step distance configured")
		_check(Animator.frame_for(profile,&"attack",0,before,timing.hit_ratio,timing.follow_through_end_ratio)<Skinner.CONTACT,id+" no early release pose")
		_check(Animator.frame_for(profile,&"attack",0,timing.hit_ratio,timing.hit_ratio,timing.follow_through_end_ratio)==Skinner.CONTACT,id+" release frame matches timing")
		var open := Skinner.posture(rig,Vector2i(2,Skinner.CONTACT))
		var taut := Skinner.posture(rig,Vector2i(2,Skinner.CONTACT-1))
		var ready := Skinner.posture(rig,Vector2i(0,0))
		_check(taut.loaded==1 and taut.loose==0 and open.loaded==0 and open.loose==1,id+" arrow leaves the actual string only on release")
		_check(ready.cheek.x-taut.cheek.x>26 and open.cheek.x<taut.cheek.x,id+" draw toward the cheek, release backwards")
		_check(Skinner._bow_point(rig,rig.upper_notch,open).distance_to(Skinner._bow_point(rig,rig.upper_notch,taut))>4,id+" bow limbs spring forward at release")
		_check(ready.loaded == 0 and ready.loose == 1 and Skinner.posture(rig, Vector2i(1,5)).loaded == 0,id+" carries a bare, untensioned bow")
		var seating := Skinner.posture(rig, Vector2i(2,5))
		var relaxed_string := (Skinner._bow_point(rig,rig.upper_notch,seating) + Skinner._bow_point(rig,rig.lower_notch,seating)) * 0.5
		_check(Skinner._shift(rig,rig.nock,seating).distance_to(relaxed_string) < 34.0 and seating.loaded > 0.8,id+" nocking hand meets the released string before drawing")
		var grip_delta := Skinner._bow_point(rig,rig.bow_grip,taut)-Skinner._bow_point(rig,rig.bow_grip,open)
		_check(grip_delta.length() < 0.1,id+" the hand and central riser hold through release")
		var original := profile.standee_for(0).get_image()
		var red := profile.standee_for(1).get_image()
		var layers := [rig.body.get_image(),rig.red_body.get_image(),rig.walking_body.get_image(),rig.walking_red.get_image()]
		var face_pixel := Vector2i(282,200)
		var boot_pixel := Vector2i(151,443)
		for side in 2:
			var source: Image=original if side==0 else red
			_check(layers[side].get_size()==source.get_size() and rig.canvas==Vector2(source.get_size()),id+" exact same painting dimensions")
			_check(layers[side].get_pixelv(face_pixel).is_equal_approx(source.get_pixelv(face_pixel)),id+" face pigment kept")
			_check(layers[side+2].get_pixelv(boot_pixel).a<0.05 and rig.walking_legs.get_image().get_pixelv(boot_pixel).a>0.96,id+" moving foot is separate from the cloak and bow")
		var fiber: Image=rig.strand.get_image()
		_check(fiber.get_pixelv(fiber.get_size()/2).a>0.8 and fiber.get_pixel(8,0).a<0.1,id+" clean source fibre and alpha edges")
		var arrow: Image=rig.arrow.get_image()
		_check(arrow.get_width()>260 and arrow.get_width()/float(arrow.get_height())>6.0 and arrow.get_pixel(0,0).a<0.1,id+" independent painted arrow with head, shaft, fletching")
		var phase_length: float=profile.gait_cycle_distance
		var pixel: float=ViewScale.troop_scale(stats)*profile.standee_rect().size.y/rig.canvas.y
		var max_slip:=0.0
		for near in [false,true]:
			var sole: Vector2=rig.near_ankle if near else rig.far_ankle
			var previous:=Vector2.ZERO
			for i in 17:
				var phase:=float(i)/32 + (0.5 if near else 0.0)
				var pose:=Skinner.posture(rig,Vector2i(1,roundi(phase*32)%32))
				var foot:=Skinner._stepped_point(rig,pose,sole,near)*pixel+Vector2(phase*phase_length,0)
				if i==0: previous=foot
				max_slip=maxf(max_slip,foot.distance_to(previous))
		_check(max_slip<1.0,id+" support phase drifts less than 1 world pixel, measured %.3f"%max_slip)
		print(id," ground contact maximum drift = ",max_slip)
		var walk:=Skinner.posture(rig,Vector2i(1,3))
		_check(Skinner._pose_mesh(rig,Vector2i(1,3),walk,true)==Skinner._pose_mesh(rig,Vector2i(1,3),walk,true),id+" shared leg geometry across units and factions")
		_check(Skinner._pose_mesh(rig,Vector2i(1,3),walk)!=Skinner._pose_mesh(rig,Vector2i(1,3),walk,true),id+" fixed bow and clothing rendered separately from walking legs")
		var tip := Skinner.muzzle(rig,profile,&"attack",0,timing.hit_ratio,timing.hit_ratio,timing.follow_through_end_ratio)
		var rect: Rect2 = profile.standee_rect()
		var scale: Vector2 = rect.size / rig.canvas
		var nock_pos := rect.position + Skinner._shift(rig,rig.nock,taut)*scale
		_check(is_equal_approx(tip.distance_to(nock_pos), rig.arrow.get_width()*scale.x), id+" release starts at the loaded arrow tip")
	_check(Scout.body!=Royal.body and Scout.impact!=Royal.impact and Scout.rest_draw!=Royal.rest_draw and Scout.stride_half!=Royal.stride_half,"two registered characters and distinct motion and impact profiles")
	_test_piercing_art()
	_finish()


func _test_piercing_art() -> void:
	var profile := Animator.profile_for(&"sharpshooter")
	var motion := profile.active_motion()
	var release := Skinner.posture(Royal, Vector2i(5, 0))
	var rebound := Skinner.posture(Royal, Vector2i(5, 3))
	var ordinary := Skinner.posture(Royal, Vector2i(2, Skinner.CONTACT - 1))
	_check(motion.has_method(&"draw_named_actor") and motion.has_method(&"draw_skill_contact"),
			"piercing has its own release pose and actual-victim impact")
	_check(release.bow.y < ordinary.bow.y - 20.0 and release.loose == 0.0
			and rebound.loose == 1.0 and rebound.cheek.x < release.cheek.x,
			"high braced skill pose yields to a connected snap-back and recoil")
	var release_anchor: Vector2 = motion.piercing_point(profile)
	var rect := profile.standee_rect()
	var shelf := Skinner._bow_shelf(Royal, release)
	_check(release_anchor.is_equal_approx(rect.position + (shelf + Vector2(21, 0)) * rect.size / Royal.canvas),
			"painted skill arrow starts along the high bow's authored shelf")
	var arrow := StarArrow.ARROW.get_image()
	var atlas := StarArrow.WIND.get_image()
	_check(arrow.get_size() == Vector2i(352, 104) and arrow.get_pixel(0, 0).a == 0.0
			and StarArrow.ARROW != Royal.arrow, "the skill arrow is distinct full-color transparent artwork")
	_check(atlas.get_size() == Vector2i(1536, 384), "eight registered shader exposures per painted layer")
	for strip in 3:
		var fingerprints := {}
		for frame in 8:
			var cell := atlas.get_region(Rect2i(frame * 192, strip * 128, 192, 128))
			fingerprints[cell.get_data().hex_encode().hash()] = true
		_check(fingerprints.size() == 8, "animated ink strip %d has eight distinct exposures" % strip)
