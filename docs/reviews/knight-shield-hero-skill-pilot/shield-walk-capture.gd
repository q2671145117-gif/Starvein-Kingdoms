extends SceneTree

const Arena := "res://scenes/combat/kingdom_battle.tscn"
const Battle := preload("res://scripts/combat/simulation.gd")
const Figures := preload("res://scripts/combat/battle_figures.gd")
const Shield := preload("res://scripts/visuals/knight_age/guard_knight.gd")
const Mage := preload("res://scripts/visuals/pilots/mage_motion.gd")
const STEP := 1.0 / 60.0
const LENGTH := 242
const CROP := Vector2i(376, 228)

var output: String
var arena
var figures: Figures


func _initialize() -> void:
	capture.call_deferred()


func capture() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		printerr("Pass a writable capture output directory")
		quit(2)
		return
	output = args[0]
	DirAccess.make_dir_recursive_absolute(output)
	var settings := root.get_node("GameSettings")
	settings.solo = false
	settings.preparation_seconds = 0
	settings.battle_rules.guide_enabled = false
	change_scene_to_file(Arena)
	await scene_changed
	arena = current_scene
	arena.set_physics_process(false)
	figures = arena.get_node("BattleView/Figures")
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Master"), true)
	await record("mage", Battle.Stats.Kind.MAGE)
	await record("knight", Battle.Stats.Kind.KNIGHT)
	arena.queue_free()
	await arena.tree_exited
	await root.get_node("AudioManager").drain()
	quit()


func record(id: String, kind: int) -> void:
	seed(19517)
	arena._restart()
	var model: Battle = arena.model
	model.preparation_left = 0.0
	var units: Array[Battle.Unit] = []
	for side in 2:
		var origin := Vector2(470 if side == 0 else 1450, 614)
		var unit := Battle.Unit.new(1000 + side, side, kind, model.unit_types[kind], origin)
		units.append(unit)
		model.units.append(unit)
		DirAccess.make_dir_recursive_absolute(output.path_join("%s-%d" % [id, side]))
	var samples: Array = []
	var top: Array[int] = []
	for step in LENGTH:
		arena._physics_process(STEP)
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		assert(image.get_size() == Vector2i(1920, 1080))
		var row: Array = [step]
		for side in 2:
			var unit := units[side]
			var state := figures._state_for(unit)
			var foot := figures.get_global_transform_with_canvas() * figures._body_foot(unit)
			if step == 0:
				top.append(roundi(foot.y) - 178)
			var crop := Rect2i(Vector2i(roundi(foot.x) - CROP.x / 2, top[side]), CROP)
			var folder := output.path_join("%s-%d" % [id, side])
			image.get_region(crop).save_jpg(folder.path_join("%03d.jpg" % step), 0.94)
			var frame: int
			if kind == Battle.Stats.Kind.KNIGHT:
				frame = Shield.walk_frame(state.gait_cycles)
			else:
				frame = Mage._pose(&"walk", state.gait_cycles, 0.0, 0.0, 0.0).y
			row.append([unit.position.x, unit.position.y, unit.facing, state.action,
				state.gait_cycles, frame, unit.hp, unit.attack_sequence, foot.x, foot.y])
		samples.append(row)
	var file := FileAccess.open(output.path_join("%s.json" % id), FileAccess.WRITE)
	file.store_string(JSON.stringify({"physics_hz": 60, "window": [1920, 1080], "kind": id,
		"speed": model.unit_types[kind].speed, "movement_scale": model.rules.movement_scale,
		"model_ticks": LENGTH, "samples": samples}))
	print("SHIELD RECORD %s: %d real combat frames per side" % [id, LENGTH])
