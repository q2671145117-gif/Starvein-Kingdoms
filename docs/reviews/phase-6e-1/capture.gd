extends "res://docs/reviews/phase-6e-0/capture.gd"
## Native-window knight-age evidence. One rendered frame per two simulation steps
## for 30 fps playback; additionally capture the precise steps at contact.
const ROSTER := [&"knight", &"archer", &"spearman", &"light_cavalry", &"crossbowman", &"catapult", &"captain", &"sharpshooter"]
const Basin := preload("res://scripts/visuals/battlefield_projection.gd")
const CastleArt := preload("res://scripts/visuals/castle_visual_layout.gd")
var recorded: Array[Unit] = []
var ally: Unit
var unit_id: StringName
var skill_tick := -1
var charged_contact := false
var piercing_victims := 0
var desired := OS.get_environment("SV_REVIEW_UNIT")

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
	for kind in model.unit_types.size():
		kinds[model.unit_types[kind].id] = kind
	model.attack_started.connect(_attack_start)
	model.attack_impact.connect(_attack_hit)
	model.skill_performed.connect(_record_skill)
	model.unit_removed.connect(_removed)
	for id: StringName in ROSTER:
		if desired.is_empty() or String(id) in desired.split(","):
			await _film_knight(id)
	_finish()


func _record_skill(u: Unit, skill_id: StringName) -> void:
	if u == subject:
		skill_tick = tick
		_mark(String(skill_id))
		_record(String(skill_id))


func _record(label: String) -> void:
	if not event_file:
		return
	var fields := PackedStringArray()
	for u in recorded:
		fields.append("%s:%d=%.3f" % [u.stats.id, u.serial, u.hp])
	event_file.store_line("%d\t%.4f\t%s\t%s\t%d\t%.2f\t%.2f" % [tick, tick * DT, label, ",".join(fields), model.castle_hp[1], subject.charge_run, subject.charge_left])


func _deploy(id: StringName) -> void:
	var start := Vector2(735, 642)
	var enemy := Vector2(1118, 605)
	if id == &"catapult":
		start = Vector2(1320, 624)
	if id == &"light_cavalry":
		start.x = 703
		enemy.x = 1175
	subject = _unit(id, 0, start)
	recorded = [subject]
	target = null
	ally = null
	match id:
		&"catapult":
			# The gate and its two existing defenders supply a natural siege target.
			pass
		&"captain":
			ally = _unit(&"knight", 0, start + Vector2(46, -38))
			recorded.append(ally)
			target = _unit(&"golem", 1, enemy + Vector2(0, -49))
			recorded.append(target)
		&"sharpshooter":
			# A long-lived squad lets the normal eight-second skill clock run.
			target = _unit(&"golem", 1, enemy)
			recorded.append(target)
		&"spearman", &"archer", &"crossbowman", &"light_cavalry":
			target = _unit(&"golem", 1, enemy)
			recorded.append(target)
		_:
			target = _unit(&"swordsman", 1, enemy)
			recorded.append(target)


func _target_foot() -> Vector2:
	if target:
		return figures._body_foot(target)
	return CastleArt.gate_impact(1, model._castle_edge(1, subject.position.y), model.ages[1])


