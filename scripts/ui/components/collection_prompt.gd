extends Control
## A wordless route between the current task and its destination.
## The battle owns the phase clock, including pauses and the arrival instant.

const MINE := preload("res://assets/ui/collection/pick_and_ore.png")
const CASTLES := [preload("res://assets/ui/collection/castle_blue.png"),
		preload("res://assets/ui/collection/castle_red.png")]
const CRYSTAL := preload("res://starvein-ui/stage4_hud/icon_crystal.png")

@onready var _plate: Control = $Plate
@onready var _origin: TextureRect = $Plate/Origin
@onready var _destination: TextureRect = $Plate/Destination
@onready var _meter: TextureProgressBar = $Plate/CollectionProgress


func _ready() -> void:
	resized.connect(_fit_plate)
	_fit_plate()


func _fit_plate() -> void:
	var factor := minf(1.0, minf(size.x / _plate.size.x, size.y / _plate.size.y))
	_plate.scale = Vector2.ONE * factor
	_plate.position = (size - _plate.size * factor) * 0.5


func show_phase(phase: StringName, side: int, description: String) -> void:
	match phase:
		&"outbound":
			_origin.texture = CASTLES[side]
			_destination.texture = MINE
		&"mining":
			_origin.texture = MINE
			_destination.texture = CRYSTAL
		&"returning":
			_origin.texture = CRYSTAL
			_destination.texture = CASTLES[side]
	accessibility_description = description
	_meter.accessibility_name = description
	show()


func set_progress(fraction: float) -> void:
	_meter.value = fraction
