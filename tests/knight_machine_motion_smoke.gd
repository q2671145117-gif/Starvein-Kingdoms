extends "res://tests/smoke.gd"
## Original painted workshop mechanisms, authentic equipment registration, and contact times.
const Sling := preload("res://scripts/visuals/knight_age/machine_catapult.gd")
const Bow := preload("res://scripts/visuals/knight_age/machine_crossbowman.gd")
const CartProfile := preload("res://resources/visuals/units/catapult.tres")
const BowProfile := preload("res://resources/visuals/units/crossbowman.tres")
const U := BattleModel.Unit
const K := BattleModel.Stats.Kind
const DT := 1.0/60.0

func _run() -> void:
	_check(CartProfile.active_motion() == Sling and BowProfile.active_motion() == Bow,
			"two independently registered machines provide distinct native motion")
	for ink in [Sling.Art, Bow.Art]:
		for name: StringName in ink.plates:
			var texture: Texture2D = ink.plates[name]
			_check(texture != null and texture.get_image().get_used_rect().has_area(),
					"%s loads painted pixels for %s" % [ink.resource_path,name])
	_check(Sling.Art.plates[&"chassis"].get_image().get_pixel(437,314) != Sling.Art.plates[&"chassis_red"].get_image().get_pixel(437,314), "heraldry remains team-specific on the working chassis")
	for side in 2:
		var original: Image = BowProfile.standee_for(side).get_image()
		var body: Image = Bow.Art.plates[&"unloaded" if side==0 else &"unloaded_red"].get_image()
		for point in [Vector2i(236,145),Vector2i(49,443),Vector2i(267,435),Vector2i(57,217)]:
			_check(original.get_pixelv(point).is_equal_approx(body.get_pixelv(point)),"team %d retains skin, both boots and shoulder at %s" % [side,point])
		_check(body.get_pixel(297,175).a < 0.05, "discharged bow has no second taut string in the open span")
		var stock := Bow._stock(Bow._pose(Vector2i(1,22)))
		_check(is_equal_approx(stock.determinant(),1.0), "whole stock and broadhead stay rigid")
	_check(Bow._mesh(Vector2i(1,18))==Bow._mesh(Vector2i(1,18)), "shared registered meshes are reused after sampling")
	var walk = BowProfile.painted_actions[&"walk"]
	_check(walk == BowProfile.painted_actions[&"charge"] and walk.frame_count == 8,
			"the dwarf travels on his eight full-body drawings")
	for team_atlas: Texture2D in [walk.texture, walk.red_texture]:
		var sheet := team_atlas.get_image()
		var cell := Vector2i(walk.cell_size())
		var foot := roundi(walk.foot_uv.y * cell.y)
		var forward := _support_center(sheet, cell, 0, foot)
		var transfer := _support_center(sheet, cell, 2, foot)
		var rear := _support_center(sheet, cell, 7, foot)
		_check(forward > transfer + 32.0 and transfer > rear + 22.0,
				"real painted soles travel back along the ground throughout the step")
	var axle: Vector2 = Sling.Art.joints[&"axle"]
	var stone: Vector2 = Sling.Art.joints[&"stone"]
	for angle: float in [-12.0,0.0,23.0,52.0]:
		var arm := Sling._thrower(angle)
		_check((arm*axle).is_equal_approx(axle) and is_equal_approx((arm*stone).distance_to(axle),stone.distance_to(axle)), "original stone cup and steel axle share a solid lever at %d degrees" % angle)
	_check(Sling.shot_origin(CartProfile).is_equal_approx(Sling.staff_anchor(CartProfile,&"attack",0,0.34*Sling.LAUNCH,0.34,0.68)),"stone leaves the lifted painted cup at its fixed sling launch instant")
	var firing = BowProfile.painted_actions[&"attack"]
	_check(Bow.shot_origin(BowProfile).is_equal_approx(firing.release_point(1))
			and not Bow.shot_origin(BowProfile).is_equal_approx(firing.release_point(0)),
			"the departing bolt originates at the painted sighted arrow tip")
	var wheel_scale := Sling.C.fit(CartProfile, Sling.Art.source_size).x.length() * Sling.ViewScale.wide_unit_scale
	var travelled := TAU * Sling.WHEEL_RADII.x * wheel_scale
	var angle := Sling.wheel_angles(CartProfile, travelled)
	_check(is_equal_approx(angle.x, TAU) and angle.y > angle.x
			and Sling.wheel_angles(CartProfile, -travelled).is_equal_approx(-angle),
			"both solid wheels roll with signed travelled distance and their own radii")
	var reach := Bow._reload_hand(0.22)
	var draw := Bow._reload_hand(0.47)
	var seat := Bow._reload_hand(0.72)
	_check(reach.x > 0 and draw.x < 0 and seat.x > 0 and Bow._reload_hand(1.0).is_zero_approx(),
			"reload reaches, pulls back, seats the bolt and restores its supporting hand")
	for side in 2:
		_attack(K.CATAPULT,Sling,77,24.0,side)
		_attack(K.CROSSBOWMAN,Bow,36,22.0,side)
	_finish()


func _attack(kind: int, motion: Script, tick: int, damage: float, side: int) -> void:
	var rules := BattleModel.Rules.new()
	rules.preparation_seconds=0
	rules.castle_defense_enabled=false
	var model:=BattleModel.new(rules)
	model.auto_enabled.assign([false,false])
	var actor:=U.new(1,side,kind,model.unit_types[kind],Vector2(960,590))
	var victim:=U.new(2,1-side,K.GOLEM,model.unit_types[K.GOLEM],actor.position + Vector2(205 if side==0 else -205,0))
	model.units.assign([actor,victim])
	var cycle := model.normal_attack_cycle(actor.stats)
	var timing := actor.stats.attack_timing
	actor.begin_attack(victim,-1,cycle)
	for i in tick-1:
		model.step(DT)
	_check(victim.hp==victim.stats.max_hp and motion.frame_for(&"attack",0,actor.attack_progress(),timing.hit_ratio,timing.follow_through_end_ratio)<motion.CONTACT,
			"team %s %s preceding step stays before contact" % [side,actor.stats.id])
	model.step(DT)
	_check(victim.hp==victim.stats.max_hp-damage and motion.frame_for(&"attack",0,actor.attack_progress(),timing.hit_ratio,timing.follow_through_end_ratio)==motion.CONTACT,
			"team %s %s step %s puts this real target and the rig on the same hit" % [side,actor.stats.id,tick])


func _support_center(atlas: Image, cell: Vector2i, frame: int, foot: int) -> float:
	var origin := Vector2i((frame % 4) * cell.x, floori(frame / 4.0) * cell.y)
	var sum_x := 0.0
	var samples := 0
	for y in range(foot - 2, foot + 1):
		for x in cell.x:
			if atlas.get_pixelv(origin + Vector2i(x, y)).a8 > 145:
				sum_x += x
				samples += 1
	return sum_x / maxi(1, samples)
