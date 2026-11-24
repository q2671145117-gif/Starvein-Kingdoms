extends Resource
## A roster entry. The simulation reads these values for both kingdoms.

@export var id: StringName
@export var display_name: String
@export_range(1, 500) var max_hp: int = 50
@export_range(1, 100) var damage: int = 10
@export_range(0, 30) var defense: int = 0
@export_range(36, 500) var reach: float = 50.0
@export_range(10, 500) var speed: float = 100.0
@export_range(0.1, 10.0) var interval: float = 1.0
@export_range(1, 10) var cost: int = 2
@export_range(0, 200) var splash: float = 0.0
