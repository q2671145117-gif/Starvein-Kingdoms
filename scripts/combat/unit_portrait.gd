extends Control
## Shared picture-book silhouettes. The same painter illustrates cards and troops.
## draw_figure expects the caller's canvas origin at the feet, facing right.

const BLUE := Color("#2478b2")
const BLUE_LIGHT := Color("#81d5eb")
const RED := Color("#b7494c")
const RED_LIGHT := Color("#ffab87")
const INK := Color("#343147")
const BOOT := Color("#554753")
const SKIN := Color("#f2c297")
const GOLD := Color("#e8c178")
const STEEL := Color("#c6d5d3")
const MAGIC := Color("#f5e6a7")

@export_range(0, 1) var side: int = 0:
	set(value):
		side = value
		queue_redraw()

@export_enum("骑士", "弓箭手", "法师") var kind: int = 0:
	set(value):
		kind = value
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var factor := minf(size.x / 68.0, size.y / 68.0)
	if factor <= 0.0:
		return
	var feet := Vector2(size.x * 0.5, size.y * 0.93)
	var facing := 1.0 if side == 0 else -1.0
	draw_set_transform(feet, 0.0, Vector2(facing * factor, factor))
	draw_figure(self, side, kind)


static func team_color(team: int) -> Color:
	return BLUE if team == 0 else RED


static func _shape(canvas: CanvasItem, vertices: PackedVector2Array, fill: Color) -> void:
	canvas.draw_colored_polygon(vertices, fill)
	var outline := vertices.duplicate()
	outline.append(vertices[0])
	canvas.draw_polyline(outline, INK, 1.65, true)


static func _line(canvas: CanvasItem, start: Vector2, end: Vector2, fill: Color, width: float) -> void:
	canvas.draw_line(start, end, INK, width + 2.6, true)
	canvas.draw_line(start, end, fill, width, true)


static func _face(canvas: CanvasItem) -> void:
	canvas.draw_circle(Vector2(1, -36), 11, INK, true, -1, true)
	canvas.draw_circle(Vector2(1, -36), 9.4, SKIN, true, -1, true)
	canvas.draw_circle(Vector2(7, -36), 1.5, INK, true, -1, true)


static func draw_figure(canvas: CanvasItem, team: int, unit_kind: int, stride: float = 0.0) -> void:
	var cloth := team_color(team)
	var trim := BLUE_LIGHT if team == 0 else RED_LIGHT
	_line(canvas, Vector2(-5, -14), Vector2(-7 + stride, -1), BOOT, 5.0)
	_line(canvas, Vector2(4, -14), Vector2(7 - stride, -2), BOOT, 5.0)
	_shape(canvas, [Vector2(-7,-33), Vector2(6,-31), Vector2(10,-12), Vector2(6,-9), Vector2(-12,-10)], cloth)
	match unit_kind:
		0: _knight(canvas, cloth, trim)
		1: _archer(canvas, cloth, trim)
		2: _mage(canvas, cloth, trim)


static func _knight(canvas: CanvasItem, cloth: Color, trim: Color) -> void:
	# A broad steel face guard, feather crest and heraldic kite shield.
	_line(canvas, Vector2(12,-20), Vector2(19,-40), STEEL, 4)
	_line(canvas, Vector2(9,-27), Vector2(19,-23), GOLD, 2.5)
	canvas.draw_circle(Vector2(12,-20), 3.5, SKIN)
	_face(canvas)
	_shape(canvas, [Vector2(-11,-36), Vector2(-10,-44), Vector2(-5,-49), Vector2(4,-49), Vector2(10,-45), Vector2(12,-39), Vector2(0,-39), Vector2(-4,-32)], STEEL)
	_shape(canvas, [Vector2(-3,-49), Vector2(-8,-54), Vector2(-16,-55), Vector2(-20,-51), Vector2(-19,-45), Vector2(-13,-49), Vector2(-6,-47)], trim)
	_line(canvas, Vector2(-6,-40), Vector2(11,-40), GOLD, 2)
	_shape(canvas, [Vector2(-15,-31), Vector2(-4,-32), Vector2(0,-28), Vector2(-2,-18), Vector2(-8,-12), Vector2(-16,-19), Vector2(-18,-27)], cloth)
	canvas.draw_polyline(PackedVector2Array([Vector2(-15,-25), Vector2(-9,-21), Vector2(-3,-26)]), trim, 2.5, true)
	canvas.draw_circle(Vector2(-9,-25), 2, GOLD)


static func _archer(canvas: CanvasItem, cloth: Color, trim: Color) -> void:
	# The bowstring forms a visible triangle against the curved wooden limb.
	_line(canvas, Vector2(-6,-16), Vector2(-13,-37), BOOT, 5)
	_line(canvas, Vector2(-12,-35), Vector2(-17,-44), GOLD, 1.8)
	_face(canvas)
	_shape(canvas, [Vector2(-13,-31), Vector2(-13,-40), Vector2(-8,-47), Vector2(-15,-49), Vector2(-2,-50), Vector2(12,-43), Vector2(13,-40), Vector2(2,-41), Vector2(-5,-35), Vector2(-6,-29)], cloth)
	canvas.draw_line(Vector2(-2,-43), Vector2(9,-41), trim, 2.2, true)
	_line(canvas, Vector2(-8,-29), Vector2(7,-14), GOLD, 2)
	var bow := PackedVector2Array([Vector2(18,-44), Vector2(23,-39), Vector2(26,-31), Vector2(26,-22), Vector2(22,-13), Vector2(18,-9)])
	canvas.draw_polyline(bow, INK, 5, true)
	canvas.draw_polyline(bow, GOLD, 2.5, true)
	canvas.draw_polyline(PackedVector2Array([bow[0], Vector2(8,-26), bow[-1]]), STEEL, 1, true)
	_line(canvas, Vector2(4,-25), Vector2(23,-25), trim, 3.5)
	canvas.draw_circle(Vector2(23,-26), 2.8, SKIN)


static func _mage(canvas: CanvasItem, cloth: Color, trim: Color) -> void:
	# Long split robe, bent hat and a lit four-point crystal.
	_shape(canvas, [Vector2(-7,-31), Vector2(5,-31), Vector2(10,-17), Vector2(15,-6), Vector2(3,-8), Vector2(-3,-5), Vector2(-15,-7)], cloth)
	canvas.draw_line(Vector2(1,-28), Vector2(3,-10), trim, 2.4, true)
	_face(canvas)
	_shape(canvas, [Vector2(-15,-40), Vector2(-8,-44), Vector2(-4,-54), Vector2(-10,-59), Vector2(-1,-57), Vector2(9,-45), Vector2(16,-42), Vector2(11,-39), Vector2(-3,-41)], cloth)
	canvas.draw_line(Vector2(-7,-45), Vector2(9,-43), GOLD, 2.3, true)
	_line(canvas, Vector2(15,-3), Vector2(21,-39), GOLD, 3)
	canvas.draw_circle(Vector2(20,-46), 9, Color(MAGIC, 0.20))
	_shape(canvas, [Vector2(21,-54), Vector2(26,-47), Vector2(20,-38), Vector2(16,-46)], trim)
	canvas.draw_circle(Vector2(21,-46), 2, MAGIC)
	_line(canvas, Vector2(2,-26), Vector2(18,-23), trim, 4)
	canvas.draw_circle(Vector2(18,-23), 2.6, SKIN)
