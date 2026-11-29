extends Resource
## Painter-facing registration for the right-facing crescent mage. All points
## use coordinates in the original transparent painting, before battlefield scale.
@export_group("Registered body layers")
@export var canvas_size: Vector2
@export var garment: Texture2D
@export var held_staff: Texture2D
@export var staff_shoulder: Vector2
@export var holding_hand: Vector2
@export var crystal_center: Vector2
@export var neck: Vector2
@export var free_shoulder: Vector2
@export_group("Painted spell accents")
@export var comet: Texture2D
@export var bloom: Texture2D
@export var crescent: Texture2D
@export var prism: Texture2D
@export var comet_tip_uv := Vector2(0.94, 0.52)
