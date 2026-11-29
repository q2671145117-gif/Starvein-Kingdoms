extends "res://tests/smoke.gd"
## Production mesh, exact authored alpha in every packed layer, sockets and clocks.
const Motion:=preload("res://scripts/visuals/legendary_age/sky_motion.gd")
const Crowd:=preload("res://scripts/visuals/magic_age/crowd_detail.gd")
const Animator:=preload("res://scripts/visuals/unit_animation.gd")
const IDS:=["wyvern","phoenix","dragon_king"]

func _contains_painted_pixels(rig: Motion.Rig,plane: int,image: Image) -> bool:
	if not rig.has_crowd_plane(plane): return false
	var grid:=Vector2i(rig.crowd_grids[plane])
	var mask:=rig.crowd_triangle_masks[plane]
	var box:=Vector2i(rig.source_box(plane).size)
	var atlas:=Vector2i(rig.uv_origins[plane])
	for y in box.y:
		for x in box.x:
			if image.get_pixel(atlas.x+x,atlas.y+y).a<=0: continue
			var point:=(Vector2(x,y)+Vector2(0.5,0.5))*Vector2(grid)/Vector2(box)
			var cell:=Vector2i(point.floor())
			var triangle:=1 if point.y-cell.y>=point.x-cell.x else 2
			if not (mask[cell.y*grid.x+cell.x]&triangle): return false
	return true

func _run() -> void:
	var board:=Node2D.new()
	Crowd.update(board,95)
	_check(not Crowd.is_active(board),"natural battles remain on the fine topology")
	Crowd.update(board,96)
	_check(Crowd.is_active(board),"96 actors opt into the dense mesh")
	Crowd.update(board,80)
	_check(Crowd.is_active(board),"80 actors preserve hysteresis")
	Crowd.update(board,79)
	_check(not Crowd.is_active(board),"79 actors return to the original topology")
	for id in IDS:
		var rig: Motion.Rig=load("res://resources/visuals/legendary_age/sky_"+id+".tres")
		var image:=rig.atlas.get_image()
		for p in rig.parts.size():
			_check(_contains_painted_pixels(rig,p,image),id+" packed alpha for "+rig.parts[p]+" stays inside retained triangles")
		var profile:=Animator.profile_for(id)
		var pose:=Motion.CONTACT
		var socket:=Motion.anchor(rig,profile,&"attack",pose)
		var fine:=Motion.mesh(rig,&"attack",pose,false)
		var dense:=Motion.mesh(rig,&"attack",pose,true)
		var fv:=fine.surface_get_array_len(0)
		var dv:=dense.surface_get_array_len(0)
		var ft:=fine.surface_get_array_index_len(0)/3
		var dt:=dense.surface_get_array_index_len(0)/3
		print("AERIAL_MESH\t%s\t%d\t%d\t%d\t%d"%[id,fv,dv,ft,dt])
		_check(dv<fv*0.52 and dt<ft*0.5,id+" dense flight actually reduces vertices and shaded triangles")
		var complete_rectangles:=0
		for grid in rig.crowd_grids:
			complete_rectangles+=roundi(grid.x*grid.y*2)
		_check(dt<complete_rectangles,id+" entirely transparent UV triangles are omitted")
		var indices:PackedInt32Array=dense.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
		var used:={}
		for i in indices: used[i]=true
		_check(used.size()==dv,id+" removed unreferenced vertices never reach the renderer")
		_check(fine!=dense and Motion.mesh(rig,&"attack",pose,true)==dense and Motion.mesh(rig,&"attack",pose)==fine,id+" dense and fine posed meshes cache separately")
		_check(Motion.anchor(rig,profile,&"attack",pose).is_equal_approx(socket),id+" original true release socket after a density transition")
		var stats: BattleModel.Stats=load("res://resources/units/%s.tres"%id)
		var timing:=stats.attack_timing
		_check(Motion.sample(rig,&"attack",0,timing.hit_ratio,timing.hit_ratio,timing.follow_through_end_ratio)==pose,id+" original animation contact step")
	board.free()
	_finish()
