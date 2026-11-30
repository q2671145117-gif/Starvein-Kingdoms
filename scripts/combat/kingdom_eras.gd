extends Node2D
## Both buildings are cosmetic subscribers to their kingdom's age and durability.
const CastleLayout := preload("res://scripts/visuals/castle_visual_layout.gd")
const TEAM_SHADER := preload("res://assets/art/castles/team_heraldry.gdshader")
const NAMES := ["骑士时代", "魔法时代", "传奇时代"]
const NUMERALS := ["Ⅰ", "Ⅱ", "Ⅲ"]
const CELEBRATION_SECONDS := 2.4
const FADE_SECONDS := 0.7
const FACE := preload("res://assets/fonts/interface.otf")
const ARCANE := Color("#ad91ff")
const CELESTIAL := Color("#ffde84")
const DURABILITY_TINT := [Color("#93dcf8"), Color("#ff9c96")]

var _images: Array[Array] = [[], []]
var _feedback := Node2D.new()
var _ages: Array[int] = [0, 0]
var _previous: Array[int] = [0, 0]
var _celebrate_until := [-INF, -INF]
var _health := PackedFloat32Array([1.0, 1.0])
var _flash := PackedFloat32Array([0.0, 0.0])
var _time := 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for side in 2:
		for age in CastleLayout.PROFILES.size():
			var profile := CastleLayout.PROFILES[age]
			var image := Sprite2D.new()
			image.name = "%s%d" % ["Blue" if side == 0 else "Red", age]
			image.centered = false
			image.texture = profile.texture
			image.transform = CastleLayout.art_transform(side, age)
			if side == 1:
				var material_for_age := ShaderMaterial.new()
				material_for_age.shader = TEAM_SHADER
				material_for_age.set_shader_parameter("heraldry_mask", profile.heraldry_mask)
				image.material = material_for_age
			image.visible = age == 0
			add_child(image)
			_images[side].append(image)
	_feedback.name = "CastleFeedback"
	add_child(_feedback)
	_feedback.draw.connect(_draw_feedback)


static func announcement(age: int) -> String:
	return NAMES[age] + "开启！"


func advance(side: int, time: float) -> void:
	_previous[side] = _ages[side]
	_celebrate_until[side] = time + CELEBRATION_SECONDS


func reset_effects() -> void:
	_celebrate_until.fill(-INF)
	_previous.fill(0)
	_ages.fill(0)
	_health.fill(1.0)
	_flash.fill(0.0)
	_time = 0.0
	_update_visuals()


func refresh(ages: Array[int], time: float, enabled: bool, settled := false) -> void:
	var was_animating := _time < maxf(_celebrate_until[0], _celebrate_until[1])
	var next: Array[int] = [0, 0]
	if enabled:
		next = ages
	if not enabled or settled:
		_celebrate_until.fill(-INF)
	var redraw := _ages != next or (was_animating and (time != _time or not enabled or settled))
	_ages.assign(next)
	_time = time
	if redraw:
		_update_visuals()


func set_castle_state(side: int, health_ratio: float, flash: float) -> void:
	if is_equal_approx(_health[side], health_ratio) and is_equal_approx(_flash[side], flash):
		return
	_health[side] = clampf(health_ratio, 0.0, 1.0)
	_flash[side] = clampf(flash, 0.0, 1.0)
	_update_visuals()


func _update_visuals() -> void:
	for side in 2:
		var elapsed: float = CELEBRATION_SECONDS - (_celebrate_until[side] - _time)
		var blend := smoothstep(0.0, FADE_SECONDS, elapsed)
		for age in _images[side].size():
			var image: Sprite2D = _images[side][age]
			var alpha := 0.0
			if age == _ages[side]:
				alpha = blend if _previous[side] != age else 1.0
			elif age == _previous[side]:
				alpha = 1.0 - blend
			image.visible = alpha > 0.0
			var tint := Color("#aca9af") if _health[side] <= 0.0 else Color.WHITE
			image.self_modulate = Color(tint, alpha)
	queue_redraw()
	_feedback.queue_redraw()


func _draw() -> void:
	for side in 2:
		var age := _ages[side]
		var base := CastleLayout.art_transform(side, age) * CastleLayout.PROFILES[age].ground
		var size := CastleLayout.bounds(side, age).size
		draw_set_transform(base, 0.0, Vector2(size.x * 0.46, size.y * 0.045))
		draw_circle(Vector2.ZERO, 1.0, Color("#294d3a48"), true, -1, true)
	draw_set_transform(Vector2.ZERO)


