extends Control


var _start_at_rest: StyleBox


func _ready() -> void:
	_start_at_rest = %StartButton.get_theme_stylebox(&"normal")
	%StartButton.focus_entered.connect(_sync_start_focus)
	%StartButton.focus_exited.connect(_sync_start_focus)
	%StartButton.grab_focus()
	%StartButton.pressed.connect(_open_mode_select)
	%TeacherButton.pressed.connect(_open_teacher)
	%QuitButton.pressed.connect(AudioManager.request_quit)


func _sync_start_focus() -> void:
	var start: Button = %StartButton
	start.add_theme_stylebox_override(&"normal", start.get_theme_stylebox(&"hover") if start.has_focus() else _start_at_rest)


func _open_mode_select() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/mode_select.tscn")


func _open_teacher() -> void:
	get_tree().set_meta(&"settings_from_main", true)
	get_tree().change_scene_to_file("res://scenes/ui/teacher_settings.tscn")
