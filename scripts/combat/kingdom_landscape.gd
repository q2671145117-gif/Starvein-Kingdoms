extends Node2D

# The arena, gates and units share one 1920 × 1080 coordinate space.
const WIDTH := 1920.0
const CastleLayout := preload("res://scripts/visuals/castle_visual_layout.gd")
const BLUE := [Color("#426eb2"), Color("#65a8de"), Color("#334e85")]
const RED := [Color("#c65d64"), Color("#ed9790"), Color("#88485c")]

var _castles: Array[Node2D] = []
var _health := PackedFloat32Array([1.0, 1.0])
var _flash := PackedFloat32Array([0.0, 0.0])


func _ready() -> void:
	for side in range(2):
		var castle := Node2D.new()
		_castles.append(castle)
		castle.transform = CastleLayout.blueprint_transform(side)
		add_child(castle)
		castle.draw.connect(_draw_castle.bind(castle, side))


## Side 0 guards the left gate, side 1 the right. Both values range from 0 to 1.
func set_castle_state(side: int, health_ratio: float, flash: float) -> void:
	if side < 0 or side > 1:
		return
	var health := clampf(health_ratio, 0.0, 1.0)
	var intensity := clampf(flash, 0.0, 1.0)
	if is_equal_approx(_health[side], health) and is_equal_approx(_flash[side], intensity):
		return
	_health[side] = health
	_flash[side] = intensity
	if side < _castles.size():
		_castles[side].queue_redraw()


func _draw() -> void:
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


func _draw_castle(canvas: Node2D, side: int) -> void:
	var paint: Array = BLUE if side == 0 else RED
	var flash := _flash[side]
	var wall := Color("#f2dba6").lerp(Color.WHITE, flash * 0.85)
	var stone := Color("#d9b995").lerp(Color("#fff4cc"), flash)
	var shadow := Color("#ad8d83").lerp(Color("#f3d8b8"), flash)
	var roof: Color = paint[0].lerp(Color("#fff2bf"), flash * 0.7)
	var glint: Color = paint[1].lerp(Color("#fffad6"), flash * 0.7)
	var edge: Color = paint[2]
	var front_x := CastleLayout.front_tower_x()
	var shadow_radius := (front_x + 39.0 - CastleLayout.SHADOW_LEFT) * 0.5
	_ellipse(canvas, Vector2(CastleLayout.SHADOW_LEFT + shadow_radius, 613),
		Vector2(shadow_radius, 18), Color("#66876b70"))
	var flag_y := CastleLayout.flag_y()
	# Keep the full-height keep. Only the decorative roof pitch and mast adapt to headroom.
	_tower(canvas, 125, 284, 600, 79, stone, shadow, roof, glint, edge, 284.0 - flag_y - 15.0)
	_flag(canvas, Vector2(CastleLayout.FLAG.x, flag_y), roof, glint, edge)
	_tower(canvas, 26, 375, 608, 68, wall, stone, roof, glint, edge)
	var parapet := PackedVector2Array([Vector2(64, 418), Vector2(80, 418), Vector2(80, 432),
		Vector2(97, 432), Vector2(97, 417), Vector2(113, 417), Vector2(113, 432),
		Vector2(132, 432), Vector2(132, 417), Vector2(147, 417), Vector2(147, 432),
		Vector2(166, 432), Vector2(166, 417), Vector2(182, 417), Vector2(182, 432),
		Vector2(200, 432), Vector2(200, 417), Vector2(220, 417), Vector2(220, 605), Vector2(64, 605)])
	canvas.draw_colored_polygon(parapet, wall)
	canvas.draw_line(Vector2(64, 445), Vector2(215, 445), stone, 5)
	_banner(canvas, Vector2(87, 453), roof, glint, edge)
	for brick in [Vector2(61, 524), Vector2(114, 506), Vector2(144, 540), Vector2(116, 581)]:
		canvas.draw_line(brick, brick + Vector2(14, 0), stone, 3)
	_tower(canvas, front_x, 409, 608, 33, wall, stone, roof, glint, edge)
	# The enclosure moves in from the edge; the gate remains on the real siege line.
	canvas.draw_set_transform(Vector2.LEFT * CastleLayout.wall_inset())
	_arch(canvas, Vector2(210, 608), 46, 123, shadow)
	_arch(canvas, Vector2(210, 608), 40, 119, wall)
	_arch(canvas, Vector2(210, 608), 33, 107, edge)
	for k in range(-2, 3):
		var dx := float(k) * 11
		var top := 534.0 - sqrt(33.0 * 33.0 - dx * dx)
		canvas.draw_line(Vector2(210 + dx, top + 2), Vector2(210 + dx, top + 18), stone, 3.2)
	canvas.draw_line(Vector2(180, 604), Vector2(239, 604), shadow, 7)
	canvas.draw_set_transform(Vector2.ZERO)
	if _health[side] < 0.6:
		canvas.draw_polyline(PackedVector2Array([Vector2(154, 462), Vector2(148, 480),
			Vector2(156, 478), Vector2(148, 500)]), shadow, 3.0, true)
	if _health[side] < 0.3:
		canvas.draw_polyline(PackedVector2Array([Vector2(47, 465), Vector2(40, 479),
			Vector2(43, 486), Vector2(34, 499)]), shadow, 3.0, true)


