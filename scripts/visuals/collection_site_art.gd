extends Resource
## Landing and contact marks are measured in each original, right-facing art.
## The complete site (including its route and contact marks) is mirrored for red.

@export var mine: Texture2D
@export var mining_frames: SpriteFrames
@export var transport: Texture2D
@export var raw_ore: Texture2D
@export var refined_crystal: Texture2D
@export var accent := Color.WHITE

@export_group("Mine")
@export var site_ground: Vector2
@export var mine_width: float
@export var mine_ground_uv: Vector2
@export var mine_contact_uv: Vector2

@export_group("Collector")
@export var mining_height: float
@export var mining_foot_uv: Vector2
@export var mining_contact_uv: Vector2
@export var impact_frame: int
@export var transport_height: float
@export var transport_foot_uv: Vector2

@export_group("Travel")
@export var walk_strip: Texture2D
@export var haul_strip: Texture2D
## Distance along the screen's horizontal axis per gait cycle, in painted frame pixels.
@export var walk_stride: float
@export var haul_stride: float
