extends Node2D
## Presentation layer. Battle rules and damage timing belong to the model.
## All visual clocks advance only when the controller calls advance_visuals().

const Simulation := preload("res://scripts/combat/simulation.gd")
const Unit := preload("res://scripts/combat/unit.gd")
const Figure := preload("res://scripts/combat/unit_portrait.gd")
const SPARK := Color("#fff1b8")
const SHADOW := Color("#26253868")
const IMPACT_HEIGHT := Vector2(0, 27)

enum Effect { SLASH, ARROW, SPELL, DEPARTURE }

class VisualEffect:
	var type: int
	var side: int
	var start: Vector2
	var end: Vector2
	var duration: float
	var age := 0.0

	func _init(which: int, team: int, origin: Vector2, target: Vector2, seconds: float) -> void:
		type = which
		side = team
		start = origin
		end = target
		duration = seconds


var _model: Simulation
var _clock := 0.0
var _effects: Array[VisualEffect] = []


func bind(model: Simulation) -> void:
	if is_instance_valid(_model):
		_model.attacked.disconnect(_on_attacked)
		_model.defeated.disconnect(_on_defeated)
	_model = model
	if is_instance_valid(_model):
		_model.attacked.connect(_on_attacked)
		_model.defeated.connect(_on_defeated)
	reset_visuals()


func reset_visuals() -> void:
	_clock = 0.0
	_effects.clear()
	queue_redraw()


func advance_visuals(delta: float) -> void:
	if _effects.is_empty() and (_model.units.is_empty() or _model.winner != -1):
		return
	if _model.winner == -1:
		_clock += delta
	for index in range(_effects.size() - 1, -1, -1):
		var effect := _effects[index]
		effect.age += delta
		if effect.age >= effect.duration:
			_effects.remove_at(index)
	queue_redraw()


func _on_attacked(side: int, kind: int, origin: Vector2, target: Vector2) -> void:
	var seconds := 0.24
	if kind == Effect.ARROW:
		seconds = 0.31
	elif kind == Effect.SPELL:
		seconds = 0.48
	_effects.append(VisualEffect.new(kind, side, origin - IMPACT_HEIGHT, target - IMPACT_HEIGHT, seconds))
	queue_redraw()


func _on_defeated(side: int, at: Vector2) -> void:
	_effects.append(VisualEffect.new(Effect.DEPARTURE, side, at - IMPACT_HEIGHT, at - IMPACT_HEIGHT, 0.63))
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(_model):
		return
	# Sort a copy to leave simulation order and hit resolution untouched.
	var ordered: Array[Unit] = _model.units.duplicate()
	ordered.sort_custom(_by_depth)
	for unit in ordered:
		_draw_unit(unit)
	draw_set_transform(Vector2.ZERO)
	for effect in _effects:
		_draw_effect(effect)


func _by_depth(a: Unit, b: Unit) -> bool:
	if a.position.y == b.position.y:
		return a.serial < b.serial
	return a.position.y < b.position.y


func _draw_unit(unit: Unit) -> void:
	var foot: Vector2 = unit.position
	var swing := 0.0
	if unit.moving:
		swing = sin(_clock * 12.0 + float(unit.serial) * 2.4)
	var bob := absf(swing) * 2.6
	draw_set_transform(foot, 0, Vector2(1.0, 0.30))
	draw_circle(Vector2.ZERO, 17, SHADOW, true, -1, true)
	draw_set_transform(foot - Vector2(0, bob), 0, Vector2(unit.facing, 1))
	Figure.draw_figure(self, unit.side, unit.kind, swing * 3.5)
	draw_set_transform(foot)
	var ratio := clampf(float(unit.hp) / float(_model.unit_types[unit.kind].max_hp), 0.0, 1.0)
	var bar := Rect2(-16, -68 - bob, 32, 5)
	draw_rect(bar.grow(1.2), Figure.INK)
	draw_rect(bar, Color("#3d3f48"))
	if ratio > 0.0:
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * ratio, bar.size.y)), Figure.team_color(unit.side).lightened(0.32))
	if unit.hurt_flash > 0:
		var hit_center := Vector2(-unit.facing * 10, -33 - bob)
		_draw_spark(hit_center, 3.0 + 9.0 * unit.hurt_flash, Color(SPARK, unit.hurt_flash))


func _draw_spark(at: Vector2, radius: float, ink: Color) -> void:
	var points := PackedVector2Array()
	for i in 8:
		var length := radius if i % 2 == 0 else radius * 0.29
		points.append(at + Vector2.UP.rotated(i * TAU / 8.0) * length)
	draw_colored_polygon(points, ink)


func _draw_effect(effect: VisualEffect) -> void:
	var t := clampf(effect.age / effect.duration, 0.0, 1.0)
	var tint := Figure.team_color(effect.side).lightened(0.4)
	match effect.type:
		Effect.SLASH:
			var center := effect.start.lerp(effect.end, 0.72)
			var angle := (effect.end - effect.start).angle()
			draw_arc(center, 18.0 + t * 9.0, angle - 1.3 + t * 0.5, angle + t + 0.7, 15, Color(SPARK, 1.0 - t), 3, true)
		Effect.ARROW:
			var arc := sin(PI * t) * 28.0
			var tip := effect.start.lerp(effect.end, t) - Vector2(0, arc)
			var velocity := effect.end - effect.start - Vector2(0, PI * 28.0 * cos(PI * t))
			var heading := velocity.normalized()
			var tail := tip - heading * 21.0
			draw_line(tail, tip, Figure.INK, 3.8, true)
			draw_line(tail, tip, Figure.GOLD, 1.7, true)
			draw_colored_polygon(PackedVector2Array([tip + heading * 4, tip - heading * 4 + heading.orthogonal() * 3.5, tip - heading * 4 - heading.orthogonal() * 3.5]), SPARK)
		Effect.SPELL:
			var travel := minf(t / 0.48, 1.0)
			if travel < 1.0:
				var point := effect.start.lerp(effect.end, travel)
				draw_circle(point, 10, Color(tint, 0.32))
				_draw_spark(point, 7, SPARK)
			else:
				var spread := (t - 0.48) / 0.52
				var ground := effect.end + IMPACT_HEIGHT
				draw_set_transform(ground)
				var radius := lerpf(4.0, _model.unit_types[Effect.SPELL].splash, spread)
				draw_circle(Vector2.ZERO, radius, Color(tint, 0.17 * (1.0 - spread)))
				draw_arc(Vector2.ZERO, radius, 0, TAU, 45, Color(SPARK, 1.0 - spread), 2, true)
				draw_set_transform(Vector2.ZERO)
		Effect.DEPARTURE:
			for i in 7:
				var ray := Vector2.from_angle(i * TAU / 7.0 + 0.3)
				var point := effect.start + ray * (5.0 + 26.0 * t) - Vector2(0, 20.0 * t)
				_draw_spark(point, 1.0 + 4.5 * (1.0 - t), Color(SPARK if i % 2 == 0 else tint, 1.0 - t))
