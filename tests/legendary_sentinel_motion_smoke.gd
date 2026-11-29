extends "res://tests/smoke.gd"
## Art registration, ground-facing gait, model contact and actual target altitude.
const Motion:=preload("res://scripts/visuals/legendary_age/sentinel_motion.gd")
const Ink:=preload("res://resources/visuals/legendary_age/sentinel_sky_warrior.tres")
const Animator:=preload("res://scripts/visuals/unit_animation.gd")
const Scale:=preload("res://resources/visuals/battle_view_scale.tres")

func _run() -> void:
	var profile:=Animator.profile_for(&"sky_warrior")
	var m:=BattleModel.new()
	var s:=m.unit_types[BattleModel.Stats.Kind.SKY_WARRIOR]
	_check(profile.active_motion()==Motion and profile.active_motion().has_method(&"draw_aimed_actor") and profile.active_motion().has_method(&"weapon_point_aimed"),"new lance bearer uses the optional target-aware painter for F5")
	_check(s.layer==BattleModel.Stats.GROUND and profile.hover_height==0.0 and s.can_target(BattleModel.Stats.AIR) and s.can_target(BattleModel.Stats.GROUND),"wing motion has no influence on ground/air classification")
	_check(s.damage==10 and s.prefer_air and s.air_multiplier==1.5 and s.abilities.is_empty(),"existing physical lance and anti-air priority")
	var cycle:=m.normal_attack_cycle(s)
	var hit:=s.attack_timing.hit_ratio
	var tail:=s.attack_timing.follow_through_end_ratio
	var step:=ceili(hit*cycle*60)
	_check(is_equal_approx(cycle,1.5625) and step==23,"unchanged release at physical step 23")
	for side in [0,1]:
		var pre:=Animator.frame_for(profile,&"attack",0,(step-1)/(cycle*60),hit,tail)
		var current:=Animator.frame_for(profile,&"attack",0,step/(cycle*60),hit,tail)
		_check(pre<Motion.CONTACT and current==Motion.CONTACT,"last windup pose and first real release on side %d"%side)
		var facing:=1.0 if side==0 else -1.0
		var attachment:=Transform2D(Vector2(1.9*facing,0),Vector2(0,1.7),Vector2(430,350))
		for target in [Vector2(104,-84),Vector2(103,-23)]:
			var screen: Vector2=attachment*Vector2(target)
			var aim:=attachment.affine_inverse()*screen
			var bearing:=Motion.bearing_for(profile,aim)
			var state:=Motion.sample(&"attack",0,hit,hit,tail)
			var release:=Motion.pose(state,bearing)
			var shaft:=Motion._pole(release)
			var rect:=profile.standee_rect()
			var hand:=rect.position+(shaft*Ink.grip)*rect.size/Ink.canvas
			var tip:=Motion.weapon_point_aimed(profile,hit,hit,tail,aim)
			var expected:=hand.direction_to(target)
			_check(is_equal_approx((tip-hand).length(),(Ink.tip-Ink.grip).length()*rect.size.x/Ink.canvas.x),"the complete native lance stays rigid")
			_check(hand.direction_to(tip).dot(expected)>0.9999 and hand.distance_to(tip)<hand.distance_to(target),"release follows the true rendered target altitude on both teams")
			_check(Motion.vertex(Motion.Layer.BODY,Ink.sleeve,release).distance_to(shaft*Ink.sleeve)<0.001,"presenting sleeve remains under the shaft-hand plate")
	_check(Motion.bearing_for(profile,Vector2(104,-84))+0.35<Motion.bearing_for(profile,Vector2(103,-23)),"anti-air release raises the actual held weapon")
	_check(Motion.bearing_for(profile,Vector2.INF)==Motion.PREVIEW_BEARING,"loss of a valid point supplies a finite preview fallback")
	var image:=profile.standee_for(0).get_image()
	for item in [[Ink.cuirass,Vector2i(269,209)],[Ink.spear,Vector2i(357,319)],[Ink.spear,Vector2i(423,144)],
			[Ink.trailing_wing,Vector2i(74,283)],[Ink.leading_wing,Vector2i(343,126)],[Ink.rear_greave,Vector2i(319,500)],[Ink.front_greave,Vector2i(206,503)]]:
		var plate: Image=item[0].get_image()
		var pt:Vector2i=item[1]
		var src:=image.get_pixelv(pt)
		_check(src.a>0.74 and src.is_equal_approx(plate.get_pixelv(pt)),"painted native source pigment preserved at %s"%pt)
	var pole_ink:=Ink.spear.get_image()
	var torso:=Ink.cuirass.get_image()
	var walk:=Ink.march_cuirass.get_image()
	_check(torso.get_pixel(423,144).a<0.02 and torso.get_pixel(357,319).a<0.02 and pole_ink.get_pixel(269,209).a<0.02,"no residual lance head, glove or duplicate helmet")
	_check(walk.get_pixel(319,500).a<0.02 and walk.get_pixel(206,503).a<0.02,"both stationary shoes removed in the gait underlayer")
	var q0:=Motion.pose(Vector2i(0,0),0)
	var q1:=Motion.pose(Vector2i(0,6),0)
	var tip0:=Motion.vertex(Motion.Layer.NEAR_WING,Vector2(25,279),q0)
	var tip1:=Motion.vertex(Motion.Layer.NEAR_WING,Vector2(25,279),q1)
	_check(tip0.distance_to(tip1)>4.5 and Motion.vertex(Motion.Layer.NEAR_WING,Ink.left_root,q1).distance_to(Ink.left_root)<3,"feather tips open naturally while wing root stays under pauldron")
	var pixel:float=Scale.troop_scale(s)*profile.standee_rect().size.y/Ink.canvas.y
	for front in [false,true]:
		var slip:=0.0
		var start:=Vector2.ZERO
		var sole:=Vector2(204,505) if front else Vector2(286,501)
		for i in 17:
			var phase:=float(i)/32 + (0.5 if front else 0.0)
			var q:=Motion.pose(Vector2i(1,roundi(phase*32)%32),0)
			var current:=Motion.vertex(Motion.Layer.FRONT_LEG if front else Motion.Layer.REAR_LEG,sole,q)*pixel+Vector2(phase*profile.gait_cycle_distance,0)
			if i==0: start=current
			slip=maxf(slip,start.distance_to(current))
		_check(slip<0.75,"contact-foot drift %.2f px under the grounded wingbeat"%slip)
	for tex in [Ink.flight,Ink.corona,Ink.feather,Ink.wake]:
		var img:Image=tex.get_image()
		_check(img.get_width()>100 and img.get_pixel(0,0).a==0 and img.get_used_rect().size.x>85,"transparent illustrated holy-lance texture")
	var q:=Motion.pose(Vector2i(1,4),0.0)
	for layer: Motion.Layer in [Motion.Layer.BODY,Motion.Layer.FAR_WING,Motion.Layer.NEAR_WING,Motion.Layer.FRONT_LEG,Motion.Layer.REAR_LEG]:
		var fine:=Motion._mesh(layer,Vector2i(1,4),0.0,q,false)
		var dense:=Motion._mesh(layer,Vector2i(1,4),0.0,q,true)
		_check(fine!=dense and dense.surface_get_array_len(0)<fine.surface_get_array_len(0)*0.50,"dense mesh trims transparent costs but retains each grounded body part")
	var arr:=Motion._spear_plate().surface_get_arrays(0)
	var uv:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV]
	_check(uv[0]==Vector2.ZERO and uv[2]==Vector2.ONE,"spear top / butt oriented like original")
	_finish()
