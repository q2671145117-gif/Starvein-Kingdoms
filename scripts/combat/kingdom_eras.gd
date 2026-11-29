extends Node2D
## Lightweight upgrades attached to the two castle towers, below the troop layer.

const NAMES := ["骑士时代", "魔法时代", "传奇时代"]
const NUMERALS := ["Ⅰ", "Ⅱ", "Ⅲ"]
const MAGIC := Color("#ae86e1")
const GOLD := Color("#f6c34e")
const RIM := Color("#555068")
const FACE := preload("res://assets/fonts/interface.otf")
const CELEBRATION_SECONDS := 2.4
const CastleLayout := preload("res://scripts/visuals/castle_visual_layout.gd")

var _ages := [0, 0]
var _celebrate_until := [-INF, -INF]
var _time := 0.0


static func announcement(age: int) -> String:
	return NAMES[age] + "开启！"


func advance(side: int, time: float) -> void:
	_celebrate_until[side] = time + CELEBRATION_SECONDS
	queue_redraw()


func reset_effects() -> void:
	_celebrate_until.fill(-INF)
	_ages.fill(0)
	_time = 0.0
	queue_redraw()


func refresh(ages: Array[int], time: float, enabled: bool) -> void:
	visible = enabled
	if not enabled:
		return
	var redraw: bool = _ages != ages or (_time != time and _time < maxf(_celebrate_until[0], _celebrate_until[1]))
	_ages.assign(ages)
	_time = time
	if redraw:
		queue_redraw()


func _draw() -> void:
	for side in 2:
		var age: int = _ages[side]
		if age <= 0:
			continue
		# The second fort mirrors the landscape's geometry; its lettering stays upright.
		var tower := CastleLayout.tower_badge(side)
		var tint := GOLD if age == 2 else MAGIC
		draw_set_transform(tower, 0.0, Vector2.ONE * CastleLayout.scale_factor())
		if age == 2:
			var crown := PackedVector2Array([Vector2(-23, -20), Vector2(-15, -9), Vector2(-7, -22),
				Vector2(0, -8), Vector2(10, -25), Vector2(16, -12), Vector2(24, -18),
				Vector2(18, -1), Vector2(-17, -1)])
			draw_colored_polygon(crown, GOLD)
			draw_polyline(crown + PackedVector2Array([crown[0]]), RIM, 1.7, true)
		_draw_crystal(Vector2.ZERO, 12, tint)
		var remaining: float = _celebrate_until[side] - _time
		if remaining > 0.0:
			var t := clampf(1.0 - remaining / CELEBRATION_SECONDS, 0.0, 1.0)
			var alpha := 1.0 - smoothstep(0.55, 1.0, t)
			var radius := 29.0 + 37.0 * t
			draw_arc(Vector2.ZERO, radius, 0, TAU, 72, Color(tint, alpha * 0.8), 3.0, true)
			for i in 7:
				var point := Vector2.from_angle(TAU * i / 7.0 + 0.3) * radius
				draw_circle(point, 3.5, Color(Color("#fff5d0"), alpha), true, -1, true)
			var label_at := Vector2(-119, 66 - t * 8)
			draw_string_outline(FACE, label_at, announcement(age), HORIZONTAL_ALIGNMENT_CENTER, 238, 28, 6, Color(RIM, alpha))
			draw_string(FACE, label_at, announcement(age), HORIZONTAL_ALIGNMENT_CENTER, 238, 28, Color(Color("#fff5d0"), alpha))
	draw_set_transform(Vector2.ZERO)


func _draw_crystal(center: Vector2, radius: float, tint: Color) -> void:
	var top := center - Vector2(0, radius * 1.4)
	var right := center + Vector2(radius, 0)
	var bottom := center + Vector2(0, radius * 1.4)
	var left := center - Vector2(radius, 0)
	draw_colored_polygon(PackedVector2Array([top, right, bottom, left]), tint.darkened(0.2))
	draw_colored_polygon(PackedVector2Array([top, right, center, left]), tint.lightened(0.25))
	draw_polyline(PackedVector2Array([top, right, bottom, left, top]), RIM, 1.6, true)
