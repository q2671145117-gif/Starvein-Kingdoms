extends Control

const CHART_SIZE := Vector2(1920, 1080)
const SEA := Color("#111c26")
const GRID := Color("#24343e")
const GRID_MARK := Color("#354750")
const LAND := Color("#1b3036")
const PEAK := Color("#223b3f")
const CONTOUR := Color("#355256")
const INDEX_CONTOUR := Color("#50807c")
const SUMMIT := Color("#aa996d")
const MARKER := Color("#f0cd86")

var _ridges: Array[PackedVector2Array] = []
var _levels := PackedInt32Array()
var _marker := Vector2.ZERO
var _has_marker := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	_add_ridge(Vector2(345, 260), Vector2(350, 166), -0.52, 1.3, 14)
	_add_ridge(Vector2(1370, 370), Vector2(450, 210), -0.36, 3.7, 17)
	_add_ridge(Vector2(702, 845), Vector2(355, 181), -0.45, 5.9, 14)
	_add_ridge(Vector2(1840, 980), Vector2(218, 112), -0.44, 2.4, 10)


## Mark the selected point in coordinates relative to this control (0..1).
func set_marker(normalized: Vector2) -> void:
	_marker = normalized.clamp(Vector2.ZERO, Vector2.ONE)
	_has_marker = true
	queue_redraw()


func _add_ridge(center: Vector2, axes: Vector2, angle: float, phase: float, count: int) -> void:
	# Keep each summit off-centre so the contours show steep and shallow slopes.
	for level in range(count):
		var fraction := float(level) / count
		var radius := 1.0 - fraction
		var summit_shift := Vector2(axes.x * 0.27, -axes.y * 0.13) * fraction
		var outline := PackedVector2Array()
		for step in range(160):
			var t := TAU * step / 160.0
			var shape := 1.0 + 0.17 * sin(3.0 * t + phase) + 0.10 * cos(5.0 * t - phase)
			shape += radius * (0.05 * sin(8.0 * t + phase) + 0.025 * cos(12.0 * t))
			var local := axes * Vector2.from_angle(t) * shape * radius + summit_shift
			outline.append(center + local.rotated(angle))
		outline.append(outline[0])
		_ridges.append(outline)
		_levels.append(level)


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, size / CHART_SIZE)
	draw_rect(Rect2(Vector2.ZERO, CHART_SIZE), SEA)
	for x in range(0, int(CHART_SIZE.x), 96):
		draw_line(Vector2(x, 0), Vector2(x, CHART_SIZE.y), GRID)
	for y in range(0, int(CHART_SIZE.y), 96):
		draw_line(Vector2(0, y), Vector2(CHART_SIZE.x, y), GRID)
	for x in range(96, int(CHART_SIZE.x), 192):
		for y in range(96, int(CHART_SIZE.y), 192):
			var cross := Vector2(x, y)
			draw_line(cross - Vector2(4, 0), cross + Vector2(4, 0), GRID_MARK)
			draw_line(cross - Vector2(0, 4), cross + Vector2(0, 4), GRID_MARK)

	for i in range(_ridges.size()):
		var level := _levels[i]
		var points := _ridges[i]
		if level == 0 or level == 8:
			draw_colored_polygon(points.slice(0, points.size() - 1), LAND if level == 0 else PEAK)
		var ink := CONTOUR
		if level % 4 == 0:
			ink = INDEX_CONTOUR if level < 12 else SUMMIT
		draw_polyline(points, ink, 1.5 if level % 4 == 0 else 1.0, true)

	for station in [Vector2(547, 433), Vector2(865, 294), Vector2(1093, 652), Vector2(1525, 775)]:
		draw_circle(station, 2.5, SUMMIT)
		draw_arc(station, 7.5, 0, TAU, 24, GRID_MARK, 1.0, true)

	if _has_marker:
		var position_on_chart := _marker * CHART_SIZE
		draw_circle(position_on_chart, 3.5, MARKER)
		draw_arc(position_on_chart, 14.0, 0, TAU, 40, MARKER, 1.8, true)
		for direction in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
			draw_line(position_on_chart + direction * 17.0, position_on_chart + direction * 24.0, MARKER, 1.6, true)
