extends "res://tests/smoke.gd"

const Layout := preload("res://scripts/visuals/castle_visual_layout.gd")
const Era := preload("res://scripts/combat/kingdom_eras.gd")
const DefenseView := preload("res://scripts/combat/castle_defense_view.gd")
const ARENA := "res://scenes/combat/kingdom_battle.tscn"
const PLAY_WINDOW := Rect2(0, 122, 1920, 666)


func _run() -> void:
	if not _check(change_scene_to_file(ARENA) == OK, "load actual castle battle") or not await _expect_scene(ARENA):
		_finish()
		return
	current_scene.set_physics_process(false)
	var eras: Era = current_scene.get_node("BattleView/CastleEras")
	for age in 3:
		_check_profile(age, eras)
	_check_events(eras)
	_finish()


func _check_profile(age: int, eras: Era) -> void:
	var profile := Layout.PROFILES[age]
	_check(profile.texture.get_size() == Vector2(1402, 1122) and profile.heraldry_mask.get_size() == profile.texture.get_size(),
		"full original RGBA artwork and registered heraldry mask, age %d" % age)
	var source := profile.texture.get_image()
	var mask := profile.heraldry_mask.get_image()
	var team_pixels := [Vector2i(672,148), Vector2i(898,196), Vector2i(814,718)]
	var kept_pixels := [Vector2i(896,936), Vector2i(882,940), Vector2i(816,940)]
	_check(source.get_pixel(1, 1).a < 0.02 and mask.get_pixelv(team_pixels[age]).r > 0.9
		and mask.get_pixelv(kept_pixels[age]).r < 0.01 and mask.get_pixel(600, 980).r < 0.01,
		"transparent corner, marked pennant/crest, preserved gate material and masonry, age %d" % age)
	for side in 2:
		var sprite: Sprite2D = eras._images[side][age]
		var art := Layout.art_transform(side, age)
		var bounds := Layout.bounds(side, age)
		var direction := 1.0 if side == 0 else -1.0
		var visible_part := bounds.intersection(PLAY_WINDOW)
		_check(sprite.texture == profile.texture and sprite.transform.is_equal_approx(art)
			and signf(art.x.x) == direction and is_equal_approx(art.x.length(), art.y.length())
			and (bounds.position.x < -250 if side == 0 else bounds.end.x > 2170)
			and bounds.position.y < PLAY_WINDOW.position.y and bounds.end.y < PLAY_WINDOW.end.y
			and visible_part.size.x >= 500 and visible_part.size.y >= 460
			and visible_part.size.x * 2 <= PLAY_WINDOW.size.x - 770,
			"age %d side %d is enlarged uniformly and clipped at the outer edge while preserving an open center" % [age, side])
		_check(sprite.material == null if side == 0 else (sprite.material as ShaderMaterial).get_shader_parameter("heraldry_mask") == profile.heraldry_mask,
			"only the red side uses its age-specific spatial mask")
		_check(Layout.gate_floor(side, age).is_equal_approx(art * profile.threshold)
			and bounds.has_point(art * profile.ground) and bounds.has_point(art * profile.durability)
			and bounds.has_point(art * profile.collapse) and bounds.has_point(art * profile.crest)
			and PLAY_WINDOW.has_point(Layout.gate_floor(side, age))
			and PLAY_WINDOW.encloses(Layout.durability_rect(side, age))
			and PLAY_WINDOW.has_point(Layout.evolution_title(side, age) - Vector2(137, 24))
			and PLAY_WINDOW.has_point(Layout.evolution_title(side, age) + Vector2(137, 0)),
			"building, gate, HP, crest and destruction anchors are registered")
		var near := Layout.gate_impact(side, current_scene.model._castle_edge(side, 545), age)
		var far := Layout.gate_impact(side, current_scene.model._castle_edge(side, 650), age)
		_check(near.is_equal_approx(art * profile.hit_top) and far.is_equal_approx(art * profile.hit_bottom)
			and visible_part.has_point(near) and visible_part.has_point(far)
			and near.y < far.y and far.y < Layout.gate_floor(side, age).y, "siege effects stay inside the era-specific arch")
		for post in 2:
			var feet := Layout.post_position(side, age, post)
			var facing := Vector2(direction, 1) * DefenseView.GUARD_SCALE
			var guard_transform := Transform2D(0.0, facing, 0.0, feet)
			var archer := guard_transform * DefenseView.ARCHER.standee_rect()
			var bow := guard_transform * DefenseView.ARCHER.weapon_anchor
			_check(visible_part.has_point(feet) and PLAY_WINDOW.encloses(archer) and PLAY_WINDOW.has_point(bow)
				and feet.y < near.y and profile.posts[0] != profile.posts[1],
				"both defenders and bow origins are visible on separate platforms, age %d side %d" % [age, side])


