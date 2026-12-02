extends Button

@export var caption: String
@export var illustration: Texture2D

@onready var _face: Control = $Face
@onready var _painting: TextureRect = $Face/Illustration
@onready var _seal: TextureRect = $SelectionSeal
@onready var _finish: ShaderMaterial = _painting.material

var _motion: Tween
var _selected := false
var _down := false
var _hit_mask: BitMap
var _paint_bounds := Rect2()


func _ready() -> void:
	accessibility_name = caption
	$Face/Caption.text = caption
	_painting.texture = illustration
	if illustration:
		var art := illustration.get_image()
		if art and not art.is_empty():
			_hit_mask = BitMap.new()
			_hit_mask.create_from_image_alpha(art, 0.12)
	disabled = _hit_mask == null
	resized.connect(_fit_card)
	_fit_card()
	focus_entered.connect(_update_face)
	focus_exited.connect(_update_face)
	mouse_entered.connect(_update_face)
	mouse_exited.connect(_update_face)
	button_down.connect(_set_pressure.bind(true))
	button_up.connect(_set_pressure.bind(false))
	_update_face(false)


func set_detail(value: String) -> void:
	$Face/Detail.text = value
	accessibility_description = value


func is_selected() -> bool:
	return _selected


func set_selected(active: bool, animate := true) -> void:
	_selected = active
	if is_node_ready():
		_update_face(animate)


func _fit_card() -> void:
	_face.pivot_offset = size * 0.5
	if not _hit_mask:
		return
	# Match TextureRect's aspect-centered drawing, independent of the visual tween.
	var art_size := illustration.get_size()
	var draw_size := art_size * minf(size.x / art_size.x, size.y / art_size.y)
	_paint_bounds = Rect2((size - draw_size) * 0.5, draw_size)


func _has_point(point: Vector2) -> bool:
	if not _paint_bounds.has_point(point):
		return false
	var uv := (point - _paint_bounds.position) / _paint_bounds.size
	return _hit_mask.get_bitv(Vector2i(uv * Vector2(_hit_mask.get_size())))


func _set_pressure(down: bool) -> void:
	_down = down
	_update_face()


func _update_face(animate := true) -> void:
	var attention := float(has_focus() or is_hovered())
	var lift := -11.0 if _selected else -4.0 * attention
	var scale_factor := 1.025 if _selected else 1.0 + 0.01 * attention
	if _down:
		lift = 3.0
		scale_factor = 0.97
	if _motion:
		_motion.kill()
	_motion = create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var duration := 0.07 if _down else 0.14
	_motion.tween_property(_face, "position:y", lift, duration)
	_motion.tween_property(_face, "scale", Vector2.ONE * scale_factor, duration)
	_motion.tween_property(_seal, "modulate:a", float(_selected), minf(duration, 0.10))
	_motion.tween_property(_finish, "shader_parameter/attention", attention, duration)
	_motion.tween_property(_finish, "shader_parameter/selected", float(_selected), duration)
	_motion.tween_property(_finish, "shader_parameter/pressure", float(_down), duration)
	if not animate:
		_motion.custom_step(duration + 0.01)
