extends "res://tests/smoke.gd"
## Contracts which the legacy shared sky-rig tests cannot see: the new flying
## actor, its target-aware contact socket and registration of the three planes.
const Flight := preload("res://scripts/visuals/legendary_age/wyvern_flight.gd")
const Motion := preload("res://scripts/visuals/legendary_age/sky_wyvern.gd")
const Animator := preload("res://scripts/visuals/unit_animation.gd")


func _run() -> void:
	var profile := Animator.profile_for(&"wyvern")
	_check(profile.active_motion()==Motion, "live wyvern uses the pilot painter")
	var eye := Vector2(370,104)
	var tip := Vector2(395,125)
	for action in [&"fly",&"idle",&"charge",&"attack",&"hit",&"die"]:
		var f := 12
		var body := Flight._body_pose(action,f)
		var face_length := Flight._spine(eye,body,1.0,action).distance_to(Flight._spine(tip,body,1.0,action))
		_check(absf(face_length-eye.distance_to(tip))<.1, "rigid eye-to-nose span in %s" % action)
	for far in [false,true]:
		var root_point: Vector2 = Flight.DESIGN.far_root if far else Flight.DESIGN.near_root
		var wingtip: Vector2 = Flight.DESIGN.far_tip if far else Flight.DESIGN.near_tip
		var up := Flight._wing_pose(&"fly",2,far)
		var down := Flight._wing_pose(&"fly",14,far)
		_check(Flight._plane_point(root_point,far,down).is_equal_approx(root_point),
				"wing shoulder stays seated during the power stroke")
		_check(Flight._plane_point(wingtip,far,down).y - Flight._plane_point(wingtip,far,up).y > 65.0,
				"strong downward stroke independently readable on each wing")
	var wingtip := Flight.DESIGN.near_tip
	var from := Flight._plane_point(wingtip,false,Flight._wing_pose(&"fly",31,false))
	var seam := Flight._plane_point(wingtip,false,Flight._wing_pose(&"fly",0,false))
	var previous := Flight._plane_point(wingtip,false,Flight._wing_pose(&"fly",30,false))
	var next := Flight._plane_point(wingtip,false,Flight._wing_pose(&"fly",1,false))
	var expected_step := ((from-previous)+(next-seam))*.5
	_check((seam-from).distance_to(expected_step)<3.0, "wrap step follows approach and exit velocities")
	_check(Flight.pose_mesh(&"fly",14,false)==Flight.pose_mesh(&"walk",14,false),
			"movement aliases and both teams reuse the sampled mesh")
	_check(Flight.pose_mesh(&"fly",14,true).surface_get_array_len(0) < Flight.pose_mesh(&"fly",14,false).surface_get_array_len(0),
			"crowd mode uses the compact registered mesh")
	var crown := Flight._body_pose(&"attack",8)
	var contact := Flight._body_pose(&"attack",Motion.CONTACT)
	_check(crown.z<0 and contact.z>0 and contact.y>crown.y and absf(contact.z)<8.0, "flight braces behind the head as the mouth releases")
	var socket := Motion.release_anchor(profile)
	_check(socket.is_equal_approx(Animator.weapon_point(profile,0,.2,.2,.5)),
			"socket remains on the first contact frame")
	_check(Animator.weapon_point(profile,0,.2,.2,.5,Vector2(80,35)).y > Animator.weapon_point(profile,0,.2,.2,.5,Vector2(80,-80)).y,
			"target-aware pose and FX socket follow the enemy height")
	var art := Flight.FLIGHT_PLANES.get_image()
	var head := Flight.DESIGN.uv_origins[2] - Flight.DESIGN.source_box(2).position
	var far := Flight.DESIGN.uv_origins[0] - Flight.DESIGN.source_box(0).position
	var near := Flight.DESIGN.uv_origins[1] - Flight.DESIGN.source_box(1).position
	_check(art.get_pixelv(Vector2i(head+Vector2(396,138))).a<.04 and art.get_pixelv(Vector2i(far+Vector2(394,122))).a<.04,
			"opening the rear wing cannot expose duplicate muzzle ink")
	_check(art.get_pixelv(Vector2i(head+Vector2(262,146))).a<.04 and art.get_pixelv(Vector2i(near+Vector2(262,146))).a>.85,
			"the wing leading edge follows the wing instead of leaving a spike on the neck")
	_finish()
