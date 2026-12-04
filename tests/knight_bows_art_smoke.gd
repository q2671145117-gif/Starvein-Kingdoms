extends "res://tests/smoke.gd"
## Verify two distinct bow silhouettes, real painted fibres and foot support.
const Skinner := preload("res://scripts/visuals/knight_age/bows_skin.gd")
const Animator := preload("res://scripts/visuals/unit_animation.gd")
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
		var contact := Skinner.CONTACT
		if rig == Scout:
			var shot = profile.painted_actions[&"attack"]
			contact = shot.contact_frame
			_check(contact == 5 and shot.frame_count == 8, "field archer has five preparation and three release/recovery drawings")
			_check(shot.release_point(contact).is_equal_approx(shot.release_point(contact - 1)), "last loaded arrow tip is the first projectile origin")
			var tile := Vector2i(shot.cell_size())
			var tip := Vector2i((shot.release_uvs[contact] * shot.cell_size()).round()) - Vector2i(4, 0)
			for atlas in [shot.texture, shot.red_texture]:
				var ink: Image = atlas.get_image()
				var loaded := ink.get_pixelv(tip + Vector2i(0, tile.y))
				var released := ink.get_pixelv(tip + tile)
				_check(loaded.a > 0.8 and released.a < 0.05, "faction painting shows a loaded metal tip then an empty bow on contact")
		_check(Animator.frame_for(profile,&"attack",0,before,timing.hit_ratio,timing.follow_through_end_ratio)<contact,id+" no early release pose")
		_check(Animator.frame_for(profile,&"attack",0,timing.hit_ratio,timing.hit_ratio,timing.follow_through_end_ratio)==contact,id+" release frame matches timing")
		var open := Skinner.posture(rig,Vector2i(2,Skinner.CONTACT))
		var taut := Skinner.posture(rig,Vector2i(2,Skinner.CONTACT-1))
		var ready := Skinner.posture(rig,Vector2i(0,0))
		_check(taut.loaded==1 and taut.loose==0 and open.loaded==0 and open.loose==1,id+" arrow leaves the actual string only on release")
		_check(ready.cheek.x-taut.cheek.x>26 and open.cheek.x<taut.cheek.x,id+" draw toward the cheek, release backwards")
		_check(Skinner._bow_point(rig,rig.upper_notch,open).distance_to(Skinner._bow_point(rig,rig.upper_notch,taut))>4,id+" bow limbs spring forward at release")
		_check(ready.loaded == 0 and ready.loose == 1,id+" carries a bare, untensioned bow")
		var seating := Skinner.posture(rig, Vector2i(2,5))
		var relaxed_string := (Skinner._bow_point(rig,rig.upper_notch,seating) + Skinner._bow_point(rig,rig.lower_notch,seating)) * 0.5
		_check(Skinner._shift(rig,rig.nock,seating).distance_to(relaxed_string) < 34.0 and seating.loaded > 0.8,id+" nocking hand meets the released string before drawing")
		var grip_delta := Skinner._bow_point(rig,rig.bow_grip,taut)-Skinner._bow_point(rig,rig.bow_grip,open)
		_check(grip_delta.length() < 0.1,id+" the hand and central riser hold through release")
		var original := profile.standee_for(0).get_image()
		var red := profile.standee_for(1).get_image()
		var layers := [rig.body.get_image(),rig.red_body.get_image()]
		var face_pixel := Vector2i(282,200)
		for side in 2:
			var source: Image=original if side==0 else red
			_check(layers[side].get_size()==source.get_size() and rig.canvas==Vector2(source.get_size()),id+" exact same painting dimensions")
			_check(layers[side].get_pixelv(face_pixel).is_equal_approx(source.get_pixelv(face_pixel)),id+" face pigment kept")
		var fiber: Image=rig.strand.get_image()
		_check(fiber.get_pixelv(fiber.get_size()/2).a>0.8 and fiber.get_pixel(8,0).a<0.1,id+" clean source fibre and alpha edges")
		var arrow: Image=rig.arrow.get_image()
		_check(arrow.get_width()>260 and arrow.get_width()/float(arrow.get_height())>6.0 and arrow.get_pixel(0,0).a<0.1,id+" independent painted arrow with head, shaft, fletching")
		var sheet = profile.painted_actions[&"walk"]
		_check(sheet == profile.painted_actions[&"charge"] and sheet.frame_count == 8,
				id + " locomotion uses eight registered full-body drawings")
		for atlas in [sheet.texture, sheet.red_texture]:
			var plate: Image = atlas.get_image()
			var size := Vector2i(sheet.cell_size())
			var footprints := {}
			for i in sheet.frame_count:
				@warning_ignore("integer_division")
				var region := Rect2i(Vector2i(i % sheet.columns, i / sheet.columns) * size, size)
				var cell := plate.get_region(region)
				footprints[hash(cell.get_data())] = true
				var bounds := cell.get_used_rect()
				_check(absi(bounds.end.y - roundi(sheet.foot_uv.y * size.y)) <= 3,
						id + " foot registration in drawing " + str(i))
				_check(Animator.frame_for(profile, &"walk", (i + 0.25) / 8.0, 0, 0.5, 0.9) == i,
						id + " follows the distance clock at drawing " + str(i))
			_check(footprints.size() == 8, id + " all eight walk drawings are distinct")
		_check(Animator.frame_for(profile, &"walk", 1, 0, 0.5, 0.9) == 0, id + " loops on contact")
		var tip := Skinner.muzzle(rig,profile,&"attack",0,timing.hit_ratio,timing.hit_ratio,timing.follow_through_end_ratio)
		var rect: Rect2 = profile.standee_rect()
		var scale: Vector2 = rect.size / rig.canvas
		var nock_pos := rect.position + Skinner._shift(rig,rig.nock,taut)*scale
		_check(is_equal_approx(tip.distance_to(nock_pos), rig.arrow.get_width()*scale.x), id+" release starts at the loaded arrow tip")
	_check(Scout.body!=Royal.body and Scout.impact!=Royal.impact and Scout.rest_draw!=Royal.rest_draw,"two registered characters and distinct motion and impact profiles")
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
	var cast = motion.PiercingPose
	_check(cast.red_texture != null and cast.frame_count == 4 and release_anchor.is_equal_approx(cast.release_point(1)),
			"painted skill arrow starts at the metal point on the dedicated full-draw key on either team")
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
