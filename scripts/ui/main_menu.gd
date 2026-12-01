extends Control


func _ready() -> void:
	%StartButton.grab_focus()
	%StartButton.pressed.connect(_open_mode_select)
	%QuitButton.pressed.connect(AudioManager.request_quit)


func _open_mode_select() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/mode_select.tscn")
