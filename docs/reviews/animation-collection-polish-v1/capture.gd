extends SceneTree
## Run against either revision; see README. This fixture drives the shipped battle scene.
const Sim := preload("res://scripts/combat/simulation.gd")
const Unit := preload("res://scripts/combat/unit.gd")
const STEP := 1.0 / 60.0
const DUELS := {"swordsman": "knight", "mage": "magic_swordsman", "wyvern": "sky_warrior"}
var arena
var figures
var model: Sim
var subject: Unit
var opponent: Unit
var mode: String
var output: String
var only := ""
var tick := -1
var footage: Array = []
var gait_samples: Array = []
var events: Array = []
var death := -1
var first_impact := -1
var folder: String
var last_focus: Vector2
var summoning := false
var observer_side := 0

## Inspection-only camera variant: render only the chosen side's bodies. Model,
## projectiles, effects, and actual hit/removal signals still run for both teams.
class SingleSideFigures extends "res://scripts/combat/battle_figures.gd":
	var observer_side := 0

	func _drawing_order() -> Array[Unit]:
		var visible_units: Array[Unit] = []
		for unit in super._drawing_order():
			if unit.side == observer_side:
				visible_units.append(unit)
		return visible_units

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		printerr("Expected output directory and film, trace or profile")
		quit(2)
		return
	output = args[0]
	mode = args[1]
	if args.size() > 2:
		only = args[2]
	DirAccess.make_dir_recursive_absolute(output)
	var settings := root.get_node("GameSettings")
	settings.solo = false
	settings.battle_rules.guide_enabled = false
	settings.preparation_seconds = 0
	settings.battle_rules.collection_seconds = 5.0
	if mode in ["detail", "red", "feet"]:
		observer_side = 1 if mode == "red" else 0
		var packed := load("res://scenes/combat/kingdom_battle.tscn") as PackedScene
		var scene := packed.instantiate()
		var observer := scene.get_node("BattleView/Figures")
		observer.set_script(SingleSideFigures)
		observer.observer_side = observer_side
		change_scene_to_node(scene)
	else:
		change_scene_to_file("res://scenes/combat/kingdom_battle.tscn")
	await scene_changed
	arena = current_scene
	arena.set_physics_process(false)
	figures = arena.get_node("BattleView/Figures")
	model = arena.model
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Master"), true)
	if mode == "profile":
		await profile()
	else:
		bind_events()
		for id: String in DUELS:
			if only.is_empty() or only == id:
				await run_duel(id)
	subject = null
	opponent = null
	arena.queue_free()
	await arena.tree_exited
	model = null
	figures = null
	await root.get_node("AudioManager").drain()
	quit()

func kind(id: String) -> int:
	for i in model.unit_types.size():
		if model.unit_types[i].id == id:
			return i
	assert(false, id)
	return -1

func enter_age(age: int) -> void:
	for cycle in [0, 7, 15][age]:
		arena._physics_process(5.0)
		for side in 2:
			var q: Dictionary = model.active_questions[side]
			assert(not q.is_empty())
			model.answer_question(side, q.token, q.correct, q.ore_id)
		arena._physics_process(1.5)
	assert(model.ages[0] == age and model.ages[1] == age)

func spawn(side: int, id: String, position: Vector2) -> Unit:
	var index := kind(id)
	assert(model.summon(side, index), "Summon rejected: " + id)
	var unit: Unit = model.units.back()
	unit.position = position
	return unit

func bind_events() -> void:
	model.attack_started.connect(func(u, seq):
		if u == subject: event("windup", [seq]))
	model.attack_impact.connect(func(u, seq, hit):
		if u == subject:
			event("impact", [seq, hit])
			if hit and first_impact < 0: first_impact = tick)
	model.attack_finished.connect(func(u, seq, cancelled):
		if u == subject: event("recovery_end", [seq, cancelled]))
	model.attacked.connect(func(side, type, origin, target):
		if subject and side == subject.side and type == subject.kind:
			event("release", [origin.x, origin.y, target.x, target.y]))
	model.skill_performed.connect(func(u, action):
		if u == subject: event("skill", [String(action)]))
	model.skill_effect.connect(func(u, action, origin, target, extent):
		if u == subject: event("skill_fx", [String(action), origin.x, origin.y, target.x, target.y, extent]))
	model.damage_settled.connect(func(victim, loss, category, blocked):
		if victim == subject or victim == opponent:
			event("hurt" if victim == subject else "enemy_damage", [loss, String(category), blocked]))
	model.unit_removed.connect(func(u):
		if u == subject:
			death = tick
			event("death", []))

