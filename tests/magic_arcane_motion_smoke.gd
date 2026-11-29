extends "res://tests/smoke.gd"
## Registered paintings and event-bound timing. magic_feedback_smoke independently
## tests real barriers, chills and simultaneous storm damage in the battle model.
const Paint := preload("res://scripts/visuals/magic_age/arcane_skin.gd")
const Animator := preload("res://scripts/visuals/unit_animation.gd")
const Scale := preload("res://resources/visuals/battle_view_scale.tres")
const Ice := preload("res://resources/visuals/magic_age/arcane_frost_mage.tres")
const Hero := preload("res://resources/visuals/magic_age/arcane_archmage.tres")

func _run() -> void:
	for rig in [Ice,Hero]:
		var id := "archmage" if rig.hero else "frost_mage"
		var stats := load("res://resources/units/%s.tres"%id) as BattleModel.Stats
		var profile := Animator.profile_for(id)
		var motion := profile.active_motion()
		_check(motion!=null and motion.has_method(&"draw_approach") and motion.has_method(&"draw_impact") and motion.has_method(&"weapon_point"),id+" release and contact painters")
		var physical_steps := stats.interval*1.25*60
		var hit := stats.attack_timing.hit_ratio
		var end := stats.attack_timing.follow_through_end_ratio
		var step := ceili(hit*physical_steps)
		var before := (step-1)/physical_steps
		var after := step/physical_steps
		_check(step==(41 if rig.hero else 36),id+" configured first contact step")
		_check(Animator.frame_for(profile,&"attack",0,before,hit,end)<Paint.CONTACT and Animator.frame_for(profile,&"attack",0,after,hit,end)==Paint.CONTACT,id+" actual contact pose belongs to the impact step")
		var front := Paint.sample(&"attack",0,hit,hit,end)
		var pull := Paint.sample(&"attack",0,0.62*hit,hit,end)
		var q := Paint.pose(rig,pull)
		var matrix := Paint.staff_pose(rig,q)
		_check(matrix.basis_xform(Vector2.RIGHT).length()>0.99999 and matrix.basis_xform(Vector2.DOWN).length()>0.99999,id+" no shortening of the painted staff")
		_check(is_equal_approx((matrix*rig.crown).distance_to(matrix*rig.grip),rig.crown.distance_to(rig.grip)),id+" grip-to-crown registration remains rigid")
		_check(Paint._drape(rig,q,rig.grip).distance_to(matrix*rig.grip)<0.001,id+" sleeve meets the moving leading grip")
		if not rig.hero:
			_check(Paint._drape(rig,q,rig.second_hand).distance_to(matrix*rig.second_hand)<0.001,id+" second sleeve follows the same pole")
		var rest := motion.weapon_point(profile,&"idle",0,0,hit,end) as Vector2
		var ready := motion.weapon_point(profile,&"attack",0,hit*0.62,hit,end) as Vector2
		var contact := motion.weapon_point(profile,&"attack",0,hit,hit,end) as Vector2
		var pre := motion.weapon_point(profile,&"attack",0,before,hit,end) as Vector2
		_check(ready.distance_to(contact)>6 and ready.distance_to(rest)>2,id+" painted crystal genuinely moves with wrists")
		_check(pre.distance_to(contact)<3.6 and pre.distance_to(contact)>0.01,id+" stroke approaches contact across several frames")
		_check(Paint._mesh(rig,front,Paint.pose(rig,front))==Paint._mesh(rig,front,Paint.pose(rig,front)),id+" cached draped cloth mesh")
		var arrays:=Paint._plate(rig).surface_get_arrays(0)
		var px: PackedVector2Array=arrays[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
		_check(px[1].y==0 and px[2].y>500 and uv[0]==Vector2.ZERO and uv[2]==Vector2.ONE,id+" native plate has top-left UV origin and positive-down boots and crown")
		var original:=profile.standee_for(0).get_image()
		var robe: Image=rig.robe.get_image()
		var stick: Image=rig.staff.get_image()
		var coat: Image=rig.walking_robe.get_image()
		var face:=Vector2i(164,201)
		var core:=Vector2i(320,111)
		_check(robe.get_size()==original.get_size() and stick.get_size()==original.get_size() and coat.get_size()==original.get_size(),id+" native source canvas locked")
		_check(robe.get_pixelv(face).is_equal_approx(original.get_pixelv(face)) and stick.get_pixelv(face).a<0.01,id+" source face and hair stay on the body")
		_check(stick.get_pixelv(core).is_equal_approx(original.get_pixelv(core)) and robe.get_pixelv(core).a<0.01,id+" source crown gem travels only on the staff")
		var unit_scale: float=profile.standee_rect().size.y/rig.canvas.y*Scale.troop_scale(stats)
		for near in [false,true]:
			var point:=Vector2i(218,491) if near else Vector2i(133,494)
			var foot_image: Image=(rig.near_boot if near else rig.far_boot).get_image()
			_check(foot_image.get_pixelv(point).is_equal_approx(original.get_pixelv(point)) and coat.get_pixelv(point).a<0.01,id+" stepping boot not duplicated under the cloak")
			var max_slip:=0.0
			var start:=Vector2.ZERO
			for i in 17:
				var phase:=float(i)/32.0 + (0.5 if near else 0.0)
				var ankle:=Paint.foot(rig,phase,near)*unit_scale+Vector2(phase*profile.gait_cycle_distance,0)
				if i==0: start=ankle
				max_slip=maxf(max_slip,start.distance_to(ankle))
			_check(max_slip<0.15,id+" ground-support drift over half stride %.3f px"%max_slip)
			_check(Paint.foot(rig,0.25 if near else 0.75,near).y < -10,id+" free shoe lifts independently behind the hem")
		for tex: Texture2D in [rig.projectile, rig.burst, rig.glyph, rig.veil]:
			var ink:=tex.get_image()
			_check(tex.get_width()>100 and tex.get_height()>45 and ink.get_pixel(0,0).a==0 and ink.get_used_rect().size.x>90,id+" illustrated effect has painted coverage and transparent borders")
		_check(motion.has_method(&"draw_barrier_status")==rig.hero and motion.has_method(&"draw_frost_status")==not rig.hero,id+" correct persistent effect interface")
	var storm:=Paint.pose(Hero,Paint.sample(&"storm",0.02,0,0.3,0.6))
	var ward:=Paint.pose(Hero,Paint.sample(&"barrier",0.02,0,0.3,0.6))
	_check(storm.free_hand.distance_to(ward.free_hand)>24 and storm.angle*ward.angle<0,"storm and barrier have separate wrist, arm and staff choreography")
	_check(Ice.robe!=Hero.robe and Ice.burst!=Hero.burst and Ice.glyph!=Hero.glyph,"ice crystals and amethyst/gold storm use different written source plates")
	_finish()
