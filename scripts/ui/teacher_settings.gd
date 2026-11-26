extends Control


const WARMUPS := [0, 15, 30, 45, 60]
const CUSTOM_ID := 121


func _ready() -> void:
	for label in ["初级", "中级", "高级"]:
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
	_fill_form(GameSettings.battle_rules, GameSettings.hints_enabled, GameSettings.voice_enabled)
	%Defaults.pressed.connect(_restore_defaults)
	%Save.pressed.connect(_save)
	%Cancel.pressed.connect(_back)
	InputRouter.back_requested.connect(_back)
	%Math.grab_focus()


func _fill_form(rules: GameSettings.Rules, hints: bool, voice: bool) -> void:
	var reward_index: int = %Income.get_item_index(rules.correct_answer_reward)
	if reward_index == -1:
		%Income.add_item("自定 · %d 点" % rules.correct_answer_reward, rules.correct_answer_reward)
		reward_index = %Income.item_count - 1
	%Income.select(reward_index)
	%Math.select(rules.math_level)
	%AI.select(rules.ai_level)
	%Stock.select(rules.initial_crystals)
	%Hints.button_pressed = hints
	%Voice.button_pressed = voice
	%Starwell.button_pressed = rules.spring_enabled
	%Evolution.button_pressed = rules.evolution_enabled
	%Defense.button_pressed = rules.castle_defense_enabled
	var seconds := clampi(roundi(rules.preparation_seconds), 0, 120)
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
	_fill_form(GameSettings.DEFAULT_RULES, true, false)


func _save() -> void:
	var seconds: int = %Preparation.get_selected_id()
	if seconds == CUSTOM_ID:
		%CustomSeconds.apply()
		seconds = int(%CustomSeconds.value)
	var changes := {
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
	}
	if GameSettings.save_settings(changes) == OK:
		_back()
	else:
		%Error.text = "设置暂时无法保存，请重试。"


func _back() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/mode_select.tscn")
