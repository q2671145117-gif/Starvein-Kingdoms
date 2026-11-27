extends Control
## Draws the same actor as the battlefield in an isolated model-viewer coordinate system.

const Unit := preload("res://scripts/combat/unit.gd")
const Animator := preload("res://scripts/visuals/unit_animation.gd")

var profile
var kind := 0
var side := 0
var airborne := false
var action: StringName = &"attack"
var elapsed := 0.0
var progress := 0.0
var hit_ratio := 0.0
var end_ratio := 1.0
var force_vector := false


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#dae5df"))
	if not profile or size.y < 1:
		return
	var foot := Vector2(size.x * 0.5, size.y * 0.76)
	var flight_height := Unit.AIR_HEIGHT if airborne else 0.0
	var zoom := minf(size.y / (112.0 + flight_height), 6.8)
	var swing := 0.0
	if airborne:
		swing = sin(elapsed * 5.0)
	elif action in [&"walk", &"charge"]:
		swing = sin(elapsed * 12.0)
	var stride := swing * 3.5
	# Fixed ground reference makes it easy to check feet and compare both facings.
	draw_line(Vector2(size.x * 0.31, foot.y), Vector2(size.x * 0.69, foot.y), Color("#92aba4"), 2.0)
	var facing := 1.0 if side == 0 else -1.0
	var visual_foot := foot - Vector2(0.0, zoom * (flight_height + absf(swing) * 2.6))
	draw_set_transform_matrix(Animator.actor_transform(profile, visual_foot, facing, zoom, action, elapsed, force_vector))
	Animator.draw_actor(self, profile, kind, side, action, elapsed, progress, hit_ratio, end_ratio, stride, force_vector)
	draw_set_transform_matrix(Transform2D.IDENTITY)
