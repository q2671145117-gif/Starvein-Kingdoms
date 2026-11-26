extends Node2D

const Sim := preload("res://scripts/combat/simulation.gd")
const Portrait := preload("res://scripts/combat/unit_portrait.gd")
const ARROW_TINT := [Color("#ffe1a2"), Color("#c697f0"), Color("#ffe064")]
var _model: Sim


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
			var feet := Sim.Defense.post_position(side, post)
			draw_set_transform(feet, 0.0, Vector2(0.72 * facing, 0.72))
			Portrait.draw_figure(self, side, Sim.Stats.Kind.ARCHER)
			if _model.ages[side] > 0:
				draw_circle(Vector2(16, -34), 5, ARROW_TINT[_model.ages[side]], true, -1, true)
	draw_set_transform(Vector2.ZERO)
	for arrow in _model.defense.arrows:
		var tip := arrow.tip()
		var direction := (arrow.target.visual_position() - Sim.Defense.IMPACT_HEIGHT - arrow.start).normalized()
		var tail := tip - direction * 23.0
		draw_line(tail, tip, Color("#54425b"), 5, true)
		draw_line(tail, tip, ARROW_TINT[arrow.age], 2.5, true)
		draw_colored_polygon(PackedVector2Array([tip + direction * 6,
			tip - direction * 4 + direction.orthogonal() * 4,
			tip - direction * 4 - direction.orthogonal() * 4]), ARROW_TINT[arrow.age])
