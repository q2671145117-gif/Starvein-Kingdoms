extends Control


func _ready() -> void:
	%PlayButton.grab_focus()
	%PlayButton.pressed.connect(_open_match)
	%BattlefieldButton.pressed.connect(_open_battlefield)
	%BackButton.pressed.connect(_return_to_menu)
	InputRouter.back_requested.connect(_return_to_menu)


func _open_match() -> void:
	get_tree().change_scene_to_file("res://scenes/combat/kingdom_battle.tscn")


func _open_battlefield() -> void:
	get_tree().change_scene_to_file("res://scenes/battlefield/test_battlefield.tscn")


func _return_to_menu() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
