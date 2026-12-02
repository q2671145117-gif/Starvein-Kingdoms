extends SceneTree
## Isolate the per-contact art cost from simulation, menus and capture encoding.
## Pass a directory containing the three baseline scripts; --dense selects the
## same middle quality tier as 24 simultaneous effects on the actual battlefield.
const CURRENT := [
	preload("res://scripts/visuals/pilots/swordsman_motion.gd"),
	preload("res://scripts/visuals/pilots/mage_motion.gd"),
	preload("res://scripts/visuals/legendary_age/sky_wyvern.gd"),
]


class Gallery extends Node2D:
	var motions: Array
	var sample_frame: int
	var quality: int = 2

	func _draw() -> void:
		for index in 24:
			var phase := fposmod(float(sample_frame + index * 17) / 47.0, 1.0)
			var target := Vector2(160 + index % 6 * 311, 150 + floori(index / 6.0) * 233)
			var origin := target - Vector2(128 if index % 2 == 0 else -128, 22)
			match index % 3:
				0:
					motions[0].draw_impact(self, origin, target, phase, 1.0, 12.0, 1.0, quality)
				1:
					motions[1].draw_approach(self, origin, target, fposmod(phase + 0.18, 1.0), quality)
					motions[1].draw_ground(self, target + Vector2(0, 35), 94, phase, 0.54, quality)
					motions[1].draw_impact(self, origin, target, phase, 1.0, 94.0, 1.0, quality)
				2:
					motions[2].draw_charged_impact(self, origin, target, phase, 1.0, 12.0, 1.0, quality)


func _initialize() -> void:
	call_deferred(&"_bench")


func _bench() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("Pass a folder containing sword.gd, mage.gd and wyvern.gd from the baseline commit.")
		quit(1)
		return
	for current: Script in CURRENT:
		if not current.can_instantiate() or not current.has_method(&"draw_impact"):
			push_error("Current pilot script did not compile.")
			quit(1)
			return
	var baseline := []
	for filename in ["sword.gd", "mage.gd", "wyvern.gd"]:
		var motion := load(args[0].path_join(filename)) as Script
		if not motion or not motion.can_instantiate():
			quit(1)
			return
		baseline.append(motion)
	root.size = Vector2i(1920, 1080)
	var view := Gallery.new()
	view.motions = baseline
	view.quality = 1 if args.has("--dense") else 2
	root.add_child(view)
	var results := []
	for candidate: bool in [false, true, true, false]:
		view.motions = CURRENT if candidate else baseline
		var intervals: Array[float] = []
		var draw_calls := 0.0
		var last := Time.get_ticks_usec()
		for frame in 84:
			view.sample_frame = frame
			view.queue_redraw()
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			if frame >= 12:
				intervals.append((now - last) / 1000.0)
				draw_calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			last = now
		var sorted := intervals.duplicate()
		sorted.sort()
		results.append({
			"candidate": candidate,
			"mean_ms": intervals.reduce(func(a, b): return a + b, 0.0) / intervals.size(),
			"p95_ms": sorted[ceili(sorted.size() * 0.95) - 1],
			"mean_renderer_draw_calls": draw_calls / intervals.size(),
			"intervals_ms": intervals,
		})
	print("FX_BENCH ", JSON.stringify({
		"engine": Engine.get_version_info().string,
		"renderer": RenderingServer.get_video_adapter_name(),
		"size": str(root.size),
		"contacts": 24,
		"quality": view.quality,
		"results": results,
	}))
	quit()
