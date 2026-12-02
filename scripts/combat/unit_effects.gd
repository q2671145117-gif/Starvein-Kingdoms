extends RefCounted
## Runtime effects belong to one mobile unit and advance only on the formal battle clock.
## Refreshing a burn preserves the time until its next pulse.

var frost_left := 0.0
var frost_speed := 1.0
var frost_interval := 1.0
var burn_left := 0.0
var _burn_source: WeakRef
var _burn_tick_left := 0.0
var _burn_interval := 0.0
var _burn_damage := 0.0
var shield_hp := 0.0
var shield_left := 0.0
## Positive pool increase from the last accepted shield, excluding duration-only refreshes.
var last_shield_gain := 0.0
var ward_left := 0.0
var _ward_reduction := 0.0
var threat_left := 0.0
var engaged_left := 0.0
var storm_left := 0.0
var barrier_left := 0.0
var blessing_left := 0.0
var dome_left := 0.0
var shelter_left := 0.0
var sword_hits := 0
var judgment_left := 0.0
var chain_left := 0.0
var breath_left := 0.0
var siege_left := 0.0


func advance(delta: float) -> float:
	frost_left = maxf(0.0, frost_left - delta)
	if frost_left <= 0.000001:
		frost_speed = 1.0
		frost_interval = 1.0
	shield_left = maxf(0.0, shield_left - delta)
	if shield_left <= 0.000001:
		shield_hp = 0.0
	ward_left = maxf(0.0, ward_left - delta)
	if ward_left <= 0.000001:
		_ward_reduction = 0.0
	threat_left = maxf(0.0, threat_left - delta)
	engaged_left = maxf(0.0, engaged_left - delta)
	judgment_left = maxf(0.0, judgment_left - delta)
	chain_left = maxf(0.0, chain_left - delta)
	breath_left = maxf(0.0, breath_left - delta)
	siege_left = maxf(0.0, siege_left - delta)
	storm_left = maxf(0.0, storm_left - delta)
	barrier_left = maxf(0.0, barrier_left - delta)
	blessing_left = maxf(0.0, blessing_left - delta)
	dome_left = maxf(0.0, dome_left - delta)
	shelter_left = maxf(0.0, shelter_left - delta)
	if burn_left <= 0.0:
		return 0.0
	var source = _burn_source.get_ref()
	if source == null or source.hp <= 0.0:
		clear_burn()
		return 0.0
	_burn_tick_left -= minf(delta, burn_left)
	burn_left = maxf(0.0, burn_left - delta)
	var damage := 0.0
	while _burn_tick_left <= 0.000001:
		damage += _burn_damage
		_burn_tick_left += _burn_interval
	if burn_left <= 0.000001:
		clear_burn()
	return damage


func chill(duration: float, speed_factor: float, interval_factor: float) -> void:
	if frost_left > 0.000001 and (speed_factor > frost_speed or interval_factor < frost_interval):
		return
	frost_left = duration
	frost_speed = speed_factor
	frost_interval = interval_factor


func ignite(source: RefCounted, duration: float, interval: float, damage: float) -> void:
	if interval <= 0.0 or duration <= 0.0:
		return
	if burn_left <= 0.0:
		_burn_tick_left = interval
	burn_left = duration
	_burn_interval = interval
	_burn_damage = damage
	_burn_source = weakref(source)


func clear_burn() -> void:
	burn_left = 0.0
	_burn_source = null


func shield(amount: float, duration: float) -> bool:
	if shield_left > 0.000001 and shield_hp > amount:
		return false
	last_shield_gain = maxf(0.0, amount - shield_hp)
	shield_hp = amount
	shield_left = duration
	return true


func protect(reduction: float, duration: float) -> void:
	_ward_reduction = reduction
	ward_left = duration


## Armor and physical auras are applied per hit before this shared settlement.
func health_damage(amount: float) -> float:
	amount *= 1.0 - _ward_reduction
	var absorbed := minf(shield_hp, amount)
	shield_hp -= absorbed
	if shield_hp <= 0.0:
		shield_left = 0.0
	return amount - absorbed
