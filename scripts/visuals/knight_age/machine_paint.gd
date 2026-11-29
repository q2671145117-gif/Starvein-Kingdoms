extends Resource
## Each siege workshop illustration registers its own parts in source-pixel coordinates.
@export var source_size := Vector2.ZERO
@export var plates: Dictionary[StringName, Texture2D]
@export var joints: Dictionary[StringName, Vector2]
