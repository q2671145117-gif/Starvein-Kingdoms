extends RefCounted
## Four separately painted stages: contact, opening, break-up, residue.
## Each cel's contact point was registered when the sheet was packed.
## Meshes use atlas UVs so the caller's canvas transform survives nested effects.

const CONTACT := Vector2(0.4375, 0.541667)
static var _stages: Array[ArrayMesh] = []

static func _stage_mesh(stage: int) -> ArrayMesh:
	if _stages.is_empty():
		for index in 4:
			var uv_left := index / 4.0
			var uv_right := (index + 1) / 4.0
			var surface := []
			surface.resize(Mesh.ARRAY_MAX)
			surface[Mesh.ARRAY_VERTEX] = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
			surface[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(uv_left, 0), Vector2(uv_right, 0),
					Vector2(uv_right, 1), Vector2(uv_left, 1)])
			surface[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface)
			_stages.append(mesh)
	return _stages[stage]


static func draw(canvas: CanvasItem, sheet: Texture2D, point: Vector2, direction: Vector2,
		width: float, phase: float, pivot := CONTACT, height := 0.0, tint := Color.WHITE) -> void:
	if phase < 0.0 or phase >= 1.0 or width <= 0.0:
		return
	var stage := 0
	if phase >= 0.69:
		stage = 3
	elif phase >= 0.38:
		stage = 2
	elif phase >= 0.14:
		stage = 1
	var axis := direction.normalized() if not direction.is_zero_approx() else Vector2.RIGHT
	# Mirroring the horizontal direction must not make fragments fall upwards.
	var down := Vector2(-axis.y, axis.x) * (-1.0 if axis.x < 0.0 else 1.0)
	var across := axis * width
	var vertical := down * (height if height > 0.0 else width * 0.75)
	var pose := Transform2D(across, vertical, point - across * pivot.x - vertical * pivot.y)
	tint.a *= 1.0 - smoothstep(0.76, 1.0, phase)
	canvas.draw_mesh(_stage_mesh(stage), sheet, pose, tint)
