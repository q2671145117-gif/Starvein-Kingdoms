extends Node2D
## Temporary collection props use the existing painted rocks and crystal prints.
## The component reads the simulation, holds only visual clocks and owns no inputs.

const Simulation := preload("res://scripts/combat/simulation.gd")
const SiteArt := preload("res://scripts/visuals/collection_site_art.gd")
const FONT := preload("res://assets/fonts/interface.otf")
const PROFILES: Array[SiteArt] = [preload("res://resources/visuals/collection/knight.tres"),
	preload("res://resources/visuals/collection/magic.tres"), preload("res://resources/visuals/collection/legendary.tres")]

const ARC_SECONDS := 0.59
const ARC_LAG := 0.09
const FLASH_SECONDS := 0.86
const INK := Color("#242a43e8")
const BLUE := Color("#a7e8ff")
const RED := Color("#ffd1b3")

class CrystalFlight:
	var side: int
	var segment: int
	var began: float
	var from: Vector2
	var texture: Texture2D
	var strength: float


var _model: Simulation
var _target: Callable
var _overlay: Node2D
var _time := 0.0
var _collected_at := PackedFloat64Array([-INF, -INF])
var _refined_at := PackedFloat64Array([-INF, -INF])
var _result: Array[StringName] = [&"", &""]
var _flights: Array[CrystalFlight] = []
var _settled := false


func bind(model: Simulation, crystal_target: Callable, overlay: Node2D) -> void:
	if _model:
		_model.ore_collected.disconnect(_on_collected)
		_model.refinement_finished.disconnect(_on_refined)
	if _overlay:
		_overlay.draw.disconnect(_draw_crystals)
	_model = model
	_target = crystal_target
	_overlay = overlay
	_model.ore_collected.connect(_on_collected)
	_model.refinement_finished.connect(_on_refined)
	_overlay.draw.connect(_draw_crystals)
	reset_visuals()


func reset_visuals() -> void:
	_time = 0.0
	_settled = false
	_flights.clear()
	_collected_at.fill(-INF)
	_refined_at.fill(-INF)
	_result.fill(&"")
	_redraw()


func advance_visuals(delta: float) -> void:
	if not _model or _settled:
		return
	if _model.winner != -1:
		reset_visuals()
		_settled = true
		return
	if _model.paused or delta <= 0.0:
		return
	_time += delta
	while not _flights.is_empty() and _time - _flights.front().began >= ARC_SECONDS:
		_flights.pop_front()
	_redraw()


func _redraw() -> void:
	queue_redraw()
	if _overlay:
		_overlay.queue_redraw()


func _on_collected(side: int, _ore_id: int) -> void:
	_collected_at[side] = _time
	queue_redraw()


func _on_refined(side: int, _ore_id: int, result: StringName, crystals_added: int) -> void:
	_refined_at[side] = _time
	_result[side] = result
	var first_segment := _model.crystals[side] - crystals_added
	var profile := PROFILES[_model.ages[side]]
	for index in crystals_added:
		var flight := CrystalFlight.new()
		flight.side = side
		flight.segment = first_segment + index
		flight.began = _time + ARC_LAG * index
		flight.from = to_global(refinery_anchor(side) + Vector2(0, -35))
		flight.texture = profile.refined_crystal
		flight.strength = 0.72 if result == &"corrected" else 1.0
		_flights.append(flight)
	_redraw()


static func deposit_anchor(side: int) -> Vector2:
	return Vector2(342.0 if side == Simulation.BLUE else 1578.0, 707.0)


static func refinery_anchor(side: int) -> Vector2:
	return Vector2(492.0 if side == Simulation.BLUE else 1428.0, 707.0)


func _draw() -> void:
	if not _model:
		return
	for side in 2:
		_draw_site(side, PROFILES[_model.ages[side]])


