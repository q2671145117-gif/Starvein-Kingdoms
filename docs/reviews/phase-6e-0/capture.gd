extends "res://tests/smoke.gd"
## Run with --script and SV_REVIEW_OUT outside the project. This fixture deploys
## real units at repeatable positions, then advances the normal arena at 60 Hz.
const ARENA := "res://scenes/combat/kingdom_battle.tscn"
const Unit := BattleModel.Unit
const DT := 1.0 / 60.0
const SUBJECTS := [&"swordsman", &"mage", &"wuji_sword_immortal"]
var arena: Control
var model: BattleModel
var figures: Node2D
var output := OS.get_environment("SV_REVIEW_OUT")
var mode := OS.get_environment("SV_REVIEW_MODE")
var kinds := {}
var subject: Unit
var target: Unit
var tick := 0
var event_file: FileAccess
var key_file: FileAccess
var marks := PackedStringArray()
var has_mark := {}
var counts := {}
var serial := 0
var observed_shots := {}
var cast_started := -1
var death_step := -1

func _run() -> void:
	var settings := root.get_node("GameSettings")
	settings.solo = false
	settings.voice_enabled = false
	settings.preparation_seconds = 0
	settings.battle_rules.guide_enabled = false
	settings.battle_rules.preschool_auto_default = false
	settings.battle_rules.assist_preset = BattleModel.Rules.AssistPreset.PRESCHOOL
	change_scene_to_file(ARENA)
	if not await _expect_scene(ARENA):
		_finish()
		return
	arena = current_scene
	arena.set_physics_process(false)
	model = arena.model
	figures = arena.get_node("BattleView/Figures")
	if "effect_quality" in figures and OS.has_environment("SV_REVIEW_QUALITY"):
		figures.set("effect_quality",clampi(OS.get_environment("SV_REVIEW_QUALITY").to_int(),0,2))
	for kind in model.unit_types.size(): kinds[model.unit_types[kind].id] = kind
	DirAccess.make_dir_recursive_absolute(output)
	if mode == "stress":
		await _stress()
	else:
		model.attack_started.connect(_attack_start)
		model.attack_impact.connect(_attack_hit)
		model.sword_landed.connect(_sword_landed)
		model.skill_performed.connect(_skill)
		model.unit_removed.connect(_removed)
		for id: StringName in SUBJECTS:
			if mode in ["trace", "marks", "capture", String(id)]:
				await _movie(id)
	_finish()

func _reset(age: int) -> void:
	arena._restart()
	seed(69301)
	for side in 2:
		model.set_auto_enabled(side, false)
		if age: model._gain_experience(side, model.rules.experience_for_age(age), &"math")
	for i in 160: arena._physics_process(DT)
	serial = 1000

func _unit(id: StringName, side: int, at: Vector2) -> Unit:
	var k: int = kinds[id]
	var u := Unit.new(serial, side, k, model.unit_types[k], at)
	serial += 1
	model.units.append(u)
	return u

func _record(label: String) -> void:
	if event_file:
		event_file.store_line("%d\t%.4f\t%s\t%.2f\t%.2f\t%d\t%.1f\t%.1f" % [tick, tick*DT, label, subject.hp, target.hp, subject.sword_art.intent if subject.sword_art else 0, subject.position.x, target.position.x])

func _mark(label: String) -> void:
	if not has_mark.has(label):
		has_mark[label] = tick
		marks.append(label)

func _attack_start(u: Unit, sequence: int) -> void:
	if u == subject:
		_record("start-%d" % sequence)
		if sequence == 1: _mark("windup")

func _attack_hit(u: Unit, sequence: int, connected: bool) -> void:
	if u == subject:
		_record("impact-%d-%s" % [sequence, connected])
		if connected: _mark("impact")

func _sword_landed(shot: BattleModel.SwordFlight.Shot) -> void:
	if shot.source == subject:
		_record("blade-landed-%d" % shot.wave)
		counts[shot.wave] = counts.get(shot.wave, 0) + 1
		if shot.wave == 0 and counts[0] == 3: _mark("three-hits")

func _skill(u: Unit, key: StringName) -> void:
	if u == subject:
		_record(String(key))
		if key == &"sword_array": cast_started = tick

func _removed(u: Unit) -> void:
	if u == subject:
		death_step = tick
		_record("removed")

