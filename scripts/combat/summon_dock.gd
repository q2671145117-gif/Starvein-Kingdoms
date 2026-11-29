extends Control
## Each bench belongs to one kingdom. Unaffordable cards can explain how to collect.
signal summon_requested(side: int, kind: int)

const EraArt := preload("res://scripts/combat/kingdom_eras.gd")
const Stats := preload("res://scripts/combat/unit_stats.gd")
const Symbol := preload("res://scripts/combat/summon_symbol.gd")
const Portrait := preload("res://scripts/combat/unit_portrait.gd")
const Animator := preload("res://scripts/visuals/unit_animation.gd")
const ArtClip := preload("res://scripts/visuals/unit_visual_clip.gd")
const INK := Color("#28364a")
const MUTED := Color("#526079")
const PURPLE := Color("#694eb4")
const TEAM_INK := [Color("#235f91"), Color("#a8433c")]
const TEAM_PALE := [Color("#edf7fc"), Color("#fff1e9")]
const TEAM_EDGE := [Color("#aacada"), Color("#e9b8a2")]
const CARD_STEP := 155
const CARD_COLUMNS := 5
const CARD_ROWS := 2
const CARD_WIDTH := 150
const CARD_HEIGHT := 105
const PORTRAIT_BOX := Rect2(3, 2, 99, 78)
const GOLD := Color("#b99037")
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


class PopulationIcon extends Control:
	func _draw() -> void:
		var ink := Color("#4f7669")
		draw_circle(Vector2(7, 8), 4, ink, true, -1, true)
		draw_circle(Vector2(18, 7), 5, ink, true, -1, true)
		draw_line(Vector2(7, 16), Vector2(7, 21), ink, 9, true)
		draw_line(Vector2(18, 16), Vector2(18, 22), ink, 11, true)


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
	var preschool := false
	var state_symbol: Symbol
	var auto_symbol: Symbol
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

	func add_preschool_symbols() -> void:
		preschool = true
		state_symbol = Symbol.new()
		state_symbol.name = "StateSymbol"
		state_symbol.position = Vector2(103, 54)
		state_symbol.size = Vector2(22, 22)
		add_child(state_symbol)
		auto_symbol = Symbol.new()
		auto_symbol.name = "AutoSymbol"
		auto_symbol.symbol = &"auto"
		auto_symbol.position = Vector2(91, 82)
		auto_symbol.size = Vector2(18, 18)
		add_child(auto_symbol)

	func update_state(padlock: bool, required_era: String, time_left: float, duration: float, auto: bool, pulse: float, face: StringName) -> void:
		if preschool:
			state_symbol.symbol = face
			state_symbol.visible = not padlock
			auto_symbol.visible = auto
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
		var area := Rect2(101, 51, 46, 28)
		var center := area.get_center()
		if locked:
			draw_circle(center, 12, Color("#414a5e"))
			draw_arc(center - Vector2(0, 1), 4, PI, TAU, 14, Color.WHITE, 2, true)
			draw_rect(Rect2(center - Vector2(6, 1), Vector2(12, 8)), Color("#f7df9d"))
			if not requirement.is_empty():
				draw_string(get_theme_default_font(), Vector2(area.position.x, area.end.y), requirement,
						HORIZONTAL_ALIGNMENT_CENTER, area.size.x, 13, INK)
		elif seconds > 0:
			# The timer stays on the information rail; the actor and its price stay exposed.
			var remaining_height := area.size.y * fill
			draw_rect(Rect2(area.position.x, area.end.y - remaining_height, area.size.x, remaining_height), Color("#59738f28"))
			draw_rect(Rect2(area.position.x + 2, area.end.y - 2, (area.size.x - 4) * fill, 2), Color("#638da8"))
			if not preschool:
				draw_arc(Vector2(114, 65), 8, 0, TAU, 24, Color("#46677f"), 2.2, true)
				draw_polyline(PackedVector2Array([Vector2(114, 59), Vector2(114, 65), Vector2(118, 67)]), Color("#46677f"), 2, true)
			var font := get_theme_default_font()
			var baseline := center.y + (font.get_ascent(18) - font.get_descent(18)) * 0.5
			draw_string(font, Vector2(125, baseline), str(seconds), HORIZONTAL_ALIGNMENT_CENTER, 21, 18, INK)
		if glow > 0.0 or looping:
			if glow > 0.0:
				rim.border_color = Color("#edb934").lerp(Color("#ffdf77"), glow)
				rim.shadow_size = 3
				rim.shadow_color = Color(1.0, 0.83, 0.34, glow * 0.55)
			else:
				rim.border_color = Color("#25835e")
				rim.shadow_size = 0
			draw_style_box(rim, Rect2(Vector2.ZERO, size))
		if looping and not preschool:
			var badge := Vector2(100, 91)
			draw_circle(badge, 9, Color("#197554"), true, -1, true)
			draw_arc(badge, 5, -PI * 0.42, PI * 1.20, 18, Color.WHITE, 1.8, true)
			draw_colored_polygon(PackedVector2Array([badge + Vector2(-6,-5), badge + Vector2(-6,0), badge + Vector2(-1,-3)]), Color.WHITE)


