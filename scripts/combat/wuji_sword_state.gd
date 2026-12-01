extends RefCounted
## One deployment's sword intent, formation clock and threshold shield.
## Contains no reference to its owner or the shared ability Resources.

var intent := 0
var casting := false
var center := Vector2.ZERO
var elapsed := 0.0
var waves_released := 0
var blades_assigned: Dictionary[int, int] = {}
var cooldown_left := 0.0
var shield_used := false
var shield_pending := false


func clear() -> void:
	intent = 0
	casting = false
	center = Vector2.ZERO
	elapsed = 0.0
	waves_released = 0
	blades_assigned.clear()
	cooldown_left = 0.0
	shield_used = false
	shield_pending = false
