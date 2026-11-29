extends Resource
## Fixed-view drawing scales. Unit sizes are relative to the original artwork.
## The simulation, portraits and animation preview do not use these values.

const Stats := preload("res://scripts/combat/unit_stats.gd")
const WIDE_TAGS := Stats.Tag.LARGE | Stats.Tag.CAVALRY | Stats.Tag.SIEGE

@export_range(0.5, 3.0, 0.0001) var infantry_scale := 1.0
@export_range(0.5, 3.0, 0.0001) var shield_knight_scale := 1.0
@export_range(0.5, 3.0, 0.0001) var wide_unit_scale := 1.0
@export_range(1.0, 3.0, 0.01) var health_bar_width_scale_limit := 1.45
@export_range(1.0, 1.25, 0.01) var castle_scale := 1.0
@export_range(0.75, 1.5, 0.01) var starwell_scale := 1.0


func troop_scale(stats: Stats) -> float:
	if stats.id == &"knight":
		return shield_knight_scale
	if (stats.tags & WIDE_TAGS) != 0 or stats.layer == Stats.AIR:
		return wide_unit_scale
	return infantry_scale
