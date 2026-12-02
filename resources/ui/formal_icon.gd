@tool
extends Texture2D
## The stock Godot widgets measure their icons using native texture dimensions.
## Expose a logical icon size while sharing the original GPU texture.
@export var artwork: Texture2D
@export var display_size: Vector2i
@export var flip_vertical := false


func _get_width() -> int:
	return display_size.x


func _get_height() -> int:
	return display_size.y


func _get_rid() -> RID:
	return artwork.get_rid() if artwork else RID()


func _has_alpha() -> bool:
	return true

func _draw(item: RID, pos: Vector2, modulate: Color, transpose: bool) -> void:
	if not artwork:
		return
	var extent := Vector2(display_size)
	if flip_vertical:
		RenderingServer.canvas_item_add_set_transform(item, Transform2D(
				Vector2.RIGHT, Vector2.UP, pos + Vector2(0, extent.y)))
		artwork.draw_rect(item, Rect2(Vector2.ZERO, extent), false, modulate, transpose)
		RenderingServer.canvas_item_add_set_transform(item, Transform2D.IDENTITY)
	else:
		artwork.draw_rect(item, Rect2(pos, extent), false, modulate, transpose)
