extends Control
## Each bench belongs to one kingdom. Unaffordable cards can explain how to collect.
signal summon_requested(side: int, kind: int)

const EraArt := preload("res://scripts/combat/kingdom_eras.gd")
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


class SwitchMark extends Control:
	var on := false:
		set(value):
			if on != value:
				on = value
				queue_redraw()

	func _draw() -> void:
		var radius := size.y * 0.5
		var left := Vector2(radius, radius)
		var right := Vector2(size.x - radius, radius)
		var shade := Color("#277e5a") if on else Color("#7a827f")
		draw_line(left, right, shade, size.y)
		draw_circle(left, radius, shade, true, -1, true)
		draw_circle(right, radius, shade, true, -1, true)
		draw_circle(right if on else left, radius - 3.0, Color.WHITE, true, -1, true)


## Painted above the illustration and labels; the entire underlying card is the hit target.
class CardState extends Control:
	var locked := false
	var requirement := ""
	var seconds := 0
	var fill := 0.0
	var looping := false
	var glow := 0.0
	var rim := StyleBoxFlat.new()

	func _init() -> void:
		rim.draw_center = false
		rim.set_corner_radius_all(12)
		rim.set_border_width_all(4)

	func update_state(padlock: bool, required_era: String, time_left: float, duration: float, auto: bool, pulse: float) -> void:
		var countdown := maxi(0, ceili(time_left - 0.000001))
		var remaining := clampf(time_left / maxf(duration, 0.01), 0.0, 1.0)
		if locked == padlock and requirement == required_era and seconds == countdown and is_equal_approx(fill, remaining) and looping == auto and is_equal_approx(glow, pulse):
			return
		locked = padlock
		requirement = required_era
		seconds = countdown
		fill = remaining
		looping = auto
		glow = pulse
		queue_redraw()

	func _draw() -> void:
		var center := size * 0.5
		var area := Rect2(Vector2(3, 3), size - Vector2(6, 6))
		if locked:
			draw_rect(area, Color("#47516070"))
			draw_circle(center, 20, Color("#414a5e"))
			draw_arc(center - Vector2(0, 3), 6, PI, TAU, 18, Color.WHITE, 3, true)
			draw_rect(Rect2(center - Vector2(9, 2), Vector2(18, 13)), Color("#f7df9d"))
			if not requirement.is_empty():
				draw_rect(Rect2(4, size.y - 30, size.x - 8, 26), Color("#414a5e"))
				draw_string(get_theme_default_font(), Vector2(4, size.y - 10), requirement,
					HORIZONTAL_ALIGNMENT_CENTER, size.x - 8, 18, Color("#ffedb7"))
		elif seconds > 0:
			var height := area.size.y * fill
			draw_rect(Rect2(area.position.x, area.end.y - height, area.size.x, height), Color("#28364c8a"))
			draw_circle(center, 23, Color("#34405be6"), true, -1, true)
			var font := get_theme_default_font()
			var baseline := center.y + (font.get_ascent(35) - font.get_descent(35)) * 0.5
			draw_string(font, Vector2(0, baseline), str(seconds), HORIZONTAL_ALIGNMENT_CENTER, size.x, 35, Color.WHITE)
		if glow > 0.0 or looping:
			if glow > 0.0:
				rim.border_color = Color("#edb934").lerp(Color("#ffdf77"), glow)
				rim.shadow_size = 3
				rim.shadow_color = Color(1.0, 0.83, 0.34, glow * 0.55)
			else:
				rim.border_color = Color("#25835e")
				rim.shadow_size = 0
			draw_style_box(rim, Rect2(Vector2.ZERO, size))
		if looping:
			var badge := Vector2(14, 39)
			draw_circle(badge, 12, Color("#197554"), true, -1, true)
			draw_arc(badge, 6.5, -PI * 0.42, PI * 1.20, 22, Color.WHITE, 2, true)
			draw_colored_polygon(PackedVector2Array([badge + Vector2(-8,-7), badge + Vector2(-8,0), badge + Vector2(-2,-4)]), Color.WHITE)


var _model
var _stock_labels: Array[Label] = []
var _cards: Array[Button] = []
var _states: Array[CardState] = []
var _auto_toggles: Array[Button] = []
var _switch_marks: Array[SwitchMark] = []
var _target_buttons: Array[Button] = []
var _target_names: Array[Label] = []
var _picking := [false, false]
var _cost_labels: Array[Label] = []
var _feedback: Array[Label] = []
var _shortage := [false, false]
var _count_labels: Array[Label] = []
var _last_stock := [-1, -1]
var _counts := PackedInt32Array()
var _last_counts := PackedInt32Array()
var _unlock_until := PackedFloat64Array()


