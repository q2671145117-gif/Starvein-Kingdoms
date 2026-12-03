extends Resource
## Coordinates are registered against one right-facing formal illustration.
@export var cavalry := false
@export var canvas_size := Vector2(520, 363)
@export var blue_atlas: Texture2D
@export var red_atlas: Texture2D
@export var main_grip := Vector2.ZERO
@export var supporting_grip := Vector2.ZERO
@export var lance_tip := Vector2.ZERO
@export var stroke_poses: PackedVector3Array
@export var strike_light: Texture2D
## Each entry is hip/knee/ankle/sole in the unchanged source painting.
@export var legs: Array[PackedVector2Array]
## One full gait cycle in this atlas' source pixels, including battle zoom.
@export var travel_per_cycle := 0.0
@export var sole_tracks: PackedVector2Array
@export var stride_offsets: PackedFloat32Array
