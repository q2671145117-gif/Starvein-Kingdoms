extends "res://docs/reviews/animation-collection-polish-v1/capture.gd"
## Render and log the production battle. Deploy only standard units at explicit
## starting points and let the existing simulation drive every timed attack.
const ROSTER := ["captain", "sharpshooter"]
const SKILLS := {"captain": "royal_judgment", "sharpshooter": "piercing"}
const MAX_STEPS := 2320
const FIXTURE_SEED := 9137
const SIZE := Vector2i(1920, 1080)
const AudioCatalog := preload("res://scripts/audio/audio_catalog.gd")
var participated: Array[Unit] = []
var serial := 1000
var skill := ""
var attacks: Array[int] = []
var casts: Array[int] = []
var states: Array = []
var presentation: Array = []
var schedule: Dictionary = {}
var audio_clock: Array[int] = []
var recorder: AudioEffectRecord
var audio_started: Array = []
var audio_marks: Dictionary = {}

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 4 or args[1] not in ["trace", "film", "sound", "still"] or args[3] not in ROSTER:
		printerr("Expected output dir, trace/film/sound, blue/red, captain/sharpshooter")
		quit(2)
		return
	output = args[0]
	mode = args[1]
	observer_side = 1 if args[2] == "red" else 0
	only = args[3]
	var settings := root.get_node("GameSettings")
	settings.solo = false
	settings.battle_rules.guide_enabled = false
	settings.preparation_seconds = 0
	settings.castle_defense_enabled = false
	if mode != "sound":
		# The fixed-step visual/trace pass does not run on the audio clock.
		# Its separately recorded playback pass keeps the production catalog.
		root.get_node("AudioManager").install_catalog(AudioCatalog.new())
	change_scene_to_file("res://scenes/combat/kingdom_battle.tscn")
	await scene_changed
	arena = current_scene
	arena.set_physics_process(false)
	figures = arena.get_node("BattleView/Figures")
	model = arena.model
	var master := AudioServer.get_bus_index(&"Master")
	AudioServer.set_bus_mute(master, mode != "sound")
	bind_capture_events()
	if mode == "sound":
		recorder = AudioEffectRecord.new()
		recorder.format = AudioStreamWAV.FORMAT_16_BITS
		AudioServer.add_bus_effect(master, recorder)
		root.get_node("AudioManager").event_started.connect(func(cue: StringName, side: int):
			audio_started.append([tick, String(cue), side]))
	await exercise(only)
	if recorder:
		AudioServer.remove_bus_effect(master, AudioServer.get_bus_effect_count(master) - 1)
		recorder = null
	# Stop current mix before freeing the scene. The battle exit hook should
	# not start a transient menu stream in this one-shot review process.
	await root.get_node("AudioManager").drain()
	subject = null
	participated.clear()
	arena.queue_free()
	await arena.tree_exited
	model = null
	figures = null
	quit()