func bind(model) -> void:
	_model = model
	if _cards.is_empty():
		var slots := 2 * CARD_ORDER.size()
		_cards.resize(slots)
		_states.resize(slots)
		_cost_labels.resize(slots)
		_count_labels.resize(slots)
		_counts.resize(slots)
		_last_counts.resize(slots)
		_unlock_until.resize(slots)
		_last_counts.fill(-1)
		mouse_filter = Control.MOUSE_FILTER_STOP
		_build_bench(0, 16)
		_build_bench(1, 968)
	reset_feedback()
	refresh()


func _build_bench(side: int, x: int) -> void:
	var bench := _panel(self, Rect2(x, 5, 936, 117), TEAM_PALE[side], TEAM_EDGE[side], 14)
	var title: String = SIDE_NAMES[side] if _model.is_human(side) else "电脑"
	_label(bench, Rect2(9, 0, 76, 33), title, 22, TEAM_INK[side])
	_place(bench, CrystalIcon.new(), Rect2(8, 33, 25, 35))
	var balance := _label(bench, Rect2(37, 23, 63, 50), "", 34, PURPLE)
	balance.name = "BlueStock" if side == 0 else "RedStock"
	balance.clip_text = true
	_stock_labels.append(balance)
	var feedback := _label(bench, Rect2(7, 69, 92, 45), "", 16, MUTED)
	feedback.name = "BlueFeedback" if side == 0 else "RedFeedback"
	_feedback.append(feedback)
	_build_auto_controls(bench, side)
	for column in CARD_ORDER.size():
		_build_card(bench, side, CARD_ORDER[column], column)


func _build_auto_controls(bench: Panel, side: int) -> void:
	var prefix := "Blue" if side == 0 else "Red"
	var toggle := Button.new()
	toggle.name = prefix + "AutoToggle"
	toggle.toggle_mode = true
	toggle.accessibility_name = SIDE_NAMES[side] + "自动召唤开关"
	toggle.alignment = HORIZONTAL_ALIGNMENT_LEFT
	toggle.add_theme_font_size_override("font_size", 21)
	_place(bench, toggle, Rect2(99, 3, 135, 54))
	_style_card(toggle, side)
	toggle.pressed.connect(_toggle_auto.bind(side))
	_auto_toggles.append(toggle)
	var mark := SwitchMark.new()
	_place(toggle, mark, Rect2(87, 15, 40, 24))
	_switch_marks.append(mark)

	var target := Button.new()
	target.name = prefix + "AutoTarget"
	target.toggle_mode = true
	target.accessibility_name = SIDE_NAMES[side] + "选择自动召唤的兵种"
	_place(bench, target, Rect2(99, 60, 135, 54))
	_style_card(target, side)
	var reserve: int = _model.rules.auto_crystal_reserve
	var caption := _label(target, Rect2(2, 0, 131, 24), "选兵 · 留%d星晶" % reserve, 15, MUTED)
	caption.name = prefix + "AutoReserve"
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	target.accessibility_description = "自动召唤保留 %d 星晶" % reserve
	var selected := _label(target, Rect2(2, 18, 131, 34), "", 22, TEAM_INK[side])
	selected.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	target.pressed.connect(_toggle_picker.bind(side))
	_target_buttons.append(target)
	_target_names.append(selected)


func _toggle_auto(side: int) -> void:
	_model.set_auto_enabled(side, not _model.auto_enabled[side])
	_picking[side] = false
	refresh()


func _toggle_picker(side: int) -> void:
	_picking[side] = not _picking[side]
	clear_feedback(side)
	refresh()


func _card_pressed(side: int, kind: int) -> void:
	if _picking[side]:
		_model.set_auto_kind(side, kind)
		_picking[side] = false
		clear_feedback(side)
		refresh()
	else:
		summon_requested.emit(side, kind)


