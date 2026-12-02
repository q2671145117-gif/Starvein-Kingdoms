extends Control
## A passive layer for the question, a choice or a visual teaching cue.
## The math bank supplies all contents. The canvas never reads an answer key.

const FONT := preload("res://assets/fonts/interface.otf")
const NUMBER_TILE := preload("res://starvein-ui/stage4_hud/question_unknown.png")
const INK := Color("#263c53")
const BRANCH := Color("#58738b")
const INLINE_TILE_SIZE := 80.0
const MATH_SYMBOLS := ["+", "−", "-", "－", "＋", "×", "÷", "=", "＝", "?", "□", "▢",
	"<", ">", "＜", "＞", "↑", "↓", "←", "→", "/", "\\"]
const COLORS := {
	"red": Color("#eb7057"), "orange": Color("#ed9a46"), "gold": Color("#f6c34b"),
	"green": Color("#78ab50"), "blue": Color("#599dcc"), "purple": Color("#ac88cf"),
}
static var _apple := PackedVector2Array([Vector2(-0.09, -0.25), Vector2(-0.20, -0.32),
	Vector2(-0.34, -0.29), Vector2(-0.45, -0.19), Vector2(-0.48, -0.02), Vector2(-0.44, 0.16),
	Vector2(-0.34, 0.35), Vector2(-0.22, 0.44), Vector2(-0.09, 0.44), Vector2(0.0, 0.40),
	Vector2(0.11, 0.45), Vector2(0.22, 0.43), Vector2(0.35, 0.33), Vector2(0.44, 0.15),
	Vector2(0.48, -0.03), Vector2(0.42, -0.21), Vector2(0.31, -0.30), Vector2(0.15, -0.31),
	Vector2(0.04, -0.26)])
static var _pear := PackedVector2Array([Vector2(-0.12, -0.32), Vector2(-0.21, -0.25),
	Vector2(-0.24, -0.12), Vector2(-0.38, 0.06), Vector2(-0.41, 0.19), Vector2(-0.35, 0.34),
	Vector2(-0.20, 0.44), Vector2(0.0, 0.48), Vector2(0.20, 0.44), Vector2(0.35, 0.34),
	Vector2(0.41, 0.19), Vector2(0.38, 0.06), Vector2(0.24, -0.12), Vector2(0.21, -0.25),
	Vector2(0.12, -0.32), Vector2(0, -0.36)])
static var _stem := PackedVector2Array([Vector2(0.00, -0.33), Vector2(0.06, -0.47)])
static var _fruit_leaf := PackedVector2Array([Vector2(0.05, -0.35), Vector2(0.13, -0.47),
	Vector2(0.25, -0.49), Vector2(0.33, -0.46), Vector2(0.25, -0.37), Vector2(0.14, -0.32)])

static var _ink_rects: Dictionary[String, Rect2] = {}

var _document: Dictionary = {}
var _peer_count := 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	clip_contents = true
	resized.connect(queue_redraw)
	hide()


func configure_question(question: Dictionary) -> bool:
	if question.has("draw"):
		return set_document(question.draw)
	# Some older numeric prompts were stored as plain text. Route these
	# through the same wordless renderer, including their missing position.
	var legacy := str(question.get("visual", ""))
	var tokens := []
	var unknowns := 0
	var contains_arithmetic := false
	for glyph in RegEx.create_from_string("[0-9]+|[^\\s]").search_all(legacy):
		var part := glyph.get_string()
		if part.is_valid_int():
			tokens.append({"kind": "number", "value": int(part)})
		elif part in ["+", "−", "-", "=", "?", "□", "▢"]:
			tokens.append({"kind": "symbol", "value": part})
			if _is_blank(tokens.back()):
				unknowns += 1
			elif part != "=":
				contains_arithmetic = true
		else:
			return set_document({})
	if unknowns > 1:
		return set_document({})
	if contains_arithmetic:
		# A result or an addend can be missing; an arithmetic expression
		# on either side of a comparison can never be selected.
		if tokens.size() != 5 or tokens[1].value not in ["+", "−", "-"] or tokens[3].value != "=":
			return set_document({})
	return set_document({"layout": "row", "tokens": tokens})


