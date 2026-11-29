extends Node2D

const Sim := preload("res://scripts/combat/simulation.gd")
const Portrait := preload("res://scripts/combat/unit_portrait.gd")
const Figures := preload("res://scripts/combat/battle_figures.gd")
const CastleLayout := preload("res://scripts/visuals/castle_visual_layout.gd")
const ARROW_TINT := [Color("#ffe1a2"), Color("#c697f0"), Color("#ffe064")]
var _model: Sim
@onready var _figures: Figures = $"../Figures"


func bind(model: Sim) -> void:
	_model = model
	visible = model.defense != null
	queue_redraw()


func _draw() -> void:
	if not _model or not _model.defense:
		return
	for side in 2:
		if _model.castle_hp[side] <= 0:
			continue
		var facing := 1.0 if side == 0 else -1.0
		for post in Sim.Defense.POSTS:
			var feet := CastleLayout.project(side, Sim.Defense.post_position(side, post))
			draw_set_transform(feet, 0.0, Vector2(facing, 1) * 0.72 * CastleLayout.scale_factor())
			Portrait.draw_figure(self, side, Sim.Stats.Kind.ARCHER)
			if _model.ages[side] > 0:
				draw_circle(Vector2(16, -34), 5, ARROW_TINT[_model.ages[side]], true, -1, true)
	draw_set_transform(Vector2.ZERO)
	for arrow in _model.defense.arrows:
		var tip := arrow_tip(arrow)
		var direction := (_figures.visual_hit_point(arrow.target) - CastleLayout.project(arrow.side, arrow.start)).normalized()
		var tail := tip - direction * 23.0
		draw_line(tail, tip, Color("#54425b"), 5, true)
		draw_line(tail, tip, ARROW_TINT[arrow.age], 2.5, true)
		draw_colored_polygon(PackedVector2Array([tip,
			tip - direction * 10 + direction.orthogonal() * 4,
			tip - direction * 10 - direction.orthogonal() * 4]), ARROW_TINT[arrow.age])


## Keep the simulated flight arc and clock while joining the drawn bow and moving target.
func arrow_tip(arrow: Sim.Defense.Arrow) -> Vector2:
	var t := clampf(arrow.elapsed / arrow.duration, 0.0, 1.0)
	var bow_offset := CastleLayout.project(arrow.side, arrow.start) - arrow.start
	var model_end := arrow.target.visual_position() - Sim.Defense.IMPACT_HEIGHT
	var hit_offset := _figures.visual_hit_point(arrow.target) - model_end
	return arrow.tip() + bow_offset.lerp(hit_offset, t)
