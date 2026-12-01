extends RefCounted
## One kingdom's work in progress, one spare ore and one bound question.
## Zero means empty. Ore IDs come from the match so stale input cannot cross sides or resets.

var prepared_id := 0
var active_id := 0
var _elapsed := 0.0


func advance(delta: float, period: float, next_id: int) -> bool:
	if prepared_id != 0:
		return false
	_elapsed += delta
	if _elapsed + 0.000001 < period:
		return false
	prepared_id = next_id
	_elapsed = 0.0
	return true


func progress(period: float) -> float:
	return 1.0 if prepared_id != 0 else clampf(_elapsed / period, 0.0, 1.0)


func bind_prepared() -> int:
	if active_id != 0 or prepared_id == 0:
		return 0
	active_id = prepared_id
	prepared_id = 0
	return active_id
