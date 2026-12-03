extends Sprite2D
## A single shared sheet per hero, one playhead per living bearer. Normal
## combat and UI input continue throughout the entrance. Times are simulation
## presentation times, so pause freezes the drawing and the internal current.
const Flow := preload("res://scripts/visuals/hero_presentation/manifestation_flow.gdshader")
const Art := preload("res://scripts/visuals/hero_arrival_art.gd")
const DURATION := 2.6
var kind: StringName
var start_time: float
var flow := ShaderMaterial.new()

func configure(id: StringName, clock: float) -> void:
	kind = id
	start_time = clock
	texture = Art.SHEETS[id]
	hframes = 4
	show_behind_parent = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	flow.shader = Flow
	flow.set_shader_parameter(&"current", 0.0 if id == &"wuji_sword_immortal" else 0.008)
	material = flow

func sample(clock: float, bearer: Vector2, facing: float, quality: int) -> void:
	var seconds := clock - start_time
	var t := clampf(seconds / DURATION, 0.0, 1.0)
	var unveil := smoothstep(0.0, 0.21, t)
	var bloom := smoothstep(0.21, 0.50, t)
	var disperse := smoothstep(0.60, 0.93, t)
	var pose := unveil + bloom + disperse
	var phase := fmod(seconds, 120.0) * 1.44
	var at: Vector2
	var span: float
	var lasting: Vector2
	var small: float
	var idle_key := 3.0
	var angle := 0.0
	match kind:
		&"captain":
			at = Vector2(-42.0 + 8.0*bloom, -45.0 - 100.0*unveil - 15.0*bloom)
			span = 154.0 + 62.0*bloom
			lasting = Vector2(-28.0, -42.0 + 2.0*sin(phase))
			small = 50.0
			idle_key = 0.0
		&"sharpshooter":
			at = Vector2(-75.0 + 175.0*bloom + 28.0*disperse, -122.0 - 27.0*bloom)
			span = 195.0 + 61.0*bloom
			lasting = Vector2(29.0 + 4.0*cos(phase), -59.0 - 3.0*sin(phase))
			small = 62.0
			angle = -0.13
		&"archmage":
			at = Vector2(25.0 - 32.0*bloom, -129.0 - 20.0*unveil)
			span = 165.0 + 70.0*bloom
			lasting = Vector2(37.0*cos(phase*0.69), -87.0 + 9.0*sin(phase*0.69))
			small = 57.0
			angle = -0.10 + 0.12*sin(phase*0.55)
			idle_key = 1.0
		&"elf_queen":
			at = Vector2(-51.0 - 13.0*bloom, -48.0 - 38.0*unveil)
			span = 144.0 + 102.0*bloom
			lasting = Vector2(-35.0 - 9.0*cos(phase*0.67), -41.0 - 8.0*sin(phase*0.92))
			small = 55.0
			angle = 0.05*sin(phase)
		&"dragon_king":
			at = Vector2(-94.0 + 53.0*bloom, -159.0 - 24.0*unveil)
			span = 205.0 + 95.0*bloom
			lasting = Vector2(-52.0 - 4.0*sin(phase), -103.0 + 4.0*cos(phase))
			small = 78.0
			angle = -0.06
		&"wuji_sword_immortal":
			at = Vector2(-20.0 + 20.0*bloom, -205.0 + 66.0*bloom)
			span = 186.0 + 76.0*bloom
			lasting = Vector2(52.0*cos(phase*0.72), -82.0 + 11.0*sin(phase*0.72))
			small = 68.0
			idle_key = 0.0
			angle = 0.15*sin(phase*0.72)
	# The large apparition disappears before the smaller attendant motif
	# becomes visible in its own orbit; no figure shrinks into a miniature.
	var presence := smoothstep(0.84, 1.0, t)
	var dissolve := 1.0 - smoothstep(0.62, 0.84, t)
	var strength := 0.90 * smoothstep(0.0, 0.12, t) * dissolve
	if t >= 0.84:
		at = lasting
		span = small
		pose = idle_key
		strength = presence * (0.46 if quality > 0 else 0.32)
	position = bearer + Vector2(at.x * facing, at.y)
	rotation = angle * facing
	scale = Vector2(facing, 1.0) * span / 256.0
	self_modulate.a = strength
	flow.set_shader_parameter(&"exposure", pose)
	flow.set_shader_parameter(&"playhead", fmod(seconds, 120.0))
