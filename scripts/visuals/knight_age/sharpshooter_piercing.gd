extends RefCounted
## Dedicated painted arrow and three shader-baked phases for 贯星神箭.
## Flight is the visible front of an instantaneous model event.
const ARROW := preload("res://assets/art/vfx/sharpshooter_piercing/star_arrow.png")
const WIND := preload("res://assets/art/vfx/sharpshooter_piercing/wind_frames.png")
const PANELS := Vector2(8, 3)
const CELL := Vector2(192, 128)
const HELIX := 0
const PRESSURE := 1
const CONVERGENCE := 2


static func draw_release(canvas: CanvasItem, start: Vector2, end: Vector2, age: float,
		duration: float, quality: int) -> void:
	var distance := start.distance_to(end)
	var axis := start.direction_to(end) if distance > 1.0 else Vector2.RIGHT
	var lifetime := clampf(age / maxf(duration, 0.001), 0.0, 1.0)
	# Even with no room between bow and target, retain the painted muzzle vortex.
	if age < 0.13:
		var charge := age / 0.13
		_ink(canvas, CONVERGENCE, charge, start, axis, Vector2(126, 84),
				1.0 - smoothstep(0.45, 1.0, charge))
	if distance <= 1.0:
		return

	var flight := clampf(distance / 2450.0, 0.046, 0.124)
	var advance := clampf(age / flight, 0.0, 1.0)
	var front := start.lerp(end, advance)
	var wake_length := distance * advance
	var phase := smoothstep(0.0, 0.78, lifetime)
	var wake_alpha := 1.0 - smoothstep(0.16, 1.0, lifetime)
	if wake_length >= 8.0:
		var lanes := clampi(ceili(wake_length / 148.0), 1, 3 if quality > 0 else 2)
		var reach := wake_length / lanes
		for i in lanes:
			var center := start + axis * reach * (i + 0.5)
			_ink(canvas, HELIX, clampf(phase + i * 0.10, 0.0, 1.0), center, axis,
					Vector2(reach * 1.16, lerpf(74.0, 40.0, phase)),
					wake_alpha * (0.70 + 0.28 * i / lanes))

	var bright := 1.0 - smoothstep(flight * 0.78, flight + 0.158, age)
	if bright > 0.001:
		var length := lerpf(82.0, 151.0, smoothstep(0.05, 0.70, advance))
		_stamp(canvas, ARROW, Rect2(0.0, 0.0, 1.0, 1.0), front, axis, Vector2(length, length * 0.296),
				Vector2(0.97, 0.5), bright)


static func draw_contact(canvas: CanvasItem, at: Vector2, direction: Vector2, age: float,
		duration: float, quality: int) -> void:
	var axis := direction if not direction.is_zero_approx() else Vector2.RIGHT
	var phase := clampf(age / maxf(duration, 0.001), 0.0, 1.0)
	# One pressure front per original victim. The white core starts on the
	# settlement frame, while the drawn wind front breaks toward the exit.
	_ink(canvas, PRESSURE, pow(phase, 0.65), at, axis, Vector2(97, 70), 0.88)
	if quality > 0 and phase > 0.13 and phase < 0.93:
		var after := smoothstep(0.13, 0.26, phase) * (1.0 - smoothstep(0.50, 0.93, phase))
		_ink(canvas, HELIX, phase, at + axis * lerpf(2.0, 22.0, phase), axis,
				Vector2(68, 54), 0.44 * after)


static func _ink(canvas: CanvasItem, strip: int, phase: float, at: Vector2, axis: Vector2,
		size: Vector2, opacity: float) -> void:
	var frame := clampi(floori(phase * 8.0), 0, 7)
	var spot := Rect2((Vector2(frame, strip) + Vector2(0.5, 0.5) / CELL) / PANELS,
			(Vector2.ONE - Vector2.ONE / CELL) / PANELS)
	_stamp(canvas, WIND, spot, at, axis, size, Vector2(0.52, 0.5), opacity)


static func _stamp(canvas: CanvasItem, texture: Texture2D, uv: Rect2, at: Vector2, axis: Vector2,
		size: Vector2, pivot: Vector2, opacity: float) -> void:
	if opacity <= 0.001:
		return
	# Keep global mirroring in the selected aim axis and UVs upright.
	var x := axis * size.x
	var y := axis.orthogonal() * size.y * (-1.0 if axis.x < 0.0 else 1.0)
	var p := at - x * pivot.x - y * pivot.y
	var vertices := PackedVector2Array([p, p + x, p + x + y, p + y])
	var coords := PackedVector2Array(
			[uv.position, Vector2(uv.end.x, uv.position.y), uv.end, Vector2(uv.position.x, uv.end.y)])
	canvas.draw_primitive(vertices, PackedColorArray([Color(1.0, 1.0, 1.0, opacity)]), coords, texture)