var _model
var _population_labels: Array[Label] = []
var _display_age := [-1, -1]
var _touch_buttons: Dictionary[int, Button] = {}
var _buttons: Array[Button] = []
var _stock_labels: Array[Label] = []
var _cards: Array[Button] = []
var _states: Array[CardState] = []
var _auto_toggles: Array[Button] = []
var _switch_marks: Array[SwitchMark] = []
var _target_buttons: Array[Button] = []
var _target_names: Array[Label] = []
var _target_portraits: Array[Portrait] = []
var _picking := [false, false]
var _cost_labels: Array[Label] = []
var _feedback: Array[Label] = []
var _shortage := [false, false]
var _count_labels: Array[Label] = []
var _last_stock := [-1, -1]
var _counts := PackedInt32Array()
var _state_labels: Array[Label] = []
var _changed_age_until := [0.0, 0.0]
var _card_font := FontVariation.new()


func bind(model) -> void:
	_model = model
	if _cards.is_empty():
		# Compact line boxes let prices, population and two-line status labels
		# occupy distinct rows while retaining their full glyph sizes.
		_card_font.base_font = get_theme_default_font()
		_card_font.spacing_top = -3
		_card_font.spacing_bottom = -3
		var slots: int = 2 * _model.unit_types.size()
		_cards.resize(slots)
		_states.resize(slots)
		_cost_labels.resize(slots)
		_count_labels.resize(slots)
		_counts.resize(slots)
		_state_labels.resize(slots)
		mouse_filter = Control.MOUSE_FILTER_STOP
		_build_bench(0, 16)
		_build_bench(1, 968)
	reset_feedback()
	refresh()


func card_for(side: int, kind: int) -> Button:
	if _model == null or side < 0 or side > 1 or kind < 0 or kind >= _model.unit_types.size():
		return null
	return _cards[side * _model.unit_types.size() + kind]


