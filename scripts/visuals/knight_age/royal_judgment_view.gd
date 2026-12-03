extends RefCounted

const ATLAS := preload("res://assets/art/vfx/royal_judgment/exposures.png")
const STANDARD := preload("res://assets/art/vfx/royal_judgment/standard.png")
const BLADE_GLINT := preload("res://assets/art/vfx/royal_judgment/blade_glint.png")
const CELL := 160.0
const EXPOSURES := 10
const DURATION := 0.69
const OCHRE := Color("#e7ba63")
const CHAMPAGNE := Color("#fff2cb")

static var _glint_quad := _make_glint_quad()


static func draw_ground(canvas: CanvasItem, caster_foot: Vector2, facing: float, age: float, quality: int) -> void:
	if age < 0.0 or age >= DURATION:
		return
	var advance := 1.0 - exp(-9.0 * age)
	var width := lerpf(87.0, 218.0, advance)
	var envelope := (1.0 - smoothstep(0.22, DURATION, age)) * 0.78
	var center := caster_foot + Vector2(facing * lerpf(4.0, 29.0, advance), 1.0)
	if quality > 0 and age > 0.075:
		_paint(canvas, 1, age - 0.075, center - Vector2(facing * 10.0, 2.0), 0.0, facing,
				Vector2(width * 0.83, width * 0.65), Vector2(0.5, 0.5), Color(OCHRE, envelope * 0.36))
	_paint(canvas, 1, age, center, facing * -0.06, facing,
			Vector2(width, width * 0.68), Vector2(0.5, 0.5), Color(CHAMPAGNE, envelope))


static func draw_release(canvas: CanvasItem, sword_tip: Vector2, facing: float, age: float, quality: int) -> void:
	if age < 0.0 or age >= DURATION:
		return
	var pace := 1.0 - exp(-10.5 * age)
	var tilt := lerpf(-0.41, 0.37, smoothstep(0.0, 0.43, age))
	var center := sword_tip + Vector2(facing * lerpf(-6.0, 79.0, pace), -19.0 + 26.0 * age)
	var size := Vector2(lerpf(94.0, 170.0, pace), lerpf(106.0, 160.0, pace))
	var light := 1.0 - smoothstep(0.25, DURATION, age)
	if quality > 0 and age > 0.035:
		_paint(canvas, 0, age - 0.035, center - Vector2(facing * 19.0, -7.0),
				facing * (tilt - 0.18), facing, size * Vector2(0.95, 0.80), Vector2(0.5, 0.5), Color(OCHRE, light * 0.43))
	if quality > 1 and age > 0.085:
		_paint(canvas, 0, age - 0.078, center - Vector2(facing * 31.0, 10.0),
				facing * (tilt - 0.30), facing, size * Vector2(0.86, 0.65), Vector2(0.5, 0.5), Color(CHAMPAGNE, light * 0.27))
	_paint(canvas, 0, age, center, facing * tilt, facing, size, Vector2(0.5, 0.5), Color(Color.WHITE, light))


static func draw_contact(canvas: CanvasItem, contact: Vector2, facing: float, age: float, quality: int) -> void:
	if age < 0.0 or age >= 0.58:
		return
	var release := 1.0 - exp(-23.0 * age)
	var scatter := smoothstep(0.08, 0.51, age)
	var light := 1.0 - smoothstep(0.09, 0.58, age)
	var size := Vector2(lerpf(44.0, 83.0, release), lerpf(62.0, 111.0, release))
	_paint(canvas, 2, age * 1.16, contact + Vector2(0.0, -8.0 * scatter), facing * -0.24,
			facing, size, Vector2(0.5, 0.73), Color(Color.WHITE, light))
	if quality > 0 and age > 0.045 and age < 0.30:
		var secondary := contact + Vector2(facing * 12.0 * scatter, 0.0)
		_paint(canvas, 2, age * 1.5, secondary, facing * 0.78, facing, size * 0.80,
				Vector2(0.5, 0.70), Color(OCHRE, light * 0.39))


static func draw_standard(canvas: CanvasItem, caster_foot: Vector2, clock: float, quality: int) -> void:
	var shimmer := 0.5 + 0.5 * sin(TAU * clock / 3.4)
	var span := 77.0 if quality > 0 else 66.0
	var size := Vector2(span, span * 0.38)
	var point := caster_foot + Vector2(0.0, 7.0)
	canvas.draw_set_transform(Vector2.ZERO)
	canvas.draw_texture_rect(STANDARD, Rect2(point - size * 0.5, size), false, Color(Color.WHITE, 0.44 + 0.20 * shimmer))


static func draw_blade_charge(canvas: CanvasItem, grip: Vector2, tip: Vector2, age: float, tint: Color) -> void:
	if age < 0.0 or age > 0.24:
		return
	var travel := clampf(age / 0.105, 0.0, 1.0)
	var strength := clampf(tint.a, 0.0, 1.0) * (1.0 - smoothstep(0.098, 0.24, age))
	var shaft := tip - grip
	var glowing_point := grip.lerp(tip, lerpf(0.57, 0.75, travel))
	var size := Vector2(shaft.length() * lerpf(0.75, 1.05, travel), lerpf(8.0, 13.0, travel))
	var transform := Transform2D(shaft.angle(), size, 0.0, glowing_point)
	canvas.draw_mesh(_glint_quad, BLADE_GLINT, transform, Color(Color.WHITE, strength))


static func _paint(canvas: CanvasItem, layer: int, age: float, at: Vector2, angle: float,
		facing: float, size: Vector2, pivot: Vector2, color: Color) -> void:
	var frame := clampi(floori(age * EXPOSURES / DURATION), 0, EXPOSURES - 1)
	canvas.draw_set_transform(at, angle, Vector2(facing, 1.0))
	canvas.draw_texture_rect_region(ATLAS, Rect2(-size * pivot, size), Rect2(frame * CELL, layer * CELL, CELL, CELL), color, false, true)
	canvas.draw_set_transform(Vector2.ZERO)


static func _make_glint_quad() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var surface := []
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX] = PackedVector2Array([Vector2(-0.5, -0.5), Vector2(0.5, -0.5),
			Vector2(0.5, 0.5), Vector2(-0.5, 0.5)])
	surface[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
	surface[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface)
	return mesh
