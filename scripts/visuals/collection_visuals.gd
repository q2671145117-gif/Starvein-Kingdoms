extends Node2D
## Collectors use the simulation's actual ore phase and phase progress.
## The component only draws; it does not create timers, ore or combat units.

const Simulation := preload("res://scripts/combat/simulation.gd")
const SiteArt := preload("res://scripts/visuals/collection_site_art.gd")
const CastleLayout := preload("res://scripts/visuals/castle_visual_layout.gd")
const FONT := preload("res://assets/fonts/interface.otf")
const CHIPPING_STONE := preload("res://assets/art/units/golem/terra/rock_chip.png")
const PROFILES: Array[SiteArt] = [preload("res://resources/visuals/collection/knight.tres"),
	preload("res://resources/visuals/collection/magic.tres"), preload("res://resources/visuals/collection/legendary.tres")]

const ARC_SECONDS := 0.59
const ARC_LAG := 0.09
const FLASH_SECONDS := 0.86
const WORKER_HEIGHT := 82.0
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
		flight.from = to_global(delivery_anchor(side) + Vector2(0, -33))
		flight.texture = profile.refined_crystal
		flight.strength = 0.72 if result == &"corrected" else 1.0
		_flights.append(flight)
	_redraw()


static func deposit_anchor(side: int) -> Vector2:
	return Vector2(342.0 if side == Simulation.BLUE else 1578.0, 707.0)


func delivery_anchor(side: int) -> Vector2:
	var facing := 1.0 if side == Simulation.BLUE else -1.0
	return CastleLayout.gate_floor(side, _model.ages[side]) + Vector2(facing * 18, 12)


func worker_foot(side: int) -> Vector2:
	var progress := _model.collection_phase_progress(side)
	var facing := 1.0 if side == Simulation.BLUE else -1.0
	var threshold := delivery_anchor(side)
	var mine := deposit_anchor(side) + Vector2(-facing * 45, -1)
	match _model.collection_phase(side):
		&"outbound": return threshold.lerp(mine, progress)
		&"returning": return mine.lerp(threshold, progress)
	return mine


func worker_has_ore(side: int) -> bool:
	return _model.collection_phase(side) in [&"question", &"returning"]


func _draw() -> void:
	if not _model:
		return
	for side in 2:
		_draw_site(side, PROFILES[_model.ages[side]])


func _draw_site(side: int, profile: SiteArt) -> void:
	var deposit := deposit_anchor(side)
	var phase := _model.collection_phase(side)
	var stage_progress := _model.collection_phase_progress(side)
	var tint := (BLUE if side == Simulation.BLUE else RED).lerp(profile.accent, 0.45)
	var harvest := 1.0 - clampf((_time - _collected_at[side]) / FLASH_SECONDS, 0.0, 1.0)
	_paint(self, profile.stone, deposit - Vector2(0, 19), 96)
	var facing := 1.0 if side == Simulation.BLUE else -1.0
	if harvest > 0:
		_paint(self, profile.raw_ore, deposit + Vector2(facing * 16, -49 - 9 * (1.0 - harvest)),
				24, Color(tint, harvest))
	if phase == &"mining":
		var strike := fposmod(_time * 1.25, 1.0)
		var chip := deposit + Vector2(-facing * (21 + 22 * strike), -30 - sin(strike * PI) * 26)
		_paint(self, CHIPPING_STONE, chip, 16 - 6 * strike, Color(Color.WHITE, 1.0 - strike))
	_draw_worker(side, profile, phase, stage_progress)
	_draw_legend(deposit, profile.deposit_name, tint, _model.collection_progress(side))
	_draw_delivery_feedback(side, profile, tint)


func _draw_worker(side: int, profile: SiteArt, phase: StringName, progress: float) -> void:
	var art := profile.worker_still
	var step := 0.0
	var action: StringName = &"idle"
	if phase == &"outbound" or phase == &"returning":
		step = sin(PI * progress) * (1.8 + absf(sin(TAU * progress * 4.0)) * 3.0)
		action = &"carry" if phase == &"returning" else &"walk"
	elif phase == &"mining":
		step = absf(sin(_time * 5.5)) * 2.4
		action = &"collect"
	elif phase == &"question":
		action = &"carry"
	if profile.worker_frames:
		var frame := _frame(profile.worker_frames, action, _time)
		if frame:
			art = frame
	if not art:
		return
	var foot := worker_foot(side)
	var facing := 1.0 if side == Simulation.BLUE else -1.0
	if phase == &"returning":
		facing = -facing
	var size := art.get_size() * (WORKER_HEIGHT / art.get_height())
	draw_set_transform(foot, 0.0, Vector2(1, 0.27))
	draw_circle(Vector2.ZERO, 21, Color("#24233370"), true, -1, true)
	draw_set_transform(foot - Vector2(0, step), 0.0, Vector2(facing, 1))
	draw_texture_rect(art, Rect2(Vector2(-size.x * 0.5, -size.y), size), false)
	if worker_has_ore(side):
		_paint(self, profile.raw_ore, Vector2(19, -39), 28, Color(Color.WHITE, 0.99))
	draw_set_transform(Vector2.ZERO)


func _draw_delivery_feedback(side: int, profile: SiteArt, tint: Color) -> void:
	var alpha := 1.0 - clampf((_time - _refined_at[side]) / FLASH_SECONDS, 0.0, 1.0)
	if alpha <= 0.0:
		return
	var at := delivery_anchor(side)
	match _result[side]:
		&"correct", &"corrected":
			var strength := 0.69 if _result[side] == &"corrected" else 1.0
			var center := at - Vector2(0, 33 + (1.0 - alpha) * 13)
			_paint(self, profile.refined_crystal, center, 22 + 6 * alpha, Color(tint.lightened(0.35), alpha * strength))
		&"missed":
			var ore := deposit_anchor(side) - Vector2(0, 43 + alpha * 8)
			_paint(self, profile.raw_ore, ore, 20, Color(Color.WHITE, alpha * 0.7))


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
