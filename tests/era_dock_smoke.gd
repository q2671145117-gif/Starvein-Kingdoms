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
		var blue := _find("BlueSwordsman")
		var red := _find("RedSwordsman")
		var blue_glass := (blue.get_child(0) as ColorRect).material as ShaderMaterial
		var red_glass := (red.get_child(0) as ColorRect).material as ShaderMaterial
		_check(blue_glass.get_shader_parameter("illustration") == red_glass.get_shader_parameter("illustration")
			and CardArtwork.ink_ratio(blue, &"swordsman") >= 0.40 and CardArtwork.ink_ratio(red, &"swordsman") >= 0.40,
			"both teams share the independent official swordsman UI texture and its framing")
		_check(blue_glass.get_shader_parameter("team_color") != red_glass.get_shader_parameter("team_color"),
			"the frame identifies the team without replacing the UI portrait")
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
	var geometry_ok := true
	var ordinary := 0
	var heroes := 0
	var card_rects: Array[Rect2] = []
	for stats in model.unit_types:
		var card := _find("Blue" + String(stats.id).to_pascal_case())
		if stats.minimum_age == Match.Rules.Age.KNIGHT:
			var rect := card.get_global_rect()
			geometry_ok = geometry_ok and CardArtwork.distinct_row_slot(rect, card_rects)
			card_rects.append(rect)
			geometry_ok = geometry_ok and card.is_visible_in_tree() and dock.get_global_rect().encloses(rect)
			if stats.is_hero():
				heroes += 1
			else:
				ordinary += 1
		else:
			geometry_ok = geometry_ok and not card.is_visible_in_tree()
	var option: Button = current_scene.panels[0].get_node("Choice0")
	_check(geometry_ok and ordinary == 7 and heroes == 2 and not questions.get_global_rect().intersects(battlefield.get_global_rect())
		and not questions.get_global_rect().intersects(dock.get_global_rect()) and option.size.x >= 136 and option.size.y >= 106
		and option.get_theme_font_size("font_size") >= 64, "%s shows separate quiz and single-row targets for nine knights" % str(resolution))
	_check(_find("BlueEra1") == null and _find("RedEra2") == null, "neither kingdom requires manual paging or upgrade controls")
	var population := current_scene.find_child("BluePopulation", true, false) as Label
	var events := []
	current_scene.age_sound_requested.connect(func(side, era): events.append([side, era]))
	model.hero_progress.fill(Match.Rules.HERO_PROGRESS_LIMIT)
	dock.refresh()
	_touch_together(_find("BlueCaptain"), _find("RedSharpshooter"))
	_check(model.crystals == [4, 4] and model.hero_progress == [0, 0] and model.units.size() == 2 and _find("BlueCaptain").disabled
		and _find("RedSharpshooter").disabled and population.text == "5/30", "two native contacts spend their own hero opportunity and populate five places on each side")
	model.set_auto_kind(0, Match.Stats.Kind.SHARPSHOOTER)
	_check(model.auto_kind[0] == Match.Stats.Kind.KNIGHT and not model.is_auto_eligible(0, Match.Stats.Kind.SHARPSHOOTER),
		"the hero remains ineligible for automatic recruitment")
	model.set_auto_kind(0, Match.Stats.Kind.ARCHER)
	_check(model.auto_kind == [Match.Stats.Kind.ARCHER, Match.Stats.Kind.KNIGHT]
		and model.crystals == [4, 4], "the existing model selects one ordinary target without paying or changing red")
	var old_touch := _center(_find("BlueSwordsman"))
	_touch(2, old_touch, true)
	model._gain_experience(0, model.rules.magic_experience, &"combat")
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
			geometry_ok = geometry_ok and CardArtwork.distinct_row_slot(rect, card_rects)
			card_rects.append(rect)
			geometry_ok = geometry_ok and card.is_visible_in_tree() and dock.get_global_rect().encloses(rect)
		else:
			geometry_ok = geometry_ok and not card.is_visible_in_tree()
	order.sort_custom(func(a: Button, b: Button) -> bool:
		return a.position.x < b.position.x if a.position.y == b.position.y else a.position.y < b.position.y)
	var expected := ["BlueMagicSwordsman","BlueGolem","BlueMage","BlueFrostMage","BlueGriffin","BluePriest","BlueFireSpirit","BlueArchmage","BlueElfQueen"]
	_check(order.map(func(card): return String(card.name)) == expected, "complete magic bench follows the nine authored seats")
	_check(geometry_ok and offered == 9 and model.auto_kind[0] == Match.Stats.Kind.MAGE
		and model.auto_kind[1] == Match.Stats.Kind.KNIGHT
		and dock.card_for(0, model.auto_kind[0]) == _find("BlueMage"),
		"the current magic roster includes the independently remapped target at " + str(resolution))
	model._gain_experience(1, model.rules.magic_experience, &"combat")
	current_scene._physics_process(model.rules.collection_seconds)
	var question := model.active_questions[0]
	var answer: Button = current_scene.panels[0].get_node("Choice%d" % question.answers.find(question.correct))
	_touch_together(answer, _find("RedMage"))
	_check(model.crystals == [4, 1] and model.collection_phase(0) == &"returning",
		"the other player can buy immediately while the blue ore is still travelling")
	current_scene._physics_process(Match.OreCollection.RETURN_SECONDS)
	_check(model.crystals == [6, 1] and model.units.size() == 3 and events == [[0,1],[1,1]],
		"one child can answer while the other uses the newly opened magic roster")
	model.rules.army_limit = 1
	dock.refresh()
	_check(_find("BlueGolem").disabled and _find("BlueGolem").get_node("Status/StateSymbol").is_visible_in_tree()
		and _find("BlueGolem").get_node("Status/StateSymbol").symbol == &"population",
		"full population visibly prevents another purchase")
	_click_button("%RestartButton")
	_check(_find("BlueKnight").visible and _find("RedKnight").visible and not _find("BlueMage").visible
		and _find("BlueCaptain").disabled and model.hero_progress == [0, 0] and model.units.is_empty() and population.text == "0/1",
		"restart returns both sides to knight recruitment and frees population")
	model.rules.army_limit = 30
	_test_legendary_page(model, resolution)