func _draw_site(side: int, profile: SiteArt) -> void:
	var deposit := deposit_anchor(side)
	var refinery := refinery_anchor(side)
	var ready := _model.has_prepared_ore(side)
	var progress := clampf(_model.collection_progress(side), 0.0, 1.0)
	var tint := (BLUE if side == Simulation.BLUE else RED).lerp(profile.accent, 0.45)
	var harvest := 1.0 - clampf((_time - _collected_at[side]) / FLASH_SECONDS, 0.0, 1.0)
	var refined := 1.0 - clampf((_time - _refined_at[side]) / FLASH_SECONDS, 0.0, 1.0)
	var refining := refined > 0 and _result[side] in [&"correct", &"corrected"]
	_paint(self, profile.stone, deposit - Vector2(0, 19), 96)
	if ready or harvest > 0:
		var ore_alpha := 1.0 if ready else harvest
		_paint(self, profile.raw_ore, deposit + Vector2(19, -43), 28 + harvest * 4, Color(tint, ore_alpha))
	# Optional original worker animation is separate from the army roster.
	if profile.worker_frames:
		var action: StringName = &"idle" if ready else &"collect"
		var elapsed := _time
		if harvest > 0:
			action = &"carry"
			elapsed -= _collected_at[side]
		_paint(self, _frame(profile.worker_frames, action, elapsed), deposit - Vector2(34, 40), 46)

	_paint(self, profile.stone, refinery - Vector2(0, 14), 72, Color("#c8c2cf"))
	var rim := profile.refinery
	if profile.refinery_frames:
		var action: StringName = &"refine" if refining else &"idle"
		rim = _frame(profile.refinery_frames, action, _time - _refined_at[side] if refining else _time)
	var gain := 0.0
	if refining:
		gain = refined * (0.38 if _result[side] == &"corrected" else 0.57)
	_paint(self, rim, refinery - Vector2(0, 30), 74 + gain * 8, Color(tint.lightened(gain * 0.45), 0.71 + gain * 0.49))
	_paint(self, profile.refined_crystal, refinery - Vector2(0, 39), 27, Color(Color.WHITE, 0.32 + gain))
	if not _model.active_questions[side].is_empty():
		_paint(self, profile.raw_ore, refinery + Vector2(27, -19), 22, Color(tint, 0.95))
	_draw_legend(deposit, profile.deposit_name, tint, progress)
	_draw_legend(refinery, profile.refinery_name, tint, -1)
	if refined > 0.0:
		var label := ""
		match _result[side]:
			&"corrected": label = "做对了"
			&"missed": label = "再试一次"
		if not label.is_empty():
			_text(refinery + Vector2(-70, -75 - 8 * (1.0 - refined)), label, 140, 21, Color(Color("#fff2d3"), refined))


func _draw_legend(at: Vector2, name: String, tint: Color, progress: float) -> void:
	var panel := Rect2(at + Vector2(-54, 0), Vector2(108, 29))
	draw_rect(panel, INK)
	_text(panel.position + Vector2(4, 20), name, 100, 19, tint)
	if progress >= 0:
		var meter := Rect2(panel.position + Vector2(5, 24), Vector2(98, 3))
		draw_rect(meter, Color("#77718e"))
		meter.size.x *= progress
		if meter.size.x > 0.0:
			draw_rect(meter, tint)


func _text(at: Vector2, value: String, width: float, font_size: int, tint: Color) -> void:
	draw_string_outline(FONT, at, value, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, 3, Color(INK, tint.a))
	draw_string(FONT, at, value, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, tint)


static func _frame(frames: SpriteFrames, action: StringName, elapsed: float) -> Texture2D:
	var clip := action if frames.has_animation(action) else &"default"
	if not frames.has_animation(clip):
		return null
	var count := frames.get_frame_count(clip)
	if count <= 0:
		return null
	var step := floori(elapsed * frames.get_animation_speed(clip))
	var index := posmod(step, count) if frames.get_animation_loop(clip) else mini(step, count - 1)
	return frames.get_frame_texture(clip, index)


func _draw_crystals() -> void:
	for flight in _flights:
		var t := (_time - flight.began) / ARC_SECONDS
		if t < 0.0 or t >= 1.0:
			continue
		var to: Vector2 = _target.call(flight.side, flight.segment)
		var at := _overlay.to_local(flight.from.lerp(to, t) - Vector2(0, sin(PI * t) * 54))
		var fade := flight.strength * (1.0 - smoothstep(0.80, 1, t))
		_paint(_overlay, flight.texture, at, lerpf(24.0, 16.0, t), Color(Color.WHITE, fade))


static func _paint(canvas: CanvasItem, art: Texture2D, center: Vector2, width: float, tint := Color.WHITE) -> void:
	if not art:
		return
	var size := art.get_size() * (width / art.get_width())
	canvas.draw_texture_rect(art, Rect2(center - size * 0.5, size), false, tint)
