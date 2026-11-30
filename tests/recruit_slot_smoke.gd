extends "res://tests/smoke.gd"

const ARENA := "res://scenes/combat/kingdom_battle.tscn"
const Slot := preload("res://scripts/ui/recruit_slot.gd")
const Art := preload("res://scripts/ui/recruit_art.gd")
const K := BattleModel.Stats.Kind


func _run() -> void:
	var settings := root.get_node("GameSettings")
	settings.solo = false
	settings.voice_enabled = false
	settings.starting_crystals = 10
	settings.battle_rules.standard_auto_default = false
	settings.battle_rules.preschool_auto_default = false
	for resolution in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = resolution
		change_scene_to_file(ARENA)
		if await _expect_scene(ARENA):
			current_scene.set_physics_process(false)
			_check_match(resolution)
	_finish()


func _check_match(resolution: Vector2i) -> void:
	var model: BattleModel = current_scene.model
	var dock := current_scene.get_node("SummonDock")
	var card_area := dock.get_global_rect() as Rect2
	for side in 2:
		var count := 0
		for kind in model.unit_types.size():
			var stats := model.unit_types[kind]
			var era := ["knight", "magic", "legendary"][stats.minimum_age] as String
			var path := Art.ROOT + era.path_join(String(stats.id) + ".png")
			_check(ResourceLoader.exists(path, "Texture2D"), "%s contains one registered illustration" % stats.id)
			var button := dock.card_for(side, kind) as Button
			if stats.minimum_age != 0:
				_check(not (button is Slot) and not button.visible, "later-era illustration framing is still off")
				continue
			var card := button as Slot
			count += 1
			_check(card != null and card_area.encloses(card.get_global_rect()) and card.size == Vector2(154, 105),
					"side %d has an accessible %s slot at %s" % [side, stats.id, resolution])
			var picture: Texture2D = card._glass.get_shader_parameter("illustration")
			_check(picture != null and picture.resource_path == path and picture.get_image().detect_alpha() != Image.ALPHA_NONE
					and card._plate.mouse_filter == Control.MOUSE_FILTER_IGNORE
					and card._glass.get_shader_parameter("hero") == stats.is_hero(),
					"%s displays the player's independent card art and the appropriate rim" % stats.id)
			var price := card.get_node("CrystalCost") as Label
			_check(price.text == str(stats.cost) and price.get_theme_font_size("font_size") == 25
					and price.mouse_filter == Control.MOUSE_FILTER_IGNORE and price.rotation == 0,
					"upright price shows the authored value")
		_check(count == 9, "all nine slots are present on side %d" % side)
	var blue := dock.card_for(0, K.SWORDSMAN) as Slot
	var red := dock.card_for(1, K.ARCHER) as Slot
	var cut := blue.get_global_transform_with_canvas() * Vector2(3, 4)
	var inside := blue.get_global_transform_with_canvas() * Vector2(31, 12)
	var red_center := red.get_global_transform_with_canvas() * (red.size * 0.5)
	for pressed in [true, false]:
		_mouse_button(cut, pressed)
		_touch(1, cut, pressed)
	_check(model.units.is_empty(), "transparent upper corner ignores mouse and native touch")
	for pressed in [true, false]:
		_touch(2, inside, pressed)
		_touch(3, red_center, pressed)
	_check(model.units.size() == 2 and model.crystals == [9, 8] and blue.disabled and red.disabled,
			"independent touch contacts charge the normal cost and set each cooldown")
	_check(float(blue._glass.get_shader_parameter("cooldown")) > 0.0
			and blue.get_node("CardStatus").visible, "cooldown overlays the correct artwork")
	model.crystals[0] = 0
	dock.refresh()
	var catapult := dock.card_for(0, K.CATAPULT) as Slot
	_check(catapult._glass.get_shader_parameter("waiting") and not catapult.disabled,
			"low funds soften artwork while leaving the shortage explanation available")
