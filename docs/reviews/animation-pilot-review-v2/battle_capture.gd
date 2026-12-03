extends "res://docs/reviews/animation-collection-polish-v1/capture.gd"
## Deterministic game-scene recording. Inherits actual model signals, progression,
## legal summoning, and the 18-unit performance fixture from the baseline review.
## All frame numbers are simulation ticks at 60 Hz, including missed attacks.

func write_data(path: String, value: Dictionary) -> void:
	if path.get_file() == "profile.json":
		# Read residency only after the last timed frame.
		value["texture_bytes_at_end"] = int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED))
		value["buffer_bytes_at_end"] = int(Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED))
	super.write_data(path, value)

func run_duel(id: String) -> void:
	summoning = true
	subject = null
	opponent = null
	seed(5643)
	arena._restart()
	var age := model.unit_types[kind(id)].minimum_age
	enter_age(age)
	observer_side = 1 if mode in ["opposite", "opposite-trace"] else 0
	var sign_x := 1 if observer_side == 0 else -1
	var offset := 300 if id == "swordsman" else 211
	subject = spawn(observer_side, id, Vector2(960 - offset * sign_x, 645))
	opponent = spawn(1 - observer_side, DUELS[id], Vector2(960 + offset * sign_x, 615))
	model.preparation_left = 0.75
	events = []
	footage = []
	death = -1
	first_impact = -1
	var required_hits := 2 if id == "wyvern" else 1
	var impact_count := 0
	var last_counted := -1
	var last_impact_tick := -1
	summoning = false
	folder = output.path_join(id)
	DirAccess.make_dir_recursive_absolute(folder)
	for step_index in 650:
		tick = step_index
		arena._physics_process(STEP)
		var state = figures._state_for(subject)
		var world: Vector2 = figures.to_global(figures._body_foot(subject))
		var focus := Vector2i(world.round())
		var row := [tick, focus.x, focus.y, subject.moving, subject.is_attacking(),
				subject.attack_sequence, snappedf(subject.hp, 0.001), subject.attack_facing,
				roundi(subject.facing), String(state.action), snappedf(state.gait_cycles,0.0001),
				snappedf(subject.attack_progress(),0.0001), snappedf(subject.position.x,0.001),
				snappedf(subject.position.y,0.001), snappedf(subject.voluntary_velocity.x,0.001)]
		if impact_count < required_hits and first_impact >= 0 and last_counted < subject.attack_sequence and subject.attack_result == Unit.AttackResult.HIT:
			impact_count += 1
			last_counted = subject.attack_sequence
			last_impact_tick = tick
		footage.append(row)
		if mode not in ["trace", "opposite-trace"] and tick >= 21:
			await RenderingServer.frame_post_draw
			var image: Image = root.get_texture().get_image()
			assert(image.get_size() == Vector2i(1920,1080))
			image.save_jpg(folder.path_join("%04d.jpg" % tick), 0.92)
		if impact_count >= required_hits and tick >= last_impact_tick + 75:
			break
	write_data(folder.path_join("trace.json"), {"events":events, "frames":footage, "actors":[id,DUELS[id]],
			"side":observer_side, "simulation_hz":60, "window":[1920,1080], "first_saved":21,
			"columns":["tick","screen_x","screen_y","moving","attacking","sequence","hp","locked_facing",
			"facing","action","gait","attack_progress","position_x","position_y","voluntary_velocity_x"]})
	print(id, " side=", observer_side, " frames=", footage.size(), " first_impact=", first_impact)
