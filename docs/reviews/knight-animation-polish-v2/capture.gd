extends "res://docs/reviews/animation-collection-polish-v1/capture.gd"
## Deterministic recording of the production Godot scene and model, at 60 Hz.
const ROSTER := ["knight", "spearman", "light_cavalry", "captain", "archer",
	"crossbowman", "catapult", "sharpshooter"]
const SEED := 14053
const SHOOTERS := ["archer", "crossbowman", "sharpshooter", "catapult"]
const WARMUP_FRAMES := 45
const PROFILE_FRAMES := 600
const AudioCatalog := preload("res://scripts/audio/audio_catalog.gd")

var participants: Array[Unit]
var snapshots: Array
var view_states: Array
var opponent_count := 0
var first_contact := -1
var first_recovery := -1
var pierced_at := -1
var reference_trace_directory := ""


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or args[1] not in ["film-blue", "film-red", "trace-blue", "trace-red", "profile", "trace-profile"]:
		printerr("Expected output directory, mode and optional unit ID")
		quit(2)
		return
	output = args[0]
	mode = args[1]
	if args.size() > 2:
		only = args[2]
	if args.size() > 3:
		reference_trace_directory = args[3]
	observer_side = 1 if mode.ends_with("-red") else 0
	DirAccess.make_dir_recursive_absolute(output)
	var settings := root.get_node("GameSettings")
	settings.solo = false
	settings.battle_rules.guide_enabled = false
	settings.preparation_seconds = 0
	if mode.ends_with("profile"):
		# Measure the visual workload without timing Dummy audio decoding.
		root.get_node("AudioManager").install_catalog(AudioCatalog.new())
	change_scene_to_file("res://scenes/combat/kingdom_battle.tscn")
	await scene_changed
	arena = current_scene
	arena.set_physics_process(false)
	figures = arena.get_node("BattleView/Figures")
	model = arena.model
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Master"), true)
	if mode.ends_with("profile"):
		await profile()
	else:
		bind_review_events()
		for id: String in ROSTER:
			if only.is_empty() or id in only.split(","):
				await run_duel(id)
	subject = null
	opponent = null
	participants.clear()
	arena.queue_free()
	await arena.tree_exited
	model = null
	figures = null
	await root.get_node("AudioManager").drain()
	quit()


func bind_review_events() -> void:
	model.attack_started.connect(func(unit, sequence):
		if unit == subject: event("windup", [sequence]))
	model.attack_impact.connect(func(unit, sequence, did_hit):
		if unit == subject:
			event("impact", [sequence, did_hit])
			if did_hit and first_contact < 0: first_contact = tick)
	model.attack_finished.connect(func(unit, sequence, cancelled):
		if unit == subject:
			event("recovery_end", [sequence, cancelled])
			if first_contact >= 0 and first_recovery < 0: first_recovery = tick)
	model.attacked.connect(func(side, type, origin, target):
		if subject and side == subject.side and type == subject.kind:
			event("release", [origin.x, origin.y, target.x, target.y]))
	model.damage_settled.connect(func(victim, loss, category, blocked):
		if victim in participants:
			event("damage", [victim.stats.id, victim.side, victim.serial, loss, category, blocked]))
	model.castle_damage_settled.connect(func(side, loss, point, category):
		event("castle_damage", [side, loss, point.x, point.y, category]))
	model.piercing_fired.connect(func(side, origin, last_hit):
		if subject and side == subject.side:
			event("piercing", [origin.x, origin.y, last_hit.x, last_hit.y])
			if pierced_at < 0: pierced_at = tick)
	model.skill_performed.connect(func(unit, action):
		if unit == subject: event("skill", [action]))
	model.unit_removed.connect(func(unit):
		if unit in participants: event("removed", [unit.side, unit.serial]))


func deploy(side: int, id: String, at: Vector2) -> Unit:
	var index := kind(id)
	var unit := Unit.new(1000 + opponent_count, side, index, model.unit_types[index], at)
	opponent_count += 1
	model.units.append(unit)
	return unit


