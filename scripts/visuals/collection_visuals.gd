extends Node2D
## Collectors use the simulation's actual ore phase and phase progress.
## The component only draws; it does not create timers, ore or combat units.

const Simulation := preload("res://scripts/combat/simulation.gd")
const SiteArt := preload("res://scripts/visuals/collection_site_art.gd")
const CastleLayout := preload("res://scripts/visuals/castle_visual_layout.gd")
const CLIP := &"collect"
const FOOT_SHADOW := preload("res://resources/visuals/collection/foot_shadow.tres")
const CHIPPING_STONE := preload("res://assets/art/units/golem/terra/rock_chip.png")
const PROFILES: Array[SiteArt] = [preload("res://resources/visuals/collection/knight.tres"),
	preload("res://resources/visuals/collection/magic.tres"), preload("res://resources/visuals/collection/legendary.tres")]

const ARC_SECONDS := 0.59
const ARC_LAG := 0.09
const FLASH_SECONDS := 0.86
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


func deposit_anchor(side: int) -> Vector2:
	return _side_point(side, PROFILES[_model.ages[side]].site_ground)


func mine_contact(side: int) -> Vector2:
	var profile := PROFILES[_model.ages[side]]
	var size := profile.mine.get_size() * (profile.mine_width / profile.mine.get_width())
	var offset := size * (profile.mine_contact_uv - profile.mine_ground_uv)
	# Put the working seam toward its castle and keep the outcrop outside the combat field.
	offset.x = -offset.x
	return _side_point(side, profile.site_ground + offset)


func delivery_anchor(side: int) -> Vector2:
	var facing := 1.0 if side == Simulation.BLUE else -1.0
	return CastleLayout.gate_floor(side, _model.ages[side]) + Vector2(facing * 18, 12)


static func _side_point(side: int, blue_point: Vector2) -> Vector2:
	return blue_point if side == Simulation.BLUE else Vector2(CastleLayout.WIDTH - blue_point.x, blue_point.y)


func _working_foot(side: int) -> Vector2:
	var profile := PROFILES[_model.ages[side]]
	var frame := profile.mining_frames.get_frame_texture(CLIP, profile.impact_frame)
	var size := frame.get_size() * (profile.mining_height / frame.get_height())
	var reach := (profile.mining_contact_uv - profile.mining_foot_uv) * size
	if side == Simulation.BLUE:
		reach.x = -reach.x
	return mine_contact(side) - reach


func worker_foot(side: int) -> Vector2:
	var foot := _working_foot(side)
	var phase := _model.collection_phase(side)
	if phase == &"outbound" or phase == &"returning":
		var travel := _model.collection_phase_progress(side)
		var from_gate := travel if phase == &"outbound" else 1.0 - travel
		# One shallow arc on the grass, with matching ends in both directions.
		foot = delivery_anchor(side).lerp(foot, from_gate)
		foot.y += sin(PI * from_gate) * 7.0
	return foot


func worker_has_ore(side: int) -> bool:
	return _model.collection_phase(side) in [&"question", &"returning"]


func _mining_frame_time(side: int) -> float:
	var profile := PROFILES[_model.ages[side]]
	var count := profile.mining_frames.get_frame_count(CLIP)
	# Fit complete authored gestures into the remaining model phase. The
	# approach time is also in the collection clock, so remove it first.
	var phase_progress := _model.collection_phase_progress(side)
	var clock_progress := _model.collection_progress(side)
	var remaining := (1.0 - clock_progress) * _model.rules.collection_seconds
	var mining_seconds := remaining / maxf(1.0 - phase_progress, 0.000001)
	var clip_seconds := count / profile.mining_frames.get_animation_speed(CLIP)
	var cycles := maxi(1, roundi(snappedf(mining_seconds / clip_seconds, 0.0001)))
	return phase_progress * cycles * count


func mining_frame_index(side: int) -> int:
	if _model.collection_phase(side) != &"mining":
		return 0
	var count := PROFILES[_model.ages[side]].mining_frames.get_frame_count(CLIP)
	return floori(_mining_frame_time(side)) % count


func travel_frame_index(side: int) -> int:
	var phase := _model.collection_phase(side)
	if phase != &"outbound" and phase != &"returning":
		return 0
	var profile := PROFILES[_model.ages[side]]
	var returning := phase == &"returning"
	var strip := profile.haul_strip if returning else profile.walk_strip
	var stride := profile.haul_stride if returning else profile.walk_stride
	var cell := strip.get_height()
	@warning_ignore("integer_division")
	var count := strip.get_width() / cell
	# Match each planted-foot pass (and the cart rim) to the lateral distance.
	# The model owns pause, travel duration and the transition to mining or deposit.
	var distance := absf(delivery_anchor(side).x - _working_foot(side).x) * _model.collection_phase_progress(side)
	var stride_on_screen := stride * profile.transport_height / cell
	return floori(distance * count / stride_on_screen) % count


