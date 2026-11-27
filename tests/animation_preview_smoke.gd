extends "res://tests/smoke.gd"

const PreviewScene := preload("res://scenes/dev/unit_animation_preview.tscn")
const Viewer := preload("res://scripts/dev/unit_animation_preview.gd")
const Animator := preload("res://scripts/visuals/unit_animation.gd")
const Stats := preload("res://scripts/combat/unit_stats.gd")


func _run() -> void:
	var preview: Viewer = PreviewScene.instantiate()
	root.add_child(preview)
	preview.set_process(false)
	var units: OptionButton = preview.get_node("%Unit")
	var actions: OptionButton = preview.get_node("%Action")
	var sides: OptionButton = preview.get_node("%Team")
	var source: OptionButton = preview.get_node("%Source")
	var speed: OptionButton = preview.get_node("%Speed")
	var pause: Button = preview.get_node("%Pause")
	var progress: HSlider = preview.get_node("%Progress")
	var impact: Button = preview.get_node("%Impact")
	_check(units.item_count == 27, "developer viewer lists the three ages and 27 actual units")
	var seen := {}
	for i in units.item_count:
		_choose(units, i)
		var stats := preview.roster.unit_types[preview.kind]
		seen[stats.id] = true
		_check(units.get_item_text(i) == stats.display_name and preview.canvas.profile.unit_id == stats.id,
				"picker loads the battle visual profile for %s" % stats.id)
		for key in [&"idle", &"walk", &"attack", &"hit", &"die"]:
			if not _check(_action_index(actions, key) >= 0, "%s can preview %s" % [stats.id, key]):
				continue
			_choose(actions, _action_index(actions, key))
			preview._process(0.05)
			var expected: StringName = &"idle" if key == &"attack" and not stats.attack_timing else key
			_check(preview.canvas.action == expected and preview.elapsed > 0, "%s plays %s" % [stats.id, key])
	_check(seen.size() == 27, "unit choices are unique")
	_choose(units, units.get_item_index(Stats.Kind.SWORDSMAN))
	_check(not preview.canvas.airborne and _action_index(actions, &"fly") == -1, "ground swordsman has no flight option")
	_choose(actions, _action_index(actions, &"attack"))
	var stats := preview.roster.unit_types[preview.kind]
	_check(is_equal_approx(preview.cycle, 1.0), "viewer reads the swordsman's actual attack period")
	var shared_hit := stats.attack_timing.hit_ratio
	impact.pressed.emit()
	_check(not preview.playing and pause.button_pressed, "jump to contact pauses the viewer")
	_check(is_equal_approx(preview.elapsed, 0.3) and is_equal_approx(preview.canvas.progress, shared_hit),
			"contact button seeks to simulation contact time")
	var sample := Animator.frame_for(preview.canvas.profile, preview.action, preview.elapsed,
			preview.canvas.progress, shared_hit, stats.attack_timing.follow_through_end_ratio, true)
	_check(is_equal_approx(sample, 4.0), "swordsman contact uses the fifth battle pose")
	_choose(sides, 1)
	_check(preview.canvas.side == 1 and is_equal_approx(preview.elapsed, 0.3), "red team preserves the sampled pose")
	preview._process(3.0)
	_check(is_equal_approx(preview.elapsed, 0.3), "paused viewer clock stays frozen")
	progress.value = 0.52
	_check(is_equal_approx(preview.elapsed, 0.52), "paused viewer scrubs to chosen progress")
	_choose(source, 1)
	_check(preview.canvas.force_vector, "vector-only mode reaches the production renderer")
	_choose(source, 0)
	_check(not preview.canvas.force_vector, "configured artwork mode can be restored")
	var engine_speed := Engine.time_scale
	_choose(speed, 0)
	pause.button_pressed = false
	preview._process(0.4)
	_check(is_equal_approx(preview.elapsed, 0.1) and Engine.time_scale == engine_speed, "quarter speed affects only preview time")
	_check(is_equal_approx(stats.attack_timing.hit_ratio, shared_hit) and preview.roster.units.is_empty()
			and preview.roster.match_time == 0.0, "no simulated combat or shared resource changes from preview controls")
	_choose(units, units.get_item_index(Stats.Kind.LIGHT_CAVALRY))
	_check(_action_index(actions, &"charge") >= 0, "cavalry exposes charge preview")
	_choose(units, units.get_item_index(Stats.Kind.DRAGON_KING))
	_check(preview.canvas.airborne and _action_index(actions, &"fly") >= 0 and _action_index(actions, &"skill") >= 0, "flying hero exposes supported special actions")
	_choose(units, units.get_item_index(Stats.Kind.THUNDER_GIANT))
	_check(_action_index(actions, &"skill") >= 0, "chain lightning exposes the supported skill pose")
	_choose(units, units.get_item_index(Stats.Kind.PRIEST))
	_check(_action_index(actions, &"cast") >= 0, "healer exposes casting")
	_choose(actions, _action_index(actions, &"attack"))
	_check(is_equal_approx(preview.cycle, preview.roster.unit_types[Stats.Kind.PRIEST].interval),
			"preview inherits the healer interval exception")
	for resolution in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = resolution
		await process_frame
		await process_frame
		var bounds := preview.get_global_rect()
		_check(bounds.encloses(preview.canvas.get_global_rect()) and bounds.encloses(impact.get_global_rect())
				and bounds.encloses(preview.get_node("%Readout").get_global_rect()),
				"viewer, timeline and controls fit %s" % resolution)
	preview.free()
	_finish()


func _choose(picker: OptionButton, index: int) -> void:
	picker.select(index)
	picker.item_selected.emit(index)


func _action_index(picker: OptionButton, key: StringName) -> int:
	for index in picker.item_count:
		if picker.get_item_metadata(index) == key:
			return index
	return -1