func _build_bench(side: int, x: int) -> void:
	var bench := _panel(self, Rect2(x, 1, 936, 220), TEAM_PALE[side], TEAM_EDGE[side], 14)
	var prefix := "Blue" if side == 0 else "Red"
	var title: String = SIDE_NAMES[side] if _model.is_human(side) else "电脑"
	_label(bench, Rect2(9, 2, 60, 30), title, 22, TEAM_INK[side])
	_place(bench, CrystalIcon.new(), Rect2(10, 35, 23, 30))
	var balance := _label(bench, Rect2(38, 31, 111, 38), "", 30, PURPLE)
	balance.name = prefix + "Stock"
	balance.clip_text = true
	_stock_labels.append(balance)
	_place(bench, PopulationIcon.new(), Rect2(9, 73, 28, 28))
	var population := _label(bench, Rect2(39, 66, 111, 38), "", 26, TEAM_INK[side])
	population.name = prefix + "Population"
	population.accessibility_name = title + "人口"
	_population_labels.append(population)
	var feedback := _label(bench, Rect2(60, 1, 90, 31), "", 16, MUTED)
	feedback.name = prefix + "Feedback"
	_feedback.append(feedback)
	_build_auto_controls(bench, side)
	for age in EraArt.NAMES.size():
		var ordinary: Array[int] = []
		var heroes: Array[int] = []
		for kind in _model.unit_types.size():
			var stats: Stats = _model.unit_types[kind]
			if stats.minimum_age != age:
				continue
			if stats.is_hero():
				heroes.append(kind)
			else:
				ordinary.append(kind)
		ordinary.sort_custom(func(a: int, b: int) -> bool:
			var lhs: Stats = _model.unit_types[a]
			var rhs: Stats = _model.unit_types[b]
			if lhs.cost != rhs.cost:
				return lhs.cost < rhs.cost
			return lhs.display_order < rhs.display_order if lhs.display_order != rhs.display_order else a < b)
		for index in ordinary.size():
			_build_card(bench, side, ordinary[index], index)
		var hero_start := CARD_COLUMNS * CARD_ROWS - heroes.size()
		for index in heroes.size():
			_build_card(bench, side, heroes[index], hero_start + index)


func _build_auto_controls(bench: Panel, side: int) -> void:
	var prefix := "Blue" if side == 0 else "Red"
	var toggle := Button.new()
	toggle.name = prefix + "AutoToggle"
	toggle.toggle_mode = true
	toggle.accessibility_name = SIDE_NAMES[side] + "自动召唤开关"
	toggle.alignment = HORIZONTAL_ALIGNMENT_LEFT
	toggle.add_theme_font_size_override("font_size", 21)
	_place(bench, toggle, Rect2(6, 105, 145, 49))
	_style_card(toggle, side)
	toggle.pressed.connect(_toggle_auto.bind(side))
	_auto_toggles.append(toggle)
	var mark := SwitchMark.new()
	_place(toggle, mark, Rect2(93, 13, 42, 24))
	_switch_marks.append(mark)

	var target := Button.new()
	target.name = prefix + "AutoTarget"
	target.toggle_mode = true
	target.accessibility_name = SIDE_NAMES[side] + "选择自动召唤的兵种"
	_place(bench, target, Rect2(6, 159, 145, 56))
	_style_card(target, side)
	var reserve: int = _model.rules.auto_crystal_reserve
	var caption := _label(target, Rect2(2, 1, 141, 24), "选兵 · 留%d星晶" % reserve, 15, MUTED)
	caption.name = prefix + "AutoReserve"
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	target.accessibility_description = "自动召唤保留 %d 星晶" % reserve
	var selected := _label(target, Rect2(2, 24, 141, 28), "", 22, TEAM_INK[side])
	selected.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	target.pressed.connect(_toggle_picker.bind(side))
	_target_buttons.append(target)
	_target_names.append(selected)
	if _model.rules.is_preschool():
		toggle.alignment = HORIZONTAL_ALIGNMENT_CENTER
		var cycle := Symbol.new()
		cycle.symbol = &"auto"
		_place(toggle, cycle, Rect2(6, 6, 36, 36))
		var pointer := Symbol.new()
		pointer.symbol = &"pick"
		_place(target, pointer, Rect2(4, 0, 23, 23))
		var portrait := Portrait.new()
		portrait.name = "SelectedPortrait"
		portrait.side = side
		_set_portrait(portrait, _model.auto_kind[side])
		_place(target, portrait, Rect2(8, 18, 42, 38))
		_target_portraits.append(portrait)
		caption.position.x = 29
		caption.size.x = 115
		selected.position.x = 48
		selected.size.x = 94
		selected.add_theme_font_size_override("font_size", 18)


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
		if not _model.is_auto_eligible(side, kind):
			return
		_model.set_auto_kind(side, kind)
		_picking[side] = false
		clear_feedback(side)
		refresh()
	else:
		summon_requested.emit(side, kind)


