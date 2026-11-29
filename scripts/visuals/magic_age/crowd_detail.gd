extends RefCounted
## Only the native battlefield requests this topology. Inspector, F6, cards
## and ordinary skirmishes keep the full-size illustration meshes.
const KEY := &"magic_crowd_mesh"
const ENTER := 96
const LEAVE := 80

static func update(canvas: CanvasItem, visible_count: int) -> void:
	if visible_count >= ENTER and not canvas.has_meta(KEY):
		canvas.set_meta(KEY,true)
	elif visible_count < LEAVE and canvas.has_meta(KEY):
		canvas.remove_meta(KEY)


static func is_active(canvas: CanvasItem) -> bool:
	return canvas.has_meta(KEY)
