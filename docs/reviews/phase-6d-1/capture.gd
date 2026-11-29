extends "res://tests/smoke.gd"
## Native graphics acceptance fixture. Run against the checkout under review with an X11/Windows display.
## All setup below applies only to this external SceneTree, never to the production project.
const SCENE := "res://scenes/combat/kingdom_battle.tscn"
const Art := preload("res://scripts/visuals/unit_animation.gd")
const DT := 1.0 / 60.0
const NAMES := ["knight", "magic", "legendary"]
var arena: Control
var sim: BattleModel
var figs: Node2D
var kinds := {}
var hits := [0, 0]
var out := OS.get_environment("SV_CAPTURE_OUT")
var mode := OS.get_environment("SV_CAPTURE_SET")
var native: Vector2i

func _run() -> void:
	var settings := root.get_node("GameSettings")
	settings.solo = false
	settings.battle_rules.assist_preset = BattleModel.Rules.AssistPreset.PRESCHOOL
	settings.battle_rules.preschool_auto_default = false
	settings.battle_rules.guide_enabled = false
	settings.preparation_seconds = 0
	change_scene_to_file(SCENE)
	if not await _expect_scene(SCENE):
		_finish()
		return
	arena = current_scene
	arena.set_physics_process(false)
	sim = arena.model
	figs = arena.get_node("BattleView/Figures")
	native = DisplayServer.window_get_size()
	for k in sim.unit_types.size():
		kinds[sim.unit_types[k].id] = k
	sim.attack_impact.connect(func(u,_n,ok): if ok: hits[u.side] += 1)
	if mode in ["screens", "all", "ages", "knight"]:
		await _age_battle(0, 0)
	if mode in ["screens", "all", "ages"]:
		await _age_battle(1, 1)
		await _age_battle(2, 2)
		await _age_battle(0, 2)
	if mode in ["screens", "all", "effects"]:
		await _deployment()
		await _mixed()
		await _gates()
	if mode in ["screens", "all", "dense", "perf"]:
		await _dense()
	_finish()

func _setup(blue: int, red: int) -> void:
	seed(16060 + 3 * blue + red)
	arena._restart()
	hits = [0, 0]
	for side in 2:
		sim.set_auto_enabled(side, false)
		var age := blue if side == 0 else red
		if age:
			sim._gain_experience(side, sim.rules.experience_for_age(age), &"math")
	arena._refresh(0)

func _step() -> void:
	arena._physics_process(DT)

func _age_battle(blue: int, red: int) -> void:
	_setup(blue, red)
	for side in 2:
		sim.crystals[side] = 50
		for k in sim.unit_types.size():
			if sim.unit_types[k].minimum_age == sim.ages[side]:
				_check(sim.summon(side, k), "paid age roster purchase")
	for tick in 1500:
		_step()
		if hits[0] >= 5 and hits[1] >= 5:
			break
	_check(hits[0] >= 5 and hits[1] >= 5, "live impacts from both armies")
	_check(sim.ages == [blue, red], "expected pair of ages")
	var name := "%s-battle" % NAMES[blue] if blue == red else "mixed-eras"
	await _save(name)

func _unit(id: StringName, side: int, point: Vector2) -> void:
	var kind: int = kinds[id]
	sim.units.append(BattleModel.Unit.new(10_000 + sim.units.size(), side, kind, sim.unit_types[kind], point))

func _deployment() -> void:
	_setup(0, 1)
	for tick in 160: _step()
	sim.crystals.assign([4,4])
	_check(sim.summon(0, kinds[&"swordsman"]) and sim.summon(1, kinds[&"golem"]), "both eras recruit at their own gate")
	for tick in 5: _step()
	await _save("two-gates")

func _mixed() -> void:
	_setup(2, 2)
	for tick in 160: _step()  # Show the settled buildings in the flying / heavy-unit comparison.
	var ids := [&"frost_giant", &"thunder_giant", &"wyvern", &"phoenix", &"star_cannon", &"sky_warrior", &"dragon_king", &"star_queen", &"wuji_sword_immortal"]
	var points := [Vector2(853,550),Vector2(822,690),Vector2(713,468),Vector2(678,628),Vector2(446,687),Vector2(878,479),Vector2(508,508),Vector2(532,612),Vector2(349,556)]
	for side in 2:
		for i in ids.size():
			var p: Vector2 = points[i]
			if side == 1: p.x = 1920 - p.x
			_unit(ids[i], side, p)
	for tick in 360:
		_step()
		if hits[0] and hits[1]:
			break
	_check(hits[0] and hits[1], "titans and airborne forces engaged")
	await _save("titans-and-flight")