func event(label: String, data: Array) -> void:
	if not summoning:
		events.append([tick, label, data])

func run_duel(id: String) -> void:
	summoning = true
	subject = null
	opponent = null
	seed(5643)
	arena._restart()
	enter_age(model.unit_types[kind(id)].minimum_age)
	# Fixed starting positions let the actual target acquisition and windup run in view.
	var start_x := 735 if observer_side == 0 else 1920 - 735
	var end_x := 1160 if observer_side == 0 else 1920 - 1160
	subject = spawn(observer_side, id, Vector2(start_x, 617))
	opponent = spawn(1 - observer_side, DUELS[id], Vector2(end_x, 630))
	# For the preparation shot the unit is actually stationary. The normal scene
	# continues its visual and clock updates until preparation expires.
	model.preparation_left = 2.0
	events = []
	footage = []
	gait_samples = []
	death = -1
	first_impact = -1
	summoning = false
	folder = output.path_join(id)
	DirAccess.make_dir_recursive_absolute(folder)
	for step_index in 1200:
		tick = step_index
		arena._physics_process(STEP)
		if step_index % 2 == 0:
			var p: Vector2 = figures.to_global(figures._body_foot(subject))
			if death < 0: last_focus = p
			var row := [tick, roundi(last_focus.x), roundi(last_focus.y),
					subject.moving, subject.is_attacking(), snappedf(subject.attack_progress(), 0.001),
					snappedf(subject.hp, 0.01), snappedf(subject.hurt_flash, 0.001), death >= 0]
			footage.append(row)
			if subject.moving and death < 0:
				gait_samples.append([tick, float(figures._state_for(subject).gait_cycles)])
			var record := mode in ["film", "detail", "red"] or (mode == "feet" and tick >= 118 and tick <= 190)
			if record:
				await RenderingServer.frame_post_draw
				var image: Image = root.get_texture().get_image()
				assert(image.get_size() == Vector2i(1920, 1080))
				var box := Rect2i(clampi(roundi(last_focus.x) - (190 if observer_side == 0 else 300), 0, 1430),
						clampi(roundi(last_focus.y) - 195, 0, 815), 490, 265)
				image.get_region(box).save_jpg(folder.path_join("%04d.jpg" % tick), 0.96)
				if tick == 90 or (death >= 0 and tick - death <= 1) or (first_impact > 0 and tick - first_impact in [5, 6]):
					image.save_jpg(folder.path_join("full-%04d.jpg" % tick), 0.94)
		if death >= 0 and tick >= death + 54: break
	write_data(folder.path_join("trace.json"), {"events": events, "frames": footage,
			"units": [id, DUELS[id]], "simulation_hz": 60, "capture_hz": 30,
			"gait_samples": gait_samples, "graphic_size": [1920,1080], "crop_native_px": [490,265], "death_tick": death})
	print("DUEL ", id, " death=", death, " frames=", footage.size(), " events=", events.size())

func write_data(path: String, value: Dictionary) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(value))
	file.close()

func profile() -> void:
	seed(5643)
	arena._restart()
	# Mixed-era profile fixture, intentionally not a normal storefront transaction.
	# Fixed ranks put all three pilot kinds in motion and contact on each side.
	var n := 0
	for side in 2:
		for rank in 3:
			for id: String in DUELS:
				var k := kind(id)
				var pos := Vector2(760 + 430 * side + rank * 10, 480 + 65 * (n % 3) + rank * 12)
				model.units.append(Unit.new(100 + n, side, k, model.unit_types[k], pos))
				n += 1
	for warmup in 90:
		arena._physics_process(STEP)
		await RenderingServer.frame_post_draw
	var intervals: Array = []
	var calls: Array = []
	var active: Array = []
	var previous := Time.get_ticks_usec()
	for frame in 180:
		arena._physics_process(STEP)
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		intervals.append(now - previous)
		previous = now
		calls.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		active.append(model.units.size())
	write_data(output.path_join("profile.json"), {
		"frame_interval_us": intervals, "draw_calls": calls, "models_alive": active,
		"adapter": RenderingServer.get_video_adapter_name(), "window": [root.size.x, root.size.y],
		"warmup_frames": 90, "sample_frames": 180, "initially_deployed": n})
	print("PROFILE ", intervals.size(), " drawn frames")
