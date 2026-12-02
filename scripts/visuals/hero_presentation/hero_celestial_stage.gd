extends Node2D
## A single finite particle batch and shared painted surfaces per living hero.
## The scene's presentation clock drives every texture, particle and keyframe.
const Profile := preload("res://scripts/visuals/hero_presentation/hero_vfx_profile.gd")
const Current := preload("res://scripts/visuals/hero_presentation/nebula_current.gdshader")
const CHANNELS := [&"sky", &"gather", &"column", &"nova", &"afterglow", &"presence"]

var profile: Profile
var time_seconds := 0.0
var body_lift := 0.0
var start_clock := 0.0
var _direction := 1.0
var _nebula: Sprite2D
var _beam: Sprite2D
var _nova: Sprite2D
var _ribbons: Array[Sprite2D] = []
var _worlds: Array[Sprite2D] = []
var _dust: MultiMeshInstance2D
var _flow := ShaderMaterial.new()
var _tracks := PackedInt32Array()
var _envelopes := PackedFloat32Array()


func configure(spec: Profile, direction: float, start: float) -> void:
	profile = spec
	start_clock = start
	_direction = direction
	scale = Vector2.ONE * spec.visual_scale
	show_behind_parent = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	modulate = Color(spec.color, spec.opacity)
	_flow.shader = Current
	_flow.set_shader_parameter(&"spectrum", spec.spectrum)
	_flow.set_shader_parameter(&"glow", spec.glow)
	for channel: StringName in CHANNELS:
		_tracks.append(spec.timeline.find_track(NodePath(".:" + String(channel)), Animation.TYPE_VALUE))
		_envelopes.append(0.0)
	_nebula = _plate(spec.sky, _flow)
	for index in 2:
		_ribbons.append(_plate(spec.ribbon, _flow))
	_beam = _plate(spec.column, _flow)
	# Recover the fine gold filaments over sunlit castle stone. The nova
	# keeps the original painted alpha silhouette and uses no screen flash.
	var gold := ShaderMaterial.new()
	gold.shader = Current
	gold.set_shader_parameter(&"spectrum", spec.spectrum)
	gold.set_shader_parameter(&"current", 0.0)
	gold.set_shader_parameter(&"glow", spec.glow)
	gold.set_shader_parameter(&"filament_gain", 1.3)
	_nova = _plate(spec.burst, gold)
	for index in 2:
		_worlds.append(_plate(spec.satellite))
	_dust = MultiMeshInstance2D.new()
	_dust.texture = spec.stardust
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_2D
	batch.use_colors = true
	batch.mesh = quad
	batch.instance_count = spec.particle_count
	_dust.multimesh = batch
	add_child(_dust)


func _plate(art: Texture2D, surface: Material = null) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = art
	sprite.material = surface
	add_child(sprite)
	return sprite


func _place(sprite: Sprite2D, center: Vector2, width: float, angle: float, alpha: float) -> void:
	sprite.visible = alpha > 0.004
	if sprite.visible:
		sprite.position = Vector2(center.x * _direction, center.y)
		sprite.rotation = angle * _direction
		sprite.scale = Vector2.ONE * (width / sprite.texture.get_width())
		sprite.self_modulate.a = clampf(alpha, 0.0, 1.0)


