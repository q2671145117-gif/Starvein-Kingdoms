extends "res://tests/smoke.gd"
## Regress two actual rig defects caught in enlargement: moving saddle/tail
## pixels with hooves, and sampling the contact key before the model releases.
const Pikes := preload("res://scripts/visuals/knight_age/pole_spearman.gd")
const Horses := preload("res://scripts/visuals/knight_age/pole_light_cavalry.gd")
const Shared := preload("res://scripts/visuals/knight_age/pole_motion.gd")
const Profiles := preload("res://scripts/visuals/unit_animation.gd")
const Config = preload("res://scripts/visuals/knight_age/pole_rig.gd")


func _run() -> void:
	for id in [&"spearman", &"light_cavalry"]:
		var skin: Script = Horses if id == &"light_cavalry" else Pikes
		var rig: Config = skin.DESIGN
		var profile := Profiles.profile_for(id)
		var hit := 0.18 if rig.cavalry else 0.22
		var dt := 1.0 / 60.0 / (1.5 if rig.cavalry else 1.375)
		var release_step := ceili(hit / dt)
		_check(profile.active_motion() == skin and skin.has_method(&"weapon_point"), "%s publishes the registered painter and current spear tip" % id)
		_check(skin.frame_for(&"attack",0,(release_step-1)*dt,hit,0.48) < Shared.CONTACT and skin.frame_for(&"attack",0,release_step*dt,hit,0.48) == Shared.CONTACT, "%s samples thrust contact on simulation step %d" % [id,release_step])
		if id == &"spearman":
			var stroke = profile.painted_actions[&"attack"]
			var safe := Rect2(Vector2(0.005, 0.005), Vector2(0.99, 0.99))
			for index in stroke.frame_count:
				_check(safe.has_point(stroke.release_uvs[index]), "full spear tip remains inside its cell throughout the thrust")
			_check(Profiles.weapon_point(profile, 0, hit, hit, 0.48).is_equal_approx(stroke.release_point(stroke.contact_frame)),
					"real contact samples the newly painted forward pike tip")
		var rest: Transform2D = Shared.weapon_pose(rig,&"attack",0)
		var contact: Transform2D = Shared.weapon_pose(rig,&"attack",Shared.CONTACT)
		_check(rest.is_equal_approx(Transform2D.IDENTITY) and Shared.weapon_pose(rig,&"attack",Shared.RECOVER).is_equal_approx(rest), "%s recovers the rest grip" % id)
		var is_rigid := true
		for frame in range(Shared.RECOVER+1):
			var xf := Shared.weapon_pose(rig,&"attack",frame)
			is_rigid = is_rigid and is_equal_approx(xf.determinant(),1.0) and is_equal_approx((xf*rig.main_grip).distance_to(xf*rig.lance_tip),rig.main_grip.distance_to(rig.lance_tip))
		_check(is_rigid, "%s never stretches the weapon/holding hand throughout the stroke" % id)
		var rect := profile.standee_rect()
		var expected := rect.position + (contact*rig.lance_tip)*rect.size/rig.canvas_size
		_check(skin.release_anchor(profile).is_equal_approx(expected) and skin.weapon_point(profile,&"attack",0,hit,hit,0.48).is_equal_approx(expected), "%s release anchor follows the painted blade tip" % id)
		_check((contact*rig.lance_tip).x > rig.lance_tip.x + 20 and (contact*rig.lance_tip).y > rig.lance_tip.y + 40, "%s lowers and carries the original tip forward" % id)
		for side in 2:
			var image := (rig.red_atlas if side else rig.blue_atlas).get_image()
			var original := profile.standee_for(side).get_image()
			var size := Vector2i(rig.canvas_size)
			_check(image.get_size()==Vector2i(size.x*2,size.y*(1+rig.legs.size()/2)), "%s side %d has the right number of registered painted islands" % [id,side])
			var hand := Vector2i(rig.main_grip)
			var tip := Vector2i(452,108) if rig.cavalry else Vector2i(451,108)
			for point in [hand,tip]:
				var expected_ink := original.get_pixelv(point)
				var actual := image.get_pixelv(point+Vector2i(size.x,0))
				_check(expected_ink.is_equal_approx(actual) and actual.a > 0.98, "%s side %d preserves actual opaque glove and steel paint at %s" % [id,side,point])
			var cheek := Vector2i(191,123) if rig.cavalry else Vector2i(198,147)
			_check(original.get_pixelv(cheek).is_equal_approx(image.get_pixelv(cheek)), "%s side %d retains the original face, including local team colours" % [id,side])
			if rig.cavalry:
				var tail := Vector2i(77,300)
				var blue_tack := Vector2i(277,279)
				for point in [tail,blue_tack]:
					var isolated := image.get_pixelv(point+Vector2i(0,size.y))
					_check(original.get_pixelv(point).is_equal_approx(image.get_pixelv(point)) and isolated.a==0, "tail and original armorial tack cannot be carried by hind-leg mask")
		var orders: Array[float] = []
		for i in rig.legs.size():
			var v := Shared.sole_offset(rig,i,0.23)
			orders.append(v.x)
		_check(orders.min() + 18 < orders.max() and rig.legs.size() == (4 if rig.cavalry else 2), "%s legs separately support and swing" % id)
		var a := Shared.mesh(rig,&"walk",3,true)
		_check(a==Shared.mesh(rig,&"walk",3,true) and a!=Shared.mesh(rig,&"walk",19,true), "%s reuses poses across actors and teams" % id)
		_check_support(rig, id)
		if rig.cavalry:
			var high := skin.weapon_point_aimed(profile, hit, hit, 0.48, Vector2(65, -42)) as Vector2
			var low := skin.weapon_point_aimed(profile, hit, hit, 0.48, Vector2(65, -9)) as Vector2
			_check(low.y > high.y + 3, "lance thrust uses its actual target height while keeping the seated hand")
	_check(Profiles.profile_for(&"light_cavalry").active_motion().has_method(&"draw_charged_impact") and not Profiles.profile_for(&"spearman").active_motion().has_method(&"draw_charged_impact"), "only actual mounted charge has the longer brass double accent")
	_finish()


func _check_support(rig: Config, id: StringName) -> void:
	var order := [1, 0, 3, 2] if rig.cavalry else [0, 1]
	var last_contact := -1.0
	var correct_order := true
	for i: int in order:
		var touchdown := fposmod(-rig.stride_offsets[i], 1.0)
		correct_order = correct_order and touchdown > last_contact
		last_contact = touchdown
		var fraction := Shared.support_length(rig, i)
		var early := Shared.sole_offset(rig, i, touchdown + fraction * 0.20)
		var late := Shared.sole_offset(rig, i, touchdown + fraction * 0.80)
		_check(is_equal_approx(early.y,late.y)
				and absf((early.x - late.x) - fraction * 0.6 * rig.travel_per_cycle) < 0.0001,
				"%s foot %d stays at the same ground contact during body advance" % [id, i])
		var airborne := Shared.sole_offset(rig, i, touchdown + fraction + (1.0 - fraction) * 0.5)
		_check(airborne.y < early.y - 14, "%s foot %d lifts distinctly on its return" % [id, i])
		var endpoint := Vector2.ZERO
		var maps := Shared._leg_transforms(rig, i, &"walk", 11)
		endpoint = maps[2] * rig.legs[i][3]
		_check(endpoint.is_equal_approx(rig.legs[i][3] + Shared.sole_offset(rig, i, 11.0 / Shared.STRIDES)),
				"%s foot %d retains its mapped rigid shoe and sole contact" % [id, i])
	_check(correct_order, "%s alternates the planned contacts in order" % id)
