extends Control
## Original pictograms for the preschool bench. The parent button owns the whole touch target.

const INK := Color("#253849")
const PAPER := Color("#fffdf3")
const COLORS := {
	&"ready": Color("#2d7655"), &"cooldown": Color("#3a647e"), &"crystals": Color("#735699"),
	&"population": Color("#926031"), &"hero": Color("#855e2b"), &"auto": Color("#23735c"),
	&"pick": Color("#526a82"),
}

var symbol: StringName = &"ready":
	set(value):
		if symbol != value:
			symbol = value
			queue_redraw()

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE

func _draw() -> void:
	var radius := minf(size.x, size.y) / 32
	draw_set_transform(size * 0.5, 0, Vector2.ONE * radius)
	draw_circle(Vector2.ZERO, 15, COLORS.get(symbol, INK), true, -1, true)
	match symbol:
		&"locked":
			draw_arc(Vector2(0, -3), 5.0, PI, TAU, 16, PAPER, 2.5, true)
			draw_rect(Rect2(-7, -3, 14, 12), PAPER)
		&"ready":
			draw_polyline(PackedVector2Array([Vector2(-8,0), Vector2(-2,6), Vector2(8,-6)]), PAPER, 4, true)
		&"cooldown":
			draw_arc(Vector2.ZERO, 10, -PI / 2, 1.5 * PI, 32, PAPER, 2.2, true)
			draw_polyline(PackedVector2Array([Vector2(0,-7), Vector2.ZERO, Vector2(6,3)]), PAPER, 2.8, true)
		&"crystals":
			draw_polyline(PackedVector2Array([Vector2(0,-10), Vector2(8,-2), Vector2(0,9), Vector2(-8,-2), Vector2(0,-10)]), PAPER, 2.8, true)
			draw_line(Vector2(-6,9), Vector2(7,-8), PAPER, 2.5, true)
		&"population":
			draw_circle(Vector2(-5,-4), 3.8, PAPER, true, -1, true)
			draw_circle(Vector2(4,-5), 4.5, PAPER, true, -1, true)
			draw_line(Vector2(-5,2), Vector2(-5,7), PAPER, 6, true)
			draw_line(Vector2(4,2), Vector2(4,7), PAPER, 7.5, true)
			draw_line(Vector2(-10,9), Vector2(10,9), PAPER, 2, true)
		&"hero":
			draw_colored_polygon(PackedVector2Array([Vector2(-10,-6), Vector2(-4,-1), Vector2(0,-9),
				Vector2(4,-1), Vector2(10,-6), Vector2(7,5), Vector2(-7,5)]), PAPER)
			draw_line(Vector2(-7,8), Vector2(7,8), PAPER, 2, true)
		&"auto":
			for angle in [0.0, PI]:
				draw_arc(Vector2.ZERO, 8, angle - PI * 0.79, angle + PI * 0.04, 16, PAPER, 2.7, true)
				draw_colored_polygon(PackedVector2Array([Vector2(3,0).rotated(angle), Vector2(8,7).rotated(angle), Vector2(13,-1).rotated(angle)]), PAPER)
		&"pick":
			draw_colored_polygon(PackedVector2Array([Vector2(-6,-10), Vector2(10,2), Vector2(4,3),
				Vector2(7,9), Vector2(3,11), Vector2(-1,5), Vector2(-5,10)]), PAPER)