func _gates() -> void:
	_setup(0, 1)
	for tick in 160: _step()
	# An undefended approach lets siege units select the enemy gate normally.
	_unit(&"golem", 0, Vector2(1643, 586))
	_unit(&"catapult", 0, Vector2(1450, 657))
	_unit(&"archer", 0, Vector2(1535, 535))
	var saw_arrow := false
	for tick in 180:
		_step()
		if not saw_arrow and not sim.defense.arrows.is_empty():
			var arrow: BattleModel.Defense.Arrow = sim.defense.arrows[0]
			if arrow.elapsed >= arrow.duration * 0.36:
				await _save("tower-arrows")
				saw_arrow = true
		if sim.castle_hp[1] < 300:
			break
	_check(sim.castle_hp[0] == 300 and sim.castle_hp[1] < 300, "actual siege damage on red castle")
	await _save("siege-impact")
	if not saw_arrow:
		for tick in 150:
			_step()
			if not sim.defense.arrows.is_empty():
				var arrow: BattleModel.Defense.Arrow = sim.defense.arrows[0]
				if arrow.elapsed >= arrow.duration * 0.36:
					await _save("tower-arrows")
					saw_arrow = true
					break
	_check(saw_arrow, "castle defenders fire visible arrows")
	var old_hp: Array = sim.castle_hp.duplicate()
	sim._gain_experience(0, 50, &"math")
	sim._gain_experience(1, 100, &"math")
	_check(old_hp == sim.castle_hp and sim.ages == [1,2], "simultaneous different upgrades keep damage")
	for tick in 29: _step()
	await _save("both-evolutions")

func _dense() -> void:
	_setup(2, 2)
	for tick in 160: _step()  # Both assigned eras settle before the matched 120-unit workload.
	var front := [&"knight",&"golem",&"frost_giant",&"templar",&"thunder_giant",&"sky_warrior"]
	var other := [&"wyvern",&"star_cannon",&"swordsman",&"priest",&"griffin",&"archer",&"light_cavalry",&"mage",&"phoenix",&"crossbowman",&"spearman",&"frost_mage",&"magic_swordsman",&"fire_spirit",&"catapult"]
	var heroes := [&"wuji_sword_immortal",&"star_queen",&"dragon_king",&"captain",&"sharpshooter",&"elf_queen",&"archmage"]
	for side in 2:
		for i in 60:
			var id: StringName = front[i % front.size()] if i < 18 else other[(i-18) % other.size()]
			if i >= 53: id = heroes[i-53]
			var p := Vector2(870.0-floorf(i/6.0)*43.0, 486.0+float(i%6)*42.0)
			if side == 1: p.x = 1920-p.x
			_unit(id, side, p)
	for tick in 25: _step()
	_check(sim.population_used(0) == 60 and sim.population_used(1) == 60, "frozen 25th tick has both armies full")
	if mode != "perf":
		await _save("dense-120")
	_geometry()
	if mode == "screens":
		return
	# Advance and draw one physics tick per frame. Discard 12 warmup frames.
	var frame_us: Array[int] = []
	var step_us: Array[int] = []
	for i in 84:
		var start := Time.get_ticks_usec()
		_step()
		var physics := Time.get_ticks_usec() - start
		await RenderingServer.frame_post_draw
		# GL readback is purposefully excluded, except during screenshot saves.
		if i >= 12:
			step_us.append(physics)
			frame_us.append(Time.get_ticks_usec() - start)
	var samples := FileAccess.open(out.path_join("frame-us.tsv"), FileAccess.WRITE)
	samples.store_line("sample	production_tick_ui_us	wall_us")
	for i in frame_us.size():
		samples.store_line("%d	%d	%d" % [i + 1, step_us[i], frame_us[i]])
	samples.close()
	step_us.sort()
	frame_us.sort()
	print("FRAME display=%s n=%d wall_us median=%d p95=%d production_tick_ui_us median=%d p95=%d hits=%s alive=%d" % [
		native, frame_us.size(), frame_us[35], frame_us[68], step_us[35], step_us[68], hits, sim.units.size()])

func _geometry() -> void:
	var rects: Array[Rect2] = []
	var rows: Array = []
	var signature := PackedStringArray()
	for u in sim.units:
		signature.append("%s/%s/%.3f/%.3f/%.3f/%d" % [u.side,u.stats.id,u.position.x,u.position.y,u.hp,u.attack_sequence])
	var static_count := 0
	for u in figs._drawing_order():
		var profile = Art.profile_for(u.stats.id)
		var state = figs._state_for(u)
		if Art.uses_standee(profile, state.action, false, state.skill): static_count += 1
		var tf: Transform2D = figs.get_global_transform_with_canvas() * figs._unit_attachment(u)
		var rect: Rect2 = tf * profile.standee_rect()
		rects.append(rect)
		rows.append([u.serial,u.side,u.stats.id,rect.position.x,rect.position.y,rect.size.x,rect.size.y,tf.x.x < 0,profile.standee_for(u.side).resource_path])
	var overlap := 0
	var severe := 0
	for i in rects.size():
		for j in range(i):
			var area := rects[i].intersection(rects[j]).get_area()
			if area > 0: overlap += 1
			if area >= 0.5 * minf(rects[i].get_area(),rects[j].get_area()): severe += 1
	var f := FileAccess.open(out.path_join("dense-layout.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(rows))
	print("GEOMETRY bodies=%d standee=%d all-pairs=%d severe-pairs=%d digest=%s" % [rows.size(),static_count,overlap,severe,"\n".join(signature).sha256_text()])

func _save(label: String) -> void:
	figs.queue_redraw()
	for f in 3: await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var file := out.path_join("%s-%dx%d.webp" % [label,native.x,native.y])
	_check(frame.get_size()==native and frame.save_webp(file,false)==OK,"native lossless game screenshot "+label)
	print("CAPTURE %s size=%s t=%.3f pop=%s castle=%s ages=%s hit=%s" % [label,native,sim.match_time,[sim.population_used(0),sim.population_used(1)],sim.castle_hp,sim.ages,hits])
