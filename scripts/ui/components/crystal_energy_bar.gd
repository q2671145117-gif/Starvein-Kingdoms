extends Control
const Rules := preload("res://scripts/combat/battle_rules.gd")
const INSET := 4.0
var capacity := Rules.CRYSTAL_LIMIT
var filled := 0
var team_tint := Color.WHITE
var number: Label
var _frame := StyleBoxFlat.new()
var _track := StyleBoxFlat.new()
var _energy_surface: StyleBox
var _pulse := StyleBoxFlat.new()
var _motion: Tween
var _gain_start := 0
var _shine := 0.0:
	set(value):
		_shine = value
		queue_redraw()

func _ready() -> void:
	_frame.bg_color = Color("#15182c")
	_frame.border_color = team_tint.darkened(0.22)
	_frame.set_border_width_all(1)
	_frame.set_corner_radius_all(17)
	_track.bg_color = Color("#2e334a")
	_track.set_corner_radius_all(13)
	_energy_surface = get_theme_stylebox("fill", &"CrystalEnergy")
	_pulse.set_corner_radius_all(10)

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
	var slot := _inner_rect()
	var pitch := slot.size.x / capacity
	return Vector2(slot.position.x + pitch * (clampi(index, 0, capacity - 1) + 0.5), slot.get_center().y)

func _inner_rect() -> Rect2:
	return Rect2(Vector2.ZERO, size).grow(-INSET)

func _draw() -> void:
	draw_style_box(_frame, Rect2(Vector2.ZERO, size))
	var slot := _inner_rect()
	var pitch := slot.size.x / capacity
	draw_style_box(_track, slot)
	if filled > 0:
		var energy := Rect2(slot.position, Vector2(pitch * filled, slot.size.y))
		draw_style_box(_energy_surface, energy)
		if _shine > 0.0:
			_pulse.bg_color = Color("#fff4cd", 0.62 * _shine)
			for index in range(_gain_start, filled):
				var cell := Rect2(slot.position + Vector2(pitch * index, 0), Vector2(pitch, slot.size.y))
				draw_style_box(_pulse, cell.grow(-1.0))
	for index in range(1, capacity):
		var x := slot.position.x + index * pitch
		draw_line(Vector2(x, slot.position.y + 1), Vector2(x, slot.end.y - 1), Color("#1b1a32"), 2.0, true)
		draw_line(Vector2(x + 1.5, slot.position.y + 2), Vector2(x + 1.5, slot.end.y - 2), Color("#deceff42"), 1, true)