func mirrored(point: Vector2, side: int) -> Vector2:
	return Vector2(1920.0 - point.x, point.y) if side == 1 else point


func frame_selection(id: String) -> Dictionary:
	if reference_trace_directory.is_empty():
		return {}
	var path := reference_trace_directory.path_join(id).path_join("trace.json")
	var baseline: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var selected := {}
	if OS.get_environment("SV_REVIEW_IMPACT_RETAKE") == "1":
		# The motion exposures have already been recorded. Only the
		# corrected hit effects need new source pixels at the same ticks.
		for record in baseline.events:
			if record[1] in ["release", "skill"]:
				for frame in range(maxi(int(record[0]) - 1, 20), int(record[0]) + 38):
					selected[frame] = true
		return selected
	var first := -1
	for record in baseline.events:
		if record[1] == "windup":
			first = int(record[0])
			break
	assert(first > 0)
	if observer_side == 0:
		for frame in range(34, int(baseline.first_recovery) + 14, 2):
			selected[frame] = true
	else:
		# Record a short red approach segment for checking hoof/pivot phase.
		for frame in range(36, mini(first, 135), 2):
			selected[frame] = true
	var last := int(baseline.first_recovery) + 14
	if observer_side == 1:
		last = mini(last, int(baseline.first_contact) + 40)
	for frame in range(maxi(first - 12, 20), last):
		selected[frame] = true
	if baseline.pierced_at >= 0:
		for frame in range(int(baseline.pierced_at) - 20, int(baseline.pierced_at) + 24):
			selected[frame] = true
	return selected


func run_duel(id: String) -> void:
	summoning = true
	subject = null
	opponent = null
	seed(SEED)
	arena._restart()
	opponent_count = 0
	model.preparation_left = 0.58
	events = []
	snapshots = []
	view_states = []
	first_contact = -1
	first_recovery = -1
	pierced_at = -1
	var start := Vector2(710, 635)
	var end := Vector2(1185, 603)
	if id == "light_cavalry":
		start.x = 680
		end.x = 1200
	elif id == "catapult":
		start = Vector2(1190, 620)
	subject = deploy(observer_side, id, mirrored(start, observer_side))
	participants = [subject]
	if id != "catapult":
		opponent = deploy(1 - observer_side, "swordsman" if id == "knight" else "golem", mirrored(end, observer_side))
		participants.append(opponent)
	if id == "captain":
		participants.append(deploy(observer_side, "knight", mirrored(start + Vector2(34, -38), observer_side)))
	summoning = false
	var folder := output.path_join(id)
	DirAccess.make_dir_recursive_absolute(folder)
	var use_window := mode.begins_with("film")
	var selected := frame_selection(id)
	var clip_end := 650 if id == "sharpshooter" else 590
	for step in clip_end:
		tick = step
		if id == "sharpshooter" and step == 530 and subject.hp > 0:
			# Add ordinary opposing targets near the first natural piercing
			# opportunity. Their HP, target selection and pathing are live.
			for offset: float in [126.0, 178.0, 231.0]:
				var gap := Vector2(offset if observer_side == 0 else -offset, 0)
				participants.append(deploy(1 - observer_side, "golem", subject.position + gap))
			event("reinforcements", [])
		arena._physics_process(STEP)
		var row: Array = [tick, model.castle_hp.duplicate()]
		for unit in participants:
			row.append([unit.serial, unit.side, unit.stats.id, unit.position.x, unit.position.y,
				unit.hp, unit.facing, unit.attack_progress(), unit.attack_sequence, unit.moving,
				unit.charge_run, unit.charge_left, model.units.has(unit)])
		snapshots.append(row)
		var state = figures._state_for(subject)
		var focus: Vector2 = figures.get_global_transform_with_canvas() * figures._body_foot(subject)
		view_states.append([state.action, state.gait_cycles, focus.x, focus.y])
		if use_window and step >= 20 and (selected.is_empty() or selected.has(step)):
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			assert(image.get_size() == Vector2i(1920, 1080))
			# Native view pixels. The capture tracks the same arena foot
			# position in both versions, including while actors render recoil.
			var left := roundi(focus.x) - (393 if observer_side == 1 else 157)
			if id == "catapult":
				left = roundi(focus.x) - (462 if observer_side == 1 else 88)
			var top := clampi(roundi(focus.y) - 190, 0, 1080 - 250)
			var crop := Rect2i(clampi(left, 0, 1920 - 550), top, 550, 250)
			var clip_image := image.get_region(crop)
			clip_image.save_jpg(folder.path_join("%04d.jpg" % tick), 0.96)
			if step == first_contact or step == pierced_at:
				image.save_webp(folder.path_join("wide-%04d.webp" % tick), false, 0.93)
		if id == "sharpshooter" and pierced_at >= 0 and step >= pierced_at + 34:
			break
		if id != "sharpshooter" and first_recovery >= 0 and step >= first_recovery + 14:
			break
	var data := {"mode": mode, "unit": id, "side": observer_side, "window": [1920, 1080],
		"hz": 60, "first_contact": first_contact, "first_recovery": first_recovery,
		"pierced_at": pierced_at, "events": events, "model": snapshots, "visual": view_states}
	write_data(folder.path_join("trace.json"), data)
	print("DUEL %s side=%d ticks=%d contact=%d recovery=%d pierce=%d" %
		[id, observer_side, snapshots.size(), first_contact, first_recovery, pierced_at])


