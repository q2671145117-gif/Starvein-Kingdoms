extends Panel
## A permanent row in the command bar. The simulation owns the question and its reward.

signal answer_chosen(side: int, token: int, answer: int, ore_id: int)
signal read_requested(side: int, text: String)

@export_enum("Blue", "Red") var side := 0

const DESIGN_SIZE := Vector2(952, 128)
const FEEDBACK_RIGHT := 514.0
const HINT_FEEDBACK_RIGHT := 242.0
const INK := Color("#304054")
const MUTED := Color("#475769")
const TEAM_INK := [Color("#245e86"), Color("#944448")]
const TEAM_PAPER := [Color("#edf6fa"), Color("#fff0ea")]
const TEAM_EDGE := [Color("#a2c4d6"), Color("#deb4a9")]
const READER_SLOT := 3
const SUCCESS := Color("#286b49")
const COLLECTION_CAPTIONS := {
	&"outbound": "前往矿点",
	&"mining": "正在采矿",
	&"returning": "运回城堡",
}

class SpeakerMark extends Control:
	func _draw() -> void:
		var center := size * 0.5
		draw_set_transform(center, 0, Vector2.ONE * minf(size.x, size.y) / 64)
		var ink := Color("#375b71")
		draw_colored_polygon(PackedVector2Array([Vector2(-19,-6), Vector2(-10,-6), Vector2(0,-16),
			Vector2(0,16), Vector2(-10,6), Vector2(-19,6)]), ink)
		for radius in [9,16]:
			draw_arc(Vector2(1,0), radius, -0.9, 0.9, 20, ink, 3, true)


class HintDots extends Control:
	var groups: Array[int] = []

	func _draw() -> void:
		var colors := [Color("#42768b"), Color("#a16642"), Color("#697345")]
		for row in groups.size():
			for column in groups[row]:
				draw_circle(Vector2(6 + column * 8.5, 6 + row * 10), 3.2, colors[row], true, -1.0, true)

var _question: Dictionary
var _blocked := false
var _retrying := false
var _revealing := false
var _waiting_for_ore := false
var _collection_phase: StringName
var _lock_seconds := 0
var _show_hints := true
var _voice_available := true
var _prompt: Label
var _visual: Label
var _feedback: Label
var _collection_progress: ProgressBar
var _hint_dots: HintDots
var _reader: Button
var _choices: Array[Button] = []
var _confirmation: Tween
var _touch_attempts: Dictionary[int, Array] = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", _box(TEAM_PAPER[side], TEAM_EDGE[side], 14))
	var title := _label("TeamLabel", Rect2(14, 0, 155, 28), 19, TEAM_INK[side])
	title.text = "蓝方星晶问答" if side == 0 else "红方星晶问答"
	_prompt = _label("Prompt", Rect2(175, 0, 339, 29), 20, INK)
	_visual = _label("Visual", Rect2(62, 16, 460, 88), 64, INK)
	_visual.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback = _label("Feedback", Rect2(8, 98, FEEDBACK_RIGHT - 8, 30), 20, MUTED)
	_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_collection_progress = ProgressBar.new()
	_collection_progress.name = "CollectionProgress"
	_collection_progress.accessibility_name = "采集进度"
	_collection_progress.mouse_filter = MOUSE_FILTER_IGNORE
	_collection_progress.max_value = 1.0
	_collection_progress.step = 0.0
	_collection_progress.show_percentage = false
	_collection_progress.add_theme_stylebox_override("background", _box(TEAM_PAPER[side].darkened(0.1), TEAM_EDGE[side], 5))
	_collection_progress.add_theme_stylebox_override("fill", _box(TEAM_INK[side].lightened(0.28), TEAM_INK[side], 5))
	_collection_progress.hide()
	_place(_collection_progress, Rect2(136, 90, 312, 10))
	_hint_dots = HintDots.new()
	_hint_dots.name = "HintDots"
	_hint_dots.mouse_filter = MOUSE_FILTER_IGNORE
	_hint_dots.hide()
	_place(_hint_dots, Rect2(250, 98, 264, 30))
	_reader = _button("ReadButton", "听题", Rect2(2, 34, 60, 60), 22)
	_reader.pressed.connect(_read)
	for i in 3:
		var choice := _button("Choice%d" % i, "", Rect2(522 + 146 * i, 11, 136, 106), 64)
		choice.pressed.connect(_choose.bind(i))
		_choices.append(choice)


