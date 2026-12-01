extends Control
## Each side gets one continuous strip. Only the model can approve a purchase.
signal summon_requested(side: int, kind: int)

const EraArt := preload("res://scripts/combat/kingdom_eras.gd")
const Rules := preload("res://scripts/combat/battle_rules.gd")
const Stats := preload("res://scripts/combat/unit_stats.gd")
const Symbol := preload("res://scripts/combat/summon_symbol.gd")
const RecruitArt := preload("res://scripts/ui/recruit_art.gd")
const RecruitSlot := preload("res://scripts/ui/recruit_slot.gd")
const Landscape := preload("res://scripts/combat/kingdom_landscape.gd")
const MEADOW := preload("res://assets/art/battlefields/emerald_plain/panorama.png")
const GLASS_TEAM := [Color("#82bce7"), Color("#e68e88")]
const CREAM := Color("#fff3d6")
const STOCK_FONT_SIZE := 23
const SIDE_NAMES := ["蓝方", "红方"]

const BENCH_WIDTH := 948.0
const ROW_LEFT := 76.0
const SLOT_GAP := 3.0
const SLOT_HEIGHT := 206.0
const ENERGY_BAR_WIDTH := 560.0
const BAR_LEFT := 56.0
const WALLET_WIDTH := BAR_LEFT + ENERGY_BAR_WIDTH + 107.0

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


class CrystalMeter extends Control:
	var capacity := 1
	var filled := 0
	var golden := false

	func _ready() -> void:
		accessibility_description = "%d/%d" % [filled, capacity]

	func sync(amount: int) -> void:
		if amount != filled:
			filled = amount
			accessibility_description = "%d/%d" % [filled, capacity]
			queue_redraw()

	func _draw() -> void:
		var pitch := size.x / capacity
		var edge := Color("#e7c77f") if golden else Color("#b9a9ec")
		var shine := Color("#ffe5a5") if golden else Color("#e2caff")
		var shade := Color("#be7c37") if golden else Color("#8c61dc")
		for index in capacity:
			var active := index < filled
			var well := Rect2(index * pitch + 1, 1, pitch - 2, size.y - 2)
			draw_rect(well, Color("#3b2f24") if golden else Color("#292441"))
			draw_rect(well, edge if active else Color("#687087"), false)
			var center := well.get_center()
			var radius := Vector2(well.size.x * 0.40, well.size.y * 0.31)
			var points := PackedVector2Array([
				center - Vector2(0, radius.y), center + Vector2(radius.x, 0),
				center + Vector2(0, radius.y), center - Vector2(radius.x, 0),
			])
			if active:
				draw_polygon(points, PackedColorArray([shine, shade, shade, shine]))
			else:
				draw_colored_polygon(points, Color("#65647d"))


