extends "res://tests/smoke.gd"
## Inspect the actual production flipbook, including its disappearing ground wave.
const Lunar := preload("res://scripts/visuals/pilots/lunar_flow.gd")


func _run() -> void:
	var atlas := Lunar.INK.get_image()
	_check(atlas.get_size() == Vector2i(Lunar.PHASES, Lunar.Ink.size()) * Lunar.CELL,
			"one shared atlas supplies four tracks of 17 exposures")
	for row: int in Lunar.Ink.values():
		var silhouettes := {}
		var soft := 0
		var overflow := 0
		for n in Lunar.PHASES:
			var frame := atlas.get_region(Rect2i(Vector2i(n, row) * Lunar.CELL, Vector2i.ONE * Lunar.CELL))
			var alpha := PackedByteArray()
			for y in Lunar.CELL:
				for x in Lunar.CELL:
					var a := frame.get_pixel(x, y).a8
					alpha.append(a)
					if a > 8 and a < 248:
						soft += 1
					if a >= 24 and not Lunar.BOUNDS[row].has_point(Vector2(x, y)):
						overflow += 1
			silhouettes[hash(alpha)] = true
		_check(silhouettes.size() == Lunar.PHASES,
				"track %d has a distinct alpha silhouette for every exposure" % row)
		_check(soft > 100 and overflow == 0, "track %d preserves soft free-standing paint within its draw bounds" % row)
	var last_ripple := atlas.get_region(Rect2i(Vector2i(16, Lunar.Ink.RIPPLE) * Lunar.CELL,
				Vector2i.ONE * Lunar.CELL))
	_check(not last_ripple.get_used_rect().has_area(), "the true AoE crest disperses completely")
	for cel in 9:
		var windup := (cel + 0.5) / 9.0
		var blue := Lunar._shaft_axis(windup, 1.0)
		var red := Lunar._shaft_axis(windup, -1.0)
		_check(blue.y < -0.5 and Vector2(-blue.x, blue.y).is_equal_approx(red),
				"the shaft approaches its crystal in both kingdoms on cast pose %d" % cel)
	_finish()
