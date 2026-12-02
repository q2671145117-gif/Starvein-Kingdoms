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
		var origin := Motion.drawing_origin(Profile, frame, &"attack", 0, scale)
		var tx := Motion.blade_transform(origin, Motion.GRIPS[frame], scale, Motion.weapon_angle(&"attack", 0, phase))
		var point := tx * grip
		rigid = rigid and point.distance_to(origin + Motion.GRIPS[frame] * scale) < 0.001
		rigid = rigid and absf((tx * tip).distance_to(point) - expected) < 0.001
		var a := Animator.actor_transform(Profile, Vector2.ZERO, 1, 1, &"attack", 0)
		var b := Animator.actor_transform(Profile, Vector2.ZERO, -1, 1, &"attack", 0)
		mirrors = mirrors and is_equal_approx((a * (tx * tip)).x, -(b * (tx * tip)).x) and is_equal_approx((a * point).y, (b * point).y)
	_check(rigid and mirrors, "101 actual swing samples retain rigid length, wrist attachment and mirrored registration")
	_test_gait(blue, scale)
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


func _test_gait(blue: Image, scale: float) -> void:
	var steps := {}
	var drift := 0.0
	var baseline_error := 0.0
	var support_painted := true
	for i in 512:
		var phase := i / 512.0
		var frame := Motion.body_frame(&"walk", phase, 0)
		steps[frame] = true
		var foot := Motion.stance_foot(frame)
		var src := Vector2i((frame % 8) * Motion.CELL + 1, floori(frame / 8.0) * Motion.CELL + 1) + Vector2i(foot * 0.5 - Vector2(0,1))
		support_painted = support_painted and blue.get_pixelv(src).a > 0.5
		var point := Motion.drawing_origin(Profile, frame, &"walk", phase, scale) + foot * scale
		var visible := point * Motion.ViewScale.infantry_scale + Vector2(phase * Profile.gait_cycle_distance,0)
		var target: float = Profile.gait_cycle_distance * (0.25 if phase < 0.5 else 0.75)
		drift = maxf(drift, absf(visible.x - target))
		baseline_error = maxf(baseline_error, absf(visible.y))
	_check(steps.size() == 10 and steps.has(23) and steps.has(24), "ten walking exposures include both overlapping/alternate passing drawings")
	_check(support_painted, "registered stance contacts lie on actual opaque boot pixels")
	_check(drift < 0.001 and baseline_error < 0.001, "512 nominal-scale contact samples remain planted, max XY %.6f / %.6f" % [drift,baseline_error])
	_check(Motion.body_frame(&"walk",0,0) == Motion.body_frame(&"walk",1,0), "traveled-distance phase closes the stride")