func _tower(canvas: Node2D, x: float, top: float, base: float, width: float,
		wall: Color, stone: Color, roof: Color, glint: Color, edge: Color,
		roof_clearance := INF) -> void:
	var half := width * 0.5
	canvas.draw_rect(Rect2(x - half, top, width, base - top), wall)
	canvas.draw_rect(Rect2(x + half * 0.36, top, half * 0.64, base - top), stone)
	canvas.draw_rect(Rect2(x - half - 2, top + 12, width + 4, 6), stone)
	canvas.draw_rect(Rect2(x - half - 2, base - 15, width + 4, 12), stone)
	var tip := Vector2(x, top - minf(width * 0.89, roof_clearance))
	var left := Vector2(x - half - 9, top + 2)
	var right := Vector2(x + half + 9, top + 2)
	canvas.draw_colored_polygon(PackedVector2Array([tip, right, left]), roof)
	canvas.draw_colored_polygon(PackedVector2Array([tip, left, Vector2(x - 6, top + 2)]), glint)
	canvas.draw_line(left, right, edge, 4, true)
	for stripe in [0.64, 0.82]:
		canvas.draw_line(tip.lerp(left, stripe), tip.lerp(right, stripe), Color(edge, 0.42), 2, true)
	_arch(canvas, Vector2(x - half * 0.13, top + width * 0.81), maxf(width * 0.09, 3),
		width * 0.31, edge)


func _flag(canvas: Node2D, tip: Vector2, roof: Color, glint: Color, edge: Color) -> void:
	canvas.draw_line(tip, tip + Vector2(0, 28), edge, 4, true)
	canvas.draw_circle(tip, 4, Color("#ffe49b"), true, -1, true)
	canvas.draw_colored_polygon(PackedVector2Array([tip + Vector2(2, 3), tip + Vector2(22, 0),
		tip + Vector2(41, 4), tip + Vector2(57, 1), tip + Vector2(48, 10), tip + Vector2(57, 16),
		tip + Vector2(40, 20), tip + Vector2(21, 15), tip + Vector2(2, 20)]), roof)
	canvas.draw_line(tip + Vector2(7, 6), tip + Vector2(23, 4), glint, 3, true)


func _banner(canvas: Node2D, top: Vector2, roof: Color, glint: Color, edge: Color) -> void:
	var points := PackedVector2Array([top, top + Vector2(28, 0), top + Vector2(28, 45),
		top + Vector2(14, 57), top + Vector2(0, 45)])
	canvas.draw_colored_polygon(points, roof)
	canvas.draw_line(top + Vector2(4, 0), top + Vector2(4, 43), glint, 2)
	canvas.draw_line(top - Vector2(3, 0), top + Vector2(31, 0), edge, 4)
	var gem := top + Vector2(15, 23)
	canvas.draw_colored_polygon(PackedVector2Array([gem + Vector2(0, -11), gem + Vector2(6, 0),
		gem + Vector2(0, 11), gem + Vector2(-6, 0)]), Color("#fff1bc"))


func _arch(canvas: Node2D, foot: Vector2, radius: float, height: float, ink: Color) -> void:
	var center := foot + Vector2(0, radius - height)
	var outline := PackedVector2Array([foot + Vector2(-radius, 0)])
	for i in range(17):
		outline.append(center + Vector2.from_angle(PI + PI * i / 16.0) * radius)
	outline.append(foot + Vector2(radius, 0))
	canvas.draw_colored_polygon(outline, ink)


func _ellipse(canvas: Node2D, center: Vector2, radii: Vector2, ink: Color) -> void:
	var outline := PackedVector2Array()
	for i in range(48):
		outline.append(center + Vector2.from_angle(TAU * i / 48.0) * radii)
	canvas.draw_colored_polygon(outline, ink)