class CrystalEnergyBar extends Control:
	const INSET := 4.0
	var capacity := Rules.CRYSTAL_LIMIT
	var filled := 0
	var team_tint := Color.WHITE
	var number: Label
	var _frame := StyleBoxFlat.new()
	var _track := StyleBoxFlat.new()
	var _fill := StyleBoxFlat.new()
	var _gloss := StyleBoxFlat.new()
	var _pulse := StyleBoxFlat.new()
	var _motion: Tween
	var _gain_start := 0
	var _shine := 0.0:
		set(value):
			_shine = value
			queue_redraw()

	func _ready() -> void:
		_frame.bg_color = Color("#15182c")
		_frame.border_color = team_tint.darkened(0.22)
		_frame.set_border_width_all(1)
		_frame.set_corner_radius_all(17)
		_track.bg_color = Color("#2e334a")
		_track.set_corner_radius_all(13)
		_fill.bg_color = Color("#7864c8").lerp(team_tint, 0.18)
		_fill.set_corner_radius_all(13)
		_gloss.bg_color = Color("#e3d5ff8a")
		_gloss.set_corner_radius_all(5)
		_pulse.set_corner_radius_all(10)

	func sync(amount: int, animate_gain: bool) -> void:
		_gain_start = filled
		filled = clampi(amount, 0, capacity)
		number.text = "%d/%d" % [filled, capacity]
		accessibility_description = number.text
		reset_flash()
		if animate_gain and filled > _gain_start:
			_shine = 1.0
			_motion = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_motion.tween_property(self, "_shine", 0.0, 0.42)

	func reset_flash() -> void:
		if _motion:
			_motion.kill()
			_motion = null
		_shine = 0.0

	func segment_center(index: int) -> Vector2:
		var slot := _inner_rect()
		var pitch := slot.size.x / capacity
		return Vector2(slot.position.x + pitch * (clampi(index, 0, capacity - 1) + 0.5), slot.get_center().y)

	func _inner_rect() -> Rect2:
		return Rect2(Vector2.ZERO, size).grow(-INSET)

	func _draw() -> void:
		draw_style_box(_frame, Rect2(Vector2.ZERO, size))
		var slot := _inner_rect()
		var pitch := slot.size.x / capacity
		draw_style_box(_track, slot)
		if filled > 0:
			var energy := Rect2(slot.position, Vector2(pitch * filled, slot.size.y))
			draw_style_box(_fill, energy)
			if _shine > 0.0:
				_pulse.bg_color = Color("#fff4cd", 0.62 * _shine)
				for index in range(_gain_start, filled):
					var cell := Rect2(slot.position + Vector2(pitch * index, 0), Vector2(pitch, slot.size.y))
					draw_style_box(_pulse, cell.grow(-1.0))
			# A rounded reflected strip gives the continuous fill a glass surface.
			var reflection := Rect2(energy.position + Vector2(8, 2), Vector2(energy.size.x - 16, energy.size.y * 0.34))
			draw_style_box(_gloss, reflection)
		for index in range(1, capacity):
			var x := slot.position.x + index * pitch
			draw_line(Vector2(x, slot.position.y + 1), Vector2(x, slot.end.y - 1), Color("#1b1a32"), 2.0, true)
			draw_line(Vector2(x + 1.5, slot.position.y + 2), Vector2(x + 1.5, slot.end.y - 2), Color("#deceff42"), 1, true)


var _model
var _art := RecruitArt.new()
var _cards: Array[RecruitSlot] = []
var _state_labels: Array[Label] = []
var _block_markers: Array[Symbol] = []
var _hero_meters: Array[CrystalMeter] = []
var _seats := PackedInt32Array()
var _roster_sizes := PackedInt32Array([0, 0, 0])
var _row_capacity := 0
var _touch_buttons: Dictionary[int, RecruitSlot] = {}
var _crystal_meters: Array[CrystalEnergyBar] = []
var _population_labels: Array[Label] = []
var _feedback: Array[Label] = []
var _shortage := [false, false]
var _last_stock := [-1, -1]
var _changed_age_until := [0.0, 0.0]


func bind(model) -> void:
	_model = model
	if _cards.is_empty():
		var slots: int = 2 * _model.unit_types.size()
		_cards.resize(slots)
		_state_labels.resize(slots)
		_block_markers.resize(slots)
		_hero_meters.resize(slots)
		_seats.resize(slots)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_build_bench(0, 6)
		_build_bench(1, 966)
	reset_feedback()
	refresh()


func card_for(side: int, kind: int) -> Button:
	if _model == null or side < 0 or side > 1 or kind < 0 or kind >= _model.unit_types.size():
		return null
	return _cards[side * _model.unit_types.size() + kind]


## Scene-canvas position of the center of a crystal segment, indexed from zero.
func crystal_feedback_position(side: int, first_segment: int) -> Vector2:
	if side < 0 or side >= _crystal_meters.size():
		return Vector2.ZERO
	var meter := _crystal_meters[side]
	return meter.get_global_transform() * meter.segment_center(first_segment)


func _build_bench(side: int, x: int) -> void:
	var bench := Control.new()
	_place(self, bench, Rect2(x, 1, BENCH_WIDTH, 219))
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
			return lhs.display_order < rhs.display_order if lhs.display_order != rhs.display_order else a < b)
		ordinary.append_array(heroes)
		_roster_sizes[age] = ordinary.size()
		for index in ordinary.size():
			_build_card(bench, side, ordinary[index], index)


