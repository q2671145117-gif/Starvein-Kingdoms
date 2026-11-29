extends Node2D

const Simulation := preload("res://scripts/combat/simulation.gd")
const VIEW_SCALE := preload("res://resources/visuals/battle_view_scale.tres")
const FACE := preload("res://assets/fonts/interface.otf")
const NEUTRAL := Color("#ad8fc6")
const BLUE := Color("#4d9fce")
const RED := Color("#d97377")
const GOLD := Color("#f0bd5e")
const INK := Color("#455161")
const PAPER := Color("#fff4d8")
const REWARD_LIFETIME := 2.0
# Reserve the meadow at the spring for the armies. Only the text panel and its
# reward move together; the capture ring and takeover arc stay on the basin.
const PLAQUE_OFFSET := Vector2(0, -195)

var _model: Simulation
var _reward_time := -INF
var _reward_side := -1
var _reward_amount := 0
var _reward_experience := 0


func bind(model: Simulation) -> void:
	if _model != null and _model.spring_produced.is_connected(_on_produced):
		_model.spring_produced.disconnect(_on_produced)
	_model = model
	reset_feedback()
	if _model != null:
		_model.spring_produced.connect(_on_produced)
	refresh()


func refresh() -> void:
	visible = _model != null and _model.well != null
	if not visible:
		_reward_time = -INF
		return
	position = _model.well.CENTER
	# A restarted match reuses its model and starts its clock again at zero.
	if _model.match_time < _reward_time:
		_reward_time = -INF
	queue_redraw()


func reset_feedback() -> void:
	_reward_time = -INF
	_reward_side = -1
	_reward_amount = 0
	_reward_experience = 0
	queue_redraw()


func _on_produced(side: int, amount: int, experience: int) -> void:
	if (amount > 0 or experience > 0) and _model.well != null:
		_reward_side = side
		_reward_amount = amount
		_reward_experience = experience
		_reward_time = _model.match_time
		queue_redraw()


func _side_color(side: int) -> Color:
	match side:
		0: return BLUE
		1: return RED
		_: return NEUTRAL


func _draw() -> void:
	if _model == null or _model.well == null:
		return
	var well := _model.well
	var ink := GOLD if well.contested else _side_color(well.owner)
	var radius: float = well.radius
	var seconds: float = _model.match_time
	draw_circle(Vector2.ZERO, radius, Color(ink, 0.075), true, -1, true)
	draw_arc(Vector2.ZERO, radius, 0, TAU, 112, Color(INK, 0.25), 4, true)
	draw_arc(Vector2.ZERO, radius, 0, TAU, 112, Color(ink, 0.82), 2.5, true)
	for i in range(12):
		var angle := TAU * i / 12.0
		var edge := Vector2.from_angle(angle) * radius
		draw_circle(edge, 3.0, ink, true, -1, true)

	_draw_basin(ink, seconds)
	_draw_progress(well)
	var age := seconds - _reward_time
	if age >= 0.0 and age < REWARD_LIFETIME:
		_draw_reward(age / REWARD_LIFETIME)