func _test_legendary_page(model: Match, resolution: Vector2i) -> void:
	var dock: Control = current_scene.get_node("SummonDock")
	current_scene._physics_process(model.rules.collection_seconds)
	var question_id: int = model.active_questions[0].token
	model.crystals.assign([8, 8])
	model.hero_progress.fill(Match.Rules.HERO_PROGRESS_LIMIT)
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
			var clear := CardArtwork.distinct_row_slot(rect, rects)
			rects.append(rect)
			_check(clear and dock.get_global_rect().encloses(rect),
				"%s has its own single-row touch target at %s" % [card.name, resolution])
			var entry := card.get_node("HeroCharge" if stats.is_hero() else "CrystalCost") as Control
			var population := card.get_node("PopulationCost/Count") as Label
			var amount_ok: bool = entry.get("filled") == Match.Rules.HERO_PROGRESS_LIMIT if stats.is_hero() else entry.get("text") == str(stats.cost)
			_check(amount_ok and entry.is_visible_in_tree() and rect.encloses(entry.get_global_rect())
					and population.is_visible_in_tree() and rect.encloses(population.get_global_rect())
					and not population.get_parent().get_global_rect().intersects(card.get_node("CardStatus").get_global_rect())
					and population.text == str(stats.population_cost) and stats.display_name in card.accessibility_name and str(stats.population_cost) in card.accessibility_name,
					"the correct economy and accessible unit identity are retained on " + String(card.name))
	_check(rects.size() == 20 and model.active_questions[0].token == question_id,
		"both legendary pages have ten cards and keep the original question")
	var blue_before := model.crystals[0]
	var red_before := model.crystals[1]
	_touch_together(_find("BlueWujiSwordImmortal"), _find("RedWujiSwordImmortal"))
	_check(model.crystals == [blue_before, red_before] and model.hero_progress == [0, 0] and model.units.size() == 2
		and model.hero_alive(0, Match.Stats.Kind.WUJI_SWORD_IMMORTAL)
		and model.hero_alive(1, Match.Stats.Kind.WUJI_SWORD_IMMORTAL),
		"simultaneous contacts independently purchase one sword immortal for each side")
	model.hero_progress.fill(Match.Rules.HERO_PROGRESS_LIMIT)
	dock.refresh()
	_touch_together(_find("BlueDragonKing"), _find("RedStarQueen"))
	_check(model.units.size() == 4 and _find("BlueDragonKing").disabled and _find("RedStarQueen").disabled,
		"two simultaneous hero touches summon and lock the correct legendary cards")
	var question := model.active_questions[0]
	var answer: Button = current_scene.panels[0].get_node("Choice%d" % question.answers.find(question.correct))
	var blue: int = model.crystals[0]
	var red: int = model.crystals[1]
	_touch_together(answer, _find("RedPhoenix"))
	_check(model.crystals[0] == blue and model.collection_phase(0) == &"returning",
		"the legendary quiz closes before the blue transport credits its crystals")
	current_scene._physics_process(Match.OreCollection.RETURN_SECONDS)
	_check(model.crystals[0] == blue + Match.Rules.FIRST_ANSWER_CRYSTALS and model.crystals[1] == red - model.unit_types[Match.Stats.Kind.PHOENIX].cost
		and model.units.size() == 5, "one child answers while the other recruits a phoenix")
	_click_button("%RestartButton")
	_check(_find("BlueKnight").visible and _find("RedKnight").visible and not _find("BlueDragonKing").visible
		and model.units.is_empty() and model.experience == [0, 0], "restart clears the legendary bench for both sides")


func _test_card_portraits(artwork: Texture2D, resolution: Vector2i) -> void:
	var model: Match = current_scene.model
	for side in 2:
		var prefix := "Blue" if side == 0 else "Red"
		for kind in [Match.Stats.Kind.KNIGHT, Match.Stats.Kind.SWORDSMAN, Match.Stats.Kind.ARCHER]:
			var id := model.unit_types[kind].id
			var card := _find(prefix + String(id).to_pascal_case())
			var material := (card.get_child(0) as ColorRect).material as ShaderMaterial
			_check(material.get_shader_parameter("illustration") != artwork and CardArtwork.ink_ratio(card, id) >= 0.40,
				"%s keeps its dedicated illustration with a custom, missing or invalid combat portrait at %s" % [card.name, resolution])
	var blue := _center(_find("BlueKnight"))
	var red := _center(_find("RedKnight"))
	var stock := model.crystals.duplicate()
	var cost := model.unit_types[Match.Stats.Kind.KNIGHT].cost
	_mouse_button(blue, true)
	_mouse_button(blue, false)
	_touch(3, red, true)
	_touch(3, red, false)
	_check(model.units.size() == 2 and model.crystals == [stock[0] - cost, stock[1] - cost],
		"a mouse click and finger tap on the dedicated portraits each recruit once")
