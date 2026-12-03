extends Resource
## Whole-body, fixed registration keys. The six-blade charge overlay is
## independently registered to the hilt and tip of each sword in the rear seal.
const VolleyPose := preload("res://resources/visuals/hero_presentation/wuji_sword_immortal_cast.tres")
const GESTURES := preload("res://assets/art/units/wuji_sword_immortal/painted/celestial_gestures.png")
const SWORD_SEAL := preload("res://assets/art/units/wuji_sword_immortal/painted/sky_seal.png")
const INK := preload("res://resources/visuals/pilots/wuji_ink.tres")
const Canvas := preload("res://scripts/visuals/knight_age/machine_canvas.gd")
const SOURCE := Vector2(418, 520)
## 24 transparent pixels extend each edge of the original registered cell.
const ORIGINAL_CELL := Vector2(251, 312)
const CELL_BLEED := 24.0
const HOVER := [0, 1, 2, 3]


static func frame_for(action: StringName, elapsed: float, progress: float, hit: float, end: float, _stride := 0.0) -> int:
	match action:
		&"attack":
			if progress < hit:
				return 4 if progress < hit * 0.42 else 5
			var recovery := (progress - hit) / maxf(end - hit, 0.001)
			return 6 if recovery < 0.34 else (7 if recovery < 0.86 else 0)
		&"skill", &"cast":
			return 4 if elapsed < 0.09 else (6 if elapsed < 0.32 else 7)
		&"hit":
			return 8 if elapsed < 0.105 else (9 if elapsed < 0.22 else 0)
		&"die":
			return 9 if elapsed < 0.13 else (10 if elapsed < 0.37 else 11)
	var seconds := 1.55 if action == &"walk" else 2.0
	return HOVER[floori(fposmod(elapsed, seconds) / seconds * HOVER.size())]


@warning_ignore("integer_division")
static func region_for(index: int) -> Rect2:
	var cell := GESTURES.get_size() / Vector2(4, 3)
	return Rect2(Vector2(index % 4, index / 4) * cell, cell)


static func draw_actor(canvas: CanvasItem, profile: Resource, _side: int, action: StringName, elapsed: float,
		progress: float, hit: float, end: float, stride: float, tint: Color) -> bool:
	var place := Canvas.fit(profile, SOURCE)
	# The charging enamel is painted in this exact stationary sword wheel.
	Canvas.plate(canvas, SWORD_SEAL, place.translated_local(Vector2(0, 20)), Vector2(418, 294), tint)
	var time := elapsed
	if canvas.has_method(&"presentation_seconds"):
		time = canvas.call(&"presentation_seconds")
	var floor_pivot := Vector2(205, 477)
	var floor_pose := Canvas.around(floor_pivot, sin(time * 0.54) * 0.016)
	Canvas.plate(canvas, INK.cloud_seal, place * floor_pose.translated_local(Vector2(38, 439)), Vector2(339, 76), tint)
	var index := frame_for(action, elapsed, progress, hit, end, stride)
	var body: Rect2 = profile.standee_rect()
	var bleed := CELL_BLEED * body.size / ORIGINAL_CELL
	var region := Rect2(body.position - bleed, body.size + 2.0 * bleed)
	canvas.draw_texture_rect_region(GESTURES, region, region_for(index), tint)
	return true


static func draw_volley_actor(canvas: CanvasItem, side: int, waves_released: int, _progress: float, tint: Color) -> bool:
	var index := clampi(waves_released, 0, VolleyPose.frame_count - 1)
	VolleyPose.draw_frame(canvas, side, index, tint)
	return true
