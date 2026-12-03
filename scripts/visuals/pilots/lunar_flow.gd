extends RefCounted
## Moon-mage presentation only. The model supplies the moving socket, live aim,
## confirmed contact and real splash radius. All spell phases share one texture.
const INK := preload("res://assets/art/vfx/lunar_flow/lunar_flow.png")
const CELL := 160
const PHASES := 17
enum Ink { GATHER, DART, BURST, RIPPLE }
const BOUNDS: Array[Rect2] = [
	Rect2(2, 3, 156, 154), Rect2(2, 40, 156, 82),
	Rect2(1, 1, 158, 158), Rect2(0, 0, 160, 160),
]
const GEM := Vector2(0.5, 0.5)
const TIP := Vector2(285.0/320.0, 0.5)
const CONTACT := Vector2(62.0/320.0, 170.0/320.0)
const LAUNCH := 0.68
## Rigid grip-to-crystal shaft angles in the nine approved wind-up cels.
const CAST_ANGLES := [2.00, -1.94, -5.11, -7.00, -8.00, -8.72, -9.00, 6.06, 35.12]


static func _ink(canvas: CanvasItem, row: Ink, t: float, center: Vector2, axis: Vector2,
		size: Vector2, pivot: Vector2, opacity := 1.0) -> void:
	if opacity < 0.015 or size.x < 2.0:
		return
	var across := Vector2(-axis.y, axis.x)
	if axis.x < 0.0:
		across = -across
	var index := roundi(clampf(t, 0.0, 1.0) * (PHASES - 1))
	var bounds := BOUNDS[row]
	var source := Rect2(Vector2(index, row) * CELL + bounds.position, bounds.size)
	var destination := Rect2((bounds.position / CELL - pivot) * size, bounds.size / CELL * size)
	canvas.draw_set_transform_matrix(Transform2D(axis, across, center))
	canvas.draw_texture_rect_region(INK, destination, source, Color(1, 1, 1, opacity), false, true)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _shaft_axis(windup: float, facing: float) -> Vector2:
	var cel := clampi(floori(windup * CAST_ANGLES.size()), 0, CAST_ANGLES.size() - 1)
	var shaft := Vector2(67, -202).normalized().rotated(deg_to_rad(CAST_ANGLES[cel]))
	shaft.x *= facing
	return shaft


static func approach(canvas: CanvasItem, socket: Vector2, target: Vector2,
		windup: float, quality: int) -> void:
	var aim := socket.direction_to(target)
	if aim == Vector2.ZERO:
		return
	var charge := clampf(windup / LAUNCH, 0.0, 1.0)
	var facing := -1.0 if aim.x < 0.0 else 1.0
	var gather_alpha := smoothstep(0.0, 0.13, windup) * (1.0 - smoothstep(LAUNCH, 0.84, windup))
	if gather_alpha > 0.015:
		var shaft := _shaft_axis(windup, facing)
		var pulse := fposmod(charge * 2.35, 1.0)
		var shaft_tip := socket - shaft * (1.0 - pulse) * 19.0
		_ink(canvas, Ink.DART, pulse, shaft_tip, shaft, Vector2(21, 27), TIP,
				gather_alpha * sin(PI * pulse) * 0.94)
		# Two crescents curl round the gem, close to a star, then rupture into a seed.
		_ink(canvas, Ink.GATHER, charge, socket, aim, Vector2.ONE * 46.0, GEM, gather_alpha)
	if windup <= LAUNCH:
		return
	var flight := inverse_lerp(LAUNCH, 1.0, windup)
	var distance := socket.distance_to(target)
	var arc := minf(distance * 0.065, 8.0)
	var tip := socket.lerp(target, flight) + Vector2.UP * arc * sin(PI * flight)
	var tangent := (target - socket + Vector2.UP * arc * PI * cos(PI * flight)).normalized()
	var length := minf(67.0 if quality > 0 else 58.0, socket.distance_to(tip) / TIP.x)
	_ink(canvas, Ink.DART, flight, tip, tangent, Vector2(length, length), TIP)


static func impact(canvas: CanvasItem, socket: Vector2, target: Vector2,
		t: float, quality: int) -> void:
	var aim := socket.direction_to(target)
	if aim == Vector2.ZERO:
		aim = Vector2.RIGHT
	# The model resolves the shot at contact. The shell opens here and breaks
	# into separate crystals and wisps, independently of the spent staff seed.
	if quality > 0 and t < 0.30 and socket.distance_squared_to(target) > 625.0:
		_ink(canvas, Ink.GATHER, lerpf(0.78, 1.0, t / 0.30), socket, aim,
				Vector2.ONE * 21.0, GEM, 0.74 * (1.0 - smoothstep(0.0, 0.30, t)))
	var fade := 1.0 - smoothstep(0.69, 1.0, t)
	_ink(canvas, Ink.BURST, t, target, aim, Vector2.ONE * 79.0, CONTACT, fade)


static func ground(canvas: CanvasItem, foot: Vector2, radius: float,
		t: float, depth: float, quality: int) -> void:
	if radius <= 0.0:
		return
	# The shockfront travels within the authored frames over a fixed true radius.
	_ink(canvas, Ink.RIPPLE, t, foot, Vector2.RIGHT, 2.0 * radius * Vector2(1.0, depth),
			GEM, 0.42 if quality == 0 else 0.69)