func profile() -> void:
	seed(SEED)
	arena._restart()
	opponent_count = 0
	# Every scoped kind is deployed once per side. Four infantry spots use
	# the remaining cap in the stock 30-population default.
	var position_by_kind := [Vector2(655, 476), Vector2(684, 615), Vector2(653, 540),
		Vector2(702, 570), Vector2(596, 508), Vector2(570, 658),
		Vector2(565, 578), Vector2(624, 626)]
	for side in 2:
		for i in ROSTER.size():
			deploy(side, ROSTER[i], mirrored(position_by_kind[i], side))
		for i in 4:
			deploy(side, "swordsman", mirrored(Vector2(700.0 - 24 * i, 500 + 72 * i), side))
		assert(model.population_used(side) == model.population_limit(side))
	var initially_deployed := model.units.size()
	var attacks := [0]
	var skills := {}
	var graphical := mode == "profile"
	model.attacked.connect(func(_side, _kind, _origin, _target): attacks[0] += 1)
	model.skill_performed.connect(func(_unit, action): skills[action] = skills.get(action, 0) + 1)
	for warmup in WARMUP_FRAMES:
		arena._physics_process(STEP)
		if graphical:
			await RenderingServer.frame_post_draw
	var elapsed_us := []
	var simulation_us := []
	var draw_calls := []
	var active := []
	var movement := []
	var previous := Time.get_ticks_usec()
	for frame in PROFILE_FRAMES:
		var start := Time.get_ticks_usec()
		arena._physics_process(STEP)
		simulation_us.append(Time.get_ticks_usec() - start)
		if graphical:
			await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		elapsed_us.append(now - previous)
		previous = now
		draw_calls.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		active.append(model.units.size())
		var moving := 0
		for unit in model.units:
			moving += int(unit.moving)
		movement.append(moving)
	write_data(output.path_join("profile.json"), {
		"frame_interval_us": elapsed_us, "simulation_and_submit_us": simulation_us, "draw_calls": draw_calls,
		"models_alive": active, "moving_units": movement, "attack_signals": attacks[0], "skill_signals": skills,
		"initially_deployed": initially_deployed, "population_limit_per_side": model.population_limit(0),
		"window": [root.size.x, root.size.y], "warmup_frames": WARMUP_FRAMES, "sample_frames": PROFILE_FRAMES,
		"renderer": RenderingServer.get_current_rendering_method(), "adapter": RenderingServer.get_video_adapter_name(),
		"texture_bytes_at_end": int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)),
		"buffer_bytes_at_end": int(Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED))})
	print("PROFILE %d samples, %d attacks, skills %s" % [elapsed_us.size(), attacks[0], skills])
