extends "res://tests/smoke.gd"
## Density selects a mesh on the requesting battlefield canvas. Socket math,
## rigid gear and simulation-frame selection are independent of that choice.
const Detail := preload("res://scripts/visuals/magic_age/crowd_detail.gd")
const Animator := preload("res://scripts/visuals/unit_animation.gd")
const Terra := preload("res://scripts/visuals/magic_age/terra_skin.gd")
const Grove := preload("res://scripts/visuals/magic_age/grove_skin.gd")
const Wing := preload("res://scripts/visuals/magic_age/wing_motion.gd")
const IDS := [&"magic_swordsman",&"golem",&"frost_mage",&"griffin",&"priest",&"fire_spirit",&"archmage",&"elf_queen"]


func _mesh_for_actor(id: StringName, motion: Script, crowd: bool) -> ArrayMesh:
	match id:
		&"magic_swordsman", &"golem":
			return Terra.mesh_for(motion.Rig,&"attack",24,crowd)
		&"griffin", &"fire_spirit":
			return Wing.pose_mesh(motion.DESIGN,&"attack",Wing.CONTACT,crowd)
		&"priest":
			var state := Vector2i(1,motion.CONTACT)
			var pose: Vector4 = motion._joints(state)
			return Grove.priest(motion.Art,state,pose,motion._branch(pose),crowd)
		&"elf_queen":
			var state := Vector2i(1,motion.CONTACT)
			var pose: Vector4 = motion._joints(state)
			var opened := Grove.limb(motion.Art.pivots[&"open_shoulder"],pose.y,Vector2(0,pose.w))
			return Grove.queen(motion.Art,state,pose,motion._wrist(pose),opened,crowd)
	return null


func _uv_extent(mesh: ArrayMesh) -> Rect2:
	var uv: PackedVector2Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	var extent := Rect2(uv[0],Vector2.ZERO)
	for v in uv:
		extent=extent.expand(v)
	return extent


func _run() -> void:
	var arena := Node2D.new()
	var preview := Node2D.new()
	Detail.update(arena,95)
	_check(not Detail.is_active(arena),"ordinary battle uses full meshes")
	Detail.update(arena,96)
	_check(Detail.is_active(arena) and not Detail.is_active(preview),"crowded F5 switches independently of F6")
	Detail.update(arena,80)
	_check(Detail.is_active(arena),"hysteresis prevents switching at every departure")
	Detail.update(arena,79)
	_check(not Detail.is_active(arena),"a thinned army returns to full meshes")
	for id in IDS:
		var profile:=Animator.profile_for(id)
		var motion:=profile.active_motion()
		var stats:=load("res://resources/units/%s.tres"%id) as BattleModel.Stats
		var hit:=stats.attack_timing.hit_ratio
		var end:=stats.attack_timing.follow_through_end_ratio
		if id in [&"frost_mage", &"archmage"]:
			var plate := profile.painted_actions[&"attack"]
			var normal := Animator.weapon_point(profile, 0.0, hit, hit, end)
			Detail.update(arena, 120)
			_check(profile == Animator.profile_for(id) and plate == profile.painted_actions[&"attack"],
					"%s shares its complete pose sheet across density levels" % id)
			_check(Animator.weapon_point(profile, 0, hit, hit, end).is_equal_approx(normal),
					"%s keeps the staff crystal synchronized under battle load" % id)
			continue
		var full:=_mesh_for_actor(id,motion,Detail.is_active(preview))
		var socket:=Animator.weapon_point(profile,0,hit,hit,end)
		var key:=Animator.frame_for(profile,&"attack",0,hit,hit,end)
		Detail.update(arena,120)
		var crowd:=_mesh_for_actor(id,motion,Detail.is_active(arena))
		var small:=crowd.surface_get_array_len(0)
		var big:=full.surface_get_array_len(0)
		_check(small < big*0.56 and crowd!=full,"%s reduces inner vertices and keeps its own mesh" % id)
		_check(_uv_extent(full).is_equal_approx(_uv_extent(crowd)),"%s preserves UV coverage and independent art planes" % id)
		_check(Animator.frame_for(profile,&"attack",0,hit,hit,end)==key and Animator.weapon_point(profile,0,hit,hit,end).is_equal_approx(socket),"%s same contact step and weapon anchor" % id)
		_check(_mesh_for_actor(id,motion,false)==full and _mesh_for_actor(id,motion,true)==crowd,"%s caches both density levels independently" % id)
		print("%s crowd triangles %d / %d" % [id,crowd.surface_get_array_index_len(0)/3,full.surface_get_array_index_len(0)/3])
	arena.free()
	preview.free()
	_finish()
