extends Control
const Rules := preload("res://scripts/combat/battle_rules.gd")
const CURRENT := preload("res://assets/ui/crystal_current.gdshader")
const TRACK := preload("res://starvein-ui/stage4_hud/energy_track.png")
const FILL := preload("res://starvein-ui/stage4_hud/energy_fill.png")
const FRAME := preload("res://starvein-ui/stage4_hud/energy_frame.png")
const DIVISIONS := preload("res://starvein-ui/stage4_hud/energy_divisions.png")
const INNER := Rect2(38, 10, 1045, 48)
var capacity := Rules.CRYSTAL_LIMIT
var filled := 0
var number: Label
var _glass := ShaderMaterial.new()
var _motion: Tween
var _gain_start := 0
var _shine := 0.0:
	set(value):
		_shine = value
		_glass.set_shader_parameter(&"gain_light", value)


func _init() -> void:
	_glass.shader = CURRENT
	_glass.set_shader_parameter(&"gemstone", FILL)
	_glass.set_shader_parameter(&"bezel", FRAME)
	_glass.set_shader_parameter(&"grille", DIVISIONS)
	var native := FILL.get_size()
	_glass.set_shader_parameter(&"glass_uv", Vector4(
			INNER.position.x / native.x, INNER.position.y / native.y,
			INNER.size.x / native.x, INNER.size.y / native.y))
	_glass.set_shader_parameter(&"capacity", float(capacity))
	material = _glass


func sync(amount: int, animate_gain: bool) -> void:
	_gain_start = filled
	filled = clampi(amount, 0, capacity)
	_glass.set_shader_parameter(&"balance", float(filled))
	_glass.set_shader_parameter(&"gain_start", float(_gain_start))
	number.text = "%d/%d" % [filled, capacity]
	accessibility_description = number.text
	reset_flash()
	if animate_gain and filled > _gain_start:
		_shine = 1.0
		_motion = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_motion.tween_property(self, "_shine", 0.0, 0.42)


func reset_flash() -> void:
	if _motion:
		_motion.kill()
		_motion = null
	_shine = 0.0


func segment_center(index: int) -> Vector2:
	var px := INNER.position.x + INNER.size.x * (clampi(index, 0, capacity - 1) + 0.5) / capacity
	return Vector2(px, INNER.get_center().y) * size / FILL.get_size()


func _draw() -> void:
	draw_texture_rect(TRACK, Rect2(Vector2.ZERO, size), false)
