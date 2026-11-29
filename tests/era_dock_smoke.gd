extends "res://tests/smoke.gd"
## Exercise real scene controls with mouse and indexed native touch events.

const Match := preload("res://scripts/combat/simulation.gd")
const Settings := preload("res://scripts/settings/game_settings.gd")
const Animator := preload("res://scripts/visuals/unit_animation.gd")
const CardArtwork := preload("res://tests/fixtures/card_artwork.gd")
const ARENA := "res://scenes/combat/kingdom_battle.tscn"
const TEACHER := "res://scenes/ui/teacher_settings.tscn"


func _run() -> void:
	_test_settings_file()
	await _test_teacher_form()
	var settings := root.get_node("GameSettings")
	settings.evolution_enabled = true
	settings.solo = false
	settings.voice_enabled = false
	settings.starting_crystals = 10
	var knight := Animator.profile_for(&"knight")
	var archer := Animator.profile_for(&"archer")
	var swordsman := Animator.profile_for(&"swordsman")
	var originals := [knight.summon_portrait, archer.summon_portrait, swordsman.summon_portrait]
	var artwork := GradientTexture2D.new()
	artwork.gradient = Gradient.new()
	artwork.width = 96
	artwork.height = 160
	var invalid := AtlasTexture.new()
	invalid.atlas = artwork
	invalid.region = Rect2(96, 0, 64, 64)
	var sword_path := swordsman.standee_texture_path
	var archer_path := archer.standee_texture_path
	var sword_backup := swordsman.backup_standee_texture_path
	var archer_backup := archer.backup_standee_texture_path
	swordsman.backup_standee_texture_path = ""
	archer.backup_standee_texture_path = ""
	swordsman.standee_texture_path = ""
	archer.standee_texture_path = ""
	knight.summon_portrait = artwork
	archer.summon_portrait = invalid
	swordsman.summon_portrait = null
	for resolution: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = resolution
		change_scene_to_file(ARENA)
		if await _expect_scene(ARENA):
			_test_pages(resolution)
			_test_card_portraits(artwork, resolution)
	knight.summon_portrait = originals[0]
	archer.summon_portrait = originals[1]
	swordsman.summon_portrait = originals[2]
	swordsman.standee_texture_path = sword_path
	archer.standee_texture_path = archer_path
	swordsman.backup_standee_texture_path = sword_backup
	archer.backup_standee_texture_path = archer_backup
	change_scene_to_file(ARENA)
	if await _expect_scene(ARENA):
		for side in 2:
			var card := _find("BlueSwordsman" if side == 0 else "RedSwordsman")
			var face: TextureRect = card.get_node("Portrait")
			var cloth := face.get_node_or_null("TeamMask") as TextureRect
			var body_crop := face.texture as AtlasTexture
			var cloth_crop := cloth.texture as AtlasTexture if cloth else null
			var mask := swordsman.standee_mask_for(side)
			_check(body_crop and body_crop.atlas == swordsman.standee_for(side) and face.flip_h == (side == 1),
					"both summoning cards fit and mirror the actual swordsman")
			_check((not cloth_crop and not mask) or (cloth_crop and mask and cloth_crop.atlas == mask
					and body_crop.region == cloth_crop.region and body_crop.margin == cloth_crop.margin
					and cloth.flip_h == face.flip_h and cloth.get_global_rect().is_equal_approx(face.get_global_rect())
					and cloth.mouse_filter == Control.MOUSE_FILTER_IGNORE
					and cloth.self_modulate.is_equal_approx(swordsman.blue_tint if side == 0 else swordsman.red_tint)),
					"the swordsman's card uses either its matching mask or an authored team texture")
	_finish()


func _test_settings_file() -> void:
	var settings := Settings.new()
	var file := FileAccess.create_temp(FileAccess.READ_WRITE)
	var path := file.get_path_absolute()
	for duration in [0, 15, 30, 45, 60, 37, 120]:
		var saved := settings.save_settings({"preparation_seconds": duration, "castle_defense_enabled": false}, path)
		settings.preparation_seconds = 0
		settings.castle_defense_enabled = true
		settings.load_settings(path)
		var model := Match.new(settings.make_match_rules())
		settings.preparation_seconds = 100
		_check(saved == OK and not model.rules.castle_defense_enabled and is_equal_approx(model.preparation_left, duration),
			"saved %ds and defense preference apply to the next match and are isolated from further settings" % duration)
	for pair in [[-8, 0], [150, 120], ["invalid", 30]]:
		var config := ConfigFile.new()
		config.set_value("teacher", "preparation_seconds", pair[0])
		config.set_value("teacher", "castle_defense_enabled", "invalid")
		config.save(path)
		settings.load_settings(path)
		_check(settings.preparation_seconds == pair[1] and settings.castle_defense_enabled, "invalid preparation/defense input has safe bounds and defaults")
	var saved := settings.save_settings({"preparation_seconds": "invalid", "castle_defense_enabled": 42}, path)
	var persisted := ConfigFile.new()
	persisted.load(path)
	_check(saved == OK and settings.preparation_seconds == 30 and settings.castle_defense_enabled
		and persisted.get_value("teacher", "preparation_seconds") == 30
		and persisted.get_value("teacher", "castle_defense_enabled") == true,
		"the settings API stores validated defaults for malformed external values")
	settings.free()


