extends "res://tests/smoke.gd"
## Check the visible surfaces (including the original eye, membrane and five
## ribbons), physical-step alignment and one-life trigger in the same test.
const Wings=preload("res://scripts/visuals/legendary_age/sky_motion.gd")
const Rig=preload("res://scripts/visuals/legendary_age/sky_rig.gd")
const Anim=preload("res://scripts/visuals/unit_animation.gd")
const Figures=preload("res://scripts/combat/battle_figures.gd")
const Sim=preload("res://scripts/combat/simulation.gd")
const IDs: Array[StringName]=[&"wyvern",&"phoenix",&"dragon_king"]
const KINDS=[Sim.Stats.Kind.WYVERN,Sim.Stats.Kind.PHOENIX,Sim.Stats.Kind.DRAGON_KING]


func _run() -> void:
	var sim:=Sim.new()
	for i in IDs.size():
		var id:=IDs[i]
		var profile:=Anim.profile_for(id)
		var motion:=profile.active_motion()
		var rig: Rig=motion.DESIGN
		var stats:=sim.unit_types[KINDS[i]]
		_check(rig.unit_id==id and rig.canvas_size==profile.standee_for(0).get_size(),"%s registers its unmodified right-facing source painting" % id)
		_check(stats.layer==Sim.Stats.AIR and stats.can_target(Sim.Stats.GROUND) and stats.can_target(Sim.Stats.AIR)==(i!=0),"%s painted silhouette preserves the actual air/ground masks" % id)
		_check(rig.parts.size()==[3,9,4][i] and rig.parts.has("near") and rig.parts.has("far") and rig.parts.has("body"),"%s has the expected registered planes" % id)
		var hit:=stats.attack_timing.hit_ratio
		var end:=stats.attack_timing.follow_through_end_ratio
		var step:=1.0/(60*sim.normal_attack_cycle(stats))
		var instant := ceili(hit / step - 0.000001)
		var contact: int = Wings.CONTACT if id == &"wyvern" else profile.painted_actions[&"attack"].contact_frame
		_check(Anim.frame_for(profile,&"attack",0,(instant-1)*step,hit,end)<contact,"%s cannot enter the contact pose one tick early" % id)
		_check(Anim.frame_for(profile,&"attack",0,instant*step,hit,end)==contact,"%s contact synchronized to physical step %d" % [id,instant])
		_check(motion.release_anchor(profile).is_equal_approx(Anim.weapon_point(profile,0,instant*step,hit,end)),"%s registered mouth is attached to the real reached key" % id)
		var m0:=Wings.mesh(rig,&"fly",8)
		_check(m0==Wings.mesh(rig,&"fly",8) and m0!=Wings.mesh(rig,&"fly",24),"%s shares sampled meshes across both teams, changes pose on the wingbeat" % id)
		var down:=Wings.posture(rig,&"fly",8)
		var up:=Wings.posture(rig,&"fly",24)
		for far in [false,true]:
			var joint:=rig.far_root if far else rig.near_root
			var tip:=rig.far_tip if far else rig.near_tip
			var key:="far" if far else "near"
			_check(Wings.vertex(rig,joint,key,down).is_equal_approx(Wings.body(rig,joint,down))
					and Wings.vertex(rig,joint,key,up).is_equal_approx(Wings.body(rig,joint,up)), "%s %s wing stays attached through both extremes" % [id,key])
			_check(Wings.vertex(rig,tip,key,down).distance_to(Wings.vertex(rig,tip,key,up))>35,
					"%s distal %s wing has genuinely separate travel" % [id,key])
		var marks:=_compare_ink(rig,profile.standee_for(0).get_image())
		_check(marks.x>750 and marks.y==0,"%s: every solid sampled source pixel occurs in its packed atlas (%s)" % [id,marks])
		if id==&"wyvern":
			_check(motion.has_method(&"draw_charged_impact") and not motion.has_method(&"draw_skill_effect") and stats.charge_distance==110 and stats.charge_multiplier==1.5,
					"wyvern distinguishes the real 110-distance dive from its ordinary contact")
			var chase:=Wings.posture(rig,&"charge",8)
			_check(chase.thrust>down.thrust+.5 and Wings.mesh(rig,&"charge",8)!=m0,"a committed dive carries the head forward and gathers its wings")
		if id==&"phoenix":
			_check(rig.parts.has("halo"),"phoenix's painted cloud solar disc is separately registered")
			var separate: Array[Vector2]=[]
			for f in 5:
				var part:="tail%d" % f
				var at:=Vector2(138,270)
				separate.append(Wings.vertex(rig,at,part,down)-Wings.body(rig,at,down))
				_check(rig.parts.has(part) and Wings.vertex(rig,rig.tail_root,part,up).is_equal_approx(Wings.body(rig,rig.tail_root,up)),
						"phoenix ribbon %d is individually registered and pinned at the rump" % f)
			var distinct:=true
			for f in 4:
				distinct=distinct and separate[f].distance_to(separate[f+1])>.35
			_check(distinct,"all five original coloured tails phase independently")
			_check([Wings.life_stage(0),Wings.life_stage(.099),Wings.life_stage(.10),Wings.life_stage(.249),Wings.life_stage(.25),Wings.life_stage(.404),Wings.life_stage(.405),Wings.life_stage(.649)] ==
					[0,0,1,1,2,2,3,3],"one real rebirth has four successive phases without repeated triggers")
			var feather:=Sim.Unit.new(1,0,KINDS[i],stats,Vector2(700,600))
			feather.hp=0
			_check(feather.try_rebirth(sim.rules.attack_interval_scale) and feather.hp==roundi(stats.max_hp * stats.rebirth_ratio) and feather.reborn,"actual first lethal damage restores the configured share of maximum HP without waiting for its artwork")
			feather.hp=0
			_check(not feather.try_rebirth(sim.rules.attack_interval_scale) and feather.hp==0,"the following lethal strike takes the true death path")
		if id==&"dragon_king":
			var pose = motion.BreathPose
			var mouth: Vector2 = pose.release_point(0)
			_check(motion.skill_release_anchor(profile,&"breath").is_equal_approx(mouth) and not mouth.is_equal_approx(profile.effect_anchor) and pose.release_uvs.size() == 4 and not mouth.is_equal_approx(pose.release_point(1)),
					"heavenly fan uses the actual registered and extended muzzle instead of the old fixed anchor")
			_check(stats.breath_limit==5 and stats.breath_damage==45 and stats.breath_radius==150 and stats.breath_half_angle==35 and stats.breath_cooldown==11, "fan reuses the exact authored cone, damage cap and timer")
	for texture: Texture2D in [Wings.WIND,Wings.CLAW,Wings.SUN,Wings.EGG,Wings.FEATHER,Wings.BOLT,Wings.BREATH,Wings.STAR]:
		var img:=texture.get_image()
		_check(img.get_used_rect().size.x>95 and img.get_used_rect().size.y>57 and img.get_pixel(0,0).a<.19,
				"%s is a distinct transparent painted effect" % texture.resource_path.get_file())
	for side in 2:
		_check_moving_mouth(side)
	_finish()


