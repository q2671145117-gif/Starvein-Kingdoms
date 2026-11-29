extends RefCounted
## Render the original atlas under its inherited team transform. Every mesh is a UV
## carrier for actual painted material; no silhouette or attack mark is drawn from primitives.
const RC := preload("res://scripts/visuals/knight_age/machine_canvas.gd")
const Crowd := preload("res://scripts/visuals/magic_age/crowd_detail.gd")
const GALAXY := preload("res://assets/art/vfx/astral_court/galaxy.png")
const CORONA := preload("res://assets/art/vfx/astral_court/corona.png")
const LANCE := preload("res://assets/art/vfx/astral_court/lance.png")
const IMPACT := preload("res://assets/art/vfx/astral_court/prism_impact.png")
static var _surfaces: Dictionary[Vector2i,Dictionary] = {}
static var _meshes: Dictionary[Vector3i,ArrayMesh] = {}
static var _atlas_quads: Dictionary[int,ArrayMesh] = {}


static func remove_time_discontinuity(canvas: CanvasItem, fallback: float) -> float:
	if canvas.has_method(&"presentation_seconds"):
		return canvas.presentation_seconds()
	return fallback


static func stamp(canvas: CanvasItem, ink: Texture2D, pos: Vector2, width: float, angle: float, tint: Color, pivot := Vector2(0.5,0.5)) -> void:
	var size := ink.get_size() * width / ink.get_width()
	var orientation := Transform2D(angle,pos).translated_local(-pivot*size)
	RC.plate(canvas,ink,orientation,size,tint)


static func laser(canvas: CanvasItem, start: Vector2, end: Vector2, breadth: float, opacity: float) -> void:
	var travel := end-start
	if travel.length_squared() < 1 or opacity < 0.008:
		return
	var size := Vector2(travel.length(),breadth)
	RC.plate(canvas,LANCE,Transform2D(travel.angle(),start).translated_local(Vector2(0,-breadth*0.5)),
			size,Color(1,1,1,opacity))


static func mounted(canvas: CanvasItem, rig: Resource, name: StringName, fit: Transform2D,
		offset: Transform2D, tint: Color) -> void:
	var texture: Texture2D = rig.plates[name]
	RC.plate(canvas,texture,(fit*offset).translated_local(rig.origins[name]),texture.get_size(),tint)


static func topology(size: Vector2i) -> Dictionary:
	if _surfaces.has(size):
		return _surfaces[size]
	var uv := PackedVector2Array()
	var faces := PackedInt32Array()
	for row in size.y:
		for col in size.x:
			uv.append(Vector2(float(col)/(size.x-1),float(row)/(size.y-1)))
			if row > 0 and col > 0:
				var i := size.x*row+col
				faces.append_array(PackedInt32Array([i-size.x-1,i,i-1,i-size.x-1,i-size.x,i]))
	var grid := {"uv":uv,"indices":faces}
	_surfaces[size] = grid
	return grid


static func body_mesh(rig: Resource, state: Vector2i, queen: bool, crowd: bool, pose: Vector4) -> ArrayMesh:
	var key := Vector3i(int(queen)+2*int(crowd),state.x,state.y)
	if _meshes.has(key):
		return _meshes[key]
	var res := Vector2i(32,27) if queen else Vector2i(24,17)
	if crowd:
		res = Vector2i(18,16) if queen else Vector2i(14,11)
	var grid := topology(res)
	var uv: PackedVector2Array = grid.uv
	var vertices := PackedVector2Array()
	vertices.resize(uv.size())
	var right := arm(pose)
	var left := RC.around(Vector2(299,215),deg_to_rad(pose.y))
	var head := RC.around(Vector2(312,191),deg_to_rad(pose.z))
	for i in uv.size():
		var p: Vector2 = uv[i]*rig.source_size
		var d := Vector2.ZERO
		if queen:
			var palm := smoothstep(342,387,p.x)*smoothstep(146,177,p.y)*(1.0-smoothstep(231,265,p.y))*(1.0-smoothstep(408,430,p.x))
			var open := smoothstep(195,216,p.x)*(1.0-smoothstep(278,306,p.x))*smoothstep(201,219,p.y)*(1.0-smoothstep(267,295,p.y))
			var head_weight := smoothstep(154,218,p.x)*(1.0-smoothstep(343,364,p.x))*smoothstep(68,91,p.y)*(1.0-smoothstep(180,207,p.y))
			var ribbons := smoothstep(134,186,p.y)*(1.0-smoothstep(263,295,p.x))*(1.0-smoothstep(319,350,p.y))
			var skirting := smoothstep(241,316,p.y)*(1.0-smoothstep(344,366,p.y))*smoothstep(140,205,p.x)*(1.0-smoothstep(375,416,p.x))
			d = d.lerp(head*p-p,head_weight).lerp(left*p-p,open).lerp(right*p-p,palm)
			d += Vector2(pose.w,-absf(pose.w)*0.28)*ribbons
			d += Vector2(-pose.w*0.67,pose.z*0.55)*skirting
		else:
			# Open these two independent tips like gimballed ivory armour leaves;
			# chassis, central brooch and bore have an unchanging mechanical datum.
			var wing := 1.0-smoothstep(65,196,p.x)
			var upper := wing*(1.0-smoothstep(112,177,p.y))
			var lower := wing*smoothstep(170,254,p.y)
			d = Vector2(-pose.w*upper*0.27,-pose.w*upper)
			d += Vector2(-pose.w*lower*0.34,pose.w*lower*0.72)
		vertices[i] = p+d
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = grid.indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	_meshes[key] = mesh
	return mesh


static func arm(pose: Vector4) -> Transform2D:
	var shoulder := Vector2(344,205)
	return Transform2D(0,Vector2(maxf(0.0,pose.x)*0.36,-pose.z*0.5))*RC.around(shoulder,deg_to_rad(pose.x))


static func turning_plate(canvas: CanvasItem, rig: Resource, key: StringName, fit: Transform2D,
		joint: Transform2D, phase: float, tint: Color) -> void:
	var frame := floori(fposmod(phase,1.0)*24)
	if not _atlas_quads.has(frame):
		var tile := Vector2(frame%6,floori(frame/6.0))
		var opening := PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN])
		var uv := PackedVector2Array()
		for corner in opening:
			uv.append((tile+corner)/Vector2(6,4))
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = opening
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0,1,2,0,2,3])
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		_atlas_quads[frame]=mesh
	var atlas: Texture2D = rig.plates[key]
	var size := atlas.get_size()/Vector2(6,4)
	canvas.draw_mesh(_atlas_quads[frame],atlas,(fit*joint).translated_local(rig.origins[key]).scaled_local(size),tint)
