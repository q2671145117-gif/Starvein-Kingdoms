extends RefCounted
## Shared read-only flipbook. Each row is a different painting with eight
## shader-developed stages. Contact callbacks receive confirmed model events.
const ATLAS := preload("res://assets/art/vfx/pilot_strikes/strikes.png")
const CELLS := 8
const CELL := 144
enum Plate { SWEEP, GLINT, EMBERS, COIL, COMET, BLOOM, TALON, WAKE, PINIONS }
## Conservative visible bounds, unioned over all eight frames. Skip the
## transparent margins, especially around horizontal comets and wing wakes.
const PAINT_BOUNDS: Array[Rect2] = [
	Rect2(1,11,142,122), Rect2(1,14,143,115), Rect2(10,14,124,116),
	Rect2(0,4,144,136), Rect2(0,44,144,55), Rect2(0,0,144,144),
	Rect2(3,0,138,144), Rect2(0,26,144,93), Rect2(4,0,136,144)
]
const GLINT_CORE := Vector2(0.35, 0.51)
const BLOOM_CORE := Vector2(0.59, 0.57)


## All combat coordinates are in the battlefield canvas. Mirroring only the
## along-path axis keeps glints and paint plumes upright for the second team.
static func _plate(canvas: CanvasItem, row: Plate, t: float, center: Vector2,
		axis: Vector2, size: Vector2, opacity := 1.0, pivot := Vector2(0.5, 0.5)) -> void:
	if opacity < 0.015 or size.x < 1.0:
		return
	var direction := axis.normalized()
	if direction == Vector2.ZERO:
		direction = Vector2.RIGHT
	var upright := direction.orthogonal()
	if direction.x < 0.0:
		upright = -upright
	var frame := mini(CELLS - 1, floori(clampf(t, 0.0, 1.0) * CELLS))
	var bounds := PAINT_BOUNDS[row]
	var source := Rect2(Vector2(frame, int(row)) * CELL + bounds.position, bounds.size)
	var destination := Rect2((bounds.position / CELL - pivot) * size, bounds.size / CELL * size)
	canvas.draw_set_transform_matrix(Transform2D(direction, upright, center))
	canvas.draw_texture_rect_region(ATLAS, destination, source,
			Color(1.0, 1.0, 1.0, clampf(opacity, 0.0, 1.0)), false, true)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)


static func steel(canvas: CanvasItem, start: Vector2, target: Vector2, t: float,
		scale: float, quality: int) -> void:
	var axis := start.direction_to(target)
	var sweep_fade := 1.0 - smoothstep(0.18, 0.70, t)
	_plate(canvas, Plate.SWEEP, t, target - axis * (5.0 - 4.0*t), axis,
			Vector2.ONE * lerpf(38.0, 57.0, ease(t, 0.35)) * scale, sweep_fade)
	_plate(canvas, Plate.GLINT, t, target + axis * (2.0*t), axis,
			Vector2.ONE * lerpf(26.0, 35.0, t) * scale, 1.0 - smoothstep(0.08, 0.75, t), GLINT_CORE)
	if quality > 0 and t > 0.12:
		var trail := inverse_lerp(0.12, 1.0, t)
		var lift := Vector2.UP * 10.0 * sin(PI * trail)
		_plate(canvas, Plate.EMBERS, trail, target + axis*(4.0 + 16.0*trail) + lift, axis,
				Vector2.ONE * (14.0 + 7.0*trail) * scale, 0.92*(1.0 - trail))


static func moon_approach(canvas: CanvasItem, socket: Vector2, target: Vector2,
		windup: float, quality: int) -> void:
	const LAUNCH := 0.63
	var axis := socket.direction_to(target)
	if axis == Vector2.ZERO:
		return
	var glow := smoothstep(0.04, 0.55, windup) * (1.0 - smoothstep(0.57, 0.80, windup))
	var wind := clampf(windup / LAUNCH, 0.0, 1.0)
	if glow > 0.0:
		var turn := -0.44 + 0.74*wind
		var facing := 1.0 if axis.x >= 0.0 else -1.0
		_plate(canvas, Plate.COIL, 0.20 + 0.24*wind, socket, axis.rotated(facing * turn),
				Vector2.ONE * lerpf(16.0, 42.0, wind), glow)
		if quality >= 2:
			_plate(canvas, Plate.BLOOM, 0.6*(1.0-wind), socket, axis,
					Vector2.ONE * lerpf(7.0, 20.0, wind), glow*0.83, BLOOM_CORE)
	if windup <= LAUNCH:
		return
	# The model releases and applies damage in one tick. The painted tip
	# meets the moving target on that tick; the impact never launches a second shot.
	var flight := clampf(inverse_lerp(LAUNCH, 1.0, windup), 0.0, 1.0)
	var tip := socket.lerp(target, flight)
	var width := minf(46.0 + 4.0*quality, maxf(5.0, socket.distance_to(tip)))
	_plate(canvas, Plate.COMET, 0.1 + 0.36*flight, tip, axis, Vector2.ONE * width,
			1.0, Vector2(0.97, 0.5))


static func moon_impact(canvas: CanvasItem, start: Vector2, target: Vector2,
		t: float, quality: int) -> void:
	var axis := start.direction_to(target)
	var fade := 1.0 - smoothstep(0.50, 1.0, t)
	var growth := ease(t, 0.34)
	_plate(canvas, Plate.BLOOM, t, target, Vector2.RIGHT,
			Vector2.ONE * lerpf(38.0, 70.0, growth), fade, BLOOM_CORE)
	if quality >= 2:
		_plate(canvas, Plate.COIL, t, target + axis * (4.0*t), axis,
				Vector2.ONE * lerpf(22.0, 58.0, growth), fade * 0.86)


static func moon_ripple(canvas: CanvasItem, foot: Vector2, radius: float,
		t: float, depth: float, quality: int) -> void:
	if radius <= 0.0:
		return
	var bloom := ease(t, 0.38)
	var width := 2.0 * radius * lerpf(0.18, 0.98, bloom)
	var opacity := (1.0 - smoothstep(0.36, 1.0, t)) * (0.46 if quality == 0 else 0.73)
	_plate(canvas, Plate.COIL, t, foot, Vector2.RIGHT, Vector2(width, width * depth), opacity)


static func air_contact(canvas: CanvasItem, start: Vector2, target: Vector2,
		t: float, quality: int, charged: bool) -> void:
	var axis := start.direction_to(target)
	if axis == Vector2.ZERO:
		axis = Vector2.RIGHT
	var growth := ease(t, 0.36)
	var fade := 1.0 - smoothstep(0.28, 1.0, t)
	if charged:
		# The target can sit directly under a diving head. Extend the wake
		# downstream of contact so neither the beak nor the eye is painted over.
		var span := lerpf(63.0, 83.0, growth)
		var wake_alpha := smoothstep(0.015, 0.15, t) * fade
		_plate(canvas, Plate.WAKE, t, target + axis * lerpf(3.0, 11.0, growth), axis,
				Vector2(span, span * 0.75), wake_alpha * 0.93, Vector2(0.14, 0.5))
		if quality >= 2:
			_plate(canvas, Plate.PINIONS, t, target + axis * (8.0 + 18.0*growth),
					axis, Vector2.ONE * lerpf(25.0, 48.0, growth), wake_alpha * 0.86, Vector2(0.24, 0.5))
	_plate(canvas, Plate.TALON, t, target + axis * lerpf(1.0, 8.0, growth), axis,
			Vector2.ONE * (lerpf(32.0, 47.0, growth) if charged else lerpf(24.0, 34.0, growth)),
			fade, Vector2(0.36, 0.5))
