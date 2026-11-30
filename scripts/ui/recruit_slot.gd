extends Button
## The glass, artwork and hit shape use the same slant. Text remains upright.
const SHADER := preload("res://assets/ui/recruit_slot.gdshader")
const SLANT := 30.0

var _plate := ColorRect.new()
var _glass := ShaderMaterial.new()
var _flash: Tween
var _face := Vector3(-1, -1, -1)
var _attention := 0.0
var _hero_ready := false


func _ready() -> void:
	_glass.shader = SHADER
	_glass.set_shader_parameter("slant", SLANT)
	resized.connect(_update_size)
	_update_size()
	_plate.material = _glass
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_plate)
	move_child(_plate, 0)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	mouse_entered.connect(_feedback.bind(0.3))
	mouse_exited.connect(_feedback.bind(0.0))
	focus_entered.connect(_feedback.bind(0.3))
	focus_exited.connect(_feedback.bind(0.0))
	pressed.connect(_pulse.bind(1.0, 0.98))


func _update_size() -> void:
	_glass.set_shader_parameter("card_size", size)
	_plate.pivot_offset = size * 0.5


func configure(team: Color, hero: bool, texture: Texture2D, focus_point: Vector2, zoom: float) -> void:
	_glass.set_shader_parameter("team_color", team)
	_glass.set_shader_parameter("hero", hero)
	_glass.set_shader_parameter("has_art", texture != null)
	if texture:
		_glass.set_shader_parameter("illustration", texture)
		_glass.set_shader_parameter("art_size", texture.get_size())
		_glass.set_shader_parameter("focus", focus_point)
		_glass.set_shader_parameter("magnification", zoom)


func sync_face(affordable: bool, available: bool, remaining: float) -> void:
	var state := Vector3(float(affordable), float(available), remaining)
	if state == _face:
		return
	_glass.set_shader_parameter("waiting", not affordable)
	_glass.set_shader_parameter("locked", not available)
	_glass.set_shader_parameter("cooldown", remaining)
	if _face.z > 0.0 and remaining == 0.0 and affordable and available:
		_pulse(0.78, 1.0)
	_face = state


func set_attention(amount: float) -> void:
	if _attention != amount:
		_attention = amount
		_glass.set_shader_parameter("attention", amount)


func set_hero_ready(ready: bool) -> void:
	if _hero_ready != ready:
		_hero_ready = ready
		_glass.set_shader_parameter("hero_charged", ready)


func _has_point(point: Vector2) -> bool:
	if not Rect2(Vector2.ZERO, size).has_point(point):
		return false
	var left := SLANT * (1.0 - point.y / size.y)
	return point.x >= left and point.x < size.x - SLANT + left


func _feedback(power: float) -> void:
	if _flash and _flash.is_running():
		return
	_glass.set_shader_parameter("edge_feedback", power)


func _pulse(power: float, scale_from: float) -> void:
	if _flash:
		_flash.kill()
	_glass.set_shader_parameter("edge_feedback", power)
	_plate.scale = Vector2.ONE * scale_from
	_flash = create_tween().set_parallel(true)
	_flash.tween_method(func(value: float): _glass.set_shader_parameter("edge_feedback", value),
			power, 0.3 if is_hovered() or has_focus() else 0.0, 0.30)
	_flash.tween_property(_plate, "scale", Vector2.ONE, 0.21).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
