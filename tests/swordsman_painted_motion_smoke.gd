extends "res://tests/smoke.gd"
## Probe the same atlas, stance placement and blade transform as the battle renderer.
const Motion := preload("res://scripts/visuals/pilots/swordsman_motion.gd")
const Profile := preload("res://resources/visuals/units/swordsman.tres")
const Stats := preload("res://resources/units/swordsman.tres")
const Animator := preload("res://scripts/visuals/unit_animation.gd")


func _run() -> void:
	var blue: Image = Motion.BODY[0].get_image()
	var red: Image = Motion.BODY[1].get_image()
	_check(blue.get_size() == Vector2i(1792,896) and red.get_size() == blue.get_size(),
			"both kingdoms load the four-row high-resolution drawing atlas")
	_check(Profile.standee_for(0).get_size() == Vector2(520,496) and Profile.standee_for(1).get_size() == Vector2(520,496),
			"both approved source paintings remain available")
	var different := 0
	for y in range(0, blue.get_height(), 13):
		for x in range(0, blue.get_width(), 13):
			if blue.get_pixel(x,y).is_equal_approx(red.get_pixel(x,y)):
				continue
			different += 1
			if absf(blue.get_pixel(x,y).a - red.get_pixel(x,y).a) > 0.001:
				_check(false, "team paint cannot change the outline")
				_finish()
				return
	_check(different > 100, "registered team paint differs while sampled alpha remains identical")
	for i in Motion.GRIPS.size():
		var p: Vector2i = Vector2i((i % 8) * Motion.CELL + 1, floori(i / 8.0) * Motion.CELL + 1) + Vector2i(Motion.GRIPS[i] * 0.5)
		_check(blue.get_pixelv(p).a > 0.85 and red.get_pixelv(p).a > 0.85, "grip %s is painted on each glove" % i)
	var hit: float = Stats.attack_timing.hit_ratio
	var end: float = Stats.attack_timing.follow_through_end_ratio
	var contact_pose := Motion.attack_pose(hit, hit, end)
	_check(Motion.body_frame(&"attack", 0, Motion.attack_pose(hit - 0.001, hit, end)) != 17, "blade has not reached the lunge before damage")
	_check(Motion.body_frame(&"attack", 0, contact_pose) == 17 and is_equal_approx(contact_pose,4), "painted contact pose coincides with live impact")
	_check(Motion.body_frame(&"attack", 0, Motion.attack_pose(end, hit, end)) == 0, "recovery reaches neutral on the model boundary")
	var scale: float = Profile.standee_rect().size.y / Motion.FORMAL_HEIGHT * Motion.PAINT_TO_FORMAL
	var grip := Motion.GRIP_IN_BLADE
	var tip := Vector2(199,13)
	var expected := grip.distance_to(tip) * scale / Motion.PAINT_TO_FORMAL
	var rigid := true
	var mirrors := true
	for i in 101:
		var phase := Motion.attack_pose(end * i / 100.0, hit, end)
		var frame := Motion.body_frame(&"attack", 0, phase)
		var origin := Motion.drawing_origin(Profile, frame, &"attack", 0, scale, phase)
		var tx := Motion.blade_transform(origin, Motion.GRIPS[frame], scale, Motion.weapon_angle(&"attack", 0, phase))
		var point := tx * grip
		rigid = rigid and point.distance_to(origin + Motion.GRIPS[frame] * scale) < 0.001
		rigid = rigid and absf((tx * tip).distance_to(point) - expected) < 0.001
		var a := Animator.actor_transform(Profile, Vector2.ZERO, 1, 1, &"attack", 0)
		var b := Animator.actor_transform(Profile, Vector2.ZERO, -1, 1, &"attack", 0)
		mirrors = mirrors and is_equal_approx((a * (tx * tip)).x, -(b * (tx * tip)).x) and is_equal_approx((a * point).y, (b * point).y)
	_check(rigid and mirrors, "101 actual swing samples retain rigid length, wrist attachment and mirrored registration")
	_test_walking_blade(scale)
	_test_gait(scale)
	var unit := Animator.Unit.new(1, 0, 0, Stats, Vector2.ZERO)
	unit.moving = true
	unit.hurt_flash = 0.8
	_check(Animator.action_for(unit) == &"hit", "a hit takes visual priority over ordinary movement")
	unit.begin_attack(null, 1, Stats.interval)
	_check(Animator.action_for(unit) == &"attack" and Animator.standee_tint(&"attack", 0, unit.hurt_flash) != Color.WHITE,
			"a locked attack keeps its hit clock and still shows the received hit")
	unit.hp = 0
	_check(Animator.action_for(unit) == &"die", "defeat takes priority over the locked attack and flash")
	_check(Motion.body_frame(&"idle",2.65,0) == 1 and Motion.body_frame(&"idle",1,0) == 21,
			"eyes close briefly during a separate breathing exposure")
	_check(Motion.body_frame(&"hit",0.04,0) == 18 and Motion.body_frame(&"die",0.34,0) == 19,
			"armoured recoil and the final relaxed kneel use distinct drawings")
	_check(Animator.standee_tint(&"die", 0.63).a == 0, "the last kneeling exposure fades at the existing lifetime")
	_finish()


