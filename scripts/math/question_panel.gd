extends Control
## One kingdom's question card. The battle controller owns answers, rewards and TTS.

signal answer_chosen(side: int, token: int, answer: int)
signal closed(side: int)
signal read_requested(side: int, text: String)

const DESIGN_SIZE := Vector2(860, 455)
const INK := Color("#354453")
const PAPER := Color("#fffaf0")
const TEAM_INK := [Color("#276b90"), Color("#a24550")]
const TEAM_WASH := [Color("#dfedf3"), Color("#f8e4df")]
const PURPLE := Color("#6a4b96")
const SUCCESS := Color("#286b49")

class Crystal extends Node2D:
	func _draw() -> void:
		var edges := PackedVector2Array([Vector2(0,-18), Vector2(14,0), Vector2(0,18), Vector2(-14,0)])
		draw_colored_polygon(edges, Color("#aa8bdc"))
		draw_colored_polygon(PackedVector2Array([edges[0], edges[3], Vector2.ZERO]), Color("#e5dbfa"))
		draw_colored_polygon(PackedVector2Array([edges[1], edges[2], Vector2.ZERO]), Color("#7954af"))
		edges.append(edges[0])
		draw_polyline(edges, Color("#614884"), 2.3, true)


var _side := 0
var _token := -1
var _question: Dictionary
var _open := false
var _awaiting := false
var _rewarded := false
var _selected := -1
var _show_hints := false
var _header: Label
var _prompt: Label
var _visual: Label
var _feedback: Label
var _reader: Button
var _choices: Array[Button] = []
var _gem: Crystal
var _flight: Tween
var _frame_style: StyleBoxFlat


func _ready() -> void:
	if _choices.is_empty():
		_build()
	if not _open:
		hide()


func present(side: int, token: int, question: Dictionary, hints: bool, voice: bool) -> void:
	if _choices.is_empty():
		_build()
	dismiss()
	_side = side
	_token = token
	_question = question
	_show_hints = hints
	_open = true
	_header.text = "蓝方星晶问答" if side == 0 else "红方星晶问答"
	_header.add_theme_color_override("font_color", TEAM_INK[side])
	_frame_style.border_color = TEAM_INK[side]
	_prompt.text = str(question.prompt)
	_visual.text = str(question.visual)
	_fit_line(_visual, 38, 18)
	_feedback.text = str(question.hint) if hints else ""
	_feedback.add_theme_color_override("font_color", INK)
	_fit_line(_feedback, 25, 18)
	_reader.visible = voice
	_reader.disabled = not voice
	for i in _choices.size():
		var card := _choices[i]
		card.text = str(question.answers[i])
		card.accessibility_name = "选择答案 " + card.text
		card.disabled = false
		card.add_theme_color_override("font_disabled_color", INK)
		card.add_theme_stylebox_override("disabled", _box(Color("#efece5"), Color("#c5bbaa"), 17))
	show()
	queue_redraw()
	if voice:
		_read()


func wrong() -> void:
	if not _open or _rewarded:
		return
	_awaiting = false
	var words := "再试一次吧！"
	if _show_hints and not str(_question.hint).is_empty():
		words += " " + str(_question.hint)
	_feedback.text = words
	_feedback.add_theme_color_override("font_color", PURPLE)
	_fit_line(_feedback, 25, 18)


func reward() -> void:
	if not _open or _rewarded:
		return
	_rewarded = true
	_awaiting = false
	for card in _choices:
		card.disabled = true
	var found := _selected
	if found < 0:
		found = _question.answers.find(_question.correct)
	if found >= 0:
		_choices[found].add_theme_stylebox_override("disabled", _box(Color("#d7efd8"), SUCCESS, 17))
		_choices[found].add_theme_color_override("font_disabled_color", SUCCESS)
	_feedback.text = "答对啦！星晶 +1"
	_feedback.add_theme_color_override("font_color", SUCCESS)
	_fit_line(_feedback, 27, 18)
	_gem.show()
	var start := _choices[maxi(found, 0)].get_rect().get_center() + Vector2(42, -10)
	# Land at the crystal track on the local team's bench below the card.
	var target := Vector2(size.x * (0.60 if _side == 0 else 0.65), size.y + 53.0)
	_move_crystal(0.0, start, target)
	_flight = create_tween()
	_flight.tween_interval(0.23)
	_flight.tween_method(_move_crystal.bind(start, target), 0.0, 1.0, 0.72)
	_flight.tween_callback(_finish.bind(_token))


func dismiss() -> void:
	if _flight != null:
		_flight.kill()
		_flight = null
	_open = false
	_rewarded = false
	_awaiting = false
	_selected = -1
	_token = -1
	_question = {}
	if _gem:
		_gem.hide()
	hide()


