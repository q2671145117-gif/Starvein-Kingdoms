extends Resource
## One read-only textile rig for the final painting. Face, raised sword, engraved
## halo, blade inlays and foot seal stay registered; the free hand conducts the
## summoned blade. Opposing facings share UVs and original hand assignments.

const COLS := 26
const ROWS := 32
const SOURCE := Vector2(418, 520)
const LOOP_FRAMES := 24
const ATTACK_FRAMES := 20
const CAST_FRAMES := 16
static var _meshes: Dictionary[int, ArrayMesh] = {}
static var _uv := PackedVector2Array()
static var _indices := PackedInt32Array()
static var _weights := PackedVector4Array()


## Three smooth intervals anchored to the model's release. The wrist reaches its
## furthest extension exactly at release even if frost stretches the battle clock.
static func attack_pose(progress: float, hit_ratio: float, end_ratio: float) -> float:
	if progress < hit_ratio:
		var pre := clampf(progress / maxf(hit_ratio, 0.001), 0, 1)
		return -0.35 * smoothstep(0, 0.68, pre) + 1.35 * smoothstep(0.68, 1, pre)
	return 1.0 - smoothstep(hit_ratio, maxf(end_ratio, hit_ratio + 0.001), progress)


static func _influence(point: Vector2, center: Vector2, radii: Vector2) -> float:
	return 1.0 - smoothstep(0.0, 1.0, ((point - center) / radii).length())


static func _prepare_grid() -> void:
	if not _uv.is_empty():
		return
	for y in ROWS + 1:
		for x in COLS + 1:
			var uv := Vector2(x / float(COLS), y / float(ROWS))
			var p := uv * SOURCE
			_uv.append(uv)
			# The gesture follows the free forearm into the trailing sleeve. Upper
			# back-swords and the left hand's painted weapon lie outside these fields.
			var hand := _influence(p, Vector2(301, 286), Vector2(38, 27))
			var sleeve := _influence(p, Vector2(333, 355), Vector2(64, 52))
			var silk := _influence(p, Vector2(101, 370), Vector2(92, 75))
			var hair := _influence(p, Vector2(52, 323), Vector2(53, 51))
			_weights.append(Vector4(hand, sleeve, silk, hair))
	for y in ROWS:
		for x in COLS:
			var a := y * (COLS + 1) + x
			var b := a + COLS + 1
			_indices.append_array(PackedInt32Array([a, a + 1, b, a + 1, b + 1, b]))


static func _frame(action: StringName, elapsed: float, progress: float, hit: float, end: float) -> int:
	match action:
		&"attack":
			var sample := roundi((attack_pose(progress, hit, end) + 0.35) / 1.35 * ATTACK_FRAMES)
			return 40 + (mini(sample, ATTACK_FRAMES - 1) if progress < hit else sample)
		&"cast", &"skill":
			return 70 + clampi(roundi(elapsed / 0.55 * CAST_FRAMES), 0, CAST_FRAMES)
		&"hit":
			return 100 + clampi(roundi(elapsed / 0.28 * 8), 0, 8)
		&"die":
			return 120 + clampi(roundi(elapsed / 0.63 * 12), 0, 12)
	var phase := fposmod(elapsed * (0.73 if action == &"walk" else 0.46), 1.0)
	return floori(phase * LOOP_FRAMES)


static func _mesh(frame: int) -> ArrayMesh:
	if _meshes.has(frame):
		return _meshes[frame]
	_prepare_grid()
	var hand := 0.0
	var wind := 0.0
	if frame >= 120:
		# The long sleeves lift as the painterly spirit departs.
		var t := (frame - 120) / 12.0
		hand = -0.42 * t
		wind = sin(t * PI * 0.5) * 1.18
	elif frame >= 100:
		var t := (frame - 100) / 8.0
		hand = -0.62 * (1.0 - smoothstep(0.16, 1, t))
		wind = -sin(t * PI) * 0.64
	elif frame >= 70:
		var t := (frame - 70) / float(CAST_FRAMES)
		hand = sin(t * PI) * 0.98
		wind = sin(t * PI) * 1.30
	elif frame >= 40:
		hand = (frame - 40) / float(ATTACK_FRAMES) * 1.35 - 0.35
		wind = hand * 0.75
	else:
		wind = sin(TAU * frame / LOOP_FRAMES)
		hand = 0.12 * wind
	var points := PackedVector2Array()
	points.resize(_uv.size())
	for i in _uv.size():
		var w := _weights[i]
		var delta := w.x * Vector2(8.0, -13.4) * hand
		delta += w.y * Vector2(2.8 * wind + 3.0 * hand, -5.6 * wind - 3.2 * hand)
		delta += w.z * Vector2(-4.5, 3.8) * wind + w.w * Vector2(-2.8, -3.0) * wind
		points[i] = _uv[i] + delta / SOURCE
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_meshes[frame] = mesh
	return mesh


static func draw_actor(canvas: CanvasItem, profile, side: int, action: StringName, elapsed: float,
		progress: float, hit_ratio: float, end_ratio: float, _stride: float, tint: Color) -> bool:
	var body: Texture2D = profile.standee_for(side)
	if not body:
		return false
	var rect: Rect2 = profile.standee_rect()
	var local := Transform2D(Vector2(rect.size.x, 0), Vector2(0, rect.size.y), rect.position)
	canvas.draw_mesh(_mesh(_frame(action, elapsed, progress, hit_ratio, end_ratio)), body, local, tint)
	return true
