extends Resource
## Fixed-registration, full-body crescent mage paintings. The shared battle
## renderer supplies stride distance, real windup/contact and team facing.
const StrikeInk := preload("res://scripts/visuals/pilots/painted_strikes.gd")
const INK := preload("res://resources/visuals/pilots/crescent_mage_ink.tres")

enum Pose { IDLE, WALK, CAST, HURT, DEPART }
const CELL := Vector2i(252, 258)
const ATLAS_COLUMNS := 8
const SOURCE_ORIGIN := Vector2(-92, -132)
const PIXELS_PER_SOURCE_PIXEL := 0.375
const CONTACT_FRAME := 9
const CAST_END := 17
const DEPARTURE := 0.63

const PLATES: Array[Texture2D] = [
	preload("res://assets/art/units/mage/pilot/crescent_idle.png"),
	preload("res://assets/art/units/mage/pilot/crescent_walk.png"),
	preload("res://assets/art/units/mage/pilot/crescent_cast.png"),
	preload("res://assets/art/units/mage/pilot/crescent_hit.png"),
	preload("res://assets/art/units/mage/pilot/crescent_depart.png"),
]

## Center of the original rigid staff crystal on every painted exposure, in
## coordinates of the registered formal portrait. Both renderer and VFX use
## the same sampling function, including the frame on which damage resolves.
const CRYSTAL_TIPS := [
	[
		Vector2(332.39, 102.33), Vector2(334.47, 102.11), Vector2(335.99, 101.97), Vector2(336.55, 101.92),
		Vector2(335.99, 101.97), Vector2(334.47, 102.11), Vector2(332.39, 102.33), Vector2(330.29, 102.57),
		Vector2(328.76, 102.76), Vector2(328.19, 102.83), Vector2(328.76, 102.76), Vector2(330.29, 102.57),
	],
	[
		Vector2(323.62, 104.77), Vector2(319.99, 102.18), Vector2(307.37, 95.39), Vector2(309.80, 112.11),
		Vector2(321.39, 115.90), Vector2(326.03, 114.27), Vector2(330.58, 119.56), Vector2(332.71, 109.82),
	],
	[
		Vector2(332.39, 102.33), Vector2(316.64, 66.18), Vector2(303.42, 31.64), Vector2(294.70, -1.40),
		Vector2(287.33, 5.69), Vector2(280.98, 13.02), Vector2(276.26, 20.64), Vector2(347.44, 55.02),
		Vector2(448.31, 140.32), Vector2(497.91, 220.65), Vector2(510.50, 232.20), Vector2(519.85, 233.60),
		Vector2(507.07, 218.99), Vector2(485.32, 189.71), Vector2(457.91, 163.99), Vector2(423.59, 139.47),
		Vector2(381.77, 118.11), Vector2(332.39, 102.33),
	],
	[
		Vector2(332.39, 102.33), Vector2(293.08, 75.18), Vector2(264.34, 52.44), Vector2(260.68, 51.81),
		Vector2(276.04, 65.97), Vector2(300.23, 82.30), Vector2(332.39, 102.33),
	],
	[
		Vector2(332.39, 102.33), Vector2(292.43, 75.02), Vector2(267.98, 53.14), Vector2(279.06, 93.09),
		Vector2(304.53, 139.55), Vector2(325.85, 188.33), Vector2(334.88, 217.89), Vector2(341.47, 247.43),
		Vector2(345.48, 276.22),
	],
]


