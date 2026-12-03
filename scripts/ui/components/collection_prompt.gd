extends Control
## A wordless route between the current task and its destination.
## The battle owns the phase clock, including pauses and the arrival instant.

const MINE := preload("res://assets/ui/collection/pick_and_ore.png")
const CASTLES := [preload("res://assets/ui/collection/castle_blue.png"),
		preload("res://assets/ui/collection/castle_red.png")]
const CRYSTAL := preload("res://starvein-ui/stage4_hud/icon_crystal.png")

const COMPACT_SIZE := Vector2(384, 77)
const SOLO_SIZE := Vector2(590, 84)

var single_player := false:
	set(value):
		single_player = value
		if is_node_ready():
			_fit_plate()

@onready var _plate: Control = $Plate
@onready var _enamel: NinePatchRect = $Plate/Enamel
@onready var _arrow: TextureRect = $Plate/Direction
@onready var _origin: TextureRect = $Plate/Origin
@onready var _destination: TextureRect = $Plate/Destination
@onready var _meter: TextureProgressBar = $Plate/CollectionProgress


func _ready() -> void:
	resized.connect(_fit_plate)
	_fit_plate()


func _fit_plate() -> void:
	var natural := SOLO_SIZE if single_player else COMPACT_SIZE
	_plate.size = natural
	# The live boards fit at native size. Uniform reduction is only a fallback
	# for smaller embeddings; each board has its own rail, emblems and margins.
	var fit := minf(1.0, minf(size.x / natural.x, size.y / natural.y))
	_plate.scale = Vector2.ONE * fit
	_plate.position = (size - natural * fit) * 0.5

	_enamel.size = natural / _enamel.scale
	_origin.size = Vector2(74, 74) if single_player else Vector2(59, 61)
	_destination.size = Vector2(68, 68) if single_player else Vector2(52, 55)
	_origin.position = Vector2(44 if single_player else 38, (natural.y - _origin.size.y) * 0.5)
	var right_margin := 38.0 if single_player else 32.0
	_destination.position = Vector2(natural.x - right_margin - _destination.size.x, (natural.y - _destination.size.y) * 0.5)

	# Horizontal nine-slice growth leaves the crystal rail's metal end caps intact.
	var rail_x := _origin.position.x + _origin.size.x + (8.0 if single_player else 5.0)
	var rail_end := _destination.position.x - (36.0 if single_player else 28.0)
	_meter.scale = Vector2.ONE * (0.30 if single_player else 0.25)
	_meter.size = Vector2((rail_end - rail_x) / _meter.scale.x, _meter.texture_over.get_height())
	_meter.position = Vector2(rail_x, (natural.y - _meter.size.y * _meter.scale.y) * 0.5)
	_arrow.size = Vector2(36, 22) if single_player else Vector2(31, 20)
	_arrow.pivot_offset = _arrow.size * 0.5
	var arrow_x := _destination.position.x - (17.0 if single_player else 11.5)
	_arrow.position = Vector2(arrow_x, natural.y * 0.5) - _arrow.pivot_offset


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
