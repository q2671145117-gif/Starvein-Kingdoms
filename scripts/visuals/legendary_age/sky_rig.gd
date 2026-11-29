extends Resource
## Native pixel landmarks, relative to the supplied right-facing production art.
@export var unit_id: StringName
@export var atlas: Texture2D
@export var canvas_size: Vector2
@export var parts: PackedStringArray
@export var source_rects: PackedInt32Array
@export var uv_origins: PackedVector2Array
## Offline conservative alpha coverage for large formations. Each cell has
## two bits for its two UV triangles. Missing masks fall back to the fine plane.
@export var crowd_grids:=PackedVector2Array()
@export var crowd_triangle_masks: Array[PackedByteArray]=[]
@export var near_root: Vector2
@export var far_root: Vector2
@export var near_tip: Vector2
@export var far_tip: Vector2
@export var neck: Vector2
@export var mouth: Vector2
@export var tail_root: Vector2
@export var tail_tip: Vector2
@export var near_throw: Vector2
@export var far_throw: Vector2
@export var period := 1.0

func source_box(i: int) -> Rect2:
	var j := 4*i
	return Rect2(source_rects[j],source_rects[j+1],source_rects[j+2],source_rects[j+3])


func has_crowd_plane(i: int) -> bool:
	if i>=crowd_grids.size() or i>=crowd_triangle_masks.size(): return false
	var grid:=Vector2i(crowd_grids[i])
	return grid.x>0 and grid.y>0 and crowd_triangle_masks[i].size()==grid.x*grid.y
