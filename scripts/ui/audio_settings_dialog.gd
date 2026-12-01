extends Control
## Keeps live volume edits separate from the teacher page's saved settings.

signal accepted(preferences: Dictionary)
signal dismissed

const LABELS := {
	&"Master": "总音量", &"BGM": "背景音乐", &"Combat": "战斗音效", &"UI": "界面音效", &"Voice": "语音反馈",
}
var _original: Dictionary
var _draft: Dictionary
var _sliders: Dictionary[StringName, HSlider] = {}
var _mutes: Dictionary[StringName, Button] = {}
var _amounts: Dictionary[StringName, Label] = {}


func _ready() -> void:
	for bus: StringName in LABELS:
		var title: String = LABELS[bus]
		var label := Label.new()
		label.text = title
		%AudioRows.add_child(label)

		var slider := HSlider.new()
		slider.name = String(bus) + "Volume"
		slider.accessibility_name = title
		slider.custom_minimum_size = Vector2(340, 68)
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.step = 1.0
		slider.value_changed.connect(_volume_changed.bind(bus))
		_sliders[bus] = slider
		%AudioRows.add_child(slider)

		var amount := Label.new()
		amount.custom_minimum_size.x = 88
		amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_amounts[bus] = amount
		%AudioRows.add_child(amount)

		var mute := Button.new()
		mute.name = String(bus) + "Mute"
		mute.toggle_mode = true
		mute.accessibility_name = title + "静音"
		mute.custom_minimum_size = Vector2(150, 68)
		mute.toggled.connect(_mute_changed.bind(bus))
		_mutes[bus] = mute
		%AudioRows.add_child(mute)
	%AudioDone.pressed.connect(_accept)
	%AudioCancel.pressed.connect(cancel)


func open(preferences: Dictionary) -> void:
	_original = preferences.duplicate(true)
	_draft = preferences.duplicate(true)
	for bus: StringName in LABELS:
		var percent := roundi(100 * float(_draft.volumes[bus]))
		_sliders[bus].set_value_no_signal(percent)
		_show_mute(bus, _draft.mutes[bus])
		_amounts[bus].text = "%d%%" % percent
	show()
	_sliders[&"Master"].grab_focus()


func cancel() -> void:
	GameSettings.preview_audio_preferences(_original)
	hide()
	dismissed.emit()


func _accept() -> void:
	hide()
	accepted.emit(_draft.duplicate(true))
	dismissed.emit()


func _volume_changed(value: float, bus: StringName) -> void:
	_draft.volumes[bus] = value / 100.0
	_amounts[bus].text = "%d%%" % roundi(value)
	GameSettings.preview_audio_preferences(_draft)


func _mute_changed(muted: bool, bus: StringName) -> void:
	_draft.mutes[bus] = muted
	_show_mute(bus, muted)
	GameSettings.preview_audio_preferences(_draft)


func _show_mute(bus: StringName, muted: bool) -> void:
	var button := _mutes[bus]
	button.set_pressed_no_signal(muted)
	button.text = "已静音" if muted else "静音"
	button.theme_type_variation = &"Primary" if muted else &""
