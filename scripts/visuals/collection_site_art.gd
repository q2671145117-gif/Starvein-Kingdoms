extends Resource
## Worker clips can contain idle, collect and carry. Refinery clips can contain
## idle and refine. The default animation is the fallback for either resource.

@export var worker_name: String
@export var deposit_name: String
@export var refinery_name: String
@export var stone: Texture2D
@export var raw_ore: Texture2D
@export var refinery: Texture2D
@export var refined_crystal: Texture2D
@export var worker_frames: SpriteFrames
@export var refinery_frames: SpriteFrames
@export var accent := Color.WHITE
