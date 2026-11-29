extends Resource
## Paint registration in native right-facing source pixels. All curves and caches
## are presentation-only. The two wing roots and tips describe the actual foils.
@export var ground_dragon := false
@export var canvas_size := Vector2(520,396)
@export var blue_atlas: Texture2D
@export var red_atlas: Texture2D
@export var near_root := Vector2(231,212)
@export var far_root := Vector2(357,181)
@export var near_tip := Vector2(19,30)
@export var far_tip := Vector2(508,10)
@export var contact_point := Vector2(405,298)
@export var near_throw := Vector2(32,90)
@export var far_throw := Vector2(-15,74)
## Source-pixel clearance of the membrane-winged dragon above its ground shadow.
@export var skim_pixels := 0.0
@export var flap_period := 0.84