func bind_capture_events() -> void:
	model.attack_started.connect(func(unit: Unit, sequence: int):
		if unit == subject: event("windup", [sequence]))
	model.attack_impact.connect(func(unit: Unit, sequence: int, did_hit: bool):
		if unit == subject:
			event("impact", [sequence, did_hit])
			if did_hit: attacks.append(tick))
	model.attack_finished.connect(func(unit: Unit, sequence: int, cancelled: bool):
		if unit == subject: event("recovery", [sequence, cancelled]))
	model.attacked.connect(func(side: int, unit_kind: int, origin: Vector2, target: Vector2):
		if subject and side == subject.side and unit_kind == subject.kind:
			event("normal_release", [origin.x, origin.y, target.x, target.y]))
	model.piercing_fired.connect(func(side: int, origin: Vector2, last_hit: Vector2):
		if subject and side == subject.side:
			event("piercing_path", [origin.x, origin.y, last_hit.x, last_hit.y]))
	model.skill_performed.connect(func(unit: Unit, action: StringName):
		if unit == subject:
			event("skill", [String(action)])
			if String(action) == skill: casts.append(tick))
	model.skill_effect.connect(func(unit: Unit, action: StringName, from: Vector2, to: Vector2, extent: float):
		if unit == subject:
			event("skill_fx", [String(action), from.x, from.y, to.x, to.y, extent]))
	model.damage_settled.connect(func(unit: Unit, loss: float, category: StringName, blocked: bool):
		if unit in participated: event("damage", [unit.serial, unit.side, unit.stats.id, loss, String(category), blocked]))
	model.unit_removed.connect(func(unit: Unit):
		if unit in participated: event("removed", [unit.serial, unit.side]))
	model.castle_damage_settled.connect(func(side: int, loss: float, point: Vector2, category: StringName):
		event("castle_damage", [side, loss, point.x, point.y, String(category)]))

	if model.has_signal(&"knight_hero_skill_resolved"):
		model.connect(&"knight_hero_skill_resolved", func(caster: Unit, action: StringName, victims: Array):
			if caster != subject:
				return
			var targets: Array = []
			for victim: Unit in victims:
				targets.append([victim.serial, victim.side, victim.stats.id, victim.visual_position().x, victim.visual_position().y])
			presentation.append([tick, String(action), targets]))

func point(position: Vector2) -> Vector2:
	return Vector2(SIZE.x - position.x, position.y) if observer_side == 1 else position

func unit_at(side: int, id: String, position: Vector2) -> Unit:
	var index := kind(id)
	var unit := Unit.new(serial, side, index, model.unit_types[index], position)
	serial += 1
	model.units.append(unit)
	participated.append(unit)
	return unit

func place_initial(id: String) -> void:
	subject = unit_at(observer_side, id, point(Vector2(660, 560)))
	var allied_positions := [Vector2(588, 645), Vector2(760, 700)]
	if id == "sharpshooter":
		allied_positions.append_array([Vector2(803, 690), Vector2(799, 647), Vector2(736, 681)])
	for pos: Vector2 in allied_positions:
		unit_at(observer_side, "knight", point(pos))
	var positions := [Vector2(1116, 566), Vector2(1180, 476), Vector2(1230, 698)]
	for pos: Vector2 in positions:
		unit_at(1 - observer_side, "knight", point(pos))

func advance_reinforcements(id: String) -> void:
	var forward := 1.0 if observer_side == 0 else -1.0
	if id == "captain" and tick in [630, 1240, 1700]:
		for offset: Vector2 in [Vector2(92, 4), Vector2(124, 33), Vector2(128, -32)]:
			var at := subject.position + Vector2(forward * offset.x, offset.y)
			unit_at(1 - observer_side, "knight", at.clamp(Unit.FIELD_MIN, Unit.FIELD_MAX))
		event("reinforcements", ["knight", 3])
	if id == "sharpshooter" and tick in [525, 1065, 1605, 2145]:
		for offset: float in [124.0, 168.0, 216.0, 267.0]:
			var at := subject.position + Vector2(forward * offset, 0.0)
			unit_at(1 - observer_side, "golem", at.clamp(Unit.FIELD_MIN, Unit.FIELD_MAX))
		event("reinforcements", ["golem", 4])

func load_schedule(path: String) -> void:
	schedule.clear()
	var reference: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	assert(reference.attacks.size() > 0 and reference.casts.size() == 3)
	var normal := int(reference.attacks[0])
	for attacked_at: float in reference.attacks:
		var separated := true
		for cast_at: float in reference.casts:
			if absf(attacked_at - cast_at) < 105.0: separated = false
		if separated:
			normal = int(attacked_at)
			break
	var windows: Array = [[maxi(0, normal - 46), normal + 60, "normal", normal]]
	for i in reference.casts.size():
		var at := int(reference.casts[i])
		windows.append([maxi(0, at - 22), at + 72, "skill%d" % (i + 1), at])
	for w: Array in windows:
		var frames: Array = range(w[0], w[1] + 1) if mode != "still" else [w[3] - 12, w[3], w[3] + 5, w[3] + 12, w[3] + 24]
		for i: int in frames:
			schedule[i] = w
	write_data(folder.path_join("windows.json"), {"segments": windows, "hz": 60,
		"capture": [SIZE.x, SIZE.y], "crop": [1080, 464]})

