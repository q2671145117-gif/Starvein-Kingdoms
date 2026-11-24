extends Node

## Positions are in viewport coordinates. Mouse input uses -1, touch uses its finger index.
signal pointer_pressed(id: int, position: Vector2)
signal pointer_moved(id: int, position: Vector2)
signal pointer_released(id: int, position: Vector2)
signal pointer_canceled(id: int)
signal back_requested

const MOUSE_POINTER := -1
var _active_pointers: Dictionary[int, Vector2] = {}


func _ready() -> void:
	get_tree().scene_changed.connect(_cancel_all_pointers)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"game_back"):
		get_viewport().set_input_as_handled()
		back_requested.emit()
		return

	if event.device == InputEvent.DEVICE_ID_EMULATION or not event.is_pressed():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_begin_pointer(MOUSE_POINTER, event.position)
	elif event is InputEventScreenTouch:
		_begin_pointer(event.index, event.position)


func _input(event: InputEvent) -> void:
	# Only track gestures that began outside the GUI. Their releases may arrive over a button.
	if _active_pointers.is_empty() or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseMotion:
		_move_pointer(MOUSE_POINTER, event.position)
	elif event is InputEventScreenDrag:
		_move_pointer(event.index, event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_finish_pointer(MOUSE_POINTER, event.position, event)
	elif event is InputEventScreenTouch:
		_finish_pointer(event.index, event.position, event)


func _begin_pointer(id: int, position: Vector2) -> void:
	if not _active_pointers.has(id):
		_active_pointers[id] = position
		pointer_pressed.emit(id, position)


func _move_pointer(id: int, position: Vector2) -> void:
	if _active_pointers.has(id):
		_active_pointers[id] = position
		pointer_moved.emit(id, position)


func _finish_pointer(id: int, position: Vector2, event: InputEvent) -> void:
	if event.is_pressed() or not _active_pointers.erase(id):
		return
	if event.is_canceled():
		pointer_canceled.emit(id)
	else:
		pointer_released.emit(id, position)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_cancel_all_pointers()


func _cancel_all_pointers() -> void:
	var ids := _active_pointers.keys()
	_active_pointers.clear()
	for id in ids:
		pointer_canceled.emit(id)