func _build_card(bench: Panel, side: int, kind: int, seat: int) -> void:
	var slot: int = side * _model.unit_types.size() + kind
	var profile: Stats = _model.unit_types[kind]
	var card := Button.new()
	card.name = ("Blue" if side == 0 else "Red") + String(profile.id).to_pascal_case()
	card.accessibility_name = "%s召唤%s，%d星晶，%d人口" % [SIDE_NAMES[side], profile.display_name, profile.cost, profile.population_cost]
	card.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_place(bench, card, Rect2(158 + (seat % CARD_COLUMNS) * CARD_STEP,
		3 if seat < CARD_COLUMNS else 112, CARD_WIDTH, CARD_HEIGHT))
	_style_card(card, side, profile.is_hero())
	card.pressed.connect(_card_pressed.bind(side, kind))
	_cards[slot] = card

	var portrait := Portrait.new()
	portrait.name = "Portrait"
	portrait.side = side
	_place(card, portrait, PORTRAIT_BOX)
	_set_portrait(portrait, kind, true)
	var title := _label(card, Rect2(4, 80, 86, 23), profile.display_name, 17, INK)
	title.name = "UnitName"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var crystal := CrystalIcon.new()
	crystal.name = "CrystalIcon"
	_place(card, crystal, Rect2(103, 6, 18, 22))
	var price := _label(card, Rect2(122, 3, 25, 26), str(profile.cost), 21, Color.WHITE)
	price.add_theme_font_override("font", _card_font)
	price.name = "CrystalCost"
	_cost_labels[slot] = price
	var population_icon := PopulationIcon.new()
	population_icon.name = "PopulationIcon"
	_place(card, population_icon, Rect2(104, 32, 25, 26))
	population_icon.scale = Vector2(0.69, 0.69)
	var population := _label(card, Rect2(122, 29, 25, 21), str(profile.population_cost), 18, TEAM_INK[side])
	population.add_theme_font_override("font", _card_font)
	population.size.y = 21
	population.name = "PopulationCost"
	population.accessibility_name = "人口"
	var status := _label(card, Rect2(106, 50, 37, 31), "", 15, TEAM_INK[side])
	status.add_theme_font_override("font", _card_font)
	status.name = "CardStatus"
	status.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_constant_override("line_spacing", -3)
	_state_labels[slot] = status
	var count := _label(card, Rect2(109, 81, 36, 24), "", 16, MUTED)
	count.name = "UnitCount"
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_count_labels[slot] = count
	var state := CardState.new()
	state.name = "Status"
	_place(card, state, Rect2(Vector2.ZERO, card.size))
	_states[slot] = state
	if _model.rules.is_preschool():
		_state_labels[slot].hide()
		state.add_preschool_symbols()
	if not profile.recruitable:
		card.disabled = true
		card.tooltip_text = "战斗设计待实现 · 暂定 %d 星晶" % profile.cost
		card.accessibility_name = "%s%s，%s" % [SIDE_NAMES[side], profile.display_name, card.tooltip_text]
		price.modulate = PURPLE
		population_icon.hide()
		population.hide()
		count.hide()
		status.text = "待实现"
		status.add_theme_font_size_override("font_size", 12)
		status.position.y = 31
		status.size.y = 19
		status.show()
		state.update_state(true, "", 0.0, 1.0, false, 0.0, &"")


func _set_portrait(portrait: Portrait, kind: int, for_card := false) -> void:
	portrait.kind = kind
	portrait.visible = kind >= 0
	if kind < 0:
		portrait.set_artwork(null)
		return
	var profile := Animator.profile_for(_model.unit_types[kind].id)
	portrait.card_zoom = profile.standee_card_zoom if for_card else 0.0
	if ArtClip.usable_texture(profile.summon_portrait):
		portrait.set_artwork(profile.summon_portrait)
	else:
		var tint := profile.blue_tint if portrait.side == 0 else profile.red_tint
		var body := profile.standee_for(portrait.side)
		var bounds := profile.visible_bounds(body) if portrait.card_zoom > 0 else Rect2()
		portrait.set_artwork(body, profile.standee_mask_for(portrait.side), tint, bounds, profile.standee_card_focus)


