extends "res://docs/reviews/phase-6e-0/capture.gd"
## The movie records the live duel scene. The deployment and input clock are fixed.
const ROSTER := [&"magic_swordsman", &"golem", &"frost_mage", &"griffin", &"priest", &"fire_spirit", &"archmage", &"elf_queen"]
const CastleArt := preload("res://scripts/visuals/castle_visual_layout.gd")
var roster: Array[Unit] = []
var previous: Dictionary = {}
var selected := OS.get_environment("SV_REVIEW_UNIT")
var filming := &""
var healed := 0.0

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
	model.health_restored.connect(_heal)
	model.unit_removed.connect(_removed)
	var scenarios := ROSTER.duplicate()
	scenarios.append(&"mixed")
	for id: StringName in scenarios:
		if selected.is_empty() or String(id) in selected.split(","):
			if mode.begins_with("exit-"):
				if id != &"mixed": await _departure(id)
			else:
				await _film(id)
	_finish()

func _record(label: String) -> void:
	if event_file:
		var states := PackedStringArray()
		for u in roster:
			states.append("%s#%s:%0.2f" % [u.stats.id, u.serial,u.hp])
		event_file.store_line("%d\t%.4f\t%s\t%s\t%d" % [tick,tick*DT,label,",".join(states),model.castle_hp[1]])

func _cast(u: Unit, skill: StringName) -> void:
	if u == subject or filming == &"mixed":
		_record("cast-%s#%d:%s" % [u.stats.id,u.serial,skill])
		_mark(String(skill))

func _heal(u: Unit, amount: float) -> void:
	if not event_file or u.side != 0 or filming not in [&"priest", &"elf_queen", &"mixed"]:
		return
	healed += amount
	_record("heal#%d:+%.2f" % [u.serial,amount])
	_mark("heal")

func _add(id: StringName, side: int, x: float, y: float) -> Unit:
	var u := _unit(id,side,Vector2(x,y))
	roster.append(u)
	return u

func _deploy(id: StringName) -> void:
	if id == &"mixed":
		for side in 2:
			for i in ROSTER.size():
				var x := 846.0 - floori(i / 3.0) * 68
				if ROSTER[i] == &"archmage": x = 918.0
				var u := _add(ROSTER[i],side, x if side == 0 else 1920.0-x,598 if ROSTER[i] == &"archmage" else 547+(i%3)*55)
				if i == 0:
					if side == 0: subject = u
					else: target = u
		return
	subject = _add(id, 0, 1500 if id == &"golem" else 730, 640)
	match id:
		&"golem":
			target = null
		&"magic_swordsman", &"fire_spirit":
			target = _add(&"knight",1,1010,616)
			_add(&"knight",1,1028,641)
		&"frost_mage", &"griffin":
			target = _add(&"griffin" if id == &"frost_mage" else &"golem",1,1090,600)
		&"priest":
			target = _add(&"knight",0,825,615)
			_add(&"golem",1,1058,620)
		&"archmage":
			target = _add(&"golem",1,1044,614)
			_add(&"golem",1,1054,638)
			_add(&"golem",1,1062,593)
			_add(&"crossbowman",1,1104,652)
		&"elf_queen":
			target = _add(&"knight",0,804,612)
			_add(&"knight",0,810,657)
			_add(&"golem",1,1050,605)
			_add(&"golem",1,1056,664)
			_add(&"mage",1,1126,630)

func _target_pos() -> Vector2:
	if target: return figures._body_foot(target)
	return CastleArt.gate_impact(1, model._castle_edge(1,subject.position.y), model.ages[1])

func _observe(id: StringName) -> void:
	if tick == 15: _mark("idle")
	if id == &"mixed" and tick == 364: _mark("melee")
	if id == &"mixed" and tick == 620: _mark("late-engagement")
	if subject.moving and not has_mark.has("move0"):
		_mark("move0")
	if has_mark.has("move0") and tick == int(has_mark.move0)+12: _mark("stride")
	if subject.attack_sequence == 1 and subject.is_attacking():
		var t := subject.stats.attack_timing
		var p := subject.attack_progress()
		if p >= t.hit_ratio * 0.75: _mark("hold")
		if p >= lerpf(t.hit_ratio,t.follow_through_end_ratio,0.50): _mark("recovery")
	for u in roster:
		var old: float = previous.get(u,u.stats.max_hp)
		if u.hp != old:
			_record("hp#%d:%+.2f" % [u.serial,u.hp-old])
			if u == subject and old > u.hp: _mark("hurt")
			if id == &"fire_spirit" and is_equal_approx(old - u.hp,3) and u.effects.burn_left > 0:
				_mark("burn-tick")
			previous[u] = u.hp
		if u == target and u.effects.frost_left > 0 and not has_mark.has("frost"):
			_mark("frost")
			_record("frost#%d:%.2fs:move=%.2f:interval=%.2f" % [u.serial,u.effects.frost_left,u.effects.frost_speed,u.effects.frost_interval])
		if id == &"fire_spirit" and u != target and u.side == 1 and u.effects.burn_left > 0 and target.effects.burn_left > 0 and not has_mark.has("splash-burn"):
			_mark("splash-burn")
			_record("burning#%d+%d:%.2fs" % [target.serial,u.serial,u.effects.burn_left])
		if id == &"elf_queen" and u != subject and u.side == 0 and u.effects.ward_left > 0 and not has_mark.has("protection"):
			_mark("protection")
			_record("ward#%d:%.2fs:reduction=%.2f" % [u.serial,u.effects.ward_left,subject.stats.ward_reduction])
	if id == &"golem" and model.castle_hp[1] < model.rules.castle_health:
		if not has_mark.has("siege"): _record("siege")
		_mark("siege")
	if id == &"archmage" and subject.effects.shield_hp > 0 and not has_mark.has("shield"):
		_mark("shield")
		_record("shield:%.2f:%.2fs" % [subject.effects.shield_hp,subject.effects.shield_left])
	for key in ["impact","cleave","storm","ward","blessing","barrier","heal","burn-tick"]:
		if has_mark.has(key) and tick == int(has_mark[key])+5:
			_mark(key+"-trail")

