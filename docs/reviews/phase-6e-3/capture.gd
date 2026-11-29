extends "res://docs/reviews/phase-6e-2/capture.gd"
## Only initial placement is authored. Actors, skills, casualties and healing use
## the normal F5 duel and advance one production simulation step at a time.
const LEGENDARY := [&"templar", &"frost_giant", &"wyvern", &"sky_warrior", &"thunder_giant", &"phoenix", &"star_cannon", &"dragon_king", &"star_queen"]
var healed_targets := {}
var lightning_links := 0

func _run() -> void:
	var settings := root.get_node("GameSettings")
	settings.solo = false
	settings.voice_enabled = false
	settings.preparation_seconds = 0
	settings.battle_rules.guide_enabled = false
	change_scene_to_file(ARENA)
	if not await _expect_scene(ARENA):
		_finish()
		return
	arena = current_scene
	arena.set_physics_process(false)
	model = arena.model
	figures = arena.get_node("BattleView/Figures")
	for k in model.unit_types.size():
		kinds[model.unit_types[k].id] = k
	model.attack_started.connect(_attack_start)
	model.attack_impact.connect(_attack_hit)
	model.skill_performed.connect(_cast)
	model.skill_effect.connect(_skill_path)
	model.health_restored.connect(_heal)
	model.unit_removed.connect(_removed)
	var list := LEGENDARY.duplicate()
	list.append(&"dragon_breath")
	list.append(&"mixed")
	for id: StringName in list:
		if selected.is_empty() or String(id) in selected.split(","):
			if mode.begins_with("exit-"):
				if id in LEGENDARY: await _departure(id)
			else: await _film(id)
	_finish()

func _reset(_age: int) -> void:
	healed_targets.clear()
	lightning_links = 0
	super._reset(2)

func _deploy(id: StringName) -> void:
	if id == &"mixed":
		for side in 2:
			for i in LEGENDARY.size():
				var x := 880.0 - floori(i/3.0)*62
				if LEGENDARY[i] == &"dragon_king": x = 916
				var u := _add(LEGENDARY[i],side,x if side == 0 else 1920.0-x,550+(i%3)*55)
				if i == 0:
					if side == 0: subject = u
					else: target = u
		return
	var start_x := 1310 if id == &"star_cannon" else 730
	if id == &"star_queen": start_x = 745
	subject = _add(&"dragon_king" if id == &"dragon_breath" else id,0,start_x,640)
	match id:
		&"templar":
			target = _add(&"golem",1,1020,617)
		&"frost_giant":
			target = _add(&"golem",1,1020,622)
		&"wyvern":
			target = _add(&"archer",1,1130,623)
		&"sky_warrior":
			target = _add(&"griffin",1,999,605)
			_add(&"golem",1,990,635)
		&"thunder_giant", &"dragon_king":
			target = _add(&"golem",1,1020,620)
			_add(&"golem",1,1056,579)
			_add(&"golem",1,1058,661)
		&"dragon_breath":
			target = _add(&"golem",1,835,635)
			_add(&"golem",1,850,592)
			_add(&"golem",1,850,680)
		&"phoenix":
			target = _add(&"sky_warrior",1,1030,623)
		&"star_queen":
			target = _add(&"knight",0,850,577)
			_add(&"knight",0,850,622)
			_add(&"knight",0,850,667)
			_add(&"archmage",1,980,617)

func _skill_path(source: Unit, action: StringName, start: Vector2, end: Vector2, parameter: float) -> void:
	if not event_file or (source != subject and filming != &"mixed"): return
	_record("effect:%s:%.1f,%.1f>%.1f,%.1f:%.3f" % [action,start.x,start.y,end.x,end.y,parameter])
	if filming == &"thunder_giant" and action == &"chain":
		lightning_links += 1
		if lightning_links == 2: _mark("two-hops")

func _heal(u: Unit, amount: float) -> void:
	if not event_file or u.side != 0 or filming not in [&"star_queen",&"mixed"]: return
	healed += amount
	healed_targets[u.serial] = true
	_record("heal#%d:+%.2f" % [u.serial,amount])
	_mark("heal")

func _attack_hit(u: Unit, seq: int, connected: bool) -> void:
	super._attack_hit(u,seq,connected)
	if u == subject and connected:
		if filming == &"phoenix" and u.reborn: _mark("reborn-hit")
		if filming == &"sky_warrior" and u.attack_target:
			var victim: Unit = u.attack_target.get_ref()
			if victim and victim.stats.layer == BattleModel.Stats.AIR:
				_mark("anti-air")
				_record("air#%d:x%.2f" % [victim.serial,u.stats.air_multiplier])

