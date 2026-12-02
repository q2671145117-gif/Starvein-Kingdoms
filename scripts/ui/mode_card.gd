extends Button

@export var caption: String
@export var badge: Texture2D

var _motion: Tween


func _ready() -> void:
	accessibility_name = caption
	$Face/Caption.text = caption
	$Face/Badge.texture = badge
	$Face.pivot_offset = size * 0.5
	resized.connect(func() -> void: $Face.pivot_offset = size * 0.5)
	for event in [focus_entered, focus_exited, mouse_entered, mouse_exited, button_down, button_up]:
		event.connect(_update_face)
	_update_face()


func set_detail(value: String) -> void:
	$Face/Detail.text = value
	accessibility_description = value


func _update_face() -> void:
	var highlighted := has_focus() or is_hovered()
	var factor := 1.035 if highlighted else 1.0
	if is_pressed():
		factor = 0.978
	if _motion:
		_motion.kill()
	_motion = create_tween()
	_motion.tween_property($Face, "scale", Vector2.ONE * factor, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	$Face/Rule.visible = highlighted
