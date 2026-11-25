extends Panel
## A permanent row in the command bar. The simulation owns the question and its reward.

signal answer_chosen(side: int, token: int, answer: int)
signal next_requested(side: int)
signal read_requested(side: int, text: String)

@export_enum("Blue", "Red") var side := 0

const DESIGN_SIZE := Vector2(936, 155)
const INK := Color("#304054")
const MUTED := Color("#475769")
const TEAM_INK := [Color("#245e86"), Color("#944448")]
const TEAM_PAPER := [Color("#edf6fa"), Color("#fff0ea")]
const TEAM_EDGE := [Color("#a2c4d6"), Color("#deb4a9")]
const SUCCESS := Color("#286b49")

var _question: Dictionary
var _locked := false
var _rewarded := false
var _show_hints := true
var _voice_available := true
var _prompt: Label
var _visual: Label
var _feedback: Label
var _reader: Button
var _choices: Array[Button] = []
var _confirmation: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", _box(TEAM_PAPER[side], TEAM_EDGE[side], 14))
	var title := _label("TeamLabel", Rect2(16, 1, 155, 39), 24, TEAM_INK[side])
	title.text = "蓝方星晶问答" if side == 0 else "红方星晶问答"
	_prompt = _label("Prompt", Rect2(180, 1, 607, 39), 26, INK)
	_visual = _label("Visual", Rect2(16, 32, 460, 90), 64, INK)
	_visual.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback = _label("Feedback", Rect2(12, 116, 468, 36), 22, MUTED)
	_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reader = _button("ReadButton", "听题", Rect2(826, 3, 94, 38), 22)
	_reader.pressed.connect(_read)
	for i in 3:
		var choice := _button("Choice%d" % i, "", Rect2(484 + 150 * i, 42, 136, 106), 64)
		choice.pressed.connect(_choose.bind(i))
		_choices.append(choice)


func present(question: Dictionary, hints: bool, voice: bool) -> void:
	if _confirmation:
		_confirmation.kill()
		_confirmation = null
	_question = question
	_locked = false
	_rewarded = false
	_show_hints = hints
	_voice_available = voice
	_reader.visible = voice
	_reader.disabled = not voice
	_reader.tooltip_text = ""
	_prompt.text = question.prompt
	_visual.text = question.visual
	_fit_line(_visual, 64, 40)
	_set_feedback(question.hint if hints else "", MUTED)
	_feedback.modulate.a = 1.0
	for i in _choices.size():
		var choice := _choices[i]
		choice.text = str(question.answers[i])
		choice.accessibility_name = "选择答案 " + choice.text
		choice.disabled = false
		choice.add_theme_color_override("font_disabled_color", MUTED)
		choice.add_theme_stylebox_override("disabled", _box(Color("#edeae4"), TEAM_EDGE[side], 14))
	if voice:
		_read()


func wrong() -> void:
	var hint := "再试一次吧！"
	if _show_hints:
		hint += " " + str(_question.hint)
	_set_feedback(hint, TEAM_INK[side])


func reward() -> void:
	if _rewarded:
		return
	_rewarded = true
	for choice in _choices:
		choice.disabled = true
	var correct := _choices[_question.answers.find(_question.correct)]
	correct.add_theme_stylebox_override("disabled", _box(Color("#d5eedc"), SUCCESS, 14))
	correct.add_theme_color_override("font_disabled_color", SUCCESS)
	_reader.disabled = true
	_set_feedback("答对啦！星晶 +1", SUCCESS)
	_confirmation = create_tween()
	_confirmation.tween_property(_feedback, "modulate:a", 1.0, 0.15).from(0.55)
	_confirmation.tween_interval(0.5)
	_confirmation.tween_callback(func(): next_requested.emit(side))


func set_locked(locked: bool) -> void:
	if _locked == locked:
		return
	_locked = locked
	for choice in _choices:
		choice.disabled = locked or _rewarded
	_reader.disabled = locked or _rewarded or not _voice_available
	if _confirmation:
		if locked:
			_confirmation.pause()
		else:
			_confirmation.play()


func _choose(index: int) -> void:
	if not _locked and not _rewarded and not _question.is_empty():
		answer_chosen.emit(side, _question.token, int(_question.answers[index]))


func _read() -> void:
	if not _locked and not _rewarded and _voice_available:
		read_requested.emit(side, str(_question.speech))


func voice_unavailable() -> void:
	_voice_available = false
	_reader.disabled = true
	_reader.tooltip_text = "此设备暂无中文语音。"


func _set_feedback(value: String, ink: Color) -> void:
	_feedback.text = value
	_feedback.add_theme_color_override("font_color", ink)
	_fit_line(_feedback, 22, 18)


func _fit_line(label: Label, preferred: int, minimum: int) -> void:
	var font := label.get_theme_font("font")
	var width := (label.anchor_right - label.anchor_left) * DESIGN_SIZE.x - 4.0
	var font_size := preferred
	while font_size > minimum and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
		font_size -= 1
	label.add_theme_font_size_override("font_size", font_size)


func _place(child: Control, bounds: Rect2) -> void:
	add_child(child)
	child.anchor_left = bounds.position.x / DESIGN_SIZE.x
	child.anchor_top = bounds.position.y / DESIGN_SIZE.y
	child.anchor_right = bounds.end.x / DESIGN_SIZE.x
	child.anchor_bottom = bounds.end.y / DESIGN_SIZE.y
	child.offset_left = 0
	child.offset_top = 0
	child.offset_right = 0
	child.offset_bottom = 0


func _label(id: String, bounds: Rect2, font_size: int, ink: Color) -> Label:
	var label := Label.new()
	label.name = id
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.add_theme_color_override("font_color", ink)
	label.add_theme_font_size_override("font_size", font_size)
	_place(label, bounds)
	return label


func _box(fill: Color, edge: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(2)
	box.set_corner_radius_all(radius)
	return box


func _button(id: String, value: String, bounds: Rect2, font_size: int) -> Button:
	var button := Button.new()
	button.name = id
	button.text = value
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", font_size)
	for state in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(state, INK)
	var normal := _box(Color("#fffefa"), TEAM_EDGE[side], 14)
	normal.border_width_bottom = 5
	var pressed := _box(TEAM_EDGE[side].lightened(0.3), TEAM_INK[side], 14)
	pressed.content_margin_top = 8
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", _box(Color("#fff5d6"), TEAM_INK[side], 14))
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("hover_pressed", pressed)
	_place(button, bounds)
	return button