static func _pose(action: StringName, elapsed: float, progress: float, hit: float, end: float) -> Vector2i:
	match action:
		&"walk", &"charge":
			return Vector2i(Pose.WALK, floori(fposmod(elapsed, 1.0) * CRYSTAL_TIPS[Pose.WALK].size()))
		&"attack":
			if progress < hit:
				return Vector2i(Pose.CAST, clampi(floori(progress / maxf(hit, 0.001) * CONTACT_FRAME), 0, CONTACT_FRAME - 1))
			var recovery := clampf((progress - hit) / maxf(end - hit, 0.001), 0.0, 1.0)
			return Vector2i(Pose.CAST, CONTACT_FRAME + roundi(recovery * (CAST_END - CONTACT_FRAME)))
		&"cast", &"skill":
			return Vector2i(Pose.CAST, roundi(clampf(elapsed / 0.55, 0.0, 1.0) * CAST_END))
		&"hit":
			return Vector2i(Pose.HURT, mini(6, roundi(clampf(elapsed / 0.28, 0.0, 1.0) * 6)))
		&"die":
			return Vector2i(Pose.DEPART, roundi(clampf(elapsed / DEPARTURE, 0.0, 1.0) * 8))
	var phase := fposmod(elapsed, 2.1) / 2.1
	return Vector2i(Pose.IDLE, floori(phase * CRYSTAL_TIPS[Pose.IDLE].size()))


@warning_ignore("integer_division")
static func region_for(frame: int) -> Rect2i:
	return Rect2i(Vector2i(frame % ATLAS_COLUMNS, frame / ATLAS_COLUMNS) * CELL, CELL)


static func staff_anchor(profile: Resource, action: StringName, elapsed: float,
		progress: float, hit_ratio: float, end_ratio: float) -> Vector2:
	var pose := _pose(action, elapsed, progress, hit_ratio, end_ratio)
	var tip: Vector2 = CRYSTAL_TIPS[pose.x][pose.y]
	var rect: Rect2 = profile.standee_rect()
	return rect.position + tip * rect.size / INK.canvas_size


static func draw_actor(canvas: CanvasItem, profile: Resource, _side: int, action: StringName,
		elapsed: float, progress: float, hit_ratio: float, end_ratio: float, _stride: float,
		tint: Color) -> bool:
	var pose := _pose(action, elapsed, progress, hit_ratio, end_ratio)
	var rect: Rect2 = profile.standee_rect()
	var fit := rect.size / INK.canvas_size
	var destination := Rect2(rect.position + SOURCE_ORIGIN * fit, Vector2(CELL) * fit / PIXELS_PER_SOURCE_PIXEL)
	if pose.x == Pose.DEPART:
		# Read the kneeling silhouette before it dissolves into moonlight.
		var fade := clampf(elapsed / DEPARTURE, 0.0, 1.0)
		tint.a = 1.0 - smoothstep(0.42, 1.0, fade)
	canvas.draw_texture_rect_region(PLATES[pose.x], destination, region_for(pose.y), tint)
	if pose.x == Pose.DEPART:
		var t := clampf(elapsed / DEPARTURE, 0.0, 1.0)
		var light := smoothstep(0.40, 0.68, t) * (1.0 - smoothstep(0.74, 1.0, t))
		if light > 0.0:
			var crystal := staff_anchor(profile, action, elapsed, progress, hit_ratio, end_ratio)
			var extent := Vector2(12, 15)
			var center := crystal + Vector2(0, -7.0 * light)
			canvas.draw_texture_rect(INK.prism, Rect2(center - extent * 0.5, extent), false, Color(1, 1, 1, light * 0.76))
	return true


static func draw_approach(canvas: CanvasItem, start: Vector2, end: Vector2,
		windup_fraction: float, quality := 1) -> void:
	StrikeInk.moon_approach(canvas, start, end, clampf(windup_fraction, 0.0, 1.0), quality)


static func draw_impact(canvas: CanvasItem, start: Vector2, end: Vector2, age: float,
		duration: float, _radius: float, _depth_scale := 1.0, quality := 1) -> void:
	if age >= 0.0 and age < duration:
		StrikeInk.moon_impact(canvas, start, end, age / duration, quality)


static func draw_ground(canvas: CanvasItem, center: Vector2, radius: float, progress: float,
		depth_scale: float, quality := 1) -> void:
	StrikeInk.moon_ripple(canvas, center, radius, clampf(progress, 0.0, 1.0), depth_scale, quality)
