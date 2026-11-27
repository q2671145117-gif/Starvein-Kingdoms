extends Resource
## Fractions of the normal attack clock, including changes of speed during a swing.
const BOUNDARY_EPSILON := 1e-9

@export_range(0.001, 0.999, 0.001) var hit_ratio := 0.30
## The last swing pose must follow impact, including when editing the hit point first.
@export_range(0.002, 1.0, 0.001) var follow_through_end_ratio := 0.65:
	get:
		return maxf(follow_through_end_ratio, hit_ratio + 0.001)
enum TargetRule { CONTACT, RELEASE, PATIENT }
@export var target_rule: TargetRule = TargetRule.CONTACT
## Only grounded contact attackers that need to close on retreating targets use this forecast.
@export var anticipate_retreat := false
@export var move_during_swing := false
@export var animation_key: StringName
