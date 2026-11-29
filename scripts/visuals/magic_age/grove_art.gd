extends Resource
## Landmarks and body layers are registered in original transparent source coordinates.
@export var size := Vector2.ZERO
@export var body: Texture2D
@export var articulated: Texture2D
@export var articulated_origin := Vector2.ZERO
@export var pivots: Dictionary[StringName, Vector2]
@export var prints: Dictionary[StringName, Texture2D]
