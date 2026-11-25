extends Control
## Each bench belongs to one kingdom. Unaffordable cards can explain how to collect.
signal summon_requested(side: int, kind: int)
signal harvest_requested(side: int)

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
var _harvest: Array[Button] = []
var _feedback: Array[Label] = []
var _count_labels: Array[Label] = []
var _last_stock := [-1, -1]
var _counts := PackedInt32Array([0, 0, 0, 0, 0, 0])
var _last_counts := PackedInt32Array([-1, -1, -1, -1, -1, -1])


func bind(model) -> void:
	_model = model
	if _cards.is_empty():
		mouse_filter = Control.MOUSE_FILTER_STOP
		_panel(self, Rect2(0, 0, 1920, 290), Color("#f6eedc"), Color("#b5a586"), 0)
		_build_bench(0, 24)
		_build_bench(1, 972)
	reset_feedback()
	refresh()


func _build_bench(side: int, x: int) -> void:
	var bench := _panel(self, Rect2(x, 15, 924, 259), TEAM_PALE[side], TEAM_EDGE[side], 16)
	_label(bench, Rect2(18, 0, 176, 56), SIDE_NAMES[side] + ("召唤" if _model.is_human(side) else "电脑"), 32, TEAM_INK[side])
	_label(bench, Rect2(222, 0, 72, 56), "星晶", 26, MUTED)
	var balance := _label(bench, Rect2(298, 0, 63, 55), "", 40, PURPLE)
	_stock_labels.append(balance)
	var track := CrystalTrack.new()
	track.slots = _model.rules.crystal_limit
	_place(bench, track, Rect2(388, 1, 496, 54))
	_tracks.append(track)
	for kind in KINDS_PER_BENCH:
		_build_card(bench, side, kind)
	_build_harvest(bench, side)


func _build_card(bench: Panel, side: int, kind: int) -> void:
	var slot := side * KINDS_PER_BENCH + kind
	var card := Button.new()
	card.name = BUTTON_NAMES[slot]
	card.accessibility_name = "%s召唤%s，%d星晶" % [SIDE_NAMES[side], _model.unit_types[kind].display_name, _model.unit_types[kind].cost]
	card.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_place(bench, card, Rect2(14 + kind * 302, 58, 288, 122))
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
	var band := _panel(card, Rect2(10, 83, 268, 32), TEAM_PALE[side], TEAM_PALE[side], 9)
	_label(band, Rect2(14, -2, 76, 36), "在场", 21, TEAM_INK[side])
	var count := _label(band, Rect2(87, -2, 125, 36), "", 23, TEAM_INK[side])
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_count_labels.append(count)


func _build_harvest(bench: Panel, side: int) -> void:
	var button := Button.new()
	button.name = "BlueHarvest" if side == 0 else "RedHarvest"
	button.text = "采集星晶"
	button.accessibility_name = SIDE_NAMES[side] + "采集星晶"
	button.add_theme_font_size_override("font_size", 32)
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_place(bench, button, Rect2(14, 187, 350, 63))
	_style_card(button, side)
	button.add_theme_stylebox_override("normal", _style(PURPLE, Color("#503781"), 14))
	button.add_theme_stylebox_override("hover", _style(Color("#7859b7"), PURPLE, 14))
	button.add_theme_stylebox_override("pressed", _style(Color("#503781"), PURPLE, 14))
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(key, Color.WHITE)
	button.pressed.connect(func(): harvest_requested.emit(side))
	button.visible = _model.is_human(side)
	_harvest.append(button)
	var feedback := _label(bench, Rect2(385 if button.visible else 24, 187, 515, 62), "", 26, MUTED)
	feedback.name = "BlueFeedback" if side == 0 else "RedFeedback"
	_feedback.append(feedback)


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
		if unit.kind < KINDS_PER_BENCH:
			_counts[unit.side * KINDS_PER_BENCH + unit.kind] += 1
	for side in 2:
		var balance: int = _model.crystals[side]
		if balance != _last_stock[side]:
			_stock_labels[side].text = str(balance)
			_tracks[side].filled = balance
			_tracks[side].queue_redraw()
			_last_stock[side] = balance
		var locked: bool = _model.is_battle_paused() or _model.winner != -1 or not _model.is_human(side)
		_harvest[side].disabled = locked
		for kind in KINDS_PER_BENCH:
			var slot := side * KINDS_PER_BENCH + kind
			var affordable: bool = balance >= _model.unit_types[kind].cost
			_cards[slot].disabled = locked
			_cards[slot].modulate = Color.WHITE if affordable else Color("#b7b8be")
			_cost_labels[slot].modulate = PURPLE if affordable else MUTED
			if _counts[slot] != _last_counts[slot]:
				_count_labels[slot].text = "× %d" % _counts[slot]
				_last_counts[slot] = _counts[slot]


func crystal_destination(side: int) -> Vector2:
	return _tracks[side].get_global_rect().get_center()


func show_shortage(side: int) -> void:
	_feedback[side].text = "星晶不够，可以采集星晶。"


func show_full(side: int) -> void:
	_feedback[side].text = "星晶装满啦，可以召唤了。"


func clear_feedback(side: int) -> void:
	_feedback[side].text = ""



func reset_feedback() -> void:
	_last_stock.fill(-1)
	for side in 2:
		_feedback[side].text = "答对一题，星晶 +1" if _model.is_human(side) else "电脑自动采集和召唤"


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