func sample(clock: float, foot: Vector2, quality: int) -> void:
	position = foot
	time_seconds = maxf(0.0, clock - start_clock)
	var t := clampf(time_seconds / profile.duration, 0.0, 1.0)
	for index in _tracks.size():
		_envelopes[index] = profile.timeline.value_track_interpolate(_tracks[index], t * profile.timeline.length)
	var sky := _envelopes[0]
	var gather := _envelopes[1]
	var column := _envelopes[2]
	var explosion := _envelopes[3]
	var remnant := _envelopes[4]
	var presence := _envelopes[5]
	_flow.set_shader_parameter(&"playhead", time_seconds)
	# The queen settles through the light. Body, health pips and weapon sockets
	# share the same small visual offset, while gameplay uses the model's foot.
	body_lift = 20.0 * (1.0 - smoothstep(0.38, 0.60, t))
	var opening := smoothstep(0.0, 0.16, t)
	var closing := smoothstep(0.66, 0.99, t)
	var sky_width := lerpf(118.0, 378.0, opening) * (1.0 - 0.49 * closing)
	_place(_nebula, Vector2(-5, lerpf(-171, -80, closing)), sky_width, -0.12 + 0.05 * closing,
			0.93 * sky + 0.26 * presence)
	# Two different paths cross behind the upper body at convergence, then
	# unwind into a lingering painted galaxy at the hemline.
	var phase := TAU * time_seconds / profile.orbital_period
	for index in 2:
		var hand := -1.0 if index == 0 else 1.0
		var angle := phase * (0.64 if index == 0 else -0.48) + PI * index
		var spread := lerpf(157, 33, smoothstep(0.11, 0.43, t))
		var stream := Vector2(hand * spread, -153.0 - hand * 31.0)
		var orbit := Vector2(0.77 * profile.orbit_radius.x * cos(angle),
				-57.0 + 0.64 * profile.orbit_radius.y * sin(angle))
		var center := stream.lerp(orbit, smoothstep(0.49, 0.78, t))
		var roll := hand * lerpf(-0.92, 0.51, t) + 0.21 * sin(angle)
		_place(_ribbons[index], center, 50.0 + gather * 48.0 + 23.0 * remnant,
				roll, gather * 0.94 + remnant * 0.28 + 0.17 * presence)
	var descend := smoothstep(0.32, 0.56, t)
	var beam_height := lerpf(154.0, 370.0, descend)
	var shaft_width := beam_height * profile.column.get_width() / profile.column.get_height()
	_place(_beam, Vector2(0, -beam_height * 0.50 - 4), shaft_width, 0.0, column)
	_place(_nova, Vector2(49, -228), 106.0 + 222.0 * smoothstep(0.58, 0.79, t),
			-0.09 + 0.14 * smoothstep(0.62, 0.90, t), explosion)
	# A pair of fully shaded worlds travels around the subject at different
	# speeds. Their changing scale and opacity indicate the far half-orbit.
	for index in 2:
		var theta := phase * (1.0 if index == 0 else -0.72) + index * 2.45
		var depth := 0.5 + 0.5 * sin(theta)
		var orbit := Vector2(cos(theta), sin(theta)) * profile.orbit_radius
		orbit = orbit.rotated(-0.32 if index == 0 else 0.42) * (1.0 if index == 0 else 0.82)
		var center := Vector2(0, -90) + orbit
		var alpha := maxf(0.78 * sky, presence) * (0.55 + 0.43 * depth)
		_place(_worlds[index], center, (20.0 + depth * 13.0) * (1.0 if index == 0 else 0.74),
				-0.16 + theta * 0.06, alpha)
	_particles(t, phase, quality, gather, explosion, presence)


func _particles(t: float, phase: float, quality: int, gather: float, explosion: float, presence: float) -> void:
	var count := profile.particle_count
	if quality == 0:
		count = mini(count, 6)
	elif quality == 1:
		count = mini(count, 12)
	var active := maxf(maxf(gather, explosion), presence)
	_dust.visible = active > 0.01 and count > 0
	_dust.multimesh.visible_instance_count = count
	if not _dust.visible:
		return
	for index in count:
		# The fixed golden-angle distribution remains stable as quality changes.
		var angle := 2.399963 * index + phase * 0.38
		var seed_fraction := fposmod(0.618034 * index + 0.16, 1.0)
		var radial := Vector2(cos(angle), sin(angle))
		var origin := Vector2(0, -129)
		var distance := (66.0 + 86.0 * seed_fraction) * (1.0 - smoothstep(0.16, 0.50, t))
		var travel := radial * distance
		var opacity := gather
		if t >= 0.54:
			distance = lerpf(7.0, 65.0 + 72.0 * seed_fraction, smoothstep(0.60, 0.82, t))
			travel = radial * distance * Vector2(1.0, 0.69)
			var orbit := radial * profile.orbit_radius * (0.64 + 0.65 * seed_fraction)
			travel = travel.lerp(orbit + Vector2(0, 58), smoothstep(0.74, 0.95, t))
			var twinkle := 0.50 + 0.50 * sin(phase * 2.1 + index * 1.67)
			opacity = maxf(explosion, 0.65 * presence * pow(twinkle, 4))
		var center := (origin + travel) * Vector2(_direction, 1.0)
		var width := (2.8 + 5.4 * seed_fraction) * (1.0 + explosion * 0.68)
		var transform := Transform2D(angle * 0.14, Vector2.ONE * width, 0.0, center)
		_dust.multimesh.set_instance_transform_2d(index, transform)
		_dust.multimesh.set_instance_color(index, Color(1, 0.97, 0.92, opacity))