func _film_knight(id: StringName) -> void:
	event_file = null
	subject = null
	_reset(0)
	unit_id = id
	_deploy(id)
	marks.clear()
	has_mark.clear()
	death_step = -1
	skill_tick = -1
	charged_contact = false
	piercing_victims = 0
	var folder := output.path_join(id)
	DirAccess.make_dir_recursive_absolute(folder)
	event_file = FileAccess.open(folder.path_join("events.tsv"), FileAccess.WRITE)
	event_file.store_line("step\ttime_s\tevent\tunit_hp_by_serial\tred_castle_hp\trun_px\tcharge_cooldown")
	key_file = FileAccess.open(folder.path_join("keyframes.tsv"), FileAccess.WRITE)
	key_file.store_line("label\tstep\tsubject_x\tsubject_y\ttarget_x\ttarget_y")
	model.preparation_left = 0.6
	var frames := 0
	var initial_hp := PackedFloat64Array()
	for u in recorded:
		initial_hp.append(u.hp)
	var previous_hp := initial_hp.duplicate()
	var previous_castle := model.castle_hp[1]
	var first_contact := -1
	var is_trace := mode == "trace"
	var is_stills := mode == "marks"
	var move_tick := -1
	var last_charge := 0.0
	var max_ticks := 780 if id == &"sharpshooter" else 720
	for index in max_ticks:
		tick = index + 1
		if id == &"sharpshooter" and tick == 490:
			# Two reinforcements enter the firing corridor just before her first
			# natural skill. Once deployed all three targets use normal AI.
			var ray := subject.position.direction_to(target.position)
			for n in [1, 2]:
				var reinforcement := _unit(&"golem", 1, target.position + ray * (n * 58.0))
				recorded.append(reinforcement)
				previous_hp.append(reinforcement.hp)
			_record("two-reinforcements")
		arena._physics_process(DT)
		if tick == 15:
			_mark("idle")
		if subject.moving and move_tick < 0:
			move_tick = tick
		if tick == move_tick + 10 and move_tick > 0:
			_mark("stride-a")
		if tick == move_tick + 25 and move_tick > 0:
			_mark("stride-b")
		var hits_recorded := has_mark.has("impact")
		if hits_recorded and first_contact < 0:
			first_contact = tick
		if subject.attack_sequence == 1 and subject.is_attacking():
			var p := subject.attack_progress()
			var timing := subject.stats.attack_timing
			if p >= timing.hit_ratio * 0.76:
				_mark("hold")
			if p >= lerpf(timing.hit_ratio, timing.follow_through_end_ratio, 0.57):
				_mark("recovery")
		if first_contact > 0 and tick == first_contact + 3:
			_mark("after-impact")
		if skill_tick >= 0 and tick == skill_tick + 4:
			_mark("skill-trail")
		if subject.charge_left > last_charge:
			charged_contact = true
			_mark("charge-hit")
			_record("charged-contact")
		last_charge = subject.charge_left
		if subject.charge_run >= subject.stats.charge_distance and subject.stats.charge_distance > 0:
			if not has_mark.has("charge-ready"):
				_record("charge-earned")
			_mark("charge-ready")
		for j in recorded.size():
			var u := recorded[j]
			if previous_hp[j] != u.hp:
				if tick == skill_tick and u.side != subject.side:
					piercing_victims += 1
				_record("post-damage-%d" % u.serial)
				if u == subject:
					_mark("hurt")
				if u == ally and subject.hp > 0 and ally.position.distance_to(subject.position) <= subject.stats.aura_radius:
					_mark("aura-contact")
				previous_hp[j] = u.hp
		if previous_castle != model.castle_hp[1]:
			_mark("gate-impact")
			_record("post-damage-gate")
			previous_castle = model.castle_hp[1]
		if death_step >= 0 and tick == death_step + 12:
			_mark("departure")
		var screen_coords := figures.get_global_transform_with_canvas()
		var foot: Vector2 = screen_coords * figures._body_foot(subject)
		var other := screen_coords * _target_foot()
		for label in marks:
			key_file.store_line("%s\t%d\t%.2f\t%.2f\t%.2f\t%.2f" % [label,tick,foot.x,foot.y,other.x,other.y])
		if not is_trace and ((tick % 2 == 1 and not is_stills) or not marks.is_empty()):
			figures.queue_redraw()
			await RenderingServer.frame_post_draw
			var window := root.get_texture().get_image()
			if tick % 2 == 1 and not is_stills:
				var crop := Rect2i(600,302,690,318) if id != &"catapult" else Rect2i(1185,228,720,410)
				window.get_region(crop).save_jpg(folder.path_join("%04d.jpg" % frames),0.98)
				frames += 1
			for label in marks:
				_check(window.save_webp(folder.path_join("%04d-%s.webp" % [tick,label]),false) == OK, "native frame " + label)
		marks.clear()
		if first_contact < 0 or tick < first_contact + 90:
			continue
		if id == &"sharpshooter" and (skill_tick < 0 or tick < skill_tick + 34):
			continue
		if id == &"captain" and not has_mark.has("aura-contact"):
			continue
		if id == &"knight" and not has_mark.has("hurt"):
			continue
		break
	_check(has_mark.has("idle") and has_mark.has("hold") and has_mark.has("impact") and has_mark.has("recovery"), "windup, contact and follow-through in " + String(id))
	_check(has_mark.has("stride-b"), "actual movement in " + String(id))
	match id:
		&"captain": _check(has_mark.has("aura-contact"), "ally struck within actual guard aura")
		&"light_cavalry": _check(charged_contact, "completed approach charges an actual hit")
		&"catapult": _check(has_mark.has("gate-impact"), "artillery damages enemy castle")
		&"sharpshooter": _check(has_mark.has("skill-trail") and piercing_victims == 3, "real eight-second piercing arrow hits three actual targets")
	_record("end")
	print("FILM %s ticks=%d frames=%d marks=%s" % [id,tick,frames,has_mark])
	event_file.close()
	key_file.close()
	event_file = null