## Set once when a battle opens to make the listening control recognizable by its icon.
func configure_preschool(enabled: bool) -> void:
	if not enabled:
		return
	_reader.text = ""
	_reader.accessibility_name = "听题"
	var speaker := SpeakerMark.new()
	speaker.name = "SpeakerMark"
	speaker.mouse_filter = MOUSE_FILTER_IGNORE
	_reader.add_child(speaker)
	speaker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func shows_question(token: int) -> bool:
	return not _question.is_empty() and _question.token == token


func present(question: Dictionary, hints: bool, voice: bool, keep_reward := false) -> void:
	_cancel_touch_answers()
	_question = question
	_blocked = false
	_retrying = false
	_revealing = false
	_waiting_for_ore = false
	_collection_progress.hide()
	_lock_seconds = 0
	_show_hints = hints
	_voice_available = voice
	_reader.visible = voice
	_reader.disabled = not voice
	_reader.tooltip_text = ""
	_prompt.text = question.prompt
	_fit_line(_prompt, 20, 16)
	_visual.text = question.visual
	_fit_line(_visual, 64, 40)
	_hint_dots.hide()
	_reset_question_feedback(keep_reward)
	for i in _choices.size():
		var choice := _choices[i]
		choice.text = str(question.answers[i])
		choice.accessibility_name = "选择答案 " + choice.text
		choice.disabled = false
		choice.add_theme_color_override("font_disabled_color", MUTED)
		choice.add_theme_stylebox_override("disabled", _box(Color("#edeae4"), TEAM_EDGE[side], 14))
	if voice:
		_read()


func wait_for_ore(progress: float, phase: StringName, keep_reward := true) -> void:
	_collection_progress.value = clampf(progress, 0.0, 1.0)
	if not _waiting_for_ore or phase != _collection_phase:
		_collection_phase = phase
		_visual.text = COLLECTION_CAPTIONS.get(phase, "正在采集")
		_collection_progress.accessibility_name = _visual.text
		_fit_line(_visual, 46, 40)
	if _waiting_for_ore:
		if not keep_reward:
			_reset_question_feedback(false)
		return
	_cancel_touch_answers()
	_question = {}
	_waiting_for_ore = true
	_retrying = false
	_revealing = false
	_prompt.text = ""
	_collection_progress.show()
	_hint_dots.hide()
	_reader.hide()
	for choice in _choices:
		choice.text = ""
		choice.accessibility_name = "等待题目"
		choice.add_theme_stylebox_override("disabled", _box(Color("#edeae4"), TEAM_EDGE[side], 14))
	_reset_question_feedback(keep_reward)
	_update_lock(_blocked, 0.0)


func _reset_question_feedback(keep_reward: bool) -> void:
	_feedback.anchor_right = FEEDBACK_RIGHT / DESIGN_SIZE.x
	_feedback.accessibility_description = ""
	if keep_reward and _confirmation and _confirmation.is_valid():
		return
	_clear_confirmation()
	_set_feedback("", MUTED)


func wrong(remaining: float) -> void:
	_clear_confirmation()
	_cancel_touch_answers()
	_retrying = true
	if _show_hints:
		_hint_dots.groups.assign(_question.hint_groups)
		_hint_dots.show()
		_hint_dots.queue_redraw()
		_feedback.anchor_right = HINT_FEEDBACK_RIGHT / DESIGN_SIZE.x
		_feedback.accessibility_description = _question.hint
	_update_lock(_blocked, remaining)


func reveal_answer() -> void:
	_cancel_touch_answers()
	_retrying = false
	_revealing = true
	_hint_dots.hide()
	_feedback.anchor_right = FEEDBACK_RIGHT / DESIGN_SIZE.x
	_feedback.accessibility_description = ""
	_update_lock(_blocked, 0.0)
	var correct := _choices[_question.answers.find(_question.correct)]
	correct.add_theme_color_override("font_disabled_color", SUCCESS)
	correct.add_theme_stylebox_override("disabled", _box(Color("#d9efdf"), SUCCESS, 14))
	_set_feedback("答案是 %d，下题再试！" % _question.correct, MUTED)


## Display settlement only after the miner has actually reached the castle.
func reward(amount: int, hero_progress := 0, experience := 0, corrected := false) -> void:
	_clear_confirmation()
	var feedback := PackedStringArray(["部分提炼！" if corrected else "完美提炼！"])
	if amount > 0:
		feedback.append("星晶 +%d" % amount)
	if hero_progress > 0:
		feedback.append("英雄进度 +%d" % hero_progress)
	if experience > 0:
		feedback.append("经验 +%d" % experience)
	_set_feedback("  ".join(feedback), SUCCESS)
	_confirmation = create_tween()
	_confirmation.tween_interval(0.6)
	_confirmation.tween_property(_feedback, "modulate:a", 0.0, 0.25)
	_confirmation.tween_callback(func(): _set_feedback("", MUTED))


