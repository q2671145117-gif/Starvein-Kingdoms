extends Control

const TerrainMap = preload("res://scripts/battlefield/terrain.gd")

@onready var terrain: TerrainMap = $Terrain


func _ready() -> void:
	%BackButton.grab_focus()
	%BackButton.pressed.connect(_return_to_modes)
	InputRouter.back_requested.connect(_return_to_modes)
	InputRouter.pointer_pressed.connect(_mark_position)
	InputRouter.pointer_moved.connect(_mark_position)


func _mark_position(_id: int, viewport_position: Vector2) -> void:
	var local_position := terrain.get_global_transform_with_canvas().affine_inverse() * viewport_position
	var point := local_position.clamp(Vector2.ZERO, terrain.size)
	terrain.set_marker(point / terrain.size)
	%Coordinates.text = "X  %04d     Y  %04d" % [roundi(point.x), roundi(point.y)]


func _return_to_modes() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/mode_select.tscn")