func _test_teacher_form() -> void:
	var settings := root.get_node("GameSettings")
	settings.preparation_seconds = 37
	settings.castle_defense_enabled = false
	change_scene_to_file(TEACHER)
	if not await _expect_scene(TEACHER):
		return
	var durations: OptionButton = current_scene.get_node("%Preparation")
	var custom: SpinBox = current_scene.get_node("%CustomSeconds")
	var ids := []
	for index in durations.item_count:
		ids.append(durations.get_item_id(index))
	_check(ids == [0, 15, 30, 45, 60, 121] and custom.visible and custom.value == 37.0, "teacher can pick five presets or enter a custom integer")
	_check(not current_scene.get_node("%Defense").button_pressed and _click_button("%Defaults"), "teacher can restore the defaults in the form")
	_check(durations.get_selected_id() == 30 and not custom.visible and current_scene.get_node("%Defense").button_pressed
		and settings.preparation_seconds == 37 and not settings.castle_defense_enabled, "restore previews the original preset until the teacher saves")
	if not _click_button("%Save") or not await _expect_scene(MODE_SELECT):
		return
	_check(settings.preparation_seconds == 30 and settings.castle_defense_enabled, "save commits the restored setup")


func _find(id: String) -> Button:
	return current_scene.find_child(id, true, false) as Button


func _center(control: Control) -> Vector2:
	return control.get_global_transform_with_canvas() * (control.size * 0.5)


func _touch_together(first: Button, second: Button) -> void:
	var a := _center(first)
	var b := _center(second)
	for down: bool in [true, false]:
		_touch(0, a, down)
		_touch(1, b, down)