func _movie(id: StringName) -> void:
	var age := SUBJECTS.find(id)
	_reset(age)
	marks.clear()
	has_mark.clear()
	counts.clear()
	observed_shots.clear()
	cast_started = -1
	death_step = -1
	match id:
		&"swordsman":
			subject = _unit(id,0,Vector2(742,641))
			target = _unit(&"knight",1,Vector2(1080,598))
		&"mage":
			subject = _unit(id,0,Vector2(758,632))
			target = _unit(&"golem",1,Vector2(1045,566))
			_unit(&"swordsman",1,Vector2(1080,576))
		&"wuji_sword_immortal":
			subject = _unit(id,0,Vector2(750,637))
			# Two independently reproducible takes: a readable ranged/support formation
			# for animation review, plus a close melee showing actual occlusion.
			if OS.get_environment("SV_REVIEW_WUJI_CROWD") == "1":
				target = _unit(&"golem",1,Vector2(1045,596))
				_unit(&"golem",1,Vector2(1145,620))
				_unit(&"knight",1,Vector2(1155,550))
				_unit(&"golem",1,Vector2(1170,665))
			else:
				target = _unit(&"star_queen",1,Vector2(1025,590))
				_unit(&"priest",1,Vector2(1115,526))
				_unit(&"priest",1,Vector2(1125,696))
				_unit(&"priest",1,Vector2(1170,619))
	var folder := output.path_join(id)
	DirAccess.make_dir_recursive_absolute(folder)
	event_file = FileAccess.open(folder.path_join("events.tsv"), FileAccess.WRITE)
	event_file.store_line("physics_step\ttime_s\tevent\thero_hp_at_signal\tlocked_test_enemy_hp_at_signal\tintent_at_signal\thero_x\tenemy_x")
	key_file = FileAccess.open(folder.path_join("keyframes.tsv"), FileAccess.WRITE)
	key_file.store_line("label\tstep\tsubject_foot_x\tsubject_foot_y\tenemy_foot_x\tenemy_foot_y")
	var max_ticks := 1170 if age == 2 else 700
	var frames := 0
	var last_hp := subject.hp
	var prior_other_hp := target.hp
	# One second of real preparation shows idle; no synthetic frame or sprite.
	model.preparation_left = 1.0
	for i in max_ticks:
		tick = i+1
		arena._physics_process(DT)
		if tick == 22: _mark("idle")
		if subject.moving and tick % 18 == 1: _mark("advance")
		if subject.moving and has_mark.has("advance") and tick == int(has_mark["advance"]) + 13: _mark("stride-b")
		if subject.attack_sequence == 1 and subject.is_attacking():
			var p := subject.attack_progress()
			if p >= subject.stats.attack_timing.hit_ratio * 0.7: _mark("charge")
			if p > subject.stats.attack_timing.hit_ratio + 0.12: _mark("recovery")
		if subject.hp < last_hp and subject.hp > 0:
			_mark("hurt")
			_record("hurt")
		last_hp = subject.hp
		if prior_other_hp != target.hp:
			_record("post-step-target-hp")
		prior_other_hp = target.hp
		if death_step > 0 and tick == death_step + 12: _mark("departure")
		for shot in model.sword_flight.shots:
			if shot.source == subject and not observed_shots.has(shot):
				observed_shots[shot] = true
				_record("blade-launch-%d" % shot.wave)
			if shot.source == subject and shot.progress() > 0.35: _mark("flight-%d" % shot.wave)
		if cast_started > 0 and tick == cast_started+18: _mark("array")
		for label in marks:
			var foot: Vector2 = figures.get_global_transform_with_canvas() * figures._body_foot(subject)
			var other: Vector2 = figures.get_global_transform_with_canvas() * figures._body_foot(target)
			key_file.store_line("%s\t%d\t%.1f\t%.1f\t%.1f\t%.1f" % [label, tick, foot.x, foot.y, other.x, other.y])
		if mode != "trace" and ((mode != "marks" and tick%3 == 1) or not marks.is_empty()):
			figures.queue_redraw()
			await RenderingServer.frame_post_draw
			var screen := root.get_texture().get_image()
			if mode != "marks" and tick%3 == 1:
				# 20 frames per simulation second. Same native battlefield crop throughout each take.
				var crop := Rect2i(430,300,820,345) if age == 2 else Rect2i(640,310,590,310)
				screen.get_region(crop).save_jpg(folder.path_join("%04d.jpg" % frames), 0.98)
				frames += 1
			for label in marks:
				var path := folder.path_join("%04d-%s.webp" % [tick,label])
				_check(screen.save_webp(path,false) == OK,"native screenshot " + label)
		marks.clear()
		if age == 0 and death_step > 0 and tick >= death_step + 34: break
		if age == 1 and tick > 350 and subject.attack_sequence >= 2: break
		if age == 2 and cast_started > 0 and tick >= cast_started + 131: break
	_check(has_mark.has("impact") and has_mark.has("idle") and has_mark.has("charge"), "real windup and impact " + String(id))
	if age == 0: _check(has_mark.has("hurt") and has_mark.has("departure"), "real swordsman hit and death")
	if age == 2:
		_check(counts.get(0,0) >= 6 and cast_started > 0 and has_mark.has("flight-3"), "six earned intents open three real waves")
		_check(counts.get(1,0) == 4 and counts.get(2,0) == 4 and counts.get(3,0) == 4, "all twelve distinct swords land in this deployment")
	print("FILM %s ticks=%d frames=%d marks=%s landings=%s" % [id,tick,frames,has_mark,counts])
	key_file.close()
	event_file.close()
	event_file = null

