extends Control
## Static menu artwork, drawn in a 1920 × 1080 design space.

const DESIGN_SIZE := Vector2(1920, 1080)
const CENTER := Vector2(1360, 510)
const SKY := Color("#0b1121")
const GOLD := Color("#d5b981")
const PALE := Color("#f6e7bd")
const AQUA := Color("#75adae")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	draw_set_transform(Vector2.ZERO, 0.0, size / DESIGN_SIZE)
	draw_rect(Rect2(Vector2.ZERO, DESIGN_SIZE), SKY)
	# Broad translucent washes give the instrument a pool of blue light.
	for layer in range(36, 0, -1):
		var radius := 270.0 + layer * 17.0
		draw_circle(CENTER, radius, Color(0.19, 0.31, 0.39, 0.014))
	_draw_stars()
	_draw_constellations()
	_draw_instrument()


func _draw_stars() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8342
	for index in 275:
		var point := Vector2(rng.randf() * DESIGN_SIZE.x, rng.randf() * DESIGN_SIZE.y)
		var strength := rng.randf_range(0.20, 0.75)
		if point.x < 840.0:
			strength *= 0.55
		var ink := Color(PALE if index % 5 == 0 else AQUA, strength)
		draw_circle(point, rng.randf_range(0.6, 1.6), ink)
		if index % 27 == 0:
			draw_line(point - Vector2(3, 0), point + Vector2(3, 0), ink)
			draw_line(point - Vector2(0, 4), point + Vector2(0, 4), ink)


func _draw_constellations() -> void:
	var paths := [
		PackedVector2Array([Vector2(690, 236), Vector2(766, 209), Vector2(803, 137), Vector2(871, 155), Vector2(933, 101)]),
		PackedVector2Array([Vector2(822, 838), Vector2(922, 783), Vector2(956, 836), Vector2(1069, 860), Vector2(1111, 927)]),
		PackedVector2Array([Vector2(1647, 846), Vector2(1683, 905), Vector2(1757, 921), Vector2(1804, 855), Vector2(1865, 837)]),
		PackedVector2Array([Vector2(1750, 195), Vector2(1798, 156), Vector2(1844, 172), Vector2(1904, 112)]),
	]
	for points: PackedVector2Array in paths:
		draw_polyline(points, Color(AQUA, 0.25), 1.15, true)
		for point in points:
			draw_circle(point, 2.7, Color(GOLD, 0.73))
		draw_arc(points[0], 6.0, 0, TAU, 18, Color(AQUA, 0.5), 1, true)


func _ring(radius: float, ink: Color, weight: float = 1.0) -> void:
	draw_arc(CENTER, radius, 0, TAU, 240, ink, weight, true)


func _ellipse(major: float, minor: float, tilt: float, ink: Color) -> void:
	var points := PackedVector2Array()
	for index in 161:
		var t := TAU * index / 160.0
		points.append(CENTER + Vector2(major * cos(t), minor * sin(t)).rotated(tilt))
	draw_polyline(points, ink, 1.6, true)


func _draw_instrument() -> void:
	_ring(391, Color(AQUA, 0.17))
	_ring(353, Color(GOLD, 0.50), 1.5)
	_ring(347, Color(GOLD, 0.38))
	_ring(319, Color(GOLD, 0.43))
	_ring(296, Color(AQUA, 0.42))
	_ring(226, Color(AQUA, 0.27))
	_ring(128, Color(GOLD, 0.37))
	for index in 180:
		var direction := Vector2.RIGHT.rotated(TAU * index / 180.0)
		var length := 6.0
		if index % 15 == 0:
			length = 23.0
		elif index % 5 == 0:
			length = 14.0
		draw_line(CENTER + direction * (344.0 - length), CENTER + direction * 344.0, Color(GOLD, 0.61), 1.2, true)
	for index in 12:
		var angle := TAU * index / 12.0
		var axis := Vector2.RIGHT.rotated(angle)
		draw_dashed_line(CENTER + axis * 140.0, CENTER + axis * 314.0, Color(AQUA, 0.27), 1, 4, true, true)
		draw_arc(CENTER, 372, angle - 0.13, angle + 0.13, 22, Color(GOLD, 0.50), 1.5, true)
		var node := CENTER + axis * 372.0
		draw_circle(node, 3.5, GOLD)
		if index % 3 == 0:
			var across := axis.orthogonal()
			draw_colored_polygon(PackedVector2Array([node + axis * 22, node - across * 5, node - axis * 12, node + across * 5]), GOLD)
	_ellipse(416, 124, -0.52, Color(AQUA, 0.58))
	_ellipse(318, 142, 0.94, Color(GOLD, 0.51))
	_ellipse(297, 94, -1.35, Color(AQUA, 0.48))
	for angle in [0.28, 2.56, 4.12]:
		var satellite := CENTER + Vector2.RIGHT.rotated(angle) * 296.0
		draw_circle(satellite, 7.0, SKY)
		draw_arc(satellite, 7, 0, TAU, 24, GOLD, 1.5, true)
		draw_circle(satellite, 2.3, PALE)
	_draw_compass()


func _draw_compass() -> void:
	for index in 8:
		var angle := index * TAU / 8.0 - PI / 2.0
		var axis := Vector2.RIGHT.rotated(angle)
		var tip := CENTER + axis * (194.0 if index % 2 == 0 else 94.0)
		var left := CENTER + axis.rotated(-PI / 8.0) * 33.0
		var right := CENTER + axis.rotated(PI / 8.0) * 33.0
		draw_colored_polygon(PackedVector2Array([CENTER, left, tip]), PALE if index % 2 == 0 else GOLD)
		draw_colored_polygon(PackedVector2Array([CENTER, tip, right]), Color("#8c7556") if index % 2 == 0 else Color("#577574"))
		draw_line(left, tip, GOLD, 1, true)
		draw_line(tip, right, GOLD, 1, true)
	draw_circle(CENTER, 15, SKY)
	_ring(15, GOLD, 2)
	draw_circle(CENTER, 5, PALE)