func _test_pages(resolution: Vector2i) -> void:
	var model: Match = current_scene.model
	var dock: Control = current_scene.get_node("SummonDock")
	var questions: Control = current_scene.get_node("Questions")
	var battlefield: Control = current_scene.get_node("BattleView")
	var spring_view := current_scene.get_node("BattleView/Starwell") as Node2D
	var ring_bottom := spring_view.to_global(Vector2.DOWN * model.well.radius)
	_check(battlefield.get_global_rect().has_point(ring_bottom) and ring_bottom.y < questions.global_position.y,
		"the entire default starwell ring fits above the quiz at %s" % str(resolution))
	var geometry_ok := true
	var ordinary := 0
	var heroes := 0
	var card_rects: Array[Rect2] = []
	for stats in model.unit_types:
		var card := _find("Blue" + String(stats.id).to_pascal_case())
		if stats.minimum_age == Match.Rules.Age.KNIGHT:
			var rect := card.get_global_rect()
			for previous in card_rects:
				geometry_ok = geometry_ok and not previous.intersects(rect)
			card_rects.append(rect)
			geometry_ok = geometry_ok and card.is_visible_in_tree() and dock.get_global_rect().encloses(rect)
			geometry_ok = geometry_ok and rect.size.x >= 150 and rect.size.y >= 105
			if stats.is_hero():
				heroes += 1
			else:
				ordinary += 1
		else:
			geometry_ok = geometry_ok and not card.is_visible_in_tree()
	var option: Button = current_scene.panels[0].get_node("Choice0")
	_check(geometry_ok and ordinary == 7 and heroes == 2 and not questions.get_global_rect().intersects(battlefield.get_global_rect())
		and not questions.get_global_rect().intersects(dock.get_global_rect()) and option.size.x >= 136 and option.size.y >= 106
		and option.get_theme_font_size("font_size") >= 64, "%s shows two separate control rows and nine large knight cards" % str(resolution))
	_check(_find("BlueEra1") == null and _find("RedEra2") == null, "neither kingdom requires manual paging or upgrade controls")
	var population := current_scene.find_child("BluePopulation", true, false) as Label
	var events := []
	current_scene.age_sound_requested.connect(func(side, era): events.append([side, era]))
	_touch_together(_find("BlueCaptain"), _find("RedSharpshooter"))
	_check(model.crystals == [2, 2] and model.units.size() == 2 and _find("BlueCaptain").disabled
		and _find("RedSharpshooter").disabled and population.text == "1/60", "two native contacts recruit independently and update hero and population states")
	_click_button(current_scene.get_path_to(_find("BlueAutoTarget")))
	_check(_find("BlueSharpshooter").disabled and not _find("BlueArcher").disabled, "only ordinary troops are selectable for automatic recruitment")
	_click_button(current_scene.get_path_to(_find("BlueArcher")))
	var old_touch := _center(_find("BlueSwordsman"))
	_touch(2, old_touch, true)
	model._gain_experience(0, 50, &"combat")
	_touch(2, old_touch, false)
	_check(not _find("BlueKnight").visible and _find("RedKnight").visible and _find("BlueMage").visible
		and not _find("RedMage").visible and model.units.size() == 2 and events == [[0,1]], "automatic transition updates only one side and invalidates a held old card")
	var offered := 0
	card_rects.clear()
	var order: Array[Button] = []
	for stats in model.unit_types:
		var card := _find("Blue" + String(stats.id).to_pascal_case())
		if stats.minimum_age == Match.Rules.Age.MAGIC:
			offered += 1
			var rect := card.get_global_rect()
			order.append(card)
			for previous in card_rects:
				geometry_ok = geometry_ok and not previous.intersects(rect)
			card_rects.append(rect)
			geometry_ok = geometry_ok and card.is_visible_in_tree() and dock.get_global_rect().encloses(rect)
			geometry_ok = geometry_ok and rect.size.x >= 150 and rect.size.y >= 105
		else:
			geometry_ok = geometry_ok and not card.is_visible_in_tree()
	order.sort_custom(func(a: Button, b: Button) -> bool:
		return a.position.x < b.position.x if a.position.y == b.position.y else a.position.y < b.position.y)
	var expected := ["BlueMagicSwordsman","BlueGolem","BlueMage","BlueFrostMage","BlueGriffin","BluePriest","BlueFireSpirit","BlueArchmage","BlueElfQueen"]
	_check(order.map(func(card): return String(card.name)) == expected, "complete magic bench follows the nine authored seats")
	_check(geometry_ok and offered == 9 and model.auto_kind[0] == Match.Stats.Kind.MAGE
		and dock._target_names[0].text == model.unit_types[model.auto_kind[0]].display_name,
		"the current magic roster and mapped auto target are visible at " + str(resolution))
	model._gain_experience(1, 50, &"combat")
	var question := model.active_questions[0]
	var answer: Button = current_scene.panels[0].get_node("Choice%d" % question.answers.find(question.correct))
	_touch_together(answer, _find("RedMage"))
	_check(model.crystals == [3, 0] and model.units.size() == 3 and events == [[0,1],[1,1]],
		"one child can answer while the other uses the newly opened magic roster")
	model.rules.army_limit = 1
	dock.refresh()
	_check(_find("BlueGolem").disabled and dock._state_labels[Match.Stats.Kind.GOLEM].text == "人口不足",
		"full population visibly prevents another purchase")
	_click_button("%RestartButton")
	_check(_find("BlueKnight").visible and _find("RedKnight").visible and not _find("BlueMage").visible
		and not _find("BlueCaptain").disabled and model.units.is_empty() and population.text == "0/1",
		"restart returns both sides to knight recruitment and frees population")
	model.rules.army_limit = 60
	_test_legendary_page(model, resolution)


