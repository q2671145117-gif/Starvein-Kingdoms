extends "res://tests/smoke.gd"

const ARENA := "res://scenes/combat/kingdom_battle.tscn"
const Slot := preload("res://scripts/ui/recruit_slot.gd")
const Art := preload("res://scripts/ui/recruit_art.gd")
const Artwork := preload("res://tests/fixtures/card_artwork.gd")
const K := BattleModel.Stats.Kind
# These three latest supplied illustrations intentionally include a painted background.
const PAINTED_BACKGROUNDS := [&"frost_mage", &"phoenix", &"star_queen"]


func _run() -> void:
	var settings := root.get_node("GameSettings")
	settings.solo = false
	settings.voice_enabled = false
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
	_check_geometry(resolution)
	var rules := model.rules
	_exercise_initial_purchases()
	_check_wallet_text()
	current_scene._restart()
	for stage in [[1, 0], [1, 1], [1, 2], [2, 2]]:
		for side in 2:
			var delta := rules.experience_for_age(stage[side]) - model.experience[side]
			if delta > 0:
				model._gain_experience(side, delta, &"study")
		_check_geometry(resolution)

	# The other child's upgrade from nine to ten cards narrows *both* rows.
	# A held press on the old last seat must not become a new purchase on release.
	current_scene._restart()
	for answer in BattleModel.Rules.HERO_PROGRESS_LIMIT:
		var question := model.begin_question(0)
		_check(model.answer_question(0, question.token, question.correct) == &"correct", "a real answer charges the hero for the held-touch check")
	dock.refresh()
	var last := dock.card_for(0, K.SHARPSHOOTER) as Slot
	var old_at := last.get_global_transform_with_canvas() * (last.size * 0.5)
	_touch(4, old_at, true)
	model._gain_experience(1, rules.experience_for_age(BattleModel.Rules.Age.LEGENDARY), &"study")
	var stock := model.crystals.duplicate()
	_touch(4, old_at, false)
	_check(model.units.is_empty() and model.crystals == stock and model.hero_progress[0] == 4,
			"an opposite-side age reflow cancels a held outdated position without spending the hero charge")
	_check_geometry(resolution)
	var current_at := last.get_global_transform_with_canvas() * (last.size * 0.5)
	_touch(4, current_at, true)
	_touch(4, current_at, false)
	_check(model.hero_alive(0, K.SHARPSHOOTER) and model.crystals[0] == stock[0] and model.hero_progress[0] == 0,
			"the fresh target at its new position recruits the expected hero once")


func _check_geometry(resolution: Vector2i) -> void:
	var model: BattleModel = current_scene.model
	var dock: Control = current_scene.get_node("SummonDock")
	var scene := current_scene.get_global_rect() as Rect2
	var dock_area := dock.get_global_rect()
	var question_area: Rect2 = current_scene.get_node("Questions").get_global_rect()
	var battlefield: Rect2 = current_scene.get_node("BattleView").get_global_rect()
	var previous: Array[Rect2] = []
	var side_widths: Array[float] = []
	for side in 2:
		var row: Array[Slot] = []
		var side_rect := Rect2(scene.position.x + side * scene.size.x * 0.5, dock_area.position.y,
				scene.size.x * 0.5, dock_area.size.y)
		for kind in model.unit_types.size():
			var stats := model.unit_types[kind]
			var card := dock.card_for(side, kind) as Slot
			_check(card != null and card.is_visible_in_tree() == (stats.minimum_age == model.ages[side]),
					"only this side's current-era slots appear at %s (%d/%d)" % [resolution, side, kind])
			if not card or not card.is_visible_in_tree():
				continue
			row.append(card)
			var area := card.get_global_rect()
			_check(Artwork.distinct_row_slot(area, previous) and side_rect.encloses(area)
					and not area.intersects(question_area) and not area.intersects(battlefield) and area.position.y >= 860,
					"%s has a full-size independent touch region at %s" % [card.name, resolution])
			previous.append(area)
			var era: String = ["knight", "magic", "legendary"][stats.minimum_age]
			var path := Art.ROOT + era.path_join(String(stats.id) + ".png")
			var illustration := card._glass.get_shader_parameter("illustration") as Texture2D
			var peer := dock.card_for(1 - side, kind) as Slot
			_check(illustration != null and illustration.resource_path == path and illustration == peer._glass.get_shader_parameter("illustration")
					and ResourceLoader.exists(path, "Texture2D")
					and (illustration.get_image().detect_alpha() == Image.ALPHA_NONE) == (stats.id in PAINTED_BACKGROUNDS)
					and card._glass.get_shader_parameter("has_art") and card._glass.get_shader_parameter("hero") == stats.is_hero()
					and card._plate.mouse_filter == Control.MOUSE_FILTER_IGNORE,
					"%s uses the dedicated original illustration on both sides and its correct rim" % stats.id)
			var price := card.get_node_or_null("CrystalCost") as Label
			var charge := card.get_node_or_null("HeroCharge") as Control
			var presentation_ok := false
			if stats.is_hero():
				presentation_ok = not price and charge and charge.is_visible_in_tree() and area.encloses(charge.get_global_rect()) \
						and charge.mouse_filter == Control.MOUSE_FILTER_IGNORE and charge.rotation == 0 \
						and charge.get("capacity") == 4 and charge.get("filled") == model.hero_progress[side]
			else:
				presentation_ok = not charge and price and price.text == str(stats.cost) and price.get_theme_font_size("font_size") >= 25 \
						and price.is_visible_in_tree() and price.mouse_filter == Control.MOUSE_FILTER_IGNORE and price.rotation == 0 \
						and area.encloses(price.get_global_rect())
			_check(presentation_ok and card.get_node_or_null("UnitName") == null and stats.display_name in card.accessibility_name,
					"%s displays the correct upright price or charge and retains an accessible identity" % card.name)
		row.sort_custom(func(a: Slot, b: Slot) -> bool: return a.position.x < b.position.x)
		var count := 10 if model.ages[side] == BattleModel.Rules.Age.LEGENDARY else 9
		_check(row.size() == count, "%d single-row cards appear at %s" % [count, resolution])
		if row.is_empty():
			continue
		side_widths.append(row[0].size.x)
		for index in range(1, row.size()):
			_check(_gap_is_clear(dock, row[index - 1], row[index]), "three depths of the slanted boundary separate seats %d and %d" % [index - 1, index])
	_check(side_widths.size() == 2 and is_equal_approx(side_widths[0], side_widths[1]),
			"both children retain equal width in homogeneous and mixed eras")


