extends Resource
## Collector clips can contain idle, walk, collect and carry. A single profile
## can also use a still with the model driving the foot position and facing.

@export var worker_name: String
@export var deposit_name: String
@export var stone: Texture2D
@export var raw_ore: Texture2D
@export var refined_crystal: Texture2D
@export var worker_still: Texture2D
@export var worker_frames: SpriteFrames
@export var accent := Color.WHITE