func _build_card(bench: Panel, side: int, kind: int, column: int) -> void:
	var slot := side * CARD_ORDER.size() + kind
	var card := Button.new()
	card.name = ("Blue" if side == 0 else "Red") + String(_model.unit_types[kind].id).to_pascal_case()
	card.accessibility_name = "%s召唤%s，%d星晶" % [SIDE_NAMES[side], _model.unit_types[kind].display_name, _model.unit_types[kind].cost]
	card.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_place(bench, card, Rect2(240 + column * 115, 6, 111, 105))
	_style_card(card, side)
	card.pressed.connect(_card_pressed.bind(side, kind))
	_cards[slot] = card

	var portrait := Portrait.new()
	portrait.side = side
	portrait.kind = kind
	_place(card, portrait, Rect2(2, 28, 56, 54))
	var title := _label(card, Rect2(1, 0, 109, 32), _model.unit_types[kind].display_name, 23, INK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(card, CrystalIcon.new(), Rect2(56, 39, 20, 27))
	var price := _label(card, Rect2(79, 32, 31, 40), str(_model.unit_types[kind].cost), 28, Color.WHITE)
	_cost_labels[slot] = price
	var band := _panel(card, Rect2(5, 78, 101, 23), TEAM_PALE[side], TEAM_PALE[side], 9)
	_label(band, Rect2(6, -3, 43, 28), "在场", 17, TEAM_INK[side])
	var count := _label(band, Rect2(45, -3, 51, 28), "", 18, TEAM_INK[side])
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_count_labels[slot] = count
	var state := CardState.new()
	state.name = "Status"
	_place(card, state, Rect2(Vector2.ZERO, card.size))
	_states[slot] = state


func _style_card(card: Button, side: int) -> void:
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color", "font_disabled_color"]:
		card.add_theme_color_override(state, TEAM_INK[side])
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
			var stock := _stock_labels[side]
			stock.text = str(balance)
			var text_width := stock.get_theme_font("font").get_string_size(stock.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
			stock.add_theme_font_size_override("font_size", floori(34.0 * minf(1.0, stock.size.x / maxf(text_width, 1.0))))
			_last_stock[side] = balance
		var locked: bool = _model.paused or _model.winner != -1 or not _model.is_human(side)
		if locked:
			_picking[side] = false
		var enabled: bool = _model.auto_enabled[side]
		var target: int = _model.auto_kind[side]
		var toggle := _auto_toggles[side]
		toggle.disabled = locked or (not enabled and not _model.is_unlocked(side, target))
		toggle.set_pressed_no_signal(enabled)
		toggle.text = " 自动 开" if enabled else " 自动 关"
		_switch_marks[side].on = enabled
		var picker := _target_buttons[side]
		picker.disabled = locked
		picker.set_pressed_no_signal(_picking[side])
		_target_names[side].text = "点兵牌" if _picking[side] else _model.unit_types[target].display_name
		var auto_needed: int = _model.unit_types[target].cost + _model.rules.auto_crystal_reserve - balance
		if enabled and auto_needed > 0 and not locked:
			_feedback[side].text = "再攒 %d\n自动出兵" % auto_needed
		elif _shortage[side]:
			_feedback[side].text = "星晶不够\n答题攒星晶"
		else:
			_feedback[side].text = ""
		for kind in CARD_ORDER.size():
			var slot := side * CARD_ORDER.size() + kind
			var unlocked: bool = _model.is_unlocked(side, kind)
			var left: float = _model.cooldown_left(side, kind)
			var affordable: bool = balance >= _model.unit_types[kind].cost
			var ready: bool = _model.can_summon(side, kind)
			var reminder := 0.0
			if not locked and _model.reminder_left[side] > 0.0 and ready:
				reminder = 0.55 + 0.4 * sin(float(_model.match_time) * 4.0)
			var blocked: bool = not _picking[side] and (left > 0.0 or (affordable and not ready))
			_cards[slot].disabled = locked or not unlocked or blocked
			_cards[slot].modulate = Color.WHITE if affordable else Color("#b9c2cb")
			_cost_labels[slot].modulate = PURPLE if affordable else MUTED
			var minimum_age: int = _model.unit_types[kind].minimum_age
			var required_era := ""
			if not unlocked and _model.rules.evolution_enabled and _model.ages[side] < minimum_age:
				required_era = EraArt.NAMES[minimum_age]
			var reveal := clampf((_unlock_until[slot] - float(_model.match_time)) / EraArt.CELEBRATION_SECONDS, 0.0, 1.0)
			_states[slot].update_state(not unlocked, required_era, left, _model.cooldown_duration(kind),
				enabled and target == kind, maxf(reminder, reveal))
			if _counts[slot] != _last_counts[slot]:
				_count_labels[slot].text = "× %d" % _counts[slot]
				_last_counts[slot] = _counts[slot]


func show_shortage(side: int) -> void:
	_shortage[side] = true
	refresh()


func clear_feedback(side: int) -> void:
	_shortage[side] = false
	_feedback[side].text = ""


func show_unlocks(side: int, from_age: int, to_age: int) -> void:
	for kind in CARD_ORDER:
		var required: int = _model.unit_types[kind].minimum_age
		if required > from_age and required <= to_age and _model.is_unlocked(side, kind):
			_unlock_until[side * CARD_ORDER.size() + kind] = _model.match_time + EraArt.CELEBRATION_SECONDS


func reset_feedback() -> void:
	_unlock_until.fill(0.0)
	_last_stock.fill(-1)
	for side in 2:
		_picking[side] = false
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