func _draw() -> void:
	var source := MEADOW.get_size()
	var crop := Landscape.source_crop(source, Landscape.PLAY_RECT.size)
	var ground_height := size.y * crop.size.x / size.x
	var sample_region := Rect2(crop.position.x, source.y - ground_height, crop.size.x, ground_height)
	draw_texture_rect_region(MEADOW, Rect2(Vector2.ZERO, size), sample_region)
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]),
			PackedColorArray([Color("#1f344778"), Color("#392d4378"), Color("#292738ce"), Color("#182a37ce")]))
	draw_line(Vector2.ZERO, Vector2(size.x, 0), Color("#c6d9e4b5"), 1.0)


func _build_wallet(bench: Control, side: int, prefix: String, title: String) -> void:
	var ink: Color = GLASS_TEAM[side].lightened(0.47)
	var x := 8.0 if side == 0 else BENCH_WIDTH - WALLET_WIDTH - 8.0
	# Use the foreground below the soldiers' feet, above the question controls.
	var wallet := _chip(bench, Rect2(x, -182, WALLET_WIDTH, 48), Color("#142035e8"))
	wallet.name = prefix + "Resources"
	wallet.accessibility_name = title + "资源"
	_place(wallet, CrystalIcon.new(), Rect2(7, 2, 43, 44))
	var meter := CrystalEnergyBar.new()
	meter.name = prefix + "CrystalSlots"
	meter.team_tint = GLASS_TEAM[side]
	meter.accessibility_name = title + "星晶"
	_place(wallet, meter, Rect2(BAR_LEFT, 7, ENERGY_BAR_WIDTH, 34))
	_crystal_meters.append(meter)
	var stock := _label(meter, Rect2(Vector2.ZERO, meter.size), "", STOCK_FONT_SIZE, Color("#faf6ff"))
	stock.name = prefix + "Stock"
	stock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stock.add_theme_color_override("font_outline_color", Color("#111526"))
	stock.add_theme_constant_override("outline_size", 5)
	stock.modulate.a = 0.86
	meter.number = stock
	var people := Symbol.new()
	people.symbol = &"population"
	_place(wallet, people, Rect2(WALLET_WIDTH - 93, 11, 26, 26))
	var population := _label(wallet, Rect2(WALLET_WIDTH - 64, 0, 61, 48), "", 20, ink)
	population.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	population.name = prefix + "Population"
	population.accessibility_name = title + "人口"
	_population_labels.append(population)
	var feedback := _label(bench, Rect2(0, 173, ROW_LEFT, 35), "", 17, CREAM)
	feedback.name = prefix + "Feedback"
	feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback.append(feedback)