func _check_moving_mouth(side: int) -> void:
	const STEP = 1.0 / 60.0
	var rules := Sim.Rules.new()
	rules.preparation_seconds = 0
	rules.castle_defense_enabled = false
	var arena := Sim.new(rules)
	var view := Figures.new()
	root.add_child(view)
	view.bind(arena)
	var dragon := Sim.Unit.new(1,side,KINDS[2],arena.unit_types[KINDS[2]],Vector2(940,640))
	var golem := Sim.Stats.Kind.GOLEM
	var rock := Sim.Unit.new(2,1-side,golem,arena.unit_types[golem],
			dragon.position+Vector2(105 if side==0 else -105,-5))
	arena.units.assign([dragon,rock])
	var emitted: Array[Vector2] = []
	arena.skill_effect.connect(func(_u: Sim.Unit, key: StringName, a: Vector2, b: Vector2, _extent: float):
		if key == &"breath": emitted.append(Figures.Basin.ground(b)-Figures.Basin.ground(a)))
	arena.step(STEP)
	view.advance_visuals(STEP)
	var rays := view._effects.filter(func(e): return e.skill_key == &"breath")
	if not _check(rays.size()==1 and emitted.size()==1 and view._state_for(dragon).action==&"attack"
			and rock.hp==rock.stats.max_hp-dragon.stats.breath_damage, "real breath, regular windup and damage in one tick, side %d" % side):
		view.free()
		return
	var fx: Figures.VisualEffect = rays.front()
	var timing := dragon.stats.attack_timing
	var profile := Anim.profile_for(dragon.stats.id)
	var exact := true
	var reach_stable := true
	for i in 16:
		var mouth := view._unit_attachment(dragon)*Anim.weapon_point(profile,0.0,dragon.attack_progress(),
				timing.hit_ratio,timing.follow_through_end_ratio)
		exact = exact and fx.start.distance_to(mouth)<0.01
		reach_stable = reach_stable and (fx.end-fx.start).distance_to(emitted[0])<0.001
		arena.step(STEP)
		view.advance_visuals(STEP)
	_check(exact, "plume stays attached to the actual winding-up jaw for 16 steps, side %d" % side)
	_check(reach_stable, "mouth motion keeps the original cone direction and length on side %d" % side)
	_check(emitted.size()==1 and rock.hp==rock.stats.max_hp-dragon.stats.breath_damage,
			"painting a moving plume produces no extra skill or ordinary damage, side %d" % side)
	view.free()


func _compare_ink(rig: Rig,img: Image) -> Vector2i:
	var atlas:=rig.atlas.get_image()
	var counts:=Vector2i.ZERO
	for y in range(4,img.get_height(),7):
		for x in range(4,img.get_width(),7):
			var ink:=img.get_pixel(x,y)
			if ink.a<.9: continue
			counts.x+=1
			var found:=false
			for i in rig.parts.size():
				var box:=rig.source_box(i)
				var p:=Vector2(x,y)
				if box.has_point(p):
					var saved:=atlas.get_pixelv(Vector2i(rig.uv_origins[i]+p-box.position))
					if saved.is_equal_approx(ink): found=true
			if not found: counts.y+=1
	return counts
