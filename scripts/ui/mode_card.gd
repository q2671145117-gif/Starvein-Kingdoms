extends Button

@export var caption: String
@export var illustration: Texture2D

@onready var _face: Control = $Face
@onready var _painting: TextureRect = $Face/Illustration

var _motion: Tween
var _pointer_down := false


func _ready() -> void:
	accessibility_name = caption
	$Face/Caption.text = caption
	_painting.texture = illustration
	_set_pivot()
	resized.connect(_set_pivot)
	focus_entered.connect(_update_face)
	focus_exited.connect(_update_face)
	mouse_entered.connect(grab_focus)
	button_down.connect(_set_pressure.bind(true))
	button_up.connect(_set_pressure.bind(false))
	_update_face()


func set_detail(value: String) -> void:
	$Face/Detail.text = value
	accessibility_description = value


func _set_pivot() -> void:
	_face.pivot_offset = size * 0.5


func _set_pressure(value: bool) -> void:
	_pointer_down = value
	_update_face()


func _update_face() -> void:
	# Only the painting moves. The hit target stays in its original screen rect.
	var selected := has_focus()
	var lift := -7.0 if selected else 0.0
	var scale_factor := 1.012 if selected else 1.0
	if _pointer_down:
		lift = 3.0
		scale_factor = 0.978
	if _motion:
		_motion.kill()
	_motion = create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var duration := 0.06 if _pointer_down else 0.15
	_motion.tween_property(_face, "position:y", lift, duration)
	_motion.tween_property(_face, "scale", Vector2.ONE * scale_factor, duration)
	_motion.tween_property(_painting.material, "shader_parameter/selected", float(selected), duration)
	_motion.tween_property(_painting.material, "shader_parameter/pressure", float(_pointer_down), duration)
