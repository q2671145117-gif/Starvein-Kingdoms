extends Resource
## All offsets use pixels of the approved illustration, before field zoom and team mirroring.
@export var source_size := Vector2.ZERO
@export var plates: Dictionary[StringName,Texture2D]
@export var origins: Dictionary[StringName,Vector2]
