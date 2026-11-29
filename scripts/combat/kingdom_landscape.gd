extends Node2D

## A single original panorama covers only the play window. Source crop and unit
## projection are independent; no part of this node handles input or physics.
const WIDTH := 1920.0
const PLAY_RECT := Rect2(0, 122, 1920, 666) # BattleView origin is at screen y = -58.
@export var meadow_art: Texture2D


static func source_crop(source: Vector2, size: Vector2) -> Rect2:
	var uniform_scale := maxf(size.x / source.x, size.y / source.y)
	var extent := size / uniform_scale
	return Rect2((source - extent) * 0.5, extent)


func _draw() -> void:
	if meadow_art:
		draw_texture_rect_region(meadow_art, PLAY_RECT, source_crop(meadow_art.get_size(), PLAY_RECT.size))
		return
	# Vertex colours give the sky and grass continuous, inexpensive gradients.
	_gradient_band(0, 570, Color("#8dd5e9"), Color("#fff3cb"))
	draw_circle(Vector2(1270, 190), 83, Color("#fff3cf65"), true, -1, true)
	draw_circle(Vector2(1270, 190), 60, Color("#fff3d1"), true, -1, true)
	_cloud(Vector2(304, 182), 0.82)
	_cloud(Vector2(696, 223), 0.52)
	_cloud(Vector2(1065, 135), 0.72)
	_cloud(Vector2(1576, 218), 0.98)
	_hills(353, 53, 211, 1.1, Color("#a3cbd1"))
	_mountain(Vector2(467, 357), 95, 167)
	_mountain(Vector2(880, 381), 118, 232)
	_mountain(Vector2(1017, 385), 81, 166)
	_mountain(Vector2(1510, 374), 93, 168)
	_hills(375, 25, 124, 2.6, Color("#8fbfb1"))
	_hills(408, 25, 215, 0.7, Color("#8bbb98"))
	for tree in [Vector2(312, 403), Vector2(344, 405), Vector2(581, 399),
			Vector2(613, 404), Vector2(1301, 404), Vector2(1342, 405), Vector2(1612, 418)]:
		_tree(tree)
	_hills(443, 17, 187, 3.1, Color("#b7d99a"))
	_hills(467, 9, 236, 0.8, Color("#ccd98c"))
	_gradient_band(486, 1081, Color("#ccd98c"), Color("#88b686"))
	# Scattered marks describe the meadow without suggesting movement lanes.
	var rng := RandomNumberGenerator.new()
	rng.seed = 3812
	for i in range(105):
		var point := Vector2(rng.randf_range(0, WIDTH), rng.randf_range(486, 856))
		var length := rng.randf_range(4.0, 9.0)
		draw_line(point - Vector2(length, 0), point + Vector2(length, -1),
			Color("#8aa77164"), 1.6, true)
		if i % 5 == 0:
			draw_line(point, point - Vector2(3, 6), Color("#789a6685"), 1.8, true)
			draw_line(point, point + Vector2(4, -4), Color("#789a6685"), 1.8, true)


func _gradient_band(top: float, bottom: float, first: Color, last: Color) -> void:
	var points := PackedVector2Array([Vector2(0, top), Vector2(WIDTH, top),
		Vector2(WIDTH, bottom), Vector2(0, bottom)])
	draw_polygon(points, PackedColorArray([first, first, last, last]))


func _hills(baseline: float, height: float, period: float, phase: float, color: Color) -> void:
	var outline := PackedVector2Array()
	for x in range(0, 1937, 16):
		var y := baseline + height * (0.73 * sin(x / period + phase) + 0.27 * sin(x / (0.43 * period) + phase))
		outline.append(Vector2(x, y))
	outline.append(Vector2(1936, 490))
	outline.append(Vector2(0, 490))
	draw_colored_polygon(outline, color)


func _cloud(center: Vector2, scale_factor: float) -> void:
	var puffs := [Vector2(-62, -1), Vector2(-36, -14), Vector2(1, -25), Vector2(40, -10), Vector2(69, 0)]
	var radii := [19, 28, 35, 27, 17]
	var paper := Color("#fff7dc")
	for i in range(puffs.size()):
		draw_circle(center + puffs[i] * scale_factor, radii[i] * scale_factor, paper, true, -1, true)
	draw_line(center + Vector2(-68, 13) * scale_factor, center + Vector2(65, 13) * scale_factor,
		paper, 13 * scale_factor, true)
	draw_line(center + Vector2(-45, 26) * scale_factor, center + Vector2(36, 26) * scale_factor,
		Color("#e5ece0"), 3 * scale_factor, true)


func _mountain(foot: Vector2, height: float, half_width: float) -> void:
	var peak := foot + Vector2(-half_width * 0.13, -height)
	var left := foot - Vector2(half_width, 0)
	var right := foot + Vector2(half_width, 0)
	draw_colored_polygon(PackedVector2Array([left, peak, right]), Color("#99b9c4"))
	var ridge := peak + Vector2(-half_width * 0.11, height * 0.55)
	draw_colored_polygon(PackedVector2Array([peak, right, foot, ridge]), Color("#86aab7"))
	var snow := PackedVector2Array([left.lerp(peak, 0.72), peak, peak.lerp(right, 0.27),
		peak + Vector2(half_width * 0.11, height * 0.19), peak + Vector2(0, height * 0.28),
		peak + Vector2(-half_width * 0.08, height * 0.15)])
	draw_colored_polygon(snow, Color("#e1e8df"))


func _tree(foot: Vector2) -> void:
	draw_line(foot, foot + Vector2(0, -29), Color("#718d75"), 4.0)
	draw_circle(foot + Vector2(-5, -27), 13, Color("#7eab92"), true, -1, true)
	draw_circle(foot + Vector2(5, -32), 15, Color("#9ac1a0"), true, -1, true)
