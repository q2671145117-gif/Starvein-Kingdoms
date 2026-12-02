extends RefCounted
## The track, fill and frame share one native canvas. Clip the fill in that canvas
## so the end caps and glass facets stay stationary as the balance changes.
static func draw_meter(canvas: CanvasItem, bounds: Rect2, track: Texture2D, fill: Texture2D,
		frame: Texture2D, inner_rect: Rect2, ratio: float, divisions: Texture2D = null) -> void:
	canvas.draw_texture_rect(track, bounds, false)
	if ratio >= 1.0:
		canvas.draw_texture_rect(fill, bounds, false)
	elif ratio > 0.0:
		var tex_size := fill.get_size()
		var cut := inner_rect.position.x + inner_rect.size.x * ratio
		canvas.draw_texture_rect_region(fill,
				Rect2(bounds.position, Vector2(bounds.size.x * cut / tex_size.x, bounds.size.y)),
				Rect2(0, 0, cut, tex_size.y))
	canvas.draw_texture_rect(frame, bounds, false)
	if divisions:
		canvas.draw_texture_rect(divisions, bounds, false)