func _check_events(eras: Era) -> void:
	var model: BattleModel = current_scene.model
	model.rules.evolution_enabled = true
	model.castle_hp[0] = 173
	var guard: DefenseView = current_scene.get_node("BattleView/CastleDefense")
	var unit := BattleModel.Unit.new(0, 1, 0, model.unit_types[0], Vector2(305,600))
	model.units.append(unit)
	model.defense._fire(0, 0, 0, unit)
	var arrow: BattleModel.Defense.Arrow = model.defense.arrows.back()
	var release := guard.arrow_start(arrow)
	var duration := arrow.duration
	model._gain_experience(0, model.rules.magic_experience, &"combat")
	model.match_time += 0.35
	current_scene._refresh(0.0)
	var old_img: Sprite2D = eras._images[0][0]
	var new_img: Sprite2D = eras._images[0][1]
	_check(old_img.visible and new_img.visible and new_img.self_modulate.a > 0.3 and new_img.self_modulate.a < 0.7
		and eras._images[1][0].visible and not eras._images[1][1].visible, "only the evolving side crossfades both era artworks")
	var old_alpha := new_img.self_modulate.a
	model.paused = true
	current_scene._physics_process(1.0)
	_check(is_equal_approx(new_img.self_modulate.a, old_alpha) and model.castle_hp[0] == 173
		and guard.arrow_start(arrow).is_equal_approx(release) and arrow.duration == duration
		and guard._flights.z_index > current_scene.get_node("BattleView/Figures").z_index,
		"pause holds the fade; a launched arrow keeps its original bow, clock and foreground layer")
	model.paused = false
	model.match_time += 0.7
	current_scene._refresh(0.0)
	_check(new_img.visible and is_equal_approx(new_img.self_modulate.a, 1.0) and not old_img.visible,
		"the fade settles on the new castle")
	model._gain_experience(1, 150, &"combat")
	model._gain_experience(0, model.rules.legendary_experience - model.experience[0], &"combat")
	current_scene._refresh(0.0)
	_check(eras._ages == [2,2] and model.castle_hp[0] == 173, "both simultaneous events and a double-threshold crossing preserve HP")
	model.castle_hp[1] = 0
	model.winner = 0
	current_scene._refresh(0.0)
	_check(eras._health[1] == 0.0 and eras._images[1][2].visible and not eras._images[1][0].visible
		and eras._images[1][2].self_modulate.r < 0.8, "deciding blow keeps the defeated castle's final era and destroyed feedback")
	current_scene._restart()
	_check(eras._ages == [0,0] and eras._images[0][0].visible and eras._images[1][0].visible
		and not eras._images[0][2].visible and eras._health[1] == 1.0
		and model.castle_hp == [300,300], "restart restores both castles and removes all local presentation state")
	model.rules.evolution_enabled = false
	current_scene._refresh(0.0)
	_check(eras.visible and eras._images[0][0].is_visible_in_tree() and eras._images[1][0].is_visible_in_tree(),
		"turning off teacher evolution retains both knight castles")
