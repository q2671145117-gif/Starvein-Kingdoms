extends Control
## Each bench belongs to one kingdom. Unaffordable cards can explain how to collect.
signal summon_requested(side: int, kind: int)

const Stats := preload("res://scripts/combat/unit_stats.gd")
const Portrait := preload("res://scripts/combat/unit_portrait.gd")
const INK := Color("#28364a")
const MUTED := Color("#526079")
const PURPLE := Color("#694eb4")
const TEAM_INK := [Color("#235f91"), Color("#a8433c")]
const TEAM_PALE := [Color("#edf7fc"), Color("#fff1e9")]
const TEAM_EDGE := [Color("#aacada"), Color("#e9b8a2")]
const CARD_ORDER := [Stats.Kind.SWORDSMAN, Stats.Kind.KNIGHT, Stats.Kind.ARCHER,
	Stats.Kind.MAGE, Stats.Kind.PRIEST, Stats.Kind.GOLEM]
const SIDE_NAMES := ["蓝方", "红方"]

class CrystalIcon extends Control:
	func _draw() -> void:
		var center := size * 0.5
		var radius := minf(size.x * 0.42, size.y * 0.34)
		var top := center + Vector2(0, -radius * 1.25)
		var right := center + Vector2(radius, 0)
		var bottom := center + Vector2(0, radius * 1.25)
		var left := center + Vector2(-radius, 0)
		draw_colored_polygon(PackedVector2Array([top, right, bottom, left]), Color("#8462c9"))
		draw_colored_polygon(PackedVector2Array([top, right, center]), Color("#d5c3f3"))
		draw_colored_polygon(PackedVector2Array([top, center, left]), Color("#b698e2"))
		draw_polyline(PackedVector2Array([top, right, bottom, left, top]), Color("#726390"), 2, true)


var _model
var _stock_labels: Array[Label] = []
var _cards: Array[Button] = []
var _cost_labels: Array[Label] = []
var _feedback: Array[Label] = []
var _count_labels: Array[Label] = []
var _last_stock := [-1, -1]
var _counts := PackedInt32Array()
var _last_counts := PackedInt32Array()


func bind(model) -> void:
	_model = model
	if _cards.is_empty():
		var slots := 2 * CARD_ORDER.size()
		_cards.resize(slots)
		_cost_labels.resize(slots)
		_count_labels.resize(slots)
		_counts.resize(slots)
		_last_counts.resize(slots)
		_last_counts.fill(-1)
		mouse_filter = Control.MOUSE_FILTER_STOP
		_build_bench(0, 16)
		_build_bench(1, 968)
	reset_feedback()
	refresh()


func _build_bench(side: int, x: int) -> void:
	var bench := _panel(self, Rect2(x, 5, 936, 117), TEAM_PALE[side], TEAM_EDGE[side], 14)
	var title: String = SIDE_NAMES[side] + ("星晶" if _model.is_human(side) else "电脑")
	_label(bench, Rect2(12, 2, 140, 32), title, 24, TEAM_INK[side])
	_place(bench, CrystalIcon.new(), Rect2(11, 36, 34, 39))
	var balance := _label(bench, Rect2(48, 24, 98, 56), "", 42, PURPLE)
	balance.name = "BlueStock" if side == 0 else "RedStock"
	_stock_labels.append(balance)
	var feedback := _label(bench, Rect2(10, 78, 145, 34), "", 17, MUTED)
	feedback.name = "BlueFeedback" if side == 0 else "RedFeedback"
	_feedback.append(feedback)
	for column in CARD_ORDER.size():
		_build_card(bench, side, CARD_ORDER[column], column)