func record_frame(window: Array) -> void:
	await RenderingServer.frame_post_draw
	var frame: Image = root.get_texture().get_image()
	assert(frame.get_size() == SIZE)
	var focus: Vector2 = figures.get_global_transform_with_canvas() * figures._body_foot(subject)
	var box_x := clampi(roundi(focus.x) - (380 if observer_side == 0 else 700), 0, SIZE.x - 1080)
	var box_y := clampi(roundi(focus.y) - 285, 0, SIZE.y - 464)
	frame.get_region(Rect2i(box_x, box_y, 1080, 464)).save_jpg(folder.path_join("%04d.jpg" % tick), 0.97)
	if tick == window[3] or tick == window[3] + 12:
		frame.save_webp(folder.path_join("%s-wide-%04d.webp" % [window[2], tick]), false, 0.96)

func exercise(id: String) -> void:
	summoning = true
	subject = null
	seed(FIXTURE_SEED)
	arena._restart()
	model.preparation_left = 0.4
	participated.clear()
	serial = 1000
	skill = SKILLS[id]
	attacks.clear()
	casts.clear()
	states.clear()
	presentation.clear()
	events.clear()
	place_initial(id)
	summoning = false
	folder = output.path_join(id).path_join("red" if observer_side == 1 else "blue")
	DirAccess.make_dir_recursive_absolute(folder)
	if mode in ["film", "still", "sound"]: load_schedule(folder.path_join("reference.json"))
	var started_at := 0
	if recorder:
		await process_frame
		await process_frame
		recorder.set_recording_active(true)
		started_at = Time.get_ticks_usec()
	for frame_index in MAX_STEPS:
		if recorder:
			await physics_frame
			audio_clock.append(Time.get_ticks_usec() - started_at)
		tick = frame_index
		if recorder and schedule.has(tick) and tick in [schedule[tick][0], schedule[tick][1], schedule[tick][3]]:
			audio_marks[tick] = recorder.get_recording().get_length()
		advance_reinforcements(id)
		arena._physics_process(STEP)
		var row: Array = [tick, model.castle_hp.duplicate()]
		for unit in model.units:
			row.append([unit.serial, unit.stats.id, unit.side, unit.position.x, unit.position.y, unit.hp,
				unit.facing, unit.attack_phase, unit.attack_sequence, unit.attack_progress(), unit.moving,
				unit.effects.judgment_left, unit.skill_left, unit.effects.shield_hp])
		states.append(row)
		if mode in ["film", "still"] and schedule.has(tick): await record_frame(schedule[tick])
		if (casts.size() >= 3 and tick >= casts[2] + 80) or (subject.hp <= 0.0 and casts.size() < 3):
			break
	if recorder:
		recorder.set_recording_active(false)
		var recording := recorder.get_recording()
		assert(recording != null and recording.data.size() > 0, "The live mix recorder received no samples")
		assert(recording.save_to_wav(folder.path_join("battle-mix.wav")) == OK)
		write_data(folder.path_join("audio.json"), {"started": audio_started, "clock_us": audio_clock, "marks": audio_marks,
			"sample_rate": recording.mix_rate, "seconds": recording.get_length()})
	write_data(folder.path_join("trace.json"), {"id": id, "side": observer_side, "states": states,
		"events": events, "attacks": attacks, "casts": casts, "presentation": presentation})
	print("%s side=%d steps=%d hp=%.2f normals=%d skills=%s" %
		[id, observer_side, states.size(), subject.hp, attacks.size(), casts])
