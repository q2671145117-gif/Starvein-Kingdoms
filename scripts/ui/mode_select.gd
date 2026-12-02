extends Control

const SELECTION_HOLD_SECONDS := 0.12
const MATCH := "res://scenes/combat/kingdom_battle.tscn"

var _leaving := false


func _ready() -> void:
	var classroom: String = ["小班", "中班", "大班"][GameSettings.math_level]
	var difficulty: String = ["简单", "普通", "困难"][GameSettings.ai_level]
	%PlayButton.set_detail("%s · %s难度" % [classroom, difficulty])
	%DuelButton.set_detail("%s · 同屏对战" % classroom)
	_mark_mode(GameSettings.solo, false)
	var initial: Button = %PlayButton if GameSettings.solo else %DuelButton
	initial.grab_focus()
	%PlayButton.pressed.connect(_open_match.bind(true))
	%DuelButton.pressed.connect(_open_match.bind(false))
	%TeacherButton.pressed.connect(_open_teacher)
	%BackButton.pressed.connect(_return_to_menu)
	InputRouter.back_requested.connect(_return_to_menu)


func _mark_mode(solo: bool, animate: bool) -> void:
	%PlayButton.set_selected(solo, animate)
	%DuelButton.set_selected(not solo, animate)


func _open_match(solo: bool) -> void:
	if _leaving:
		return
	_leaving = true
	_mark_mode(solo, true)
	GameSettings.solo = solo
	# A single tap commits. Keep the selection visible briefly before loading the match.
	var confirmation := create_tween()
	confirmation.tween_interval(SELECTION_HOLD_SECONDS)
	confirmation.tween_callback(get_tree().change_scene_to_file.bind(MATCH))


func _open_teacher() -> void:
	if _leaving:
		return
	_leaving = true
	if get_tree().has_meta(&"settings_from_main"):
		get_tree().remove_meta(&"settings_from_main")
	get_tree().change_scene_to_file("res://scenes/ui/teacher_settings.tscn")


func _return_to_menu() -> void:
	if _leaving:
		return
	_leaving = true
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")


func _unhandled_key_input(event: InputEvent) -> void:
	# The existing input diagnostic stays accessible to maintenance staff on a keyboard.
	if not _leaving and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		get_viewport().set_input_as_handled()
		_leaving = true
		get_tree().change_scene_to_file("res://scenes/battlefield/test_battlefield.tscn")
