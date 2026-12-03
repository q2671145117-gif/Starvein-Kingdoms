extends RefCounted
## Three time-dependent rows of painted air: intake curl, accelerating helical
## current, and downstream pressure break. Each row has sixteen developed keys.
const GALE := preload("res://assets/art/vfx/wyvern_wind/gale.png")
const CELL := Vector2(192, 84)
const STAGES := 16
enum Row { INHALE, STREAM, BREAK }


static func _draw(canvas: CanvasItem, row: Row, phase: float, origin: Vector2, direction: Vector2,
		size: Vector2, alpha: float, pivot: Vector2) -> void:
	if alpha <= 0.01 or size.x < 1.0 or size.y < 1.0:
		return
	var frame := mini(STAGES - 1, floori(clampf(phase, 0.0, 1.0) * STAGES))
	var normal := Vector2(-direction.y, direction.x)
	if direction.x < 0:
		normal = -normal
	canvas.draw_set_transform_matrix(Transform2D(direction, normal, origin))
	var source := Rect2(Vector2(frame, int(row)) * CELL, CELL)
	canvas.draw_texture_rect_region(GALE, Rect2(-pivot * size, size), source, Color(1, 1, 1, alpha), false, true)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)


static func windup(canvas: CanvasItem, mouth: Vector2, contact: Vector2, time: float) -> void:
	var axis := mouth.direction_to(contact)
	if axis.is_zero_approx() or time <= 0.18:
		return
	var inhale := smoothstep(0.18, 0.71, time)
	# The coil converges towards the open lips. Its horn and eye stay clear.
	var width := lerpf(20.0, 36.0, inhale)
	_draw(canvas, Row.INHALE, inhale, mouth + axis * lerpf(11.0, 4.0, inhale), axis,
			Vector2(width, width * .75), .82 * inhale * (1.0 - smoothstep(.79,1.0,time)), Vector2(.3,.5))
	if time > .72:
		var progress := smoothstep(.72, 1.0, time)
		# Front crosses the last sliver of air on the simulation's hit, never before.
		var length := mouth.distance_to(contact) * .96 * progress
		_draw(canvas, Row.STREAM, .24 * progress, mouth, axis, Vector2(length, minf(37.0, length * 1.05)),
				smoothstep(.0,.25,progress), Vector2(.015,.5))


static func release(canvas: CanvasItem, mouth: Vector2, contact: Vector2,
		t: float, charged: bool, quality: int) -> void:
	var axis := mouth.direction_to(contact)
	var length := mouth.distance_to(contact)
	if axis.is_zero_approx():
		axis = Vector2.RIGHT
	var power := 1.30 if charged else 1.0
	var trailing := smoothstep(.55, .90, t)
	var stream_width := minf(48.0 * power, length * 1.10)
	var flow := mouth.lerp(contact, trailing)
	var remaining := length * (1.0 - trailing)
	_draw(canvas, Row.STREAM, lerpf(.24,1.0,smoothstep(0,.90,t)), flow, axis,
			Vector2(remaining, stream_width * (1.0 - .34 * trailing)),
			1.0 - smoothstep(.58,.94,t), Vector2(.015,.5))
	# Reflect the flow forward and sideways off the target's surface. Its
	# leading edge separates from even the broad, pale sky-guard silhouette.
	# Only this spent, transparent eddy travels beyond the resolved contact.
	var forward_sign := -1.0 if axis.x < 0 else 1.0
	var outgoing := (axis * 0.35 + Vector2(forward_sign, -.15)).normalized()
	var break_t := 1.0 - pow(1.0 - t, 1.60)
	var width := lerpf(20.0, 59.0, break_t) * power
	var bow := contact + outgoing * (62.0 * power * break_t)
	bow.y -= 12.0 * sin(PI * t)
	_draw(canvas, Row.BREAK, break_t, bow, outgoing, Vector2(width, width * .97),
			1.0 - smoothstep(.50,1.0,t), Vector2(.62,.5))
	if charged and quality > 0:
		var peel := smoothstep(.035,.95,t)
		var curl_axis := outgoing.rotated(-.42 * forward_sign)
		var curl := contact + curl_axis * (6.0 + 50.0 * peel)
		_draw(canvas, Row.INHALE, 1.0 - peel, curl, curl_axis,
				Vector2(28, 20) * (1.0 + .6 * peel), sin(PI * peel) * .86, Vector2(.45,.5))
