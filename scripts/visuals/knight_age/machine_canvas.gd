extends RefCounted
## Cached unit quad. Matrices are local to a single part and retain the caller's team mirror.
static var _quad: ArrayMesh

static func plate(canvas: CanvasItem, tex: Texture2D, local: Transform2D, size: Vector2, tint: Color) -> void:
	if not tex or minf(size.x, size.y) <= 0.0 or tint.a <= 0.001:
		return
	if not _quad:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
		a[Mesh.ARRAY_TEX_UV] = a[Mesh.ARRAY_VERTEX]
		a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
		_quad = ArrayMesh.new()
		_quad.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	canvas.draw_mesh(_quad, tex, local.scaled_local(size), tint)


static func around(pivot: Vector2, angle: float) -> Transform2D:
	var turn := Transform2D(angle, Vector2.ZERO)
	turn.origin = pivot - turn.basis_xform(pivot)
	return turn


static func fit(profile: Resource, source: Vector2) -> Transform2D:
	var rect: Rect2 = profile.standee_rect()
	var s := rect.size / source
	return Transform2D(Vector2(s.x, 0), Vector2(0, s.y), rect.position)


static func cable(canvas: CanvasItem, tex: Texture2D, fit_matrix: Transform2D, a: Vector2, b: Vector2, width: float, tint: Color) -> void:
	var d := b - a
	var axis := Transform2D(d.angle(), a)
	plate(canvas, tex, fit_matrix * axis.translated_local(Vector2(0, -width * 0.5)), Vector2(d.length(), width), tint)


## Contact frame is exclusive to the simulated hit step or later, including nonintegral cycles.
static func attack_frame(p: float, hit: float, end: float, hit_index: int, end_index: int) -> int:
	if p + 0.000001 < hit:
		return clampi(floori((p / maxf(hit, 0.00001)) * hit_index), 0, hit_index - 1)
	return hit_index + roundi(clampf((p-hit) / maxf(end-hit, 0.00001), 0, 1) * (end_index-hit_index))