func configure_choice(question: Dictionary, answer: int) -> bool:
	var choices: Dictionary = question.get("choice_graphics", {})
	var maximum := 0
	for choice: Dictionary in choices.values():
		for token: Dictionary in choice.get("tokens", []):
			if token.get("kind") == "shape":
				maximum = maxi(maximum, int(token.get("count", 1)))
	return set_document(choices.get(answer, {}), maximum)


func set_document(document: Dictionary, peer_count := 0) -> bool:
	_document = document
	_peer_count = peer_count
	visible = not document.get("tokens", []).is_empty()
	queue_redraw()
	return visible


func _draw() -> void:
	var tokens: Array = _document.get("tokens", [])
	if tokens.is_empty() or size.x < 1 or size.y < 1:
		return
	var bounds := Rect2(Vector2(6, 2), size - Vector2(12, 4))
	if _document.get("layout", "row") == "part_whole":
		_draw_part_whole(tokens, bounds)
	else:
		_draw_row(tokens, bounds, int(_document.get("cycle_length", 0)))


func _draw_row(tokens: Array, bounds: Rect2, cycle_length: int) -> void:
	if tokens.size() == 1:
		_draw_token(tokens[0], bounds)
		return
	var cells := _row_cells(tokens, bounds, cycle_length)
	var group_step := INF
	for i in tokens.size():
		var token: Dictionary = tokens[i]
		if token.get("kind") == "shape":
			group_step = minf(group_step, _grid_metrics(maxi(1, int(token.get("count", 1))), cells[i]).y)
	for i in tokens.size():
		_draw_token(tokens[i], cells[i], group_step)