func _style_card(card: Button, side: int, hero := false) -> void:
	_buttons.append(card)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color", "font_disabled_color"]:
		card.add_theme_color_override(state, TEAM_INK[side])
	card.add_theme_stylebox_override("normal", _style(Color("#fff7de") if hero else Color("#fffdf7"), GOLD if hero else TEAM_EDGE[side], 13))
	card.add_theme_stylebox_override("hover", _style(Color("#fff7ce"), Color("#b68a3e"), 13))
	card.add_theme_stylebox_override("pressed", _style(Color("#f2e4ba"), Color("#8e702f"), 13))
	card.add_theme_stylebox_override("disabled", _style(Color("#f1e9d2") if hero else Color("#e4e4df"), GOLD if hero else Color("#b9bfbb"), 13))
	var focus := _style(Color.TRANSPARENT, Color("#8b690e"), 13)
	focus.draw_center = false
	focus.set_border_width_all(4)
	card.add_theme_stylebox_override("focus", focus)


# Capture each native finger separately so the emulated primary mouse cannot recruit twice.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _model == null:
		return
	if event is InputEventMouseButton and event.device == InputEvent.DEVICE_ID_EMULATION:
		if Rect2(Vector2.ZERO, size).has_point(get_global_transform_with_canvas().affine_inverse() * event.position):
			get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenDrag and _touch_buttons.has(event.index):
		var owner := _touch_buttons[event.index]
		if owner != null and not _contains(owner, event.position):
			_touch_buttons[event.index] = null
		get_viewport().set_input_as_handled()
		return
	if not event is InputEventScreenTouch:
		return
	var picked: Button
	for button in _buttons:
		if button.is_visible_in_tree() and _contains(button, event.position):
			picked = button
			break
	if event.pressed and picked != null and not event.is_canceled():
		_touch_buttons[event.index] = picked if not picked.disabled else null
		get_viewport().set_input_as_handled()
	elif _touch_buttons.has(event.index):
		var original := _touch_buttons[event.index]
		_touch_buttons.erase(event.index)
		get_viewport().set_input_as_handled()
		if original != null and picked == original and not original.disabled and not event.is_canceled():
			original.pressed.emit()


func _contains(button: Button, point: Vector2) -> bool:
	return Rect2(Vector2.ZERO, button.size).has_point(button.get_global_transform_with_canvas().affine_inverse() * point)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_touch_buttons.clear()


