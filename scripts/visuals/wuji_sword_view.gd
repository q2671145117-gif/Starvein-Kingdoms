extends RefCounted
## Decorations read the model's charge and flight clocks. They have no gameplay timers.

const OUTLINE := Color("#274d60")
const JADE := Color("#84f3dc")
const LIGHT := Color("#fff5bf")
const RED_JADE := Color("#ffc3a7")


static func draw_intent(canvas: CanvasItem, rect: Rect2, blades: PackedVector4Array, intent: int) -> void:
	for i in mini(intent, blades.size()):
		var blade := blades[i]
		var root := rect.position + rect.size * Vector2(blade.x, blade.y)
		var tip := rect.position + rect.size * Vector2(blade.z, blade.w)
		# Illuminate the existing painted blade, including its reflection for red.
		canvas.draw_line(root, tip, Color("#326b79a0"), 4.0, true)
		canvas.draw_line(root, tip, Color("#ffd66b"), 2.7, true)
		canvas.draw_line(root, tip, Color("#fff8cc"), 1.1, true)
		canvas.draw_circle(root, 2.2, OUTLINE, true, -1, true)
		canvas.draw_circle(root, 1.4, LIGHT, true, -1, true)


static func draw_sword(canvas: CanvasItem, tip: Vector2, axis: Vector2, side: int, array_blade: bool) -> void:
	var along := axis.normalized()
	if along == Vector2.ZERO:
		along = Vector2.DOWN
	var across := along.orthogonal()
	var length := 28.0 if array_blade else 36.0
	var base := tip - along * length
	var bevel := base + along * (length * 0.35)
	var bright := JADE if side == 0 else RED_JADE
	var facet := bevel + across * 3.8
	var outline := PackedVector2Array([tip, facet, base + across * 1.6, base - across * 1.6, bevel - across * 3.8])
	var grip := base - along * 6.0
	canvas.draw_line(grip - along * 12.0, grip, Color(bright, 0.54), 3.0, true)
	canvas.draw_colored_polygon(outline, bright)
	canvas.draw_polyline(PackedVector2Array([tip, facet, base + across * 1.6, base - across * 1.6, bevel - across * 3.8, tip]), OUTLINE, 1.8, true)
	canvas.draw_line(base, tip - along * 3.0, LIGHT, 1.2, true)
	canvas.draw_line(base, grip, OUTLINE, 3.4, true)
	canvas.draw_line(base - across * 5.0, base + across * 5.0, OUTLINE, 3.8, true)
	canvas.draw_line(base - across * 4.2, base + across * 4.2, LIGHT, 1.8, true)


static func draw_array(canvas: CanvasItem, at: Vector2, radius: float, progress: float, side: int) -> void:
	# The outer edge is the model radius in the same projected ground space.
	var opacity := minf(1.0, minf(0.35 + progress * 8.0, (1.0 - progress) * 8.0))
	var bright := JADE if side == 0 else RED_JADE
	canvas.draw_circle(at, radius, Color(bright, 0.075 * opacity), true, -1, true)
	canvas.draw_arc(at, radius, 0, TAU, 80, Color(OUTLINE, 0.64 * opacity), 3.6, true)
	canvas.draw_arc(at, radius, 0, TAU, 80, Color(bright, 0.95 * opacity), 1.9, true)
	for i in 4:
		var angle := i * TAU / 4.0 + 0.22 + progress * 0.52
		canvas.draw_arc(at, radius * 0.88, angle + 0.1, angle + 0.95, 20, Color(LIGHT, 0.86 * opacity), 2.5, true)
		var ray := Vector2.from_angle(angle)
		var mark := at + ray * radius
		var rune := PackedVector2Array([mark + ray * 7.0, mark + ray.orthogonal() * 4.0, mark - ray * 7.0, mark - ray.orthogonal() * 4.0])
		canvas.draw_colored_polygon(rune, Color(OUTLINE, opacity))
		canvas.draw_line(mark - ray * 3.5, mark + ray * 3.5, Color(LIGHT, opacity), 2.3, true)
