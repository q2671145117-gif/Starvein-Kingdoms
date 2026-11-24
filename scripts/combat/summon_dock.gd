extends Control
## The two benches issue the same commands that a future opponent can issue.
signal summon_requested(side: int, kind: int)
signal pair_requested(side: int)

const Portrait := preload("res://scripts/combat/unit_portrait.gd")
const INK := Color("#28364a")
const MUTED := Color("#526079")
const PURPLE := Color("#694eb4")
const TEAM_INK := [Color("#235f91"), Color("#a8433c")]
const TEAM_PALE := [Color("#edf7fc"), Color("#fff1e9")]
const TEAM_EDGE := [Color("#aacada"), Color("#e9b8a2")]
const KINDS_PER_BENCH := 3
const SIDE_NAMES := ["蓝方", "红方"]
const BUTTON_NAMES := ["BlueKnight", "BlueArcher", "BlueMage", "RedKnight", "RedArcher", "RedMage"]

# A five-and-five arrangement makes the crystal balance countable at a glance.
class CrystalTrack extends Control:
	var slots := 10
	var filled := 0

	func _draw() -> void:
		var spacing := size.x / (slots + (0.6 if slots > 5 else 0.0))
		var radius := minf(spacing * 0.39, size.y * 0.34)
		for i in slots:
			var gap := 0.6 if i >= 5 else 0.0
			var center := Vector2(spacing * (i + 0.5 + gap), size.y * 0.5)
			var top := center + Vector2(0, -radius * 1.25)
			var right := center + Vector2(radius, 0)
			var bottom := center + Vector2(0, radius * 1.25)
			var left := center + Vector2(-radius, 0)
			var points := PackedVector2Array([top, right, bottom, left])
			if i < filled:
				draw_colored_polygon(points, Color("#8462c9"))
				draw_colored_polygon(PackedVector2Array([top, right, center]), Color("#d5c3f3"))
				draw_colored_polygon(PackedVector2Array([top, center, left]), Color("#b698e2"))
			else:
				draw_colored_polygon(points, Color("#e0dce5"))
			draw_polyline(PackedVector2Array([top, right, bottom, left, top]), Color("#726390"), 1.5, true)

var _model
var _stock_labels: Array[Label] = []
var _tracks: Array[CrystalTrack] = []
var _cards: Array[Button] = []
var _cost_labels: Array[Label] = []
var _pair_buttons: Array[Button] = []
var _count_labels: Array[Label] = []
var _compare_labels: Array[Label] = []
var _math_caption: Label
var _math_value: Label
var _last_stock := [-1, -1]
var _counts := PackedInt32Array([0, 0, 0, 0, 0, 0])
var _last_counts := PackedInt32Array([-1, -1, -1, -1, -1, -1])
var _purchase_at_msec := -10000


func bind(model) -> void:
	_model = model
	if _cards.is_empty():
		mouse_filter = Control.MOUSE_FILTER_STOP
		_panel(self, Rect2(0, 0, 1920, 290), Color("#f6eedc"), Color("#b5a586"), 0)
		_build_bench(0, 24)
		_build_bench(1, 1112)
		_build_abacus()
	reset_feedback()
	refresh()


func _build_bench(side: int, x: int) -> void:
	var bench := _panel(self, Rect2(x, 15, 784, 259), TEAM_PALE[side], TEAM_EDGE[side], 16)
	_label(bench, Rect2(18, 0, 176, 56), SIDE_NAMES[side] + "召唤", 32, TEAM_INK[side])
	_label(bench, Rect2(222, 0, 72, 56), "星晶", 26, MUTED)
	var balance := _label(bench, Rect2(298, 0, 63, 55), "", 40, PURPLE)
	_stock_labels.append(balance)
	var track := CrystalTrack.new()
	track.slots = _model.rules.crystal_limit
	_place(bench, track, Rect2(369, 1, 387, 54))
	_tracks.append(track)
	for kind in KINDS_PER_BENCH:
		_build_card(bench, side, kind)
	_build_pair(bench, side)


func _build_card(bench: Panel, side: int, kind: int) -> void:
	var slot := side * KINDS_PER_BENCH + kind
	var card := Button.new()
	card.name = BUTTON_NAMES[slot]
	card.accessibility_name = "%s召唤%s，%d星晶" % [SIDE_NAMES[side], _model.unit_types[kind].display_name, _model.unit_types[kind].cost]
	card.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_place(bench, card, Rect2(14 + kind * 254, 58, 246, 122))
	_style_card(card, side)
	card.pressed.connect(func(): summon_requested.emit(side, kind))
	_cards.append(card)

	var portrait := Portrait.new()
	portrait.side = side
	portrait.kind = kind
	_place(card, portrait, Rect2(9, 4, 82, 76))
	_label(card, Rect2(94, 0, 147, 46), _model.unit_types[kind].display_name, 31, INK)
	var price_gem := CrystalTrack.new()
	price_gem.slots = 1
	price_gem.filled = 1
	_place(card, price_gem, Rect2(97, 44, 33, 36))
	var price := _label(card, Rect2(136, 37, 92, 47), str(_model.unit_types[kind].cost), 32, Color.WHITE)
	_cost_labels.append(price)
	var band := _panel(card, Rect2(10, 83, 226, 32), TEAM_PALE[side], TEAM_PALE[side], 9)
	_label(band, Rect2(14, -2, 76, 36), "在场", 21, TEAM_INK[side])
	var count := _label(band, Rect2(87, -2, 125, 36), "", 23, TEAM_INK[side])
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_count_labels.append(count)


