extends RefCounted
## All stamps are mattes of the project's original Wuji painting. The model owns every
## charge, flight, wave, shield and impact. No spawned effect nodes or independent clocks.

const JADE := Color("#84f3dc")
const INK := preload("res://resources/visuals/pilots/wuji_ink.tres")
const SHADOW := Color("#2a556a")
const PEARL := Color("#fff2cf")
const UV := [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]


## A textured quad preserved by the inherited local canvas transform (battle or F6).
## `at` is the source UV pivot, e.g. the tip of the pictured sword, not its centre.
static func _stamp(canvas: CanvasItem, texture: Texture2D, at: Vector2, width: float,
		angle: float, ink: Color, anchor := Vector2(0.5, 0.5)) -> void:
	if texture == null or width <= 0.1 or ink.a <= 0.005:
		return
	var x := Vector2.from_angle(angle) * width
	var y := Vector2(-x.y, x.x) * (texture.get_height() / float(texture.get_width()))
	var start := at - x * anchor.x - y * anchor.y
	canvas.draw_primitive(PackedVector2Array([start, start + x, start + x + y, start + y]),
		PackedColorArray([ink]), PackedVector2Array(UV), texture)


static func _accent(side: int) -> Color:
	return Color("#adfff0") if side == 0 else Color("#ffcead")


static func draw_intent(canvas: CanvasItem, rect: Rect2, blades: PackedVector4Array, intent: int) -> void:
	if INK.charge_inlays == null:
		return
	var pixels: Vector2 = INK.charge_inlays.get_size()
	for index in mini(intent, blades.size()):
		var blade := blades[index]
		var hilt := Vector2(blade.x, blade.y) * pixels
		var tip := Vector2(blade.z, blade.w) * pixels
		# The charge appears on that existing blade in place. No second fan is drawn.
		var region := Rect2(hilt.min(tip), (tip - hilt).abs()).grow(16).intersection(Rect2(Vector2.ZERO, pixels))
		var dest := Rect2(rect.position + rect.size * region.position / pixels, rect.size * region.size / pixels)
		canvas.draw_texture_rect_region(INK.charge_inlays, dest, region)


static func draw_sword(canvas: CanvasItem, tip: Vector2, axis: Vector2, side: int, array_blade: bool, quality := 2) -> void:
	var direction := Vector2.DOWN if axis.is_zero_approx() else axis.normalized()
	var angle := direction.angle()
	var length: float = (INK.formation_width * 1.28) if array_blade else INK.ordinary_width
	# The trail comes from this hero's own silk-cloud pattern. It remains
	# attached to the one actual flying sword, including on a vertical flight.
	if quality > 0:
		var wake := tip-direction*(length*0.83)
		_stamp(canvas, INK.right_cloud, wake, length*(1.36 if array_blade else 0.80),
				angle, Color(_accent(side), 0.62 if array_blade else 0.40))
	# Short motion echoes are silhouettes of the *same* illustrated blade.
	if quality > 1:
		_stamp(canvas, INK.blade, tip - direction * 16, length * 0.86, angle, Color(_accent(side), 0.23), INK.blade_tip_uv)
	if quality > 0:
		_stamp(canvas, INK.blade, tip + Vector2(0, 0.9), length * 1.04, angle, Color(SHADOW, 0.85), INK.blade_tip_uv)
	_stamp(canvas, INK.blade, tip, length, angle, Color.WHITE, INK.blade_tip_uv)


static func draw_array(canvas: CanvasItem, at: Vector2, radius: float, progress: float, side: int, quality := 2) -> void:
	if radius <= 0:
		return
	var t := clampf(progress, 0.0, 1.0)
	var opacity := (0.55 + 0.45 * smoothstep(0.0, 0.14, t)) * (1.0 - smoothstep(0.85, 1.0, t))
	var wave := 1.0 - smoothstep(0, 0.85, fposmod(t * 3.0, 1.0))
	var accent := _accent(side).lerp(PEARL, wave * 0.58)
	# The outside engraving is reconstituted from a clean sector of the artist's
	# own printed back halo. The large unpainted centre keeps surrounding units readable.
	var engraving_width := radius * 2.0 * 192.0 / 185.0
	if quality > 0:
		_stamp(canvas, INK.engraving, at + Vector2(0, 1.2), engraving_width, 0, Color(SHADOW, 0.60 * opacity))
	_stamp(canvas, INK.engraving, at, engraving_width, 0, Color(accent, (0.60 + wave * 0.18) * opacity))
	_stamp(canvas, INK.cloud_seal, at, radius * 1.23, 0, Color(Color.WHITE, 0.78 * opacity))
	for i in 4:
		var angle := TAU * i / 4.0
		var outward := Vector2.from_angle(angle)
		var anchor := at + outward * (radius - 1.5)
		if quality > 1:
			_stamp(canvas, INK.crest, anchor + Vector2(0, 0.9), 10.4, angle - PI * 0.5, Color(SHADOW, opacity * 0.83), Vector2(0.5, 0.96))
		_stamp(canvas, INK.crest, anchor, 10.0, angle - PI * 0.5, Color(PEARL, opacity), Vector2(0.5, 0.96))
		if quality > 0:
			var scroll_angle := angle + 0.77 + 0.12 * t
			var scroll_at := at + Vector2.from_angle(scroll_angle) * radius * 0.68
			var brush: Texture2D = INK.right_cloud if i % 2 == 0 else INK.left_cloud
			_stamp(canvas, brush, scroll_at, radius * 0.42, scroll_angle + 1.10, Color(accent, opacity * (0.56 + wave * 0.25)))


## Single arrival flash; callers construct it only upon the real sword_landed signal.
static func draw_impact(canvas: CanvasItem, point: Vector2, progress: float, side: int, quality := 2) -> void:
	var t := clampf(progress, 0.0, 1.0)
	var ink := Color(_accent(side).lerp(PEARL, 0.60), 1.0 - t)
	if quality > 0:
		var width := lerpf(12.0,39.0,smoothstep(0.0,0.64,t))
		_stamp(canvas, INK.left_cloud, point, width, -0.34+0.55*t, ink)
	var count := 3 if quality > 0 else 2
	for i in count:
		var angle := TAU * i / count + 0.34
		var origin := point + Vector2.from_angle(angle) * (2.0 + 15.0 * t)
		_stamp(canvas, INK.crest, origin, 4.0 + 4.8 * sin(t * PI), angle - PI * 0.5, ink)


static func draw_guard(canvas: CanvasItem, center: Vector2, radius: float, phase: float, side: int) -> void:
	var ink := Color(_accent(side), 0.77)
	for i in 4:
		var angle := i * PI * 0.5 + phase * 0.62
		var at := center + Vector2.from_angle(angle) * radius * 0.88
		_stamp(canvas, INK.right_cloud, at + Vector2(0, 0.8), radius * 0.62, angle + 2.55, Color(SHADOW, 0.45))
		_stamp(canvas, INK.right_cloud, at, radius * 0.60, angle + 2.55, ink)


static func draw_departure(canvas: CanvasItem, at: Vector2, progress: float, side: int) -> void:
	var t := clampf(progress, 0.0, 1.0)
	var ink := Color(_accent(side).lerp(PEARL, t), (1.0 - t) * 0.92)
	for i in 5:
		var angle := TAU * i / 5.0 + 0.4
		var direction := Vector2.from_angle(angle)
		var drift := direction * (10.0 + 24.0 * t) - Vector2(0, 33.0 * t)
		_stamp(canvas, INK.crest, at + drift, 4.5 + (i % 3) * 1.4, angle * 0.28 + t * 0.35, ink)
