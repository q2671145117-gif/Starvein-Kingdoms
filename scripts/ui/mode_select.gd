extends Control


func _ready() -> void:
	%BattlefieldButton.grab_focus()
	%BattlefieldButton.pressed.connect(_open_battlefield)
	%BackButton.pressed.connect(_return_to_menu)
	InputRouter.back_requested.connect(_return_to_menu)


func _open_battlefield() -> void:
	get_tree().change_scene_to_file("res://scenes/battlefield/test_battlefield.tscn")


func _return_to_menu() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
