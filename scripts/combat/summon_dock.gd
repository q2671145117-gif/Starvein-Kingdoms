extends Control
## Each bench belongs to one kingdom. Unaffordable cards can explain how to collect.
signal summon_requested(side: int, kind: int)

const EraArt := preload("res://scripts/combat/kingdom_eras.gd")
const Stats := preload("res://scripts/combat/unit_stats.gd")
const Symbol := preload("res://scripts/combat/summon_symbol.gd")
const Portrait := preload("res://scripts/combat/unit_portrait.gd")
const Animator := preload("res://scripts/visuals/unit_animation.gd")
const ArtClip := preload("res://scripts/visuals/unit_visual_clip.gd")
const RecruitArt := preload("res://scripts/ui/recruit_art.gd")
const RecruitSlot := preload("res://scripts/ui/recruit_slot.gd")
const Landscape := preload("res://scripts/combat/kingdom_landscape.gd")
const MEADOW := preload("res://assets/art/battlefields/emerald_plain/panorama.png")
const GLASS_TEAM := [Color("#82bce7"), Color("#e68e88")]
const CREAM := Color("#fff3d6")
const STOCK_FONT_SIZE := 52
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
		draw_polygon(PackedVector2Array([top, right, bottom, left]), PackedColorArray([
			Color("#f5e3ff"), Color("#9a62dd"), Color("#452c87"), Color("#b29df6")]))
		draw_colored_polygon(PackedVector2Array([top, right, center]), Color("#bca4ff"))
		draw_colored_polygon(PackedVector2Array([top, center, left]), Color("#ead7fb"))
		draw_colored_polygon(PackedVector2Array([center, right, bottom]), Color("#6746b0"))
		draw_polyline(PackedVector2Array([top, right, bottom, left, top]), Color("#e0cefb"), 1.3, true)
		if radius > 15.0:
			draw_line(top.lerp(left, 0.28), top.lerp(left, 0.7), Color("#fff7ff"), 2.4, true)


class PopulationIcon extends Control:
	var ink := Color("#4f7669")

	func _draw() -> void:
		draw_circle(Vector2(7, 8), 4, ink, true, -1, true)
		draw_circle(Vector2(18, 7), 5, ink, true, -1, true)
		draw_line(Vector2(7, 16), Vector2(7, 21), ink, 9, true)
		draw_line(Vector2(18, 16), Vector2(18, 22), ink, 11, true)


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
	var slanted := false

	func _init() -> void:
		rim.draw_center = false
		rim.set_corner_radius_all(12)
		rim.set_border_width_all(4)

	func add_preschool_symbols() -> void:
		preschool = true
		state_symbol = Symbol.new()
		state_symbol.name = "StateSymbol"
		state_symbol.position = Vector2(19, 55) if slanted else Vector2(103, 54)
		state_symbol.size = Vector2(22, 22)
		add_child(state_symbol)
		auto_symbol = Symbol.new()
		auto_symbol.name = "AutoSymbol"
		auto_symbol.symbol = &"auto"
		auto_symbol.position = Vector2(117, 57) if slanted else Vector2(91, 82)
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
		if slanted:
			return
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
var _touch_buttons: Dictionary[int, Button] = {}
var _buttons: Array[Button] = []
var _stock_labels: Array[Label] = []
var _cards: Array[Button] = []
var _states: Array[CardState] = []
var _art := RecruitArt.new()
var _wallet_motion: Array[Tween] = [null, null]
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
	var bench := Control.new()
	_place(self, bench, Rect2(x, 1, 936, 219))
	var prefix := "Blue" if side == 0 else "Red"
	var title: String = SIDE_NAMES[side] if _model.is_human(side) else "电脑"
	_build_wallet(bench, side, prefix, title)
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
		var hero_start := ordinary.size() if age == 0 else CARD_COLUMNS * CARD_ROWS - heroes.size()
		for index in heroes.size():
			_build_card(bench, side, heroes[index], hero_start + index)


func _draw() -> void:
	var source := MEADOW.get_size()
	var crop := Landscape.source_crop(source, Landscape.PLAY_RECT.size)
	var ground_height := size.y * crop.size.x / size.x
	var sample_region := Rect2(crop.position.x, source.y - ground_height, crop.size.x, ground_height)
	draw_texture_rect_region(MEADOW, Rect2(Vector2.ZERO, size), sample_region)
	draw_rect(Rect2(Vector2.ZERO, size), Color("#202b40ad"))