func _observe(id: StringName) -> void:
	super._observe(id)
	if id == &"dragon_breath" and has_mark.get("breath",-1) == tick:
		var hurt_by_breath := 0
		for u in roster:
			if u.side != subject.side and is_equal_approx(u.hp, u.stats.max_hp - subject.stats.breath_damage): hurt_by_breath += 1
		if hurt_by_breath == 3: _mark("three-victims")
	if id == &"templar" and subject.effects.shield_hp > 0 and not has_mark.has("shield"):
		_mark("shield")
		_record("self-barrier:%.2f:%.2fs" % [subject.effects.shield_hp,subject.effects.shield_left])
	if id == &"wyvern":
		if subject.charge_run >= subject.stats.charge_distance: _mark("charged")
		if subject.charge_left > 0 and not has_mark.has("dive-hit"):
			_mark("dive-hit")
			_record("dive:x%.2f" % subject.stats.charge_multiplier)
	if id == &"star_cannon" and model.castle_hp[1] < model.rules.castle_health:
		if not has_mark.has("gate"): _record("gate-hit")
		_mark("gate")
	if id == &"star_queen":
		for u in roster:
			if u.side == subject.side and u != subject and u.effects.shield_hp > 0 and not has_mark.has("ally-shield"):
				_mark("ally-shield")
				_record("shield#%d:%.2f:%.2fs" % [u.serial,u.effects.shield_hp,u.effects.shield_left])
	if id == &"phoenix" and death_step > 0 and tick == death_step + 10: _mark("final-departure")
	if id == &"phoenix" and subject.reborn and not has_mark.has("new-life"):
		_mark("new-life")
		_record("new-life:%.2f" % subject.hp)
	for k in ["chain","breath","new-life","dive-hit","shield","siege","ally-shield","reborn-hit"]:
		if has_mark.has(k) and tick == int(has_mark[k])+5: _mark(k+"-trail")

func _needed(id: StringName) -> Array:
	match id:
		&"templar": return ["impact","shield-trail"]
		&"frost_giant": return ["impact","frost"]
		&"wyvern": return ["impact","charged","dive-hit-trail"]
		&"sky_warrior": return ["impact","anti-air"]
		&"thunder_giant": return ["impact","chain-trail","two-hops"]
		&"phoenix": return ["impact","new-life-trail","reborn-hit-trail","final-departure"]
		&"star_cannon": return ["impact","gate","siege-trail"]
		&"dragon_king": return ["impact","breath-trail"]
		&"dragon_breath": return ["impact","three-victims","breath-trail"]
		&"star_queen": return ["impact","blessing-trail","heal","ally-shield-trail"]
		_: return ["impact","breath","chain","blessing","heal"]

func _film(id: StringName) -> void:
	subject = null
	target = null
	event_file = null
	filming = id
	_reset(2)
	roster.clear()
	previous.clear()
	marks.clear()
	has_mark.clear()
	healed = 0.0
	_deploy(id)
	var folder := output.path_join(id)
	DirAccess.make_dir_recursive_absolute(folder)
	event_file = FileAccess.open(folder.path_join("events.tsv"),FileAccess.WRITE)
	event_file.store_line("step\ttime_s\tevent\thp_at_observation\tred_castle_hp")
	key_file = FileAccess.open(folder.path_join("keyframes.tsv"),FileAccess.WRITE)
	key_file.store_line("label\tstep\tsubject_x\tsubject_y\ttarget_x\ttarget_y")
	model.preparation_left = 0.6
	var frames := 0
	var stop := -1
	var required := _needed(id)
	for i in 1370:
		tick = i+1
		arena._physics_process(DT)
		_observe(id)
		var transform := figures.get_global_transform_with_canvas()
		var foot: Vector2 = transform * figures._body_foot(subject)
		var other := transform * _target_pos()
		for label in marks:
			key_file.store_line("%s\t%d\t%.2f\t%.2f\t%.2f\t%.2f" % [label,tick,foot.x,foot.y,other.x,other.y])
		if mode != "trace" and ((tick%2 == 1 and mode != "marks") or not marks.is_empty()):
			figures.queue_redraw()
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			if tick%2 == 1 and mode != "marks":
				var region := Rect2i(570,164,768,480)
				if id == &"star_cannon": region = Rect2i(1170,178,740,460)
				elif id == &"mixed": region = Rect2i(0,0,1920,1080)
				image.get_region(region).save_jpg(folder.path_join("%04d.jpg" % frames),0.97)
				frames += 1
			for label in marks:
				_check(image.save_webp(folder.path_join("%04d-%s.webp" % [tick,label]),false) == OK, "native frame "+label)
		marks.clear()
		if stop < 0 and required.all(func(key): return has_mark.has(key)):
			stop = maxi(tick + 66, 750 if id == &"mixed" else 222)
		if stop > 0 and tick >= stop: break
	_check(required.all(func(key): return has_mark.has(key)), "real outcome "+String(id)+" required="+str(required))
	_check(has_mark.has("idle") and (has_mark.has("stride") or id == &"dragon_breath") and has_mark.has("hold"), "actual animation states "+String(id))
	_record("end")
	print("FILM %s step=%d frames=%d heals=%.2f marks=%s" % [id,tick,frames,healed,has_mark])
	event_file.close()
	key_file.close()
	event_file = null
