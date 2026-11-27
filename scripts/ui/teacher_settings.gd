extends Control


const WARMUPS := [0, 15, 30, 45, 60]
const CUSTOM_ID := 121
const Preset := GameSettings.Rules.AssistPreset
var _editing_preset := Preset.STANDARD
var _drafts: Dictionary = {}


func _ready() -> void:
	for label in ["小班", "中班", "大班"]:
		%Math.add_item(label)
	for label in ["简单", "普通", "困难"]:
		%AI.add_item(label)
	for n in 11:
		%Stock.add_item(str(n))
	var speed_names := ["慢速", "标准", "活跃", "激战"]
	for index in GameSettings.Rules.INCOME_OPTIONS.size():
		var reward: int = GameSettings.Rules.INCOME_OPTIONS[index]
		%Income.add_item("%s · %d 点" % [speed_names[index], reward], reward)
	for seconds in WARMUPS:
		%Preparation.add_item("%d 秒" % seconds, seconds)
	%Preparation.add_item("自定义", CUSTOM_ID)
	%Preparation.item_selected.connect(_preparation_selected)
	_editing_preset = Preset.PRESCHOOL if GameSettings.battle_rules.is_preschool() else Preset.STANDARD
	%Preschool.set_pressed_no_signal(_editing_preset == Preset.PRESCHOOL)
	%Preschool.toggled.connect(_switch_preset)
	_fill_form(GameSettings.profile_values(_editing_preset))
	%Defaults.pressed.connect(_restore_defaults)
	%Save.pressed.connect(_save)
	%Cancel.pressed.connect(_back)
	InputRouter.back_requested.connect(_back)
	%Math.grab_focus()


func _fill_form(values: Dictionary) -> void:
	var count: int = GameSettings.Rules.INCOME_OPTIONS.size()
	if %Income.item_count > count:
		%Income.remove_item(count)
	var reward_index: int = %Income.get_item_index(values.correct_answer_reward)
	if reward_index == -1:
		%Income.add_item("自定 · %d 点" % values.correct_answer_reward, values.correct_answer_reward)
		reward_index = %Income.item_count - 1
	%Income.select(reward_index)
	%Math.select(values.math_level)
	%AI.select(values.ai_level)
	%Stock.select(values.starting_crystals)
	%Hints.button_pressed = values.hints_enabled
	%Voice.button_pressed = values.voice_enabled
	%Starwell.button_pressed = values.spring_enabled
	%Evolution.button_pressed = values.evolution_enabled
	%Defense.button_pressed = values.castle_defense_enabled
	%AutoDefault.button_pressed = values.auto_summon_default
	%Guide.button_pressed = values.guide_enabled
	%TeachingStats.button_pressed = values.show_teaching_stats
	%WrongLock.value = values.first_error_lock_seconds
	%Reveal.value = values.answer_reveal_seconds
	var seconds: int = values.preparation_seconds
	%CustomSeconds.value = seconds
	%Preparation.select(%Preparation.get_item_index(seconds if WARMUPS.has(seconds) else CUSTOM_ID))
	_preparation_selected(%Preparation.selected)


func _preparation_selected(_index: int) -> void:
	%CustomSeconds.visible = %Preparation.get_selected_id() == CUSTOM_ID
	if %CustomSeconds.visible:
		%CustomSeconds.get_line_edit().grab_focus()
	else:
		%CustomSeconds.value = %Preparation.get_selected_id()


func _restore_defaults() -> void:
	_fill_form(GameSettings.default_profile_values(_editing_preset))


func _switch_preset(enabled: bool) -> void:
	_drafts[_editing_preset] = _form_values()
	_editing_preset = Preset.PRESCHOOL if enabled else Preset.STANDARD
	_fill_form(_drafts.get(_editing_preset, GameSettings.profile_values(_editing_preset)))


func _form_values() -> Dictionary:
	var seconds: int = %Preparation.get_selected_id()
	if seconds == CUSTOM_ID:
		%CustomSeconds.apply()
		seconds = int(%CustomSeconds.value)
	for field: SpinBox in [%WrongLock, %Reveal]:
		if field.get_line_edit().has_focus():
			field.apply()
	return {
		"preparation_seconds": seconds,
		"castle_defense_enabled": %Defense.button_pressed,
		"math_level": %Math.selected,
		"ai_level": %AI.selected,
		"starting_crystals": %Stock.selected,
		"correct_answer_reward": %Income.get_selected_id(),
		"hints_enabled": %Hints.button_pressed,
		"voice_enabled": %Voice.button_pressed,
		"spring_enabled": %Starwell.button_pressed,
		"evolution_enabled": %Evolution.button_pressed,
		"auto_summon_default": %AutoDefault.button_pressed,
		"guide_enabled": %Guide.button_pressed,
		"show_teaching_stats": %TeachingStats.button_pressed,
		"first_error_lock_seconds": %WrongLock.value,
		"answer_reveal_seconds": %Reveal.value,
	}


func _save(path: String = GameSettings.FILE) -> void:
	_drafts[_editing_preset] = _form_values()
	if GameSettings.save_profiles(_editing_preset, _drafts, path) == OK:
		_back()
	else:
		%Error.text = "设置暂时无法保存，请重试。"


func _back() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/mode_select.tscn")