func _draw() -> void:
	if not _model:
		return
	for side in 2:
		_draw_site(side, PROFILES[_model.ages[side]])


func _draw_site(side: int, profile: SiteArt) -> void:
	var face_left := side == Simulation.BLUE
	var phase := _model.collection_phase(side)
	var size := profile.mine.get_size() * (profile.mine_width / profile.mine.get_width())
	_draw_anchored(profile.mine, deposit_anchor(side), size, profile.mine_ground_uv, face_left)

	var foot := worker_foot(side)
	var count := profile.mining_frames.get_frame_count(CLIP)
	var cycle := fposmod(_mining_frame_time(side), float(count)) if phase == &"mining" else 0.0
	var sprite := profile.mining_frames.get_frame_texture(CLIP, floori(cycle))
	var foot_uv := profile.mining_foot_uv
	var height := profile.mining_height
	var loaded := worker_has_ore(side)
	var moving := phase == &"outbound" or phase == &"returning"
	var source := Rect2(Vector2.ZERO, sprite.get_size())
	if moving or loaded:
		height = profile.transport_height
		foot_uv = profile.transport_foot_uv
		if loaded:
			face_left = not face_left
		if moving:
			sprite = profile.haul_strip if loaded else profile.walk_strip
			var cell := sprite.get_height()
			source = Rect2(travel_frame_index(side) * cell, 0, cell, cell)
		else:
			sprite = profile.transport
			source = Rect2(Vector2.ZERO, sprite.get_size())
	size = source.size * (height / source.size.y)
	var shadow_size := Vector2(size.x * (0.63 if loaded else 0.48), height * 0.13)
	var shadow_center := foot
	if loaded:
		shadow_center.x += (0.5 - foot_uv.x) * size.x * (-1.0 if face_left else 1.0)
	draw_texture_rect(FOOT_SHADOW, Rect2(shadow_center - shadow_size * 0.5, shadow_size), false)
	_draw_anchored(sprite, foot, size, foot_uv, face_left, source)
	var contact := mine_contact(side)
	if phase == &"mining":
		_draw_contact(side, profile, contact, cycle, count)
	var harvest := 1.0 - clampf((_time - _collected_at[side]) / FLASH_SECONDS, 0.0, 1.0)
	if harvest > 0.0:
		_paint(self, profile.raw_ore, contact - Vector2(0, 12 + 18 * (1.0 - harvest)), 17,
				Color(Color.WHITE, harvest))
	var tint := (BLUE if side == Simulation.BLUE else RED).lerp(profile.accent, 0.45)
	_draw_delivery_feedback(side, profile, tint)


func _draw_anchored(art: Texture2D, at: Vector2, size: Vector2, anchor_uv: Vector2, face_left: bool,
		source := Rect2()) -> void:
	draw_set_transform(at, 0.0, Vector2(-1.0 if face_left else 1.0, 1.0))
	var dest := Rect2(-size * anchor_uv, size)
	if source.has_area():
		draw_texture_rect_region(art, dest, source)
	else:
		draw_texture_rect(art, dest, false)
	draw_set_transform(Vector2.ZERO)


func _draw_contact(side: int, profile: SiteArt, at: Vector2, cycle: float, count: int) -> void:
	var since_impact := cycle - profile.impact_frame
	var forward := -1.0 if side == Simulation.BLUE else 1.0
	if _model.ages[side] == Simulation.Rules.Age.KNIGHT:
		if since_impact < 0.0 or since_impact >= 2.4:
			return
		var t := since_impact / 2.4
		var chip := at + Vector2(-forward * (3.0 + 20.0 * t), t * (-47.0 + 63.0 * t))
		var facet := at + Vector2(forward * 12.0 * t, t * (-62.0 + 48.0 * t))
		_paint(self, CHIPPING_STONE, chip, 9.0 - 3.0 * t, Color(Color.WHITE, 1.0 - t))
		_paint(self, profile.raw_ore, facet, 8.0 - 2.0 * t, Color(Color.WHITE, 1.0 - t))
		return
	# In the supplied frames the spell travels all the way to the seam.
	# Lift a crystal from that very seam; the rest of the spell is baked art.
	var t := clampf(inverse_lerp(float(profile.impact_frame) - 1.0, float(count), cycle), 0.0, 1.0)
	if t <= 0.0:
		return
	var highest := 20.0 if _model.ages[side] == Simulation.Rules.Age.MAGIC else 30.0
	var lift := at + Vector2(-forward * 8.0 * t, -highest * smoothstep(0.0, 1.0, t))
	_paint(self, profile.raw_ore, lift, lerpf(6.0, 13.0, t), Color(Color.WHITE, sin(PI * t) * 0.88))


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
			var ore := mine_contact(side) - Vector2(0, 10 + alpha * 8)
			_paint(self, profile.raw_ore, ore, 20, Color(Color.WHITE, alpha * 0.7))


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
