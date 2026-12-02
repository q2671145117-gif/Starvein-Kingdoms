extends Node2D
## One battlefield-local pool. Every displayed value is reported after the model settles it.
const Simulation := preload("res://scripts/combat/simulation.gd")
const CastleLayout := preload("res://scripts/visuals/castle_visual_layout.gd")
const NUMBER_FONT := preload("res://assets/fonts/interface.otf")
const Mode := Simulation.Rules.CombatTextMode
const FULL_LIMIT := 16
const SIMPLE_LIMIT := 5
const MERGE_SECONDS := 0.28
const RISE := 34.0
const CREST := preload("res://starvein-ui/stage5_badges/era_knight.png")
const MARGIN := Vector2(6, 3)
# Prefer the contact column; fan out around it only when another caption owns the path.
const CANDIDATES := [Vector2.ZERO, Vector2(-82,-8), Vector2(82,-8), Vector2(0,-94),
	Vector2(-108,-94), Vector2(108,-94), Vector2(-150,0), Vector2(150,0)]
enum Attribute { SIZE, INK, PRIORITY, PEAK }
const STYLE := {
	&"damage": [27, Color("#fff9e9"), 0, 1.12],
	&"heavy": [36, Color("#ffc47a"), 2, 1.24],
	&"hero_skill": [43, Color("#ffe38b"), 4, 1.32],
	&"heal": [30, Color("#adffbd"), 3, 1.09],
	&"shield": [30, Color("#a1edff"), 3, 1.09],
	&"block": [25, Color.WHITE, 1, 1.07],
}
const SHADOW := Vector2(1.5, 2.5)
const STROKE := 4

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
	var content_width: float
	var text_origin: Vector2
	var crest_size: float
	var inner_width: float

var _pool: Array[Entry] = []
var _model: Simulation
var _caption_anchor: Callable


func bind(model: Simulation, visual_caption_anchor: Callable) -> void:
	if _model and _model.damage_settled.is_connected(_damage):
		_model.damage_settled.disconnect(_damage)
		_model.castle_damage_settled.disconnect(_castle_damage)
		_model.health_restored.disconnect(_heal)
		_model.blessing_shield_applied.disconnect(_shield)
		_model.skill_performed.disconnect(_skill)
	_model = model
	_caption_anchor = visual_caption_anchor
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
	var point: Vector2 = _caption_anchor.call(unit)
	return point + Vector2.UP * 34.0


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
			_measure(entry)
			queue_redraw()
			return
		if STYLE[kind][Attribute.PRIORITY] > STYLE[entry.kind][Attribute.PRIORITY]:
			if replace == null or STYLE[entry.kind][Attribute.PRIORITY] < STYLE[replace.kind][Attribute.PRIORITY] or (STYLE[entry.kind][Attribute.PRIORITY] == STYLE[replace.kind][Attribute.PRIORITY] and entry.age > replace.age):
				replace = entry
	var chosen := spare if spare else replace
	if chosen == null:
		return
	# Include the maximum pop, outline, shadow and full rising path in the reservation.
	var style: Array = STYLE[kind]
	var font_size: int = style[Attribute.SIZE]
	var caption := _caption(kind, amount)
	var natural_width := _width(kind, caption, font_size)
	var inner_width := maxf(natural_width, 2.3 * font_size) if kind != &"block" else natural_width
	var height := NUMBER_FONT.get_height(font_size) if kind != &"block" else float(font_size)
	var extent := Vector2(inner_width + 2 * STROKE + SHADOW.x, height + 2 * STROKE + SHADOW.y) * float(style[Attribute.PEAK])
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
		chosen.inner_width = inner_width
		_measure(chosen)
		chosen.age = 0.0
		chosen.lifetime = 0.88 if kind == &"hero_skill" else 0.76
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


func _width(kind: StringName, caption: String, font_size: int) -> float:
	if kind == &"block":
		return float(font_size)
	var width := NUMBER_FONT.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	if kind == &"shield":
		width += font_size + 4.0
	return width


func _measure(entry: Entry) -> void:
	# Font metrics are sampled at settlement or merge time, never every frame.
	var font_size: int = STYLE[entry.kind][Attribute.SIZE]
	entry.caption = _caption(entry.kind, entry.amount)
	entry.content_width = _width(entry.kind, entry.caption, font_size)
	entry.crest_size = float(font_size) if entry.kind == &"shield" or entry.kind == &"block" else 0.0
	var left := -0.5 * entry.content_width
	if entry.kind == &"shield":
		left += entry.crest_size + 4.0
	entry.text_origin = Vector2(left, (NUMBER_FONT.get_ascent(font_size) - NUMBER_FONT.get_descent(font_size)) * 0.5)


func _impact_scale(kind: StringName, age: float) -> float:
	var peak: float = STYLE[kind][Attribute.PEAK]
	var strong := kind == &"hero_skill" or kind == &"heavy"
	var attack := 0.085 if strong else 0.055
	var release := 0.225 if strong else 0.13
	if age < attack:
		return lerpf(0.88, peak, 1.0 - pow(1.0 - age / attack, 2.0))
	var t := clampf((age - attack) / release, 0.0, 1.0)
	# One damped rebound after strong hits. The number rests at exactly 1 thereafter.
	var settle := (1.0 - t) * (1.0 - t)
	if strong:
		settle *= cos(PI * t)
	return 1.0 + (peak - 1.0) * settle


func _draw() -> void:
	for entry in _pool:
		if not entry.active:
			continue
		var t := entry.age / entry.lifetime
		var point := entry.start - Vector2(0, RISE * (1.0 - (1.0 - t) ** 2))
		# A large merged result stays in its existing reserved column.
		var scale_factor := _impact_scale(entry.kind, entry.age) * minf(1.0, entry.inner_width / entry.content_width)
		draw_set_transform(point, 0, Vector2.ONE * scale_factor)
		var ink: Color = STYLE[entry.kind][Attribute.INK]
		ink.a = 1.0 - smoothstep(0.66, 1.0, t)
		if entry.crest_size > 0.0:
			var rect := Rect2(Vector2(-entry.content_width, -entry.crest_size) * 0.5, Vector2.ONE * entry.crest_size)
			draw_texture_rect(CREST, rect, false, Color(1,1,1,ink.a))
		if not entry.caption.is_empty():
			var size_px: int = STYLE[entry.kind][Attribute.SIZE]
			var shadow := Color(0.09, 0.10, 0.17, ink.a * 0.69)
			var border := Color(0.14, 0.11, 0.19, ink.a)
			draw_string_outline(NUMBER_FONT, entry.text_origin + SHADOW, entry.caption, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, STROKE + 1, shadow)
			draw_string_outline(NUMBER_FONT, entry.text_origin, entry.caption, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, STROKE, border)
			draw_string(NUMBER_FONT, entry.text_origin, entry.caption, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, ink)
	draw_set_transform(Vector2.ZERO)