func _clear_confirmation() -> void:
	if _confirmation:
		_confirmation.kill()
		_confirmation = null
	_feedback.modulate.a = 1.0


func set_locked(blocked: bool, remaining: float) -> void:
	if _blocked != blocked:
		if blocked:
			_cancel_touch_answers()
		if _confirmation and _confirmation.is_valid():
			if blocked:
				_confirmation.pause()
			else:
				_confirmation.play()
		_update_lock(blocked, remaining)
	elif _lock_seconds != _shown_seconds(remaining):
		_update_lock(blocked, remaining)


func _update_lock(blocked: bool, remaining: float) -> void:
	_blocked = blocked
	_lock_seconds = _shown_seconds(remaining)
	for choice in _choices:
		choice.disabled = blocked or _waiting_for_ore or _revealing or _lock_seconds > 0
	_reader.disabled = blocked or _waiting_for_ore or _revealing or not _voice_available
	if _retrying:
		var message := "稍等 %d 秒" % _lock_seconds if _lock_seconds > 0 else "再试一次吧！"
		_set_feedback(message, TEAM_INK[side])


func _shown_seconds(remaining: float) -> int:
	return ceili(remaining - 0.000001)


func _cancel_touch_answers() -> void:
	for finger in _touch_attempts:
		_touch_attempts[finger] = []


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_touch_attempts.clear()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventMouseButton and event.device == InputEvent.DEVICE_ID_EMULATION:
		if _slot_at(event.position) != -1:
			get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenDrag and _touch_attempts.has(event.index):
		var attempt := _touch_attempts[event.index]
		if not attempt.is_empty() and _slot_at(event.position) != attempt[1]:
			_touch_attempts[event.index] = []
		get_viewport().set_input_as_handled()
		return
	if not event is InputEventScreenTouch:
		return
	var slot := _slot_at(event.position)
	if event.pressed and slot != -1 and not event.is_canceled():
		var button := _reader if slot == READER_SLOT else _choices[slot]
		_touch_attempts[event.index] = [] if button.disabled or _question.is_empty() else [_question.token, slot]
		get_viewport().set_input_as_handled()
	elif _touch_attempts.has(event.index):
		var attempt := _touch_attempts[event.index]
		_touch_attempts.erase(event.index)
		get_viewport().set_input_as_handled()
		if not _question.is_empty() and not event.is_canceled() and attempt == [_question.token, slot]:
			if slot == READER_SLOT:
				_read()
			else:
				_choose(slot)


func _slot_at(point: Vector2) -> int:
	if _reader.is_visible_in_tree():
		var local := _reader.get_global_transform_with_canvas().affine_inverse() * point
		if Rect2(Vector2.ZERO, _reader.size).has_point(local):
			return READER_SLOT
	for i in _choices.size():
		var choice := _choices[i]
		var local := choice.get_global_transform_with_canvas().affine_inverse() * point
		if Rect2(Vector2.ZERO, choice.size).has_point(local):
			return i
	return -1


func _choose(index: int) -> void:
	if not _blocked and not _revealing and _lock_seconds == 0 and not _question.is_empty():
		answer_chosen.emit(side, _question.token, int(_question.answers[index]), _question.get("ore_id", -1))


func _read() -> void:
	if not _blocked and not _revealing and _voice_available and not _question.is_empty():
		read_requested.emit(side, str(_question.speech))


func voice_unavailable() -> void:
	_voice_available = false
	_reader.disabled = true
	_reader.tooltip_text = "此设备暂无中文语音。"


func _set_feedback(value: String, ink: Color) -> void:
	_feedback.text = value
	_feedback.add_theme_color_override("font_color", ink)
	_fit_line(_feedback, 20, 18)


func _fit_line(label: Label, preferred: int, minimum: int) -> void:
	var font := label.get_theme_font("font")
	var width := (label.anchor_right - label.anchor_left) * DESIGN_SIZE.x - 4.0
	var font_size := preferred
	while font_size > minimum and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
		font_size -= 1
	label.add_theme_font_size_override("font_size", font_size)


func _place(child: Control, bounds: Rect2) -> void:
	add_child(child)
	_set_bounds(child, bounds)


func _set_bounds(child: Control, bounds: Rect2) -> void:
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