func _build_card(bench: Control, side: int, kind: int, seat: int) -> void:
	var slot: int = side * _model.unit_types.size() + kind
	var profile: Stats = _model.unit_types[kind]
	var card := RecruitSlot.new()
	card.name = ("Blue" if side == 0 else "Red") + String(profile.id).to_pascal_case()
	var currency := "英雄进度满%d" % Rules.HERO_PROGRESS_LIMIT if profile.is_hero() else "%d星晶" % profile.cost
	card.accessibility_name = "%s召唤%s，%s，%d人口" % [SIDE_NAMES[side], profile.display_name, currency, profile.population_cost]
	card.tooltip_text = profile.display_name
	_place(bench, card, Rect2(ROW_LEFT, 6, 112, SLOT_HEIGHT))
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	card.pressed.connect(func(): summon_requested.emit(side, kind))
	card.configure(GLASS_TEAM[side], profile.is_hero(), _art.portrait_for(profile.id),
			_art.focus_for(profile.id), _art.zoom_for(profile.id))
	_cards[slot] = card
	_seats[slot] = seat

	# Attach the price to the right edge, clear of the portrait's eye line.
	if profile.is_hero():
		var plaque := _chip(card, Rect2(-64, 9, 52, 33), Color("#261e2ded"))
		_anchor_horizontal(plaque, 1.0, -64)
		var meter := CrystalMeter.new()
		meter.name = "HeroCharge"
		meter.golden = true
		meter.capacity = Rules.HERO_PROGRESS_LIMIT
		meter.accessibility_name = "英雄进度"
		_place(card, meter, Rect2(-61, 14, 46, 22))
		_anchor_horizontal(meter, 1.0, -61)
		_hero_meters[slot] = meter
	else:
		var plaque := _chip(card, Rect2(-58, 9, 46, 33), Color("#161b30ed"))
		_anchor_horizontal(plaque, 1.0, -58)
		var crystal := CrystalIcon.new()
		crystal.name = "CrystalIcon"
		_place(card, crystal, Rect2(-57, 14, 16, 22))
		_anchor_horizontal(crystal, 1.0, -57)
		var price := _label(card, Rect2(-40, 9, 26, 33), str(profile.cost), 27, CREAM)
		price.name = "CrystalCost"
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_anchor_horizontal(price, 1.0, -40)

	var people := _chip(card, Rect2(7, 173, 28, 23), Color("#161b30ed"))
	people.name = "PopulationCost"
	var symbol := Symbol.new()
	symbol.symbol = &"population"
	_place(people, symbol, Rect2(1, 3, 15, 16))
	var count := _label(people, Rect2(14, 0, 13, 23), str(profile.population_cost), 16, CREAM)
	count.name = "Count"
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var status := _label(card, Rect2(-19, 163, 38, 32), "", 22, CREAM)
	status.name = "CardStatus"
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_stylebox_override("normal", _glass_style(Color("#11192bdb"), 8))
	_anchor_horizontal(status, 0.5, -19)
	_state_labels[slot] = status
	var marker_group := Control.new()
	marker_group.name = "Status"
	_place(card, marker_group, Rect2(-12, 169, 24, 24))
	_anchor_horizontal(marker_group, 0.5, -12)
	var marker := Symbol.new()
	marker.name = "StateSymbol"
	_place(marker_group, marker, Rect2(0, 0, 24, 24))
	_block_markers[slot] = marker
	card.disabled = not profile.recruitable


func _anchor_horizontal(control: Control, edge: float, local_x: float) -> void:
	var width := control.size.x
	control.anchor_left = edge
	control.anchor_right = edge
	control.offset_left = local_x
	control.offset_right = local_x + width


func _update_row_capacity() -> void:
	# Both kingdoms get the same hit width, including during asynchronous evolution.
	var capacity := maxi(_roster_sizes[_model.ages[0]], _roster_sizes[_model.ages[1]])
	if capacity == _row_capacity:
		return
	_row_capacity = capacity
	var pitch := (BENCH_WIDTH - ROW_LEFT - RecruitSlot.SLANT) / capacity
	for slot in _cards.size():
		var card := _cards[slot]
		card.position.x = ROW_LEFT + pitch * _seats[slot]
		card.size.x = pitch - SLOT_GAP + RecruitSlot.SLANT
	# A held touch must not purchase when an age change slides a new card under it.
	for finger in _touch_buttons:
		_touch_buttons[finger] = null


func _card_at(point: Vector2) -> RecruitSlot:
	var local := get_global_transform_with_canvas().affine_inverse() * point
	if not Rect2(Vector2.ZERO, size).has_point(local):
		return null
	for card in _cards:
		if card.is_visible_in_tree() and card._has_point(card.get_global_transform_with_canvas().affine_inverse() * point):
			return card
	return null


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _model == null:
		return
	if event is InputEventMouseButton and event.device == InputEvent.DEVICE_ID_EMULATION:
		if _card_at(event.position) != null:
			get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenDrag and _touch_buttons.has(event.index):
		var owner := _touch_buttons[event.index]
		if owner != null and _card_at(event.position) != owner:
			_touch_buttons[event.index] = null
		get_viewport().set_input_as_handled()
		return
	if not event is InputEventScreenTouch:
		return
	var picked := _card_at(event.position)
	if event.pressed and picked != null and not event.is_canceled():
		_touch_buttons[event.index] = picked if not picked.disabled else null
		get_viewport().set_input_as_handled()
	elif _touch_buttons.has(event.index):
		var original := _touch_buttons[event.index]
		_touch_buttons.erase(event.index)
		get_viewport().set_input_as_handled()
		if original != null and picked == original and not original.disabled and not event.is_canceled():
			original.pressed.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_touch_buttons.clear()