## Measure the expression at reading size first. A wider single-player board
## centers the whole expression without spacing its symbols further apart.
static func _row_cells(tokens: Array, bounds: Rect2, cycle_length: int) -> Array[Rect2]:
	var widths := PackedFloat32Array()
	var gap := minf(9.0, bounds.size.x / 52.0)
	var period_gap := gap if cycle_length > 0 else 0.0
	var divisions := floori(float(tokens.size() - 1) / maxi(cycle_length, 1)) if cycle_length > 0 else 0
	var gaps := gap * (tokens.size() - 1) + period_gap * divisions
	var natural_width := 0.0
	var font_size := mini(68, floori(bounds.size.y * 0.91))
	for token: Dictionary in tokens:
		var width: float
		if _is_blank(token):
			width = minf(INLINE_TILE_SIZE, bounds.size.y)
		elif token.get("kind") == "shape":
			width = 56.0 * clampi(int(token.get("count", 1)), 1, 5)
		else:
			width = FONT.get_string_size(str(token.get("value", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 5.0
		widths.append(width)
		natural_width += width
	var fit := clampf((bounds.size.x - gaps) / maxf(1.0, natural_width), 0.0, 1.0)
	var x := bounds.get_center().x - (natural_width * fit + gaps) * 0.5
	var cells: Array[Rect2] = []
	for i in tokens.size():
		var width := widths[i] * fit
		cells.append(Rect2(x, bounds.position.y, width, bounds.size.y))
		x += width + gap
		if cycle_length > 0 and (i + 1) % cycle_length == 0:
			x += period_gap
	return cells


func _draw_token(token: Dictionary, bounds: Rect2, max_step := INF) -> void:
	match token.get("kind"):
		"shape":
			_draw_group(str(token.get("shape", "circle")), str(token.get("color", "blue")),
					int(token.get("count", 1)), bounds, max_step)
		"number":
			var value: Variant = token.get("value")
			if value is int:
				_draw_value(str(value), bounds)
		"symbol":
			var sign := str(token.get("value", ""))
			if _is_blank(token):
				_draw_blank(bounds)
			elif sign in MATH_SYMBOLS:
				_draw_value(sign, bounds)


func _draw_group(shape: String, color: String, count: int, bounds: Rect2, max_step: float) -> void:
	if count <= 0:
		_draw_value("0", bounds)
		return
	var grid := _grid_metrics(count, bounds)
	var columns := int(grid.x)
	var step := minf(grid.y, max_step)
	if _peer_count > count:
		step = minf(step, _grid_metrics(_peer_count, bounds).y)
	var rows := ceili(float(count) / columns)
	var glyph := step * 0.75
	var center := bounds.get_center()
	for row in rows:
		var row_count := mini(columns, count - columns * row)
		var y := center.y + (float(row) - (rows - 1) * 0.5) * step
		for column in row_count:
			var x := center.x + (float(column) - (row_count - 1) * 0.5) * step
			_draw_shape(shape, color, Vector2(x, y), glyph)


static func _grid_metrics(count: int, bounds: Rect2) -> Vector2:
	var columns := 1
	var step := 0.0
	# Prompt groups prefer five objects across. In a narrow answer the third
	# row can keep a dense group larger without running into the click target.
	for candidate in range(mini(count, 5), 0, -1):
		var candidate_rows := ceili(float(count) / candidate)
		var candidate_step := minf(66.0, minf(bounds.size.x / candidate, bounds.size.y / candidate_rows))
		if candidate_step > step:
			columns = candidate
			step = candidate_step
	return Vector2(columns, step)


func _draw_part_whole(tokens: Array, bounds: Rect2) -> void:
	if tokens.size() < 2:
		_draw_row(tokens, bounds, 0)
		return
	var frames := _tree_frames(bounds)
	for i in range(1, frames.size()):
		var start := Vector2(frames[0].get_center().x, frames[0].end.y - 2.0)
		var end := Vector2(frames[i].get_center().x, frames[i].position.y + 2.0)
		draw_line(start, end, BRANCH, 3.0, true)
	for i in mini(frames.size(), tokens.size()):
		var token: Dictionary = tokens[i]
		var value := "?" if _is_blank(token) else str(token.get("value", ""))
		_draw_number_tile(frames[i], value)


static func _tree_frames(bounds: Rect2) -> Array[Rect2]:
	var side := minf(50.0, minf(bounds.size.y * 0.42, bounds.size.x * 0.24))
	var spread := minf(59.0, bounds.size.x * 0.24)
	var cx := bounds.get_center().x
	var top := Vector2(cx - side * 0.5, bounds.position.y)
	var low := Vector2(top.x, bounds.end.y - side)
	return [Rect2(top, Vector2.ONE * side), Rect2(low - Vector2(spread, 0), Vector2.ONE * side),
			Rect2(low + Vector2(spread, 0), Vector2.ONE * side)]


static func _is_blank(token: Dictionary) -> bool:
	return token.get("kind") == "symbol" and token.get("value") in ["?", "□", "▢"]


func _draw_blank(bounds: Rect2) -> void:
	var side := minf(INLINE_TILE_SIZE, minf(bounds.size.x, bounds.size.y))
	if side <= 0:
		return
	var square := Rect2(bounds.get_center() - Vector2.ONE * side * 0.5, Vector2.ONE * side)
	_draw_number_tile(square, "?")


func _draw_number_tile(tile: Rect2, value: String) -> void:
	draw_texture_rect(NUMBER_TILE, tile, false)
	_draw_value(value, tile.grow(-tile.size.y * 0.07))


func _draw_value(value: String, bounds: Rect2) -> void:
	match value:
		"-", "－": value = "−"
		"＋": value = "+"
		"＝": value = "="
		"＜": value = "<"
		"＞": value = ">"
	var font_size := maxi(10, floori(minf(68.0, bounds.size.y * 0.91)))
	var text_width := FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	if text_width > bounds.size.x:
		font_size = maxi(10, floori(font_size * bounds.size.x / text_width))
	var origin := (bounds.get_center() - _ink_bounds(value, font_size).get_center()).round()
	draw_string(FONT, origin, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, INK)


## Align the visible glyph, including the dot of a question mark. A font's
## ascent/descent center describes a whole line and places many symbols too low.
static func _ink_bounds(value: String, font_size: int) -> Rect2:
	var cache_key := value + "/" + str(font_size)
	if _ink_rects.has(cache_key):
		return _ink_rects[cache_key]
	var server := TextServerManager.get_primary_interface()
	var font_rid: RID = FONT.get_rids()[0]
	var size_key := Vector2i(font_size, 0)
	var pen := Vector2.ZERO
	var ink := Rect2()
	for glyph in value:
		var code := glyph.unicode_at(0)
		var glyph_id := server.font_get_glyph_index(font_rid, font_size, code, 0)
		server.font_render_glyph(font_rid, size_key, glyph_id)
		var part := Rect2(pen + server.font_get_glyph_offset(font_rid, size_key, glyph_id),
				server.font_get_glyph_size(font_rid, size_key, glyph_id))
		ink = ink.merge(part) if ink.has_area() else part
		pen.x += FONT.get_char_size(code, font_size).x
	_ink_rects[cache_key] = ink
	return ink


func _draw_shape(shape: String, color: String, at: Vector2, size_px: float) -> void:
	var paint: Color = COLORS.get(color, COLORS["blue"])
	var edge := paint.darkened(0.53)
	var pen := clampf(2.0 / size_px, 0.035, 0.12)
	draw_set_transform(at, 0, Vector2.ONE * size_px)
	match shape:
		"apple", "pear":
			_draw_fruit(_apple if shape == "apple" else _pear, paint, edge, pen)
		"circle", "dot":
			_polish(_radial_polygon(32, 0.44), paint, edge, pen)
		"square", "rectangle":
			var block := Rect2(-0.42, -0.42, 0.84, 0.84) if shape == "square" else Rect2(-0.45, -0.29, 0.90, 0.58)
			draw_rect(block, paint)
			draw_rect(block, edge, false, pen)
		"diamond", "rhombus":
			_polish(PackedVector2Array([Vector2(0, -0.51), Vector2(0.39, 0), Vector2(0, 0.51), Vector2(-0.39, 0)]), paint, edge, pen)
		"triangle":
			_polish(PackedVector2Array([Vector2(0, -0.47), Vector2(0.5, 0.39), Vector2(-0.5, 0.39)]), paint, edge, pen)
		"star":
			_polish(_radial_polygon(5, 0.49, 0.23), paint, edge, pen)
		_:
			_polish(_radial_polygon(8, 0.46), paint, edge, pen)
	draw_set_transform(Vector2.ZERO)


func _draw_fruit(points: PackedVector2Array, paint: Color, edge: Color, pen: float) -> void:
	draw_polyline(_stem, Color("#68492c"), pen * 1.4, true)
	_polish(points, paint, edge, pen)
	_polish(_fruit_leaf, Color("#77a743"), Color("#4b662f"), pen * 0.72)
	draw_arc(Vector2(-0.06, 0.05), 0.23, PI * 1.05, PI * 1.39, 11, Color(Color.WHITE, 0.67), pen * 1.42, true)


func _polish(points: PackedVector2Array, paint: Color, edge: Color, pen: float) -> void:
	draw_colored_polygon(points, paint)
	draw_polyline(points + PackedVector2Array([points[0]]), edge, pen, true)


static func _radial_polygon(spokes: int, outer: float, inner := 0.0) -> PackedVector2Array:
	var count := spokes * 2 if inner > 0 else spokes
	var path := PackedVector2Array()
	for i in count:
		var angle := i * TAU / count - PI * 0.5
		var radius := inner if inner > 0 and i % 2 == 1 else outer
		path.append(Vector2.from_angle(angle) * radius)
	return path