func _finish(expected_token: int) -> void:
	if not _open or _token != expected_token:
		return
	var side := _side
	dismiss()
	closed.emit(side)


func _choose(index: int) -> void:
	if not _open or _rewarded or _awaiting:
		return
	_selected = index
	_awaiting = true
	answer_chosen.emit(_side, _token, int(_question.answers[index]))


func voice_unavailable() -> void:
	_reader.disabled = true
	_feedback.text = "此设备暂无中文语音。"
	_fit_line(_feedback, 25, 18)


func _read() -> void:
	if _open and _reader.visible:
		read_requested.emit(_side, str(_question.speech))


func _move_crystal(progress: float, start: Vector2, target: Vector2) -> void:
	_gem.position = start.lerp(target, progress) - Vector2(0, 78.0 * sin(PI * progress))
	_gem.scale = Vector2.ONE * lerpf(1.15, 0.67, progress)


func _build() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	if size == Vector2.ZERO:
		size = DESIGN_SIZE
	_frame_style = _box(PAPER, TEAM_INK[_side], 23)
	_frame_style.shadow_color = Color("#31394b49")
	_frame_style.shadow_size = 5
	_frame_style.shadow_offset = Vector2(0, 4)
	_header = _label("TeamLabel", Rect2(36, 15, 458, 52), 31, INK)
	_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_reader = _button("ReadButton", "听题", Rect2(560, 18, 132, 54), 25)
	_reader.pressed.connect(_read)
	var close_button := _button("CloseButton", "关闭", Rect2(709, 18, 123, 54), 25)
	close_button.pressed.connect(func(): _finish(_token))
	_prompt = _label("Prompt", Rect2(23, 84, 814, 84), 32, INK)
	_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_visual = _label("Visual", Rect2(30, 173, 800, 72), 38, PURPLE)
	_feedback = _label("Feedback", Rect2(24, 251, 812, 60), 25, INK)
	for index in 3:
		var card := _button("Choice%d" % index, "", Rect2(28 + index * 272, 322, 258, 104), 51)
		card.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		card.pressed.connect(_choose.bind(index))
		_choices.append(card)
	_gem = Crystal.new()
	_gem.name = "RewardCrystal"
	add_child(_gem)
	_gem.hide()


func _draw() -> void:
	if not _frame_style:
		return
	draw_style_box(_frame_style, Rect2(Vector2.ZERO, size))
	var area := Rect2(Vector2(24, 170) * size / DESIGN_SIZE, Vector2(812, 78) * size / DESIGN_SIZE)
	draw_style_box(_box(TEAM_WASH[_side], TEAM_WASH[_side], 14), area)
	draw_line(Vector2(24, 80) * size / DESIGN_SIZE, Vector2(836, 80) * size / DESIGN_SIZE, Color("#d4c9ae"), 1.5)


func _place(control: Control, bounds: Rect2) -> void:
	add_child(control)
	control.anchor_left = bounds.position.x / DESIGN_SIZE.x
	control.anchor_top = bounds.position.y / DESIGN_SIZE.y
	control.anchor_right = bounds.end.x / DESIGN_SIZE.x
	control.anchor_bottom = bounds.end.y / DESIGN_SIZE.y
	control.offset_left = 0
	control.offset_top = 0
	control.offset_right = 0
	control.offset_bottom = 0


func _label(id: String, bounds: Rect2, font_size: int, ink: Color) -> Label:
	var label := Label.new()
	label.name = id
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", ink)
	label.add_theme_font_size_override("font_size", font_size)
	_place(label, bounds)
	return label


func _box(fill: Color, border: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(2)
	box.set_corner_radius_all(radius)
	return box


func _button(id: String, caption: String, bounds: Rect2, font_size: int) -> Button:
	var button := Button.new()
	button.name = id
	button.text = caption
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", font_size)
	for state in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(state, INK)
	button.add_theme_stylebox_override("normal", _box(Color("#fffdf6"), Color("#b6a683"), 17))
	button.add_theme_stylebox_override("hover", _box(Color("#fff0c2"), Color("#99804c"), 17))
	button.add_theme_stylebox_override("pressed", _box(Color("#f5dda3"), Color("#99804c"), 17))
	_place(button, bounds)
	return button


func _fit_line(label: Label, preferred: int, minimum: int) -> void:
	var font := label.get_theme_font("font")
	var font_size := preferred
	var width := maxf(1.0, (label.anchor_right - label.anchor_left) * size.x - 12.0)
	while font_size > minimum and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
		font_size -= 1
	label.add_theme_font_size_override("font_size", font_size)
