extends RefCounted
## Sample the original elf drawings. Geometry is a UV carrier for painted pixels.
## Each distinctive pose is baked once for both sides and all actors in the scene.
const C := preload("res://scripts/visuals/knight_age/machine_canvas.gd")
const COLS := 35
const ROWS := 39
static var _grids := {}
static var _priest_meshes: Dictionary[int, ArrayMesh] = {}
static var _queen_meshes: Dictionary[int, ArrayMesh] = {}

static func _grid(crowd: bool) -> Dictionary:
	if _grids.has(crowd):
		return _grids[crowd]
	var cols := 19 if crowd else COLS
	var rows := 20 if crowd else ROWS
	var uv := PackedVector2Array()
	var faces := PackedInt32Array()
	for row in rows:
		for col in cols:
			uv.append(Vector2(float(col)/(cols-1), float(row)/(rows-1)))
			if row and col:
				var i := row*cols+col
				faces.append_array(PackedInt32Array([i-cols-1,i,i-1,i-cols-1,i-cols,i]))
	var grid := {"uv":uv,"indices":faces}
	_grids[crowd]=grid
	return grid


static func cache_key(state: Vector2i) -> int:
	return state.x * 64 + state.y


static func limb(pivot: Vector2, angle: float, shift: Vector2) -> Transform2D:
	return Transform2D(0,shift) * C.around(pivot,deg_to_rad(angle))


static func foot(phase: float, half_stride: float, lift: float) -> Vector2:
	var u := fposmod(phase,1)
	if u < 0.5:
		return Vector2(lerpf(half_stride,-half_stride,2*u),0)
	var swing := 2*(u-0.5)
	return Vector2(lerpf(-half_stride,half_stride,smoothstep(0,1,swing)),-lift*sin(PI*swing))


static func priest(art: Resource, state: Vector2i, pose: Vector4, staff: Transform2D, crowd := false) -> ArrayMesh:
	var key := cache_key(state)+(1024 if crowd else 0)
	if _priest_meshes.has(key):
		return _priest_meshes[key]
	var grid := _grid(crowd)
	var _uv: PackedVector2Array = grid.uv
	var verts := PackedVector2Array()
	verts.resize(_uv.size())
	var head := limb(art.pivots[&"neck"],pose.y,Vector2(0,pose.z))
	var phase := state.y/48.0
	var left_foot := foot(phase,28.0,18.0)
	var right_foot := foot(phase+0.50,28.0,18.0)
	for i in verts.size():
		var p := _uv[i] * Vector2(art.size)
		# Rooted in two shoulders, the elastic cuffs meet the two painted grip islands.
		var left_arm := smoothstep(203,247,p.x)*smoothstep(286,321,p.y)*(1.0-smoothstep(346,391,p.y))
		var right_arm := smoothstep(260,298,p.x)*smoothstep(244,265,p.y)*(1.0-smoothstep(305,330,p.y))
		var sleeves := maxf(left_arm,right_arm)
		var cranium := 1.0-smoothstep(204,261,p.y)
		var waist := 1.0-smoothstep(286,429,p.y)
		var d := Vector2(0,pose.z*waist).lerp(head*p-p,cranium).lerp(staff*p-p,sleeves)
		# The long braid and cape hem lag the leading arms; the face has no cloth weight.
		var braid := (1.0-smoothstep(96,147,p.x))*smoothstep(229,365,p.y)
		d.x += pose.w*braid
		if state.x == 2:
			var skirt := smoothstep(355,450,p.y)
			var legs := smoothstep(431,489,p.y)
			d += left_foot.lerp(right_foot,smoothstep(142,209,p.x))*legs
			d.x += 3.0 * skirt * sin(TAU*phase-0.40) * (1.0-legs)
		verts[i] = p + d
	var mesh := _bake(verts,grid)
	_priest_meshes[key] = mesh
	return mesh


static func queen(art: Resource, state: Vector2i, pose: Vector4, raised: Transform2D, open: Transform2D, crowd := false) -> ArrayMesh:
	var key := cache_key(state)+(1024 if crowd else 0)
	if _queen_meshes.has(key):
		return _queen_meshes[key]
	var grid := _grid(crowd)
	var _uv: PackedVector2Array = grid.uv
	var verts := PackedVector2Array()
	verts.resize(_uv.size())
	var head := limb(art.pivots[&"neck"],pose.z,Vector2(0,pose.w))
	var phase := state.y/44.0
	for i in verts.size():
		var p := _uv[i] * Vector2(art.size)
		# The raised hand joins its own wrist and hanging sleeve. The other sleeve
		# crosses the skirt; its outer border stops before the painted waist jewel.
		var right_sleeve := smoothstep(347,416,p.x)*smoothstep(211,239,p.y)*(1.0-smoothstep(379,427,p.y))
		var left_sleeve := (1.0-smoothstep(219,254,p.x))*smoothstep(153,181,p.x)*smoothstep(302,333,p.y)*(1.0-smoothstep(403,453,p.y))
		var crown := (1.0-smoothstep(209,263,p.y))*(1.0-smoothstep(373,394,p.x))
		var drape := smoothstep(226,356,p.y)*(1.0-smoothstep(110,189,p.x))
		var d := Vector2(0,pose.w*(1.0-smoothstep(271,450,p.y)))
		d = d.lerp(head*p-p,crown).lerp(open*p-p,left_sleeve).lerp(raised*p-p,right_sleeve)
		d.x += drape*(pose.x-pose.y)*0.15
		if state.x == 2:
			# The original full-length gown hides her legs. Let the two lower
			# skirt panels pass in opposing phases while the centre stays grounded.
			var train := smoothstep(361,495,p.y)
			var flap := sin(TAU*phase)
			d += Vector2(flap*8.0, -3.8*maxf(flap,0.0))*train*(1.0-smoothstep(180,290,p.x))
			d -= Vector2(flap*6.5, 3.2*maxf(-flap,0.0))*train*smoothstep(330,445,p.x)
		verts[i] = p+d
	var mesh := _bake(verts,grid)
	_queen_meshes[key] = mesh
	return mesh


static func _bake(vertices: PackedVector2Array,grid: Dictionary) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = grid.uv
	arrays[Mesh.ARRAY_INDEX] = grid.indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh


## Preserve each hand-painted stamp's aspect ratio and inherited canvas/faction transform.
static func print_at(canvas: CanvasItem, texture: Texture2D, position: Vector2, width: float, angle: float, tint: Color, pivot := Vector2(0.5,0.5)) -> void:
	if not texture or tint.a < 0.005:
		return
	var size := Vector2(width,width*texture.get_height()/texture.get_width())
	C.plate(canvas,texture,Transform2D(angle,position).translated_local(-size*pivot),size,tint)
