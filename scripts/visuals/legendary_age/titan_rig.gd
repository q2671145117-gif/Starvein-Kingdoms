extends Resource
## Pivots and joint angles measured in texels of each supplied illustration.
@export var id: StringName
@export var atlas: Texture2D
@export var size: Vector2
@export var hip: Vector2
@export var neck: Vector2
@export var shoulder: Vector2
@export var elbow: Vector2
@export var wrist: Vector2
@export var tip: Vector2
@export var off_shoulder: Vector2
@export var off_elbow: Vector2
@export var off_wrist: Vector2
@export var near_sole: Vector2
@export var far_sole: Vector2
@export var plates: Array[Rect2]
@export var stroke: PackedFloat32Array
@export var arms: Array[Vector4]
@export var weight: Array[Vector4]
@export var core: Texture2D
@export var core_rect: Rect2
@export var step_span: float
@export var step_height: float
