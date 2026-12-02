extends Control
## The fixed painting and all overlay placements use the same 1920 × 1080 canvas.

const ART_SIZE := Vector2(1920, 1080)
const FAR_HOME := Vector2(177, 655)
const NEAR_HOME := Vector2(1000, 716)

@export_range(0.0, 1.0) var wind_phase := 0.0:
	set(value):
		wind_phase = value
		if is_node_ready():
			_pose(value)

@onready var world: Node2D = $World
@onready var far_mist: Sprite2D = $World/FarMist
@onready var near_mist: Sprite2D = $World/NearMist
@onready var flowers: Sprite2D = $World/Harebells
@onready var daylight: ShaderMaterial = $World/Painting.material


func _ready() -> void:
	resized.connect(_fit_world)
	_fit_world()
	_pose(wind_phase)


func _fit_world() -> void:
	var cover := maxf(size.x / ART_SIZE.x, size.y / ART_SIZE.y)
	world.scale = Vector2.ONE * cover
	world.position = (size - ART_SIZE * cover) * 0.5


func _pose(phase: float) -> void:
	var cycle := TAU * phase
	far_mist.position = FAR_HOME + Vector2(56.0 * sin(cycle + 0.35), 3.0 * sin(2.0 * cycle))
	near_mist.position = NEAR_HOME + Vector2(86.0 * sin(2.0 * cycle - 0.4), 6.0 * sin(3.0 * cycle))
	near_mist.self_modulate.a = 0.24 + 0.035 * sin(3.0 * cycle + 0.8)
	flowers.rotation = 0.018 * sin(18.0 * cycle) + 0.006 * sin(36.0 * cycle + 0.4)
	daylight.set_shader_parameter(&"daylight", 0.5 + 0.5 * sin(3.0 * cycle))
	_falling_petal($World/PetalA, fposmod(phase * 6.0 + 0.27, 1.0), Vector2(165, 346), Vector2(301, 291))
	_falling_petal($World/PetalB, fposmod(phase * 5.0 + 0.71, 1.0), Vector2(51, 536), Vector2(306, 250))


func _falling_petal(petal: Sprite2D, travel: float, start: Vector2, distance: Vector2) -> void:
	# Each passage vanishes in the wind before the track wraps to the tree canopy.
	var arc := Vector2(14.0 * sin(TAU * travel * 2.0), 9.0 * sin(TAU * travel))
	petal.position = start + distance * travel + arc
	petal.rotation = 0.6 * sin(TAU * travel * 2.0)
	petal.self_modulate.a = 0.74 * smoothstep(0.0, 0.17, travel) * (1.0 - smoothstep(0.73, 1.0, travel))
