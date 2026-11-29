extends Resource
## Boundaries are traced over the shipped 520x496 right-facing painting.
## Regions are clipped in order. The remaining pixels belong to the tunic.
@export var regions: Dictionary[StringName, PackedVector2Array]
@export var cut_order: Array[StringName]
@export var draw_order: Array[StringName]
@export_file("*.png", "*.tres") var contact_texture_path := ""
@export_group("Eight authored attack poses")
@export var grip_degrees: PackedFloat32Array
@export var body_degrees: PackedFloat32Array
@export var weight_x: PackedFloat32Array
@export var free_arm_degrees: PackedFloat32Array
@export var scarf_degrees: PackedFloat32Array
