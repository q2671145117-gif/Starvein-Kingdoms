extends Node2D
## One battlefield-local pool. Every displayed value is reported after the model settles it.
const Simulation := preload("res://scripts/combat/simulation.gd")
const CastleLayout := preload("res://scripts/visuals/castle_visual_layout.gd")
const NUMBER_FONT := preload("res://assets/fonts/interface.otf")
const Mode := Simulation.Rules.CombatTextMode
const FULL_LIMIT := 16
const SIMPLE_LIMIT := 5
const MERGE_SECONDS := 0.28
const RISE := 29.0
const MARGIN := Vector2(6, 3)
const CANDIDATES := [Vector2.ZERO, Vector2(-75,-12), Vector2(75,-12), Vector2(0,-78),
	Vector2(-78,-85), Vector2(78,-85)]
const STYLE := {
	&"damage": [21, Color("#fff8ec"), 0],
	&"heavy": [28, Color("#ffbf78"), 2],
	&"hero_skill": [34, Color("#ffdf73"), 4],
	&"heal": [26, Color("#a6ffc1"), 3],
	&"shield": [25, Color("#8ee5ff"), 3],
	&"block": [21, Color("#c8e8ff"), 1],
}
static var _shield_face := PackedVector2Array([Vector2(-9,-8), Vector2(0,-11), Vector2(9,-8),
	Vector2(8,2), Vector2(5,7), Vector2(0,11), Vector2(-5,7), Vector2(-8,2)])
static var _shield_rim := PackedVector2Array([Vector2(-9,-8), Vector2(0,-11), Vector2(9,-8),
	Vector2(8,2), Vector2(5,7), Vector2(0,11), Vector2(-5,7), Vector2(-8,2), Vector2(-9,-8)])

class Entry:
	var active := false
	var target: int
	var kind: StringName
	var amount: float
	var start: Vector2
	var age: float
	var lifetime: float
	var caption: String
	var reservation: Rect2

var _pool: Array[Entry] = []
var _model: Simulation
var _hit_anchor: Callable


func bind(model: Simulation, visual_hit_point: Callable) -> void:
	if _model and _model.damage_settled.is_connected(_damage):
		_model.damage_settled.disconnect(_damage)
		_model.castle_damage_settled.disconnect(_castle_damage)
		_model.health_restored.disconnect(_heal)
		_model.blessing_shield_applied.disconnect(_shield)
		_model.skill_performed.disconnect(_skill)
	_model = model
	_hit_anchor = visual_hit_point
	if _pool.is_empty():
		for i in FULL_LIMIT:
			_pool.append(Entry.new())
	reset()
	if model.rules.combat_text_mode == Mode.OFF:
		return
	model.damage_settled.connect(_damage)
	model.castle_damage_settled.connect(_castle_damage)
	model.health_restored.connect(_heal)
	model.blessing_shield_applied.connect(_shield)
	model.skill_performed.connect(_skill)


func _at(unit: Simulation.Unit) -> Vector2:
	var point: Vector2 = _hit_anchor.call(unit)
	return point + Vector2.UP * 36.0


func _damage(unit: Simulation.Unit, hp_lost: float, kind: StringName, blocked: bool) -> void:
	var point := _at(unit)
	if hp_lost > 0:
		_present(unit.serial, point, kind, hp_lost)
	if blocked:
		_present(unit.serial, point, &"block", 0)


func _castle_damage(side: int, hp_lost: int, contact: Vector2, kind: StringName) -> void:
	var point := CastleLayout.gate_impact(side, contact, _model.ages[side])
	_present(-1 - side, point, kind, hp_lost)


func _heal(unit: Simulation.Unit, gained: float) -> void:
	_present(unit.serial, _at(unit), &"heal", gained)


func _shield(_caster: Simulation.Unit, target: Simulation.Unit) -> void:
	if target.effects.last_shield_gain > 0.0:
		_present(target.serial, _at(target), &"shield", target.effects.last_shield_gain)


func _skill(caster: Simulation.Unit, action: StringName) -> void:
	if action == &"sword_guard" or action == &"barrier":
		_shield(caster, caster)


func reset() -> void:
	for entry in _pool:
		entry.active = false
	queue_redraw()


func advance(delta: float) -> void:
	var dirty := false
	for entry in _pool:
		if entry.active:
			dirty = true
			entry.age += delta
			entry.active = entry.age < entry.lifetime
	if dirty:
		queue_redraw()


