extends Resource
## Anatomical landmarks are in the approved right-facing source painting.
@export var id: StringName
@export var image_size: Vector2i
@export var blue_atlas: Texture2D
@export var red_atlas: Texture2D
@export var contact: Texture2D
@export var crest: Texture2D
@export var hip: Vector2
@export var neck: Vector2
@export var shoulder: Vector2
@export var elbow: Vector2
@export var wrist: Vector2
@export var shield_grip: Vector2
@export var blade_tip: Vector2
@export var planted_span: float
@export var boot_lift: float
## Each row is an authored pose: upper arm, forearm, wrist, shield angle (degrees).
@export var guard_poses: Array[Vector4]
## Each row controls the body's x, y displacement, spine tilt and shield advance.
@export var weight_poses: Array[Vector4]

## Original upper leg, knee and ankle of each armoured boot (left-to-right on the painting).
@export var rear_leg: PackedVector2Array
@export var front_leg: PackedVector2Array
@export var shield_rect: Rect2
@export var shield_slot: Vector2
@export var shield_turned := false
@export var sword_rect: Rect2