func _gap_is_clear(dock: Control, left: Slot, right: Slot) -> bool:
	for y: float in [8.0, 104.0, 198.0]:
		var inset := Slot.SLANT * (1.0 - y / left.size.y)
		var edge_left := left.get_global_transform_with_canvas() * Vector2(left.size.x - Slot.SLANT + inset, y)
		var edge_right := right.get_global_transform_with_canvas() * Vector2(inset, y)
		# Route the real viewport coordinates through the same picker as indexed touch.
		var px := left.get_global_transform_with_canvas().x.length()
		var width := (edge_right.x - edge_left.x) / px
		if width < 1.95 or width > 3.05:
			return false
		if dock._card_at(edge_left - Vector2(px, 0)) != left or dock._card_at(edge_right + Vector2(px, 0)) != right:
			return false
		if dock._card_at(edge_left.lerp(edge_right, 0.5)) != null:
			return false
	return true


func _check_wallet_text() -> void:
	var model: BattleModel = current_scene.model
	var dock: Control = current_scene.get_node("SummonDock")
	var questions := current_scene.get_node("Questions") as Control
	for balances in [[0, 8], [1, 9], [4, 10]]:
		model.crystals.assign(balances)
		dock.refresh()
		for side in 2:
			var prefix := "Blue" if side == 0 else "Red"
			var stock := dock.find_child(prefix + "Stock", true, false) as Label
			var population := dock.find_child(prefix + "Population", true, false) as Label
			var crystals := dock.find_child(prefix + "CrystalSlots", true, false) as Control
			var font_size := stock.get_theme_font_size("font_size")
			var ink_width := stock.get_theme_font("font").get_string_size(stock.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			_check(stock.text == "%d/10" % balances[side] and ink_width <= stock.size.x + 0.01
					and crystals.get("capacity") == 10 and crystals.get("filled") == balances[side]
					and not stock.get_global_rect().intersects(crystals.get_global_rect())
					and not stock.get_global_rect().intersects(population.get_global_rect())
					and not questions.get_global_rect().intersects(crystals.get_global_rect())
					and not questions.get_global_rect().intersects(stock.get_global_rect()),
					"%s renders its independent %s balance in full with room for population" % [prefix, stock.text])


func _exercise_initial_purchases() -> void:
	var model: BattleModel = current_scene.model
	var dock := current_scene.get_node("SummonDock")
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
	_check(model.units.size() == 2 and model.crystals == [3, 2] and blue.disabled and red.disabled,
			"independent touch contacts charge the normal cost and set each cooldown")
	_check(float(blue._glass.get_shader_parameter("cooldown")) > 0.0
			and blue.get_node("CardStatus").visible, "cooldown overlays the correct artwork")
	model.crystals[0] = 0
	dock.refresh()
	var catapult := dock.card_for(0, K.CATAPULT) as Slot
	_check(catapult._glass.get_shader_parameter("waiting") and not catapult.disabled,
			"low funds soften artwork while leaving the shortage explanation available")
	var at := catapult.get_global_transform_with_canvas() * (catapult.size * 0.5)
	_touch(4, at, true)
	_touch(4, at, false)
	var feedback := dock.find_child("BlueFeedback", true, false) as Label
	var population := dock.find_child("BluePopulation", true, false) as Label
	_check("答题" in feedback.text and feedback.is_visible_in_tree() and model.crystals[0] == 0
			and dock.get_global_rect().encloses(feedback.get_global_rect())
			and not population.get_global_rect().intersects(feedback.get_global_rect()),
			"the shortage suggestion fits below the population without falling outside the screen")
