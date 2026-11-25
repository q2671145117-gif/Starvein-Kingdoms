extends Control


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
	var reward_index: int = %Income.get_item_index(GameSettings.correct_answer_reward)
	if reward_index == -1:
		%Income.add_item("自定 · %d 点" % GameSettings.correct_answer_reward, GameSettings.correct_answer_reward)
		reward_index = %Income.item_count - 1
	%Income.select(reward_index)
	%Math.select(GameSettings.math_level)
	%AI.select(GameSettings.ai_level)
	%Stock.select(GameSettings.starting_crystals)
	%Hints.button_pressed = GameSettings.hints_enabled
	%Voice.button_pressed = GameSettings.voice_enabled
	%Starwell.button_pressed = GameSettings.spring_enabled
	%Evolution.button_pressed = GameSettings.evolution_enabled
	%Save.pressed.connect(_save)
	%Cancel.pressed.connect(_back)
	InputRouter.back_requested.connect(_back)
	%Math.grab_focus()


func _save() -> void:
	var changes := {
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