func refresh() -> void:
	if _model.paused or _model.winner != -1:
		_touch_buttons.clear()
	_update_row_capacity()
	for side in 2:
		var balance: int = _model.crystals[side]
		_refresh_stock(side, balance)
		var occupied: int = _model.population_used(side)
		var limit: int = _model.population_limit(side)
		_population_labels[side].text = "%d/%d" % [occupied, limit]
		_population_labels[side].modulate = Color("#ffc290") if occupied >= limit else Color.WHITE
		var locked: bool = _model.paused or _model.winner != -1 or not _model.is_human(side)
		_feedback[side].text = "去答题" if _shortage[side] else ""
		for kind in _model.unit_types.size():
			var slot: int = side * _model.unit_types.size() + kind
			var profile: Stats = _model.unit_types[kind]
			var card := _cards[slot]
			card.visible = profile.minimum_age == _model.ages[side]
			if card.visible:
				_refresh_card(side, kind, slot, balance, limit - occupied, locked)


func _refresh_stock(side: int, balance: int) -> void:
	if balance == _last_stock[side]:
		return
	_crystal_meters[side].sync(balance, _last_stock[side] >= 0)
	_last_stock[side] = balance


func _refresh_card(side: int, kind: int, slot: int, balance: int, space: int, match_locked: bool) -> void:
	var card := _cards[slot]
	var profile: Stats = _model.unit_types[kind]
	var unlocked: bool = _model.is_unlocked(side, kind)
	var cooldown: float = _model.cooldown_left(side, kind)
	var duration: float = _model.cooldown_duration(kind)
	var meter := _hero_meters[slot]
	var hero_ready: bool = _model.hero_progress[side] >= Rules.HERO_PROGRESS_LIMIT
	if meter:
		meter.sync(_model.hero_progress[side])
	var affordable := hero_ready if meter else balance >= profile.cost
	var fits := profile.population_cost <= space
	var deployed: bool = _model.hero_alive(side, kind)
	var available := unlocked and fits and not deployed
	# A crystal-short ordinary card remains interactive to point back to the quiz.
	var shortage_prompt := not meter and not affordable and available and cooldown <= 0.0
	card.disabled = match_locked or (not _model.can_summon(side, kind) and not shortage_prompt)
	if meter:
		card.set_hero_ready(not card.disabled)
	var fraction := clampf(cooldown / maxf(duration, 0.01), 0, 1) if not deployed else 0.0
	card.sync_face(affordable, available and not match_locked, fraction)
	var pulse := clampf((_changed_age_until[side] - float(_model.match_time)) / EraArt.CELEBRATION_SECONDS, 0.0, 1.0)
	if not card.disabled and affordable and _model.reminder_left[side] > 0.0:
		pulse = maxf(pulse, 0.55 + 0.4 * sin(float(_model.match_time) * 4.0))
	card.set_attention(pulse)

	var status := _state_labels[slot]
	status.visible = fraction > 0.0 and not deployed
	if status.visible:
		status.text = str(ceili(cooldown - 0.000001))
	var marker := _block_markers[slot]
	marker.visible = not status.visible and (not unlocked or (meter != null and not hero_ready) or not fits or deployed)
	if marker.visible:
		marker.symbol = &"hero" if deployed else (&"population" if not fits else &"locked")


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
		_crystal_meters[side].reset_flash()
		clear_feedback(side)


func _place(parent: Control, child: Control, bounds: Rect2) -> void:
	child.position = bounds.position
	child.size = bounds.size
	child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(child)


func _glass_style(fill: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = Color("#c9d5e367")
	style.set_corner_radius_all(radius)
	style.set_border_width_all(1)
	return style


func _chip(parent: Control, bounds: Rect2, fill: Color) -> Panel:
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", _glass_style(fill, 7))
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