func _draw_progress(well: Simulation.Starwell) -> void:
	var owner_ink := _side_color(well.owner)
	var plaque := Rect2(-109, -163, 218, 79)
	draw_set_transform(PLAQUE_OFFSET)
	draw_rect(plaque, Color("#354657ee"))
	draw_rect(Rect2(plaque.position, Vector2(5, plaque.size.y)), owner_ink)
	var state := "中立"
	if well.owner >= 0:
		state = "蓝方" if well.owner == 0 else "红方"
	draw_string(FACE, Vector2(-88, -136), "星脉泉", HORIZONTAL_ALIGNMENT_LEFT, 99, 24, PAPER)
	draw_string(FACE, Vector2(4, -136), state, HORIZONTAL_ALIGNMENT_RIGHT, 85, 22, owner_ink.lightened(0.55))
	var progress := 0.0
	var status := "等待占领"
	var bar_color := GOLD
	if well.owner >= 0:
		progress = clampf(well.income_elapsed / well.income_seconds, 0.0, 1.0)
		if not well.producing() or _model.paused:
			status = "产出暂停"
			bar_color = Color("#aab7bd")
		else:
			status = "产出  %d / %d 秒" % [floori(well.income_elapsed), ceili(well.income_seconds)]
	elif well.contested:
		status = "争夺中"
	elif well.challenger >= 0:
		status = "正在占领"
		bar_color = _side_color(well.challenger)
		progress = clampf(well.capture_elapsed / well.capture_seconds, 0.0, 1.0)
	draw_string(FACE, Vector2(-96, -108), status, HORIZONTAL_ALIGNMENT_CENTER, 192, 21, PAPER)
	var track := Rect2(-92, -101, 184, 10)
	draw_rect(track, Color("#576b7c"))
	if progress > 0.0:
		draw_rect(Rect2(track.position, Vector2(track.size.x * progress, track.size.y)), bar_color)
	draw_set_transform(Vector2.ZERO)
	# When a challenger pauses existing income, its separate ring shows the takeover.
	if well.owner >= 0 and well.challenger >= 0 and well.capture_elapsed > 0.0:
		var angle := TAU * clampf(well.capture_elapsed / well.capture_seconds, 0.0, 1.0)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * VIEW_SCALE.starwell_scale)
		draw_arc(Vector2(0, -40), 26, -PI / 2, -PI / 2 + angle, 36, _side_color(well.challenger), 4, true)
		draw_set_transform(Vector2.ZERO)


func _draw_basin(ink: Color, seconds: float) -> void:
	# The wide stone lip and its band use the valley's warm, illustrated masonry.
	var zoom := VIEW_SCALE.starwell_scale
	draw_set_transform(Vector2(0, 9) * zoom, 0, Vector2(1, 0.29) * zoom)
	draw_circle(Vector2.ZERO, 56, Color("#54755d60"), true, -1, true)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * zoom)
	draw_colored_polygon(PackedVector2Array([Vector2(-47, -9), Vector2(47, -9),
		Vector2(36, 6), Vector2(21, 12), Vector2(-22, 12), Vector2(-38, 5)]), Color("#bc9886"))
	draw_set_transform(Vector2(0, -9) * zoom, 0, Vector2(1, 0.31) * zoom)
	draw_circle(Vector2.ZERO, 48, Color("#f3dfb3"), true, -1, true)
	draw_circle(Vector2.ZERO, 39, ink.darkened(0.15), true, -1, true)
	draw_arc(Vector2.ZERO, 28, -0.5, 2.5, 34, Color(PAPER, 0.80), 3, true)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * zoom)
	# The two arcs of water end in the same pool as the faceted crystal.
	for side in [-1, 1]:
		var water := PackedVector2Array()
		for i in range(19):
			var t := i / 18.0
			water.append(Vector2(side * (3.0 + 23.0 * t), -15.0 - sin(PI * t) * 24.0 + 5.0 * t))
		draw_polyline(water, ink.lightened(0.35), 3.2, true)
	var bob := 1.9 * sin(seconds * 2.2)
	var top := Vector2(0, -58 + bob)
	var left := Vector2(-12, -40 + bob)
	var right := Vector2(12, -40 + bob)
	var foot := Vector2(0, -21 + bob)
	draw_colored_polygon(PackedVector2Array([top, right, foot, left]), ink.darkened(0.21))
	draw_colored_polygon(PackedVector2Array([top, foot, left]), ink.lightened(0.35))
	draw_line(top, left, PAPER, 2.0, true)
	draw_set_transform(Vector2.ZERO)


func _draw_reward(fraction: float) -> void:
	var alpha := 1.0 - smoothstep(0.55, 1.0, fraction)
	var baseline := PLAQUE_OFFSET + Vector2(-165, -176 - 18 * fraction)
	var rewards := PackedStringArray()
	if _reward_amount > 0:
		rewards.append("星晶 +%d" % _reward_amount)
	if _reward_experience > 0:
		rewards.append("王国经验 +%d" % _reward_experience)
	var reward := "   ".join(rewards)
	draw_string_outline(FACE, baseline, reward, HORIZONTAL_ALIGNMENT_CENTER, 330, 28, 6,
		Color(INK, alpha))
	draw_string(FACE, baseline, reward, HORIZONTAL_ALIGNMENT_CENTER, 330, 28,
		Color(_side_color(_reward_side).lightened(0.6), alpha))
