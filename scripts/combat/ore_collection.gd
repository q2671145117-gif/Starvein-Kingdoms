extends RefCounted
## One miner transports exactly one bound ore. Travel and digging share the
## teacher's collection period. Loaded travel is a separate, visible journey.

const OUTBOUND := &"outbound"
const MINING := &"mining"
const QUESTION := &"question"
const RETURNING := &"returning"
const REVEAL := &"reveal"
const OUTBOUND_SHARE := 0.24
const MAX_OUTBOUND_SECONDS := 1.2
const RETURN_SECONDS := 1.5
const EPSILON := 0.000001

var phase: StringName = OUTBOUND
var active_id := 0
var result: StringName = &""
var last_deposit_id := 0
var last_hero_gain := 0
var _elapsed := 0.0


func outbound_seconds(period: float) -> float:
	return minf(period * OUTBOUND_SHARE, MAX_OUTBOUND_SECONDS)


## A single clock covers both legs, so crossing the outbound boundary does
## not discard a fractional physics step or extend the teacher's total period.
func advance_to_ore(delta: float, period: float) -> bool:
	_elapsed += delta
	if _elapsed + EPSILON >= period:
		phase = QUESTION
		return true
	if _elapsed + EPSILON >= outbound_seconds(period):
		phase = MINING
	return false


func finish_question(outcome: StringName) -> void:
	result = outcome
	_elapsed = 0.0
	phase = REVEAL if outcome == &"missed" else RETURNING


func advance_return(delta: float) -> bool:
	_elapsed += delta
	return _elapsed + EPSILON >= RETURN_SECONDS


func depart() -> void:
	active_id = 0
	result = &""
	_elapsed = 0.0
	phase = OUTBOUND


## A rejected ore never enters the cart. The miner is already at the site
## and starts digging there without a visual jump or another outbound journey.
func resume_mining(period: float) -> void:
	active_id = 0
	result = &""
	_elapsed = outbound_seconds(period)
	phase = MINING


func collection_progress(period: float) -> float:
	if phase == QUESTION:
		return 1.0
	if phase == OUTBOUND or phase == MINING:
		return clampf(_elapsed / period, 0.0, 1.0)
	return 0.0


func phase_progress(period: float) -> float:
	match phase:
		OUTBOUND:
			return clampf(_elapsed / outbound_seconds(period), 0.0, 1.0)
		MINING:
			var travel := outbound_seconds(period)
			return clampf((_elapsed - travel) / (period - travel), 0.0, 1.0)
		RETURNING:
			return clampf(_elapsed / RETURN_SECONDS, 0.0, 1.0)
	return 1.0