func _test_walking_blade(scale: float) -> void:
	var angles := PackedFloat32Array()
	var turning_points := 0
	var max_step := 0.0
	var rigid := true
	var grip := Motion.GRIP_IN_BLADE
	var tip := Vector2(199, 13)
	var length := tip.distance_to(grip) * scale / Motion.PAINT_TO_FORMAL
	for i in Motion.STRIDE_SAMPLES:
		var phase := float(i) / Motion.STRIDE_SAMPLES
		var angle := Motion.weapon_angle(&"walk", phase, 0)
		angles.append(angle)
		var palm := Motion.stride_socket(i)
		var tx := Motion.blade_transform(Vector2.ZERO, palm, scale, angle)
		rigid = rigid and (tx * grip).is_equal_approx(palm * scale)
		rigid = rigid and is_equal_approx((tx * tip).distance_to(tx * grip), length)
	for i in angles.size():
		var incoming := angles[i] - angles[i - 1]
		var outgoing := angles[(i + 1) % angles.size()] - angles[i]
		if incoming * outgoing < 0.0:
			turning_points += 1
		max_step = maxf(max_step, absf(outgoing))
	angles.sort()
	var swing := angles[-1] - angles[0]
	_check(swing >= 2.0 and swing <= 6.0 and turning_points == 2,
			"walking sword eases through one restrained backswing and return per stride")
	_check(max_step < 0.7, "no consecutive walking cels whip the blade, including the loop seam")
	_check(rigid, "grip attachment and blade length are preserved on every walking exposure")


func _test_gait(scale: float) -> void:
	var blue: Image = Motion.STRIDE[0].get_image()
	var red: Image = Motion.STRIDE[1].get_image()
	_check(blue.get_size() == Vector2i(8,4) * Motion.CELL and red.get_size() == blue.get_size(),
			"both kingdoms load identically registered stride exposures")
	var max_slip := 0.0
	var max_crown_shift := 0.0
	var max_hand_shift := 0.0
	var last_head := Vector2.ZERO
	var last_hand := Vector2.ZERO
	var support_painted := true
	var grip_painted := true
	# Analyze the rendered texture silhouette itself. A frozen ankle alone
	# cannot detect a torso dragged backward by contact compensation.
	for sample in range(Motion.STRIDE_SAMPLES + 1):
		var i := sample % Motion.STRIDE_SAMPLES
		var phase := float(i) / Motion.STRIDE_SAMPLES
		var frame := Motion.body_frame(&"walk", phase, 0)
		var origin := Motion.drawing_origin(Profile, frame, &"walk", phase, scale)
		var cell := Vector2i(i % 8, floori(i / 8.0)) * Motion.CELL + Vector2i.ONE
		var root_travel := phase * Profile.gait_cycle_distance
		var stance_x := Profile.gait_cycle_distance * (0.25 if phase < 0.5 else 0.75)
		var heel := Vector2((stance_x - root_travel) / Motion.ViewScale.infantry_scale,0)
		var pixel := cell + Vector2i(((heel-origin) / (scale * 2)).round()) - Vector2i(0,1)
		support_painted = support_painted and blue.get_pixelv(pixel).a > 0.5 and red.get_pixelv(pixel).a > 0.5
		var crown := Vector2.ZERO
		var count := 0
		for y in range(2,70,2):
			for x in range(20,188,2):
				if blue.get_pixelv(cell + Vector2i(x,y)).a > 0.92:
					crown += Vector2(x,y)
					count += 1
		var head := origin + crown / maxf(1,count) * 2 * scale
		var hand := origin + Motion.stride_socket(i) * scale
		var palm_pixel := cell + Vector2i((Motion.stride_socket(i) * 0.5).round())
		grip_painted = grip_painted and blue.get_pixelv(palm_pixel).a > 0.85 and red.get_pixelv(palm_pixel).a > 0.85
		if sample > 0:
			max_crown_shift = maxf(max_crown_shift, head.distance_to(last_head) * Motion.ViewScale.infantry_scale)
			max_hand_shift = maxf(max_hand_shift, hand.distance_to(last_hand) * Motion.ViewScale.infantry_scale)
		last_head = head
		last_hand = hand
		for sub_tick in 16:
			var subphase := phase + float(sub_tick) / (16 * Motion.STRIDE_SAMPLES)
			var held_origin := Motion.drawing_origin(Profile, frame, &"walk", subphase, scale)
			var local_foot := heel + held_origin - origin
			var screen_x := local_foot.x * Motion.ViewScale.infantry_scale + subphase * Profile.gait_cycle_distance
			max_slip = maxf(max_slip,absf(screen_x - stance_x))
	_check(support_painted, "registered contact positions coincide with boot pixels in both kingdoms")
	_check(grip_painted, "both team textures contain an opaque fist at the animated rigid socket")
	_check(max_crown_shift < 1.3 and max_hand_shift < 0.5,
			"consecutive registered exposures, including wrap: crown %.3f px, grip %.3f px" % [max_crown_shift,max_hand_shift])
	_check(max_slip < Profile.gait_cycle_distance / Motion.STRIDE_SAMPLES, "maximum intra-exposure support slip %.3f px" % max_slip)
	_check(Motion.body_frame(&"walk",0,0) == Motion.body_frame(&"walk",1,0), "the registered stride closes at the same head, hand and support")
