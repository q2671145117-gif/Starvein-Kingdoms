extends Control
## Short visual cues for a question's collection and settlement states.

const INK := Color("#304054")
const ORE := Color("#7968ad")
const GOLD := Color("#d9a545")
const CRYSTAL := preload("res://starvein-ui/stage4_hud/icon_crystal.png")
const SUCCESS := Color("#286b49")

var state: StringName
var rewards := Vector3i.ZERO
var seconds := 0
var with_hints := false


func show_cue(next: StringName, description: String, gains := Vector3i.ZERO, remaining := 0, hints := false) -> void:
	state = next
	rewards = gains
	seconds = remaining
	with_hints = hints
	accessibility_description = description
	visible = next != &"none"
	queue_redraw()


func _draw() -> void:
	var origin := size * 0.5
	if state in [&"retry_locked", &"retry_ready"] and with_hints:
		origin.x *= 0.50
	draw_set_transform(origin)
	match state:
		&"holding":
			var extent := CRYSTAL.get_size() * (22.0 / CRYSTAL.get_height())
			draw_texture_rect(CRYSTAL, Rect2(-0.5 * extent, extent), false)
		&"retry_locked":
			_clock(Vector2(-12, 0))
			_number(Vector2(11, 8), str(seconds))
		&"retry_ready":
			_retry(Vector2.ZERO)
		&"revealed":
			_check(Vector2(-17, 0), SUCCESS)
			_retry(Vector2(16, 0))
		&"correct_choice":
			_check(Vector2.ZERO, SUCCESS)
		&"perfect", &"partial":
			_draw_rewards()


func _draw_rewards() -> void:
	var tokens: Array[int] = []
	for index in 3:
		if rewards[index] > 0:
			tokens.append(index)
	var start := -float(tokens.size()) * 40.0
	_check(Vector2(start, 0), SUCCESS)
	for order in tokens.size():
		var index := tokens[order]
		var icon := Vector2(start + 31.0 + order * 80.0, 0)
		match index:
			0: _gem(icon, 9.0, ORE)
			1: _crown(icon)
			2: _star(icon, 10.0)
		_number(icon + Vector2(14, 8), "+%d" % rewards[index], SUCCESS)


func _gem(at: Vector2, radius: float, color: Color) -> void:
	var top := at + Vector2(0, -radius)
	var left := at - Vector2(radius * 0.70, 0)
	var right := at + Vector2(radius * 0.70, 0)
	var bottom := at + Vector2(0, radius)
	draw_colored_polygon(PackedVector2Array([top, right, bottom, left]), color)
	draw_colored_polygon(PackedVector2Array([top, at, left]), color.lightened(0.47))
	draw_colored_polygon(PackedVector2Array([at, right, bottom]), color.darkened(0.30))
	draw_polyline(PackedVector2Array([top, right, bottom, left, top]), INK, maxf(1.2, radius * 0.08), true)


func _clock(at: Vector2) -> void:
	draw_circle(at, 11, Color("#fff2cb"), true, -1, true)
	draw_circle(at, 11, Color("#a47039"), false, 2, true)
	draw_polyline(PackedVector2Array([at + Vector2(0, -6), at, at + Vector2(5, 2)]), INK, 2, true)


func _retry(at: Vector2) -> void:
	var amber := Color("#926033")
	draw_arc(at, 9, -2.3, 3.2, 18, amber, 2.4, true)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-11, -2), at + Vector2(-7, 6), at + Vector2(-3, -2)]), amber)


func _check(at: Vector2, color: Color) -> void:
	draw_circle(at, 11, Color("#d9efdf"), true, -1, true)
	draw_polyline(PackedVector2Array([at + Vector2(-5, 0), at + Vector2(-1, 4), at + Vector2(6, -5)]), color, 3, true)


func _crown(at: Vector2) -> void:
	var silhouette := PackedVector2Array([at + Vector2(-10, -5), at + Vector2(-5, -1),
			at + Vector2(0, -8), at + Vector2(5, -1), at + Vector2(10, -5), at + Vector2(7, 8), at + Vector2(-7, 8)])
	draw_colored_polygon(silhouette, GOLD)
	silhouette.append(silhouette[0])
	draw_polyline(silhouette, Color("#815921"), 1.5, true)


func _star(at: Vector2, radius: float) -> void:
	var path := PackedVector2Array()
	for spoke in 10:
		var angle := -PI * 0.5 + spoke * TAU / 10.0
		path.append(at + Vector2.from_angle(angle) * radius * (1.0 if spoke % 2 == 0 else 0.49))
	draw_colored_polygon(path, GOLD)
	path.append(path[0])
	draw_polyline(path, Color("#815921"), 1.4, true)


func _number(at: Vector2, text: String, color := INK) -> void:
	draw_string(get_theme_default_font(), at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, color)