func refresh() -> void:
	if _model.paused or _model.winner != -1:
		_touch_buttons.clear()
	_counts.fill(0)
	for unit in _model.units:
		if unit.kind < _model.unit_types.size():
			_counts[unit.side * _model.unit_types.size() + unit.kind] += 1
	for side in 2:
		var balance: int = _model.crystals[side]
		if balance != _last_stock[side]:
			var stock := _stock_labels[side]
			stock.text = str(balance)
			var text_width := stock.get_theme_font("font").get_string_size(stock.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
			stock.add_theme_font_size_override("font_size", floori(30.0 * minf(1.0, stock.size.x / maxf(text_width, 1.0))))
			_last_stock[side] = balance
		var occupied: int = _model.population_used(side)
		var limit: int = _model.population_limit(side)
		_population_labels[side].text = "%d/%d" % [occupied, limit]
		_population_labels[side].modulate = Color("#b98744") if occupied >= limit else Color.WHITE
		if _display_age[side] != _model.ages[side]:
			_picking[side] = false
			_display_age[side] = _model.ages[side]
		var locked: bool = _model.paused or _model.winner != -1 or not _model.is_human(side)
		if locked:
			_picking[side] = false
		var enabled: bool = _model.auto_enabled[side]
		var target: int = _model.auto_kind[side]
		var toggle := _auto_toggles[side]
		toggle.disabled = locked or (not enabled and not _model.is_unlocked(side, target))
		toggle.set_pressed_no_signal(enabled)
		if _model.rules.is_preschool():
			toggle.text = "开" if enabled else "关"
		else:
			toggle.text = " 自动 开" if enabled else " 自动 关"
		_switch_marks[side].on = enabled
		var picker := _target_buttons[side]
		picker.disabled = locked
		picker.set_pressed_no_signal(_picking[side])
		var selected := "选兵"
		var auto_needed := 0
		if target >= 0:
			selected = _model.unit_types[target].display_name
			auto_needed = _model.unit_types[target].cost + _model.rules.auto_crystal_reserve - balance
		if _model.rules.is_preschool() and _target_portraits[side].kind != target:
			_set_portrait(_target_portraits[side], target)
		_target_names[side].text = "点兵牌" if _picking[side] else selected
		if enabled and auto_needed > 0 and not locked:
			_feedback[side].text = "自动还差 %d" % auto_needed
		elif _shortage[side]:
			_feedback[side].text = "答题攒星晶"
		else:
			_feedback[side].text = ""
		for kind in _model.unit_types.size():
			var slot: int = side * _model.unit_types.size() + kind
			var profile: Stats = _model.unit_types[kind]
			var card := _cards[slot]
			card.visible = profile.minimum_age == _model.ages[side]
			if not card.visible or not profile.recruitable:
				continue
			var unlocked: bool = _model.is_unlocked(side, kind)
			var left: float = _model.cooldown_left(side, kind)
			var affordable := balance >= profile.cost
			var fits := occupied + profile.population_cost <= limit
			var deployed := profile.is_hero() and _counts[slot] > 0
			var blocked := not unlocked or not fits or deployed or left > 0.0
			card.disabled = locked or (not _model.is_auto_eligible(side, kind) if _picking[side] else blocked)
			card.modulate = Color.WHITE if affordable or _picking[side] else Color("#b9c2cb")
			_cost_labels[slot].modulate = PURPLE if affordable else MUTED
			var status := "英雄" if profile.is_hero() else "在场"
			if deployed:
				status = "英雄在场"
			elif left <= 0 and not fits:
				status = "人口不足"
			elif not affordable:
				status = "星晶不足"
			_state_labels[slot].text = status
			_state_labels[slot].visible = not _model.rules.is_preschool() and unlocked and (deployed or left <= 0.0)
			_state_labels[slot].modulate = Color("#b47938") if status == "人口不足" else Color.WHITE
			_count_labels[slot].text = "×%d" % _counts[slot]
			var pulse := clampf((_changed_age_until[side] - float(_model.match_time)) / EraArt.CELEBRATION_SECONDS, 0.0, 1.0)
			if not locked and not blocked and affordable and _model.reminder_left[side] > 0:
				pulse = maxf(pulse, 0.55 + 0.4 * sin(float(_model.match_time) * 4.0))
			var face: StringName = &"ready"
			if deployed:
				face = &"hero"
			elif left > 0.0:
				face = &"cooldown"
			elif not fits:
				face = &"population"
			elif not affordable:
				face = &"crystals"
			_states[slot].update_state(not unlocked, "", 0.0 if deployed else left, _model.cooldown_duration(kind),
				enabled and target == kind, pulse, face)


func show_shortage(side: int) -> void:
	_shortage[side] = true
	refresh()


func clear_feedback(side: int) -> void:
	_shortage[side] = false
	_feedback[side].text = ""


func show_new_era(side: int) -> void:
	_changed_age_until[side] = _model.match_time + EraArt.CELEBRATION_SECONDS
	refresh()


func reset_feedback() -> void:
	_display_age.fill(-1)
	_touch_buttons.clear()
	_changed_age_until.fill(0.0)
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
