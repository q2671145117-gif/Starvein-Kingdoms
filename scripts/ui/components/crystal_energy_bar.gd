extends Control
const Rules := preload("res://scripts/combat/battle_rules.gd")
const Gauge := preload("res://scripts/ui/components/formal_gauge.gd")
const TRACK := preload("res://starvein-ui/stage4_hud/energy_track.png")
const FILL := preload("res://starvein-ui/stage4_hud/energy_fill.png")
const FRAME := preload("res://starvein-ui/stage4_hud/energy_frame.png")
const DIVISIONS := preload("res://starvein-ui/stage4_hud/energy_divisions.png")
const INNER := Rect2(38, 10, 1045, 48)
var capacity := Rules.CRYSTAL_LIMIT
var filled := 0
var number: Label
var _motion: Tween
var _gain_start := 0
var _shine := 0.0:
	set(value):
		_shine = value
		queue_redraw()


func sync(amount: int, animate_gain: bool) -> void:
	_gain_start = filled
	filled = clampi(amount, 0, capacity)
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
	var bounds := Rect2(Vector2.ZERO, size)
	Gauge.draw_meter(self, bounds, TRACK, FILL, FRAME, INNER, float(filled) / capacity, DIVISIONS)
	if _shine > 0.0:
		var pitch := INNER.size.x / capacity
		var source := Rect2(INNER.position + Vector2(pitch * _gain_start, 0), Vector2(pitch * (filled - _gain_start), INNER.size.y))
		var scale_factor := size / FILL.get_size()
		draw_texture_rect_region(FILL, Rect2(source.position * scale_factor, source.size * scale_factor), source,
				Color(1.5, 1.5, 1.5, 0.75 * _shine))
		draw_texture_rect(DIVISIONS, bounds, false)