func _needed(id: StringName) -> Array:
	match id:
		&"magic_swordsman": return ["impact","cleave-trail"]
		&"golem": return ["impact","siege"]
		&"frost_mage": return ["impact","frost"]
		&"griffin": return ["impact","recovery"]
		&"priest": return ["impact","heal-trail"]
		&"fire_spirit": return ["impact","splash-burn","burn-tick"]
		&"archmage": return ["storm-trail","shield","barrier-trail","impact"]
		&"elf_queen": return ["ward-trail","blessing-trail","heal","protection","impact"]
		_: return ["storm","ward","heal","impact"]

func _film(id: StringName) -> void:
	subject = null
	target = null
	event_file = null
	filming = id
	_reset(1)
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
				var region := Rect2i(594,242,720,392)
				if id == &"golem": region = Rect2i(1220,211,694,432)
				elif id == &"mixed": region = Rect2i(0,0,1920,1080)
				image.get_region(region).save_jpg(folder.path_join("%04d.jpg" % frames),0.97)
				frames += 1
			for label in marks:
				_check(image.save_webp(folder.path_join("%04d-%s.webp" % [tick,label]),false) == OK, "native frame "+label)
		marks.clear()
		if stop < 0 and required.all(func(key): return has_mark.has(key)):
			stop = maxi(tick + 66, 685 if id == &"mixed" else 195)
		if stop > 0 and tick >= stop: break
	_check(required.all(func(key): return has_mark.has(key)), "real outcome "+String(id)+" required="+str(required))
	_check(has_mark.has("idle") and has_mark.has("stride") and has_mark.has("hold"), "actual animation states "+String(id))
	_record("end")
	print("FILM %s step=%d frames=%d heals=%.2f marks=%s" % [id,tick,frames,healed,has_mark])
	event_file.close()
	key_file.close()
	event_file = null

## Separate red engagement. First measure the release step, then record its native viewport window.
func _departure(id: StringName) -> void:
	subject = null
	event_file = null
	_reset(1)
	filming = id
	roster.clear()
	marks.clear()
	has_mark.clear()
	death_step = -1
	var start := Vector2(1010, 643)
	subject = _unit(id, 1, start)
	roster.append(subject)
	for i in 6:
		var offset := Vector2((i % 2) * 47, floori(i / 2.0) * 41)
		var shooter := _unit(&"crossbowman", 0, Vector2(804, 571) + offset)
		if i == 0: target = shooter
	var folder := output.path_join(id)
	DirAccess.make_dir_recursive_absolute(folder)
	event_file = FileAccess.open(folder.path_join("exit-events.tsv"), FileAccess.WRITE)
	event_file.store_line("step\ttime_s\tevent\thp_at_observation\tred_castle_hp")
	var range_path := folder.path_join("exit-steps.tsv")
	var trace := mode == "exit-trace"
	var expected := 0 if trace else FileAccess.get_file_as_string(range_path).strip_edges().to_int()
	if not trace and not _check(expected > 0, "read the observed death from trace before capture"):
		return
	var frames := 0
	var prior := subject.hp
	for i in 900:
		tick = i + 1
		arena._physics_process(DT)
		if subject.hp != prior:
			_record("post-injury")
			prior = subject.hp
		if not trace and tick >= expected - 29 and tick <= expected + 37 and (tick - expected + 29) % 2 == 0:
			figures.queue_redraw()
			await RenderingServer.frame_post_draw
			var screen := root.get_texture().get_image()
			var foot: Vector2 = figures.get_global_transform_with_canvas() * figures._body_foot(subject)
			# A fixed size, 1:1 pixel crop tracks the foot throughout this separate take.
			var region := Rect2i(roundi(foot.x)-180,roundi(foot.y)-168,360,190)
			screen.get_region(region).save_jpg(folder.path_join("exit-%03d.jpg" % frames), 0.98)
			frames += 1
		if death_step > 0 and tick == death_step + 37:
			break
	_check(subject.hp <= 0 and not model.units.has(subject) and death_step > 0, "red subject defeated naturally " + String(id))
	if trace:
		var file := FileAccess.open(range_path, FileAccess.WRITE)
		file.store_line(str(death_step))
		file.close()
	else:
		_check(death_step == expected and frames == 34, "fixed sim step across the two renders")
	print("EXIT %s death=%d frames=%d post_release_population=%d" % [id, death_step,frames,model.population_used(1)])
	event_file.close()
	event_file = null