func active_count() -> int:
	var count := 0
	for entry in _pool:
		if entry.active:
			count += 1
	return count


## A read-only sample for runtime verification, separate from the settlement stream.
func visible_entries() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry in _pool:
		if entry.active:
			result.append({"target": entry.target, "kind": entry.kind, "amount": entry.amount,
				"position": entry.start, "region": entry.reservation})
	return result


func _present(target: int, at: Vector2, kind: StringName, amount: float) -> void:
	var mode := _model.rules.combat_text_mode
	if mode == Mode.OFF:
		return
	var limit := SIMPLE_LIMIT if mode == Mode.SIMPLE else FULL_LIMIT
	var spare: Entry
	var replace: Entry
	for i in limit:
		var entry := _pool[i]
		if not entry.active:
			if spare == null:
				spare = entry
			continue
		if entry.target == target and entry.kind == kind and entry.age <= MERGE_SECONDS:
			entry.amount += amount
			entry.caption = _caption(kind, entry.amount)
			queue_redraw()
			return
		if STYLE[kind][2] > STYLE[entry.kind][2]:
			if replace == null or STYLE[entry.kind][2] < STYLE[replace.kind][2] or (STYLE[entry.kind][2] == STYLE[replace.kind][2] and entry.age > replace.age):
				replace = entry
	var chosen := spare if spare else replace
	if chosen == null:
		return
	# Reserve the whole upward path, including the heavy-hit pop and a 3-digit decimal.
	# A merge never changes the occupied region or displaces neighbouring captions.
	var extent := Vector2(26, 29) if kind == &"block" else Vector2(STYLE[kind][0] * 3.8, STYLE[kind][0] * 1.48)
	var bounds := Rect2(Vector2(12, 136), (get_parent() as Control).size - Vector2(24, 148))
	for offset: Vector2 in CANDIDATES:
		var center := (at + offset).clamp(bounds.position + extent * 0.5 + Vector2(0, RISE), bounds.end - extent * 0.5)
		var region := Rect2(center - extent * 0.5 - Vector2(0, RISE), extent + Vector2(0, RISE)).grow_individual(MARGIN.x, MARGIN.y, MARGIN.x, MARGIN.y)
		var free := true
		for other in _pool:
			if other != chosen and other.active and region.intersects(other.reservation):
				free = false
				break
		if not free:
			continue
		chosen.target = target
		chosen.kind = kind
		chosen.amount = amount
		chosen.caption = _caption(kind, amount)
		chosen.age = 0.0
		chosen.lifetime = 0.82 if kind == &"hero_skill" else 0.70
		chosen.reservation = region
		chosen.start = center
		chosen.active = true
		queue_redraw()
		return


func _caption(kind: StringName, amount: float) -> String:
	if kind == &"block":
		return ""
	var prefix := "+" if kind in [&"heal", &"shield"] else "−"
	if amount > 0.0 and amount < 0.01:
		return "<0.01"
	var rounded := snappedf(amount, 0.01)
	if rounded == floorf(rounded):
		return prefix + str(roundi(rounded))
	return prefix + String.num(rounded, 2)


func _draw() -> void:
	for entry in _pool:
		if not entry.active:
			continue
		var t := entry.age / entry.lifetime
		var point := entry.start - Vector2(0, RISE * (1.0 - (1.0 - t) ** 2))
		var pulse := 1.0
		if entry.kind in [&"heavy", &"hero_skill"]:
			pulse += 0.13 * sin(PI * minf(t / 0.33, 1.0))
		draw_set_transform(point, 0, Vector2.ONE * pulse)
		var ink: Color = STYLE[entry.kind][1]
		ink.a = 1.0 - smoothstep(0.56, 1.0, t)
		var outline := Color(0.10, 0.13, 0.20, ink.a)
		if entry.kind == &"block":
			draw_colored_polygon(_shield_face, outline)
			draw_polyline(_shield_rim, ink, 2.5, true)
			draw_line(Vector2(0,-6), Vector2(0,6), ink, 2, true)
		else:
			var font_size: int = STYLE[entry.kind][0]
			var width := NUMBER_FONT.get_string_size(entry.caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			var origin := Vector2(-width * 0.5, (NUMBER_FONT.get_ascent(font_size) - NUMBER_FONT.get_descent(font_size)) * 0.5)
			draw_string_outline(NUMBER_FONT, origin, entry.caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, outline)
			draw_string(NUMBER_FONT, origin, entry.caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)
	draw_set_transform(Vector2.ZERO)
