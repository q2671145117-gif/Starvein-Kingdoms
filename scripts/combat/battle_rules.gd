extends Resource

@export_range(1, 10) var crystal_limit: int = 10
@export_range(0, 10) var initial_crystals: int = 10
@export_range(0.25, 30.0) var income_interval: float = 3.0
@export_range(1, 1000) var castle_health: int = 120
