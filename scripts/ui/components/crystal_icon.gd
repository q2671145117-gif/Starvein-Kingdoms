extends Control
func _draw() -> void:
	var center := size * 0.5
	var radius := minf(size.x * 0.42, size.y * 0.34)
	var top := center + Vector2(0, -radius * 1.25)
	var right := center + Vector2(radius, 0)
	var bottom := center + Vector2(0, radius * 1.25)
	var left := center + Vector2(-radius, 0)
	draw_polygon(PackedVector2Array([top, right, bottom, left]), PackedColorArray([
		Color("#f5e3ff"), Color("#9a62dd"), Color("#452c87"), Color("#b29df6")]))
	draw_colored_polygon(PackedVector2Array([top, right, center]), Color("#bca4ff"))
	draw_colored_polygon(PackedVector2Array([top, center, left]), Color("#ead7fb"))
	draw_colored_polygon(PackedVector2Array([center, right, bottom]), Color("#6746b0"))
	draw_polyline(PackedVector2Array([top, right, bottom, left, top]), Color("#e0cefb"), 1.3, true)
	if radius > 15.0:
		draw_line(top.lerp(left, 0.28), top.lerp(left, 0.7), Color("#fff7ff"), 2.4, true)