func _build_wallet(bench: Control, side: int, prefix: String, title: String) -> void:
	var ink: Color = GLASS_TEAM[side].lightened(0.37)
	var wallet := _panel(bench, Rect2(0, 6, 140, 204), Color("#151c33bb"), Color(ink, 0.68), 12)
	var heading := _label(wallet, Rect2(8, 12, 124, 22), title, 19, ink)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(wallet, CrystalIcon.new(), Rect2(46, 33, 48, 57))
	var stock := _label(wallet, Rect2(9, 85, 122, 61), "", STOCK_FONT_SIZE, CREAM)
	stock.name = prefix + "Stock"
	stock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stock.pivot_offset = stock.size * 0.5
	stock.clip_text = true
	_stock_labels.append(stock)
	var population_icon := PopulationIcon.new()
	population_icon.ink = ink
	_place(wallet, population_icon, Rect2(21, 151, 28, 28))
	var population := _label(wallet, Rect2(50, 147, 81, 34), "", 24, ink)
	population.name = prefix + "Population"
	population.accessibility_name = title + "人口"
	_population_labels.append(population)
	var feedback := _label(wallet, Rect2(3, 178, 134, 24), "", 16, CREAM)
	feedback.name = prefix + "Feedback"
	feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback.append(feedback)


func _build_card(bench: Control, side: int, kind: int, seat: int) -> void:
	var slot: int = side * _model.unit_types.size() + kind
	var profile: Stats = _model.unit_types[kind]
	if profile.minimum_age == 0:
		_build_knight_card(bench, side, kind, seat, slot, profile)
		return
	var card := Button.new()
	card.name = ("Blue" if side == 0 else "Red") + String(profile.id).to_pascal_case()
	card.accessibility_name = "%s召唤%s，%d星晶，%d人口" % [SIDE_NAMES[side], profile.display_name, profile.cost, profile.population_cost]
	card.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_place(bench, card, Rect2(158 + (seat % CARD_COLUMNS) * CARD_STEP,
		3 if seat < CARD_COLUMNS else 112, CARD_WIDTH, CARD_HEIGHT))
	_style_card(card, side, profile.is_hero())
	card.pressed.connect(func(): summon_requested.emit(side, kind))
	_cards[slot] = card

	var portrait := Portrait.new()
	portrait.name = "Portrait"
	portrait.side = side
	_place(card, portrait, PORTRAIT_BOX)
	_set_portrait(portrait, kind)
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


func _build_knight_card(bench: Control, side: int, kind: int, seat: int, slot: int, profile: Stats) -> void:
	var card := RecruitSlot.new()
	card.name = ("Blue" if side == 0 else "Red") + String(profile.id).to_pascal_case()
	card.accessibility_name = "%s召唤%s，%d星晶，%d人口" % [SIDE_NAMES[side], profile.display_name, profile.cost, profile.population_cost]
	var second_row := seat >= CARD_COLUMNS
	var x := 151 + (seat % CARD_COLUMNS) * 155 + (74 if second_row else 0)
	_place(bench, card, Rect2(x, 6 if not second_row else 113, 154, 105))
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	card.pressed.connect(func(): summon_requested.emit(side, kind))
	card.configure(GLASS_TEAM[side], profile.is_hero(), _art.portrait_for(profile.id),
			_art.focus_for(profile.id), _art.zoom_for(profile.id))
	_buttons.append(card)
	_cards[slot] = card

	# The narrow price plaque is upright and sits inside both sloping edges.
	_panel(card, Rect2(94, 6, 51, 31), Color("#171b30ed"), Color("#aeb4cd88"), 8)
	var crystal := CrystalIcon.new()
	crystal.name = "CrystalIcon"
	_place(card, crystal, Rect2(98, 9, 17, 23))
	var price := _label(card, Rect2(116, 6, 26, 31), str(profile.cost), 25, CREAM)
	price.name = "CrystalCost"
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cost_labels[slot] = price
	var title := _label(card, Rect2(13, 81, 122, 21), profile.display_name, 16, CREAM)
	title.name = "UnitName"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var status := _label(card, Rect2(36, 47, 82, 29), "", 19, CREAM)
	status.name = "CardStatus"
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_color_override("font_outline_color", Color("#172039"))
	status.add_theme_constant_override("outline_size", 6)
	_state_labels[slot] = status
	var count := _label(card, Rect2(117, 37, 25, 19), "", 15, CREAM)
	count.name = "UnitCount"
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count.add_theme_color_override("font_outline_color", Color("#172039"))
	count.add_theme_constant_override("outline_size", 5)
	_count_labels[slot] = count
	var state := CardState.new()
	state.name = "Status"
	state.slanted = true
	_place(card, state, Rect2(Vector2.ZERO, card.size))
	_states[slot] = state
	if _model.rules.is_preschool():
		state.add_preschool_symbols()


