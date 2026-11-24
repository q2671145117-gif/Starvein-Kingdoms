extends Button

@export_enum("Pause", "Restart", "Back") var command: int
var resuming := false


func _draw() -> void:
	var center := Vector2(34, size.y * 0.5)
	var ink := Color("#3e5060")
	if disabled:
		ink.a = 0.45
	match command:
		0:
			if resuming:
				draw_colored_polygon(PackedVector2Array([center + Vector2(-8, -13), center + Vector2(13, 0), center + Vector2(-8, 13)]), ink)
			else:
				for x in [-8, 3]:
					draw_rect(Rect2(center + Vector2(x, -11), Vector2(6, 22)), ink)
		1:
			draw_arc(center, 12, -2.2, 2.75, 24, ink, 3.5, true)
			draw_colored_polygon(PackedVector2Array([center + Vector2(-14, -14), center + Vector2(-13, -3), center + Vector2(-3, -8)]), ink)
		2:
			draw_line(center + Vector2(-10, 0), center + Vector2(12, 0), ink, 4, true)
			draw_polyline(PackedVector2Array([center + Vector2(-1, -10), center + Vector2(-11, 0), center + Vector2(-1, 10)]), ink, 4, true)