func _build_pair(bench: Panel, side: int) -> void:
	var pair := Button.new()
	pair.name = "BluePair" if side == 0 else "RedPair"
	var knight_cost: int = _model.unit_types[0].cost
	var archer_cost: int = _model.unit_types[1].cost
	var total := knight_cost + archer_cost
	pair.accessibility_name = "%s结伴召唤骑士和弓箭手，%d星晶" % [SIDE_NAMES[side], total]
	pair.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_place(bench, pair, Rect2(14, 187, 754, 62))
	_style_card(pair, side)
	pair.pressed.connect(func(): pair_requested.emit(side))
	_pair_buttons.append(pair)
	for kind in 2:
		var portrait := Portrait.new()
		portrait.side = side
		portrait.kind = kind
		_place(pair, portrait, Rect2(14 + 74 * kind, 4, 56, 54))
	_label(pair, Rect2(68, 0, 28, 62), "+", 26, MUTED)
	_label(pair, Rect2(161, 0, 194, 62), "结伴召唤", 27, TEAM_INK[side])
	var gem := CrystalTrack.new()
	gem.slots = 1
	gem.filled = 1
	_place(pair, gem, Rect2(479, 15, 32, 32))
	var equation := "%d + %d = %d" % [knight_cost, archer_cost, total]
	_label(pair, Rect2(527, 0, 215, 62), equation, 31, PURPLE)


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


func _build_abacus() -> void:
	var center := _panel(self, Rect2(824, 15, 272, 259), Color("#fffcf0"), Color("#d4c69e"), 16)
	_center_label(center, Rect2(0, 11, 272, 45), "星晶比一比", 26, MUTED)
	for i in 3:
		var tint: Color = [TEAM_INK[0], MUTED, TEAM_INK[1]][i]
		_compare_labels.append(_center_label(center, Rect2(15 + i * 81, 52, 80, 68), "", 44, tint))
	_panel(center, Rect2(30, 128, 212, 2), Color("#e1d9bf"), Color("#e1d9bf"), 0)
	_math_caption = _center_label(center, Rect2(0, 142, 272, 42), "", 23, MUTED)
	_math_value = _center_label(center, Rect2(3, 185, 266, 58), "", 36, INK)


func refresh() -> void:
	if _model == null:
		return
	var changed := false
	for side in 2:
		var balance: int = _model.crystals[side]
		var last: int = _last_stock[side]
		if balance != last:
			if last >= 0 and balance > last and Time.get_ticks_msec() - _purchase_at_msec >= 2800:
				_show_equation(side, "增加", "%d + %d = %d" % [last, balance - last, balance])
			_last_stock[side] = balance
			_stock_labels[side].text = str(balance)
			_tracks[side].filled = balance
			_tracks[side].queue_redraw()
			changed = true
		var pair_cost: int = _model.unit_types[0].cost + _model.unit_types[1].cost
		var lock_pair: bool = balance < pair_cost or _model.paused or _model.winner != -1
		if _pair_buttons[side].disabled != lock_pair:
			_pair_buttons[side].disabled = lock_pair
	if changed:
		var a: int = _last_stock[0]
		var b: int = _last_stock[1]
		_compare_labels[0].text = str(a)
		_compare_labels[1].text = "=" if a == b else ("<" if a < b else ">")
		_compare_labels[2].text = str(b)

	_counts.fill(0)
	for unit in _model.units:
		if unit.kind < KINDS_PER_BENCH:
			_counts[unit.side * KINDS_PER_BENCH + unit.kind] += 1
	for idx in _cards.size():
		var side := floori(float(idx) / KINDS_PER_BENCH)
		var cost: int = _model.unit_types[idx % KINDS_PER_BENCH].cost
		var affordable := int(_model.crystals[side]) >= cost
		var disabled: bool = not affordable or _model.paused or _model.winner != -1
		if _cards[idx].disabled != disabled:
			_cards[idx].disabled = disabled
		var tint := PURPLE if affordable else Color("#a74634")
		if _cost_labels[idx].modulate != tint:
			_cost_labels[idx].modulate = tint
		if _counts[idx] != _last_counts[idx]:
			_count_labels[idx].text = "× %d" % _counts[idx]
			_last_counts[idx] = _counts[idx]


func show_purchase(side: int, before: int, cost: int, after: int) -> void:
	_purchase_at_msec = Time.get_ticks_msec()
	_show_equation(side, "召唤", "%d - %d = %d" % [before, cost, after])


func reset_feedback() -> void:
	_last_stock.fill(-1)
	_last_counts.fill(-1)
	_purchase_at_msec = -10000
	_math_caption.text = "三种各召 1 名"
	_math_caption.add_theme_color_override("font_color", MUTED)
	var knight: int = _model.unit_types[0].cost
	var archer: int = _model.unit_types[1].cost
	var mage: int = _model.unit_types[2].cost
	_math_value.text = "%d + %d + %d = %d" % [knight, archer, mage, knight + archer + mage]


func _show_equation(side: int, action: String, equation: String) -> void:
	_math_caption.text = SIDE_NAMES[side] + action
	_math_caption.add_theme_color_override("font_color", TEAM_INK[side])
	_math_value.text = equation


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


func _center_label(parent: Control, bounds: Rect2, value: String, font_size: int, tint: Color) -> Label:
	var label := _label(parent, bounds, value, font_size, tint)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label