func _set_portrait(portrait: Portrait, kind: int) -> void:
	portrait.kind = kind
	var profile := Animator.profile_for(_model.unit_types[kind].id)
	portrait.card_zoom = profile.standee_card_zoom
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
	var local := button.get_global_transform_with_canvas().affine_inverse() * point
	if button is RecruitSlot:
		return button._has_point(local)
	return Rect2(Vector2.ZERO, button.size).has_point(local)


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
			var text_width := stock.get_theme_font("font").get_string_size(stock.text, HORIZONTAL_ALIGNMENT_LEFT, -1, STOCK_FONT_SIZE).x
			stock.add_theme_font_size_override("font_size", floori(STOCK_FONT_SIZE * minf(1.0, stock.size.x / maxf(text_width, 1.0))))
			if _last_stock[side] >= 0:
				_animate_wallet(side, balance > _last_stock[side])
			_last_stock[side] = balance
		var occupied: int = _model.population_used(side)
		var limit: int = _model.population_limit(side)
		_population_labels[side].text = "%d/%d" % [occupied, limit]
		_population_labels[side].modulate = Color("#b98744") if occupied >= limit else Color.WHITE
		var locked: bool = _model.paused or _model.winner != -1 or not _model.is_human(side)
		var enabled: bool = _model.auto_enabled[side]
		var target: int = _model.auto_kind[side]
		_feedback[side].text = "答题攒星晶" if _shortage[side] else ""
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
			card.disabled = locked or blocked
			if card is RecruitSlot:
				var duration: float = _model.cooldown_duration(kind)
				card.sync_face(affordable, unlocked and not locked and fits and not deployed,
						clampf(left / maxf(duration, 0.01), 0, 1) if not deployed else 0.0)
			else:
				card.modulate = Color.WHITE if affordable else Color("#b9c2cb")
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
			if card is RecruitSlot:
				card.set_attention(pulse)
				if left > 0.0 and not deployed:
					_state_labels[slot].text = str(ceili(left - 0.000001))
					_state_labels[slot].show()
				elif not unlocked and not locked:
					_state_labels[slot].text = "未解锁"
					_state_labels[slot].show()
				elif locked or face in [&"ready", &"crystals"]:
					_state_labels[slot].hide()
				_count_labels[slot].visible = _counts[slot] > 0
			_states[slot].update_state(not unlocked, "", 0.0 if deployed else left, _model.cooldown_duration(kind),
				enabled and target == kind, pulse, face)


func _animate_wallet(side: int, gaining: bool) -> void:
	var stock := _stock_labels[side]
	if _wallet_motion[side]:
		_wallet_motion[side].kill()
	stock.scale = Vector2.ONE * (1.10 if gaining else 0.96)
	stock.modulate = Color("#cfecff") if gaining else Color("#ffbf8d")
	var motion := create_tween().set_parallel(true)
	_wallet_motion[side] = motion
	motion.tween_property(stock, "scale", Vector2.ONE, 0.27).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	motion.tween_property(stock, "modulate", Color.WHITE, 0.31)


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
	_touch_buttons.clear()
	_changed_age_until.fill(0.0)
	_last_stock.fill(-1)
	for side in 2:
		if _wallet_motion[side]:
			_wallet_motion[side].kill()
		_stock_labels[side].modulate = Color.WHITE
		_stock_labels[side].scale = Vector2.ONE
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