func _stress() -> void:
	_reset(2)
	var casters: Array[Unit] = []
	var lineup := [&"swordsman", &"mage", &"knight", &"wyvern", &"golem", &"archer", &"priest", &"frost_giant"]
	for side in 2:
		for i in 60:
			var at := Vector2(862-floori(i/6.0)*42, 489.0+(i%6)*41.0)
			if side == 1: at.x = 1920.0-at.x
			var u := _unit(&"wuji_sword_immortal" if i == 2 else lineup[i%lineup.size()], side, at)
			if u.sword_art: casters.append(u)
	_check(model.population_used(0)==60 and model.population_used(1)==60,"60+60 soldiers using actual population limits")
	for i in 12:
		arena._physics_process(DT)
		await RenderingServer.frame_post_draw
	# A fixed precharged snapshot presents synchronized ultimates during the timed window.
	for u in casters: u.sword_art.intent = u.stats.intent_limit
	var tokens := [model.active_questions[0].token,model.active_questions[1].token]
	var coins := model.crystals.duplicate()
	var points: Array[Vector2] = []
	for side in 2:
		var q: Dictionary = model.active_questions[side]
		var choice: Button = arena.panels[side].get_node("Choice%d" % q.answers.find(q.correct))
		points.append(choice.get_global_rect().get_center())
	var table := FileAccess.open(output.path_join("frame-us.tsv"),FileAccess.WRITE)
	table.store_line("tick\twall_us\tlogic_ui_us\tactive_casts\tlive_flights\tarmy_size")
	var fingers := FileAccess.open(output.path_join("touch.tsv"), FileAccess.WRITE)
	fingers.store_line("step\tblue_token\tred_token\tblue_crystals\tred_crystals\tactive_casts")
	var peak := 0
	var peak_flights := 0
	for i in 108:
		var start := Time.get_ticks_usec()
		if i == 6:
			_touch(1,points[0],true)
			_touch(2,points[1],true)
		if i == 14: _touch(2,points[1],false)
		if i == 28: _touch(1,points[0],false)
		arena._physics_process(DT)
		var logic := Time.get_ticks_usec()-start
		await RenderingServer.frame_post_draw
		var wall := Time.get_ticks_usec()-start
		var active := int(casters[0].sword_art != null and casters[0].sword_art.casting)+int(casters[1].sword_art != null and casters[1].sword_art.casting)
		peak = maxi(peak,active)
		peak_flights = maxi(peak_flights,model.sword_flight.shots.size())
		table.store_line("%d\t%d\t%d\t%d\t%d\t%d" % [i+1,wall,logic,active,model.sword_flight.shots.size(),model.units.size()])
		if i in [0, 6, 14, 28, 107]:
			fingers.store_line("%d\t%d\t%d\t%d\t%d\t%d" % [i+1,model.active_questions[0].token,model.active_questions[1].token,model.crystals[0],model.crystals[1],active])
		if i == 15:
			_check(model.active_questions[0].token == tokens[0] and model.active_questions[1].token != tokens[1],"red touch resolves while blue finger holds")
	_check(model.crystals == [coins[0]+model.rules.correct_answer_reward,coins[1]+model.rules.correct_answer_reward] and model.active_questions[0].token != tokens[0], "both answers receive exactly their one normal reward")
	_check(peak==2 and peak_flights>=8,"simultaneous independent ultimates under load")
	print("STRESS size=%s ticks=108 peak_casts=%d peak_swords=%d survivors=%d" % [root.size,peak,peak_flights,model.units.size()])