func _test_legendary_page(model: Match, resolution: Vector2i) -> void:
	var dock: Control = current_scene.get_node("SummonDock")
	var question_id: int = model.active_questions[0].token
	model.crystals.assign([60, 60])
	model._gain_experience(0, 150, &"combat")
	_check(_find("BlueTemplar").is_visible_in_tree() and _find("RedKnight").is_visible_in_tree(),
		"one kingdom can use the legendary bench while the other is still in the knight age")
	model._gain_experience(1, 150, &"combat")
	var rects: Array[Rect2] = []
	for side in 2:
		var prefix := "Blue" if side == 0 else "Red"
		for kind in model.unit_types.size():
			var stats := model.unit_types[kind]
			var card := _find(prefix + String(stats.id).to_pascal_case())
			var legendary := stats.minimum_age == Match.Rules.Age.LEGENDARY
			_check(card.is_visible_in_tree() == legendary, "final page visibility for " + String(card.name))
			if not legendary:
				continue
			var rect := card.get_global_rect()
			var clear := true
			for previous in rects:
				clear = clear and not rect.intersects(previous)
			rects.append(rect)
			_check(clear and dock.get_global_rect().encloses(rect) and rect.size.x >= 150 and rect.size.y >= 105,
				"%s has its own two-row touch target at %s" % [card.name, resolution])
			var pop: Label = card.get_node("PopulationCost")
			var price: Label = dock._cost_labels[side * model.unit_types.size() + kind]
			_check(price.text == str(stats.cost) and rect.encloses(price.get_global_rect())
				and (pop.visible and pop.text == str(stats.population_cost) and rect.encloses(pop.get_global_rect())
					if stats.recruitable else not pop.visible and card.disabled),
				"crystal price is visible and population is shown only for playable " + String(card.name))
	_check(rects.size() == 20 and model.active_questions[0].token == question_id,
		"both legendary pages have ten cards and keep the original question")
	var blue_before := model.crystals[0]
	var red_before := model.crystals[1]
	_touch_together(_find("BlueWujiSwordImmortal"), _find("RedWujiSwordImmortal"))
	_check(model.crystals == [blue_before - 8, red_before - 8] and model.units.size() == 2
		and model.hero_alive(0, Match.Stats.Kind.WUJI_SWORD_IMMORTAL)
		and model.hero_alive(1, Match.Stats.Kind.WUJI_SWORD_IMMORTAL),
		"simultaneous contacts independently purchase one sword immortal for each side")
	_touch_together(_find("BlueDragonKing"), _find("RedStarQueen"))
	_check(model.units.size() == 4 and _find("BlueDragonKing").disabled and _find("RedStarQueen").disabled,
		"two simultaneous hero touches summon and lock the correct legendary cards")
	var question := model.active_questions[0]
	var answer: Button = current_scene.panels[0].get_node("Choice%d" % question.answers.find(question.correct))
	var blue: int = model.crystals[0]
	var red: int = model.crystals[1]
	_touch_together(answer, _find("RedPhoenix"))
	_check(model.crystals[0] == blue + 1 and model.crystals[1] == red - model.unit_types[Match.Stats.Kind.PHOENIX].cost
		and model.units.size() == 5, "one child answers while the other recruits a phoenix")
	_click_button("%RestartButton")
	_check(_find("BlueKnight").visible and _find("RedKnight").visible and not _find("BlueDragonKing").visible
		and model.units.is_empty() and model.experience == [0, 0], "restart clears the legendary bench for both sides")


func _test_card_portraits(artwork: Texture2D, resolution: Vector2i) -> void:
	var model: Match = current_scene.model
	for side in 2:
		var prefix := "Blue" if side == 0 else "Red"
		var card := _find(prefix + "Knight")
		var portrait: TextureRect = card.get_node("Portrait")
		_check(portrait.texture == artwork and portrait.flip_h == (side == 1)
			and portrait.expand_mode == TextureRect.EXPAND_IGNORE_SIZE
			and portrait.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			and portrait.mouse_filter == Control.MOUSE_FILTER_IGNORE
			and card.get_global_rect().encloses(portrait.get_global_rect()) and CardArtwork.visible_rect(portrait, artwork).size.y >= card.size.y * 0.66,
			"%s uses the fitted artwork in its existing hit area at %s" % [card.name, resolution])
		for kind in [Match.Stats.Kind.SWORDSMAN, Match.Stats.Kind.ARCHER]:
			var fallback = _find(prefix + String(model.unit_types[kind].id).to_pascal_case()).get_node("Portrait")
			_check(fallback.is_visible_in_tree() and fallback.texture == null and fallback.side == side and fallback.kind == kind,
				"absent or invalid artwork keeps the correct team and unit silhouette")
	var blue := _center(_find("BlueKnight").get_node("Portrait"))
	var red := _center(_find("RedKnight").get_node("Portrait"))
	var stock := model.crystals.duplicate()
	var cost := model.unit_types[Match.Stats.Kind.KNIGHT].cost
	_mouse_button(blue, true)
	_mouse_button(blue, false)
	_touch(3, red, true)
	_touch(3, red, false)
	_check(model.units.size() == 2 and model.crystals == [stock[0] - cost, stock[1] - cost],
		"a mouse click and finger tap on the custom portraits each recruit once")