func _build_card(bench: Panel, side: int, kind: int, column: int) -> void:
	var slot := side * CARD_ORDER.size() + kind
	var card := Button.new()
	card.name = ("Blue" if side == 0 else "Red") + String(_model.unit_types[kind].id).to_pascal_case()
	card.accessibility_name = "%s召唤%s，%d星晶" % [SIDE_NAMES[side], _model.unit_types[kind].display_name, _model.unit_types[kind].cost]
	card.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_place(bench, card, Rect2(154 + column * 130, 6, 124, 105))
	_style_card(card, side)
	card.pressed.connect(func(): summon_requested.emit(side, kind))
	_cards[slot] = card

	var portrait := Portrait.new()
	portrait.side = side
	portrait.kind = kind
	_place(card, portrait, Rect2(4, 28, 62, 54))
	var title := _label(card, Rect2(1, 0, 122, 32), _model.unit_types[kind].display_name, 23, INK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(card, CrystalIcon.new(), Rect2(66, 39, 21, 27))
	var price := _label(card, Rect2(89, 32, 34, 40), str(_model.unit_types[kind].cost), 28, Color.WHITE)
	_cost_labels[slot] = price
	var band := _panel(card, Rect2(5, 78, 114, 23), TEAM_PALE[side], TEAM_PALE[side], 9)
	_label(band, Rect2(6, -3, 43, 28), "在场", 17, TEAM_INK[side])
	var count := _label(band, Rect2(48, -3, 59, 28), "", 18, TEAM_INK[side])
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_count_labels[slot] = count


func _style_card(card: Button, side: int) -> void:
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.add_theme_stylebox_override("normal", _style(Color("#fffdf7"), TEAM_EDGE[side], 13))
	card.add_theme_stylebox_override("hover", _style(Color("#fff7ce"), Color("#b68a3e"), 13))
	card.add_theme_stylebox_override("pressed", _style(Color("#f2e4ba"), Color("#8e702f"), 13))
	card.add_theme_stylebox_override("disabled", _style(Color("#e4e4df"), Color("#b9bfbb"), 13))
	var focus := _style(Color.TRANSPARENT, Color("#8b690e"), 13)
	focus.draw_center = false
	focus.set_border_width_all(4)
	card.add_theme_stylebox_override("focus", focus)


func refresh() -> void:
	_counts.fill(0)
	for unit in _model.units:
		if unit.kind < CARD_ORDER.size():
			_counts[unit.side * CARD_ORDER.size() + unit.kind] += 1
	for side in 2:
		var balance: int = _model.crystals[side]
		if balance != _last_stock[side]:
			_stock_labels[side].text = str(balance)
			_last_stock[side] = balance
		var locked: bool = _model.paused or _model.winner != -1 or not _model.is_human(side)
		for kind in CARD_ORDER.size():
			var slot := side * CARD_ORDER.size() + kind
			var affordable: bool = balance >= _model.unit_types[kind].cost
			_cards[slot].disabled = locked
			_cards[slot].modulate = Color.WHITE if affordable else Color("#b7b8be")
			_cost_labels[slot].modulate = PURPLE if affordable else MUTED
			if _counts[slot] != _last_counts[slot]:
				_count_labels[slot].text = "× %d" % _counts[slot]
				_last_counts[slot] = _counts[slot]


func show_shortage(side: int) -> void:
	_feedback[side].text = "星晶不够，答题 +1"


func clear_feedback(side: int) -> void:
	_feedback[side].text = ""


func reset_feedback() -> void:
	_last_stock.fill(-1)
	for side in 2:
		clear_feedback(side)


func _place(parent: Control, child: Control, bounds: Rect2) -> void:
	child.position = bounds.position
	child.size = bounds.size
	child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(child)


func _style(fill: Color, edge: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_corner_radius_all(radius)
	style.set_border_width_all(2)
	return style


func _panel(parent: Control, bounds: Rect2, fill: Color, edge: Color, radius: int) -> Panel:
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", _style(fill, edge, radius))
	_place(parent, panel, bounds)
	return panel


func _label(parent: Control, bounds: Rect2, value: String, font_size: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(parent, label, bounds)
	return label