func _draw_feedback() -> void:
	for side in 2:
		var age := _ages[side]
		var profile := CastleLayout.PROFILES[age]
		var transform_art := CastleLayout.art_transform(side, age)
		if _health[side] < 1.0:
			var bar := CastleLayout.durability_rect(side, age)
			_feedback.draw_rect(bar, Color("#302e42"))
			var fill := bar.grow(-2)
			fill.size.x *= _health[side]
			_feedback.draw_rect(fill, DURABILITY_TINT[side])
		if _health[side] <= 0.0:
			var at := transform_art * profile.collapse
			_feedback.draw_arc(at, 28.0, PI * 1.08, PI * 1.92, 20, Color("#fff0b3cf"), 3, true)
			for i in 5:
				var offset := Vector2.from_angle(PI * (1.1 + 0.2 * i))
				_feedback.draw_line(at + offset * 23, at + offset * 34, Color("#dec6a4"), 3, true)
		elif _flash[side] > 0.0:
			var at := transform_art * profile.hit_top.lerp(profile.hit_bottom, 0.5)
			var alpha := _flash[side]
			var radius := 12 + 23 * (1 - alpha)
			_feedback.draw_arc(at, radius, 0, TAU, 32, Color(Color("#fff4cb"), alpha * 0.92), 3, true)
		var remaining: float = _celebrate_until[side] - _time
		if remaining > 0.0 and age > 0:
			_draw_evolution(side, age, 1.0 - remaining / CELEBRATION_SECONDS)


func _draw_evolution(side: int, age: int, t: float) -> void:
	var profile := CastleLayout.PROFILES[age]
	var art := CastleLayout.art_transform(side, age)
	var bounds := CastleLayout.bounds(side, age)
	var base := art * profile.ground
	var tint := CELESTIAL if age == 2 else ARCANE
	var alpha := smoothstep(0.0, 0.14, t) * (1.0 - smoothstep(0.60, 1.0, t))
	_feedback.draw_set_transform(base - Vector2(0, 8 + t * 38), 0.0, Vector2(1, 0.23))
	_feedback.draw_arc(Vector2.ZERO, bounds.size.x * (0.32 + 0.10 * t), 0, TAU, 64, Color(tint, alpha * 0.78), 5, true)
	_feedback.draw_set_transform(Vector2.ZERO)
	for i in (13 if age == 2 else 9):
		var phase := fposmod(t + 0.38197 * i, 1.0)
		var point := base + Vector2(sin(i * 2.4 + phase * 2.0) * bounds.size.x * 0.37, -phase * bounds.size.y)
		var ink := Color(tint.lerp(Color.WHITE, phase), alpha * sin(PI * phase))
		if age == 2:
			var r := 3.0 + 3.0 * phase
			_feedback.draw_colored_polygon(PackedVector2Array([point - Vector2(0,r), point + Vector2(r*0.4,-1),
				point + Vector2(r,0), point + Vector2(1,r*0.35), point + Vector2(0,r), point + Vector2(-1,r*0.35),
				point - Vector2(r,0), point - Vector2(1,1)]), ink)
		else:
			_feedback.draw_circle(point, 2.5 + phase * 2.0, ink, true, -1, true)
	if age == 2:
		var crest := art * profile.crest
		# Keep the evolution ring visible when the temple's high dome is off-frame.
		crest.y = maxf(crest.y, 174.0)
		_feedback.draw_set_transform(crest + Vector2(0, 48 - 10 * t), 0.0, Vector2(1, 0.40))
		_feedback.draw_arc(Vector2.ZERO, 39 + 20 * t, 0, TAU, 64, Color(Color("#fff5cf"), 0.85 * alpha), 3, true)
		_feedback.draw_set_transform(Vector2.ZERO)
	var title := announcement(age)
	var label_at := CastleLayout.evolution_title(side, age) - Vector2(137, 0)
	_feedback.draw_string_outline(FACE, label_at, title, HORIZONTAL_ALIGNMENT_CENTER, 274, 24,
		4, Color(Color("#51475f"), alpha))
	_feedback.draw_string(FACE, label_at, title, HORIZONTAL_ALIGNMENT_CENTER, 274, 24,
		Color(Color("#fff5d0"), alpha))
