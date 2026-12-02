extends Resource
## Textures use their native aspect. Sizes and orbital paths are in the
## 1920 × 1080 battlefield's visual coordinates; no gameplay coordinates.
@export var unit_id: StringName
@export var timeline: Animation
@export var sky: Texture2D
@export var ribbon: Texture2D
@export var column: Texture2D
@export var burst: Texture2D
@export var satellite: Texture2D
@export var stardust: Texture2D
@export var spectrum: GradientTexture1D
@export var color := Color.WHITE
@export_range(0.0, 1.0) var opacity := 1.0
@export_range(0.0, 1.0) var glow := 0.25
@export_range(0.25, 3.0) var visual_scale := 1.0
@export_range(0.25, 10.0, 0.05, "suffix:s") var duration := 3.9
@export var orbit_radius := Vector2(69.0, 23.0)
@export_range(1.0, 12.0, 0.1, "suffix:s") var orbital_period := 5.4
@export_range(0, 36, 1) var particle_count := 22
