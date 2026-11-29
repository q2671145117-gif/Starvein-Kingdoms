extends Node2D
## Archers remain on their battlements. Only the flying shafts draw above the army.
const Sim := preload("res://scripts/combat/simulation.gd")
const Portrait := preload("res://scripts/combat/unit_portrait.gd")
const Figures := preload("res://scripts/combat/battle_figures.gd")
const CastleLayout := preload("res://scripts/visuals/castle_visual_layout.gd")
const ARCHER := preload("res://resources/visuals/units/archer.tres")
const GUARD_SCALE := 0.70
const ARROW_TINT := [Color("#ffe1a2"), Color("#d7b7ff"), Color("#ffe064")]
var _model: Sim
var _flights := Node2D.new()
var _post_state := [-1, -1]
var _has_flights := false
@onready var _figures: Figures = $"../Figures"


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_flights.name = "ArrowFlights"
	_flights.z_index = 1
	add_child(_flights)
	_flights.draw.connect(_draw_arrows)


func bind(model: Sim) -> void:
	_model = model
	visible = model.defense != null
	_post_state.fill(-1)
	_has_flights = true
	refresh()


func refresh() -> void:
	if not _model or not _model.defense:
		return
	for side in 2:
		var state := _model.ages[side] if _model.castle_hp[side] > 0 else -2
		if _post_state[side] != state:
			_post_state[side] = state
			queue_redraw()
	var has_flights := not _model.defense.arrows.is_empty()
	if has_flights or _has_flights:
		_flights.queue_redraw()
	_has_flights = has_flights


func _draw() -> void:
	if not _model or not _model.defense:
		return
	for side in 2:
		if _model.castle_hp[side] <= 0:
			continue
		var facing := 1.0 if side == 0 else -1.0
		var texture := ARCHER.standee_for(side)
		for post in Sim.Defense.POSTS:
			var feet := CastleLayout.post_position(side, _model.ages[side], post)
			draw_set_transform(feet, 0.0, Vector2(facing, 1) * GUARD_SCALE)
			if texture:
				draw_texture_rect(texture, ARCHER.standee_rect(), false)
			else:
				Portrait.draw_figure(self, side, Sim.Stats.Kind.ARCHER)
	draw_set_transform(Vector2.ZERO)


func _draw_arrows() -> void:
	if not _model or not _model.defense:
		return
	for arrow in _model.defense.arrows:
		var tip := arrow_tip(arrow)
		var direction := (_figures.visual_hit_point(arrow.target) - arrow_start(arrow)).normalized()
		var tail := tip - direction * 23.0
		_flights.draw_line(tail, tip, Color("#54425b"), 5, true)
		_flights.draw_line(tail, tip, ARROW_TINT[arrow.age], 2.5, true)
		_flights.draw_colored_polygon(PackedVector2Array([tip,
			tip - direction * 10 + direction.orthogonal() * 4,
			tip - direction * 10 - direction.orthogonal() * 4]), ARROW_TINT[arrow.age])


func arrow_start(arrow: Sim.Defense.Arrow) -> Vector2:
	# The simulation records the originating bow and age in the shot. Those
	# remain stable even if the kingdom evolves during this arrow's flight.
	var facing := 1.0 if arrow.side == 0 else -1.0
	var first_bow_x := Sim.Defense.post_position(arrow.side, 0).x + facing * 12.0
	var post := 0 if is_equal_approx(arrow.start.x, first_bow_x) else 1
	var feet := CastleLayout.post_position(arrow.side, arrow.age, post)
	var bow := ARCHER.weapon_anchor if ARCHER.standee_for(arrow.side) else Vector2(25, -27)
	return feet + bow * Vector2(facing, 1) * GUARD_SCALE


func arrow_tip(arrow: Sim.Defense.Arrow) -> Vector2:
	var t := clampf(arrow.elapsed / arrow.duration, 0.0, 1.0)
	var start := arrow_start(arrow)
	var end := _figures.visual_hit_point(arrow.target)
	# Preserve the model's arc above its linear interpolation. Ground
	# projection applies only to endpoints, never to this airborne offset.
	var model_end := arrow.target.visual_position() - Sim.Defense.IMPACT_HEIGHT
	return start.lerp(end, t) + (arrow.tip() - arrow.start.lerp(model_end, t))
