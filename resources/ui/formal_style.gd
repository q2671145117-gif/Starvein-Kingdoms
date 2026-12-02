@tool
extends StyleBox
## Paint a full-resolution nine-patch at its authored UI density. Content padding
## belongs to the widget, independently of the high-resolution ornamental border.
var _rim: StyleBoxTexture
@export var artwork: StyleBoxTexture:
	set(value):
		artwork = value
		_rim = null
@export_range(0.1, 2.0, 0.05) var density_scale := 0.5
@export var rim_only := false


func _draw(canvas_item: RID, rect: Rect2) -> void:
	if artwork:
		var patch := artwork
		if rim_only:
			if not _rim:
				_rim = artwork.duplicate()
				_rim.draw_center = false
			patch = _rim
		var transform := Transform2D.IDENTITY.scaled(Vector2.ONE * density_scale)
		RenderingServer.canvas_item_add_set_transform(canvas_item, transform)
		patch.draw(canvas_item, Rect2(rect.position / density_scale, rect.size / density_scale))
		RenderingServer.canvas_item_add_set_transform(canvas_item, Transform2D.IDENTITY)
