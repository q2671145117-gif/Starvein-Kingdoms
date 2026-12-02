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
	_check_inactive_cards()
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
		model.step(model.rules.collection_seconds)
		var question := model.begin_question(0)
		_check(not question.is_empty() and model.answer_question(0, question.token, question.correct) == &"correct",
				"a real first answer starts a delivery for the held-touch check")
		model.step(BattleModel.OreCollection.RETURN_SECONDS)
		_check(model.hero_progress[0] == answer + 1, "each delivered ore fills one of the six hero segments")
	dock.refresh()
	var last := dock.card_for(0, K.SHARPSHOOTER) as Slot
	var old_at := last.get_global_transform_with_canvas() * (last.size * 0.5)
	_touch(4, old_at, true)
	model._gain_experience(1, rules.experience_for_age(BattleModel.Rules.Age.LEGENDARY), &"study")
	var stock := model.crystals.duplicate()
	_touch(4, old_at, false)
	_check(model.units.is_empty() and model.crystals == stock and model.hero_progress[0] == BattleModel.Rules.HERO_PROGRESS_LIMIT,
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
						and charge.get("capacity") == BattleModel.Rules.HERO_PROGRESS_LIMIT and charge.get("filled") == model.hero_progress[side]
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
	var meters: Array[Control] = []
	var labels: Array[Label] = []
	for side in 2:
		var prefix := "Blue" if side == 0 else "Red"
		var meter := dock.find_child(prefix + "CrystalSlots", true, false) as Control
		var stock := dock.find_child(prefix + "Stock", true, false) as Label
		var population := dock.find_child(prefix + "Population", true, false) as Label
		var wallet := dock.find_child(prefix + "Resources", true, false) as Control
		if not _check(meter != null and stock != null and population != null and wallet != null,
				"%s has its own complete resource strip" % prefix):
			return
		meters.append(meter)
		labels.append(stock)
		var bounds := meter.get_global_rect()
		var strip := Rect2(side * 960.0, 679, 960, 48)
		_check(strip.encloses(wallet.get_global_rect()) and wallet.get_global_rect().encloses(bounds)
				and bounds.size == Vector2(560, 34) and bounds.position.y == 686
				and not bounds.intersects(population.get_global_rect()) and not bounds.intersects(questions.get_global_rect()),
				"%s has a wider ten-cell bar within its own foreground strip, clear of population and math" % prefix)
		_check(meter.FRAME.get_size() == Vector2(1120, 68) and meter.FRAME.get_size() == meter.DIVISIONS.get_size()
				and meter.TRACK.get_size() == meter.FILL.get_size(), "%s uses registered formal layers" % prefix)
		var glass := meter.material as ShaderMaterial
		_check(glass != null and glass.get_shader_parameter(&"gemstone") == meter.FILL
				and glass.get_shader_parameter(&"bezel") == meter.FRAME and glass.get_shader_parameter(&"grille") == meter.DIVISIONS
				and is_equal_approx(glass.get_shader_parameter(&"capacity"), 10.0),
				"%s uses registered crystal artwork and the ten-cell aperture" % prefix)
		_check(stock.get_theme_font("font") == dock.STOCK_FONT and stock.get_theme_font_size("font_size") == dock.STOCK_FONT_SIZE
				and not stock.use_parent_material and stock.get_theme_font("font").has_char(47),
				"%s keeps the counter and its slash above the current" % prefix)
		for segment in BattleModel.Rules.CRYSTAL_LIMIT:
			var anchor: Vector2 = dock.crystal_feedback_position(side, segment)
			var native_center := Vector2(38 + (segment + 0.5) * 104.5, 34)
			var expected_center := bounds.position + native_center * bounds.size / Vector2(1120, 68)
			_check(anchor.is_equal_approx(expected_center), "%s gains point to the actual segment center %d" % [prefix, segment])
		_check(stock.get_parent() == meter and bounds.encloses(stock.get_global_rect())
				and bounds.get_center().distance_to(stock.get_global_rect().get_center()) <= 1.0
				and stock.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER and stock.vertical_alignment == VERTICAL_ALIGNMENT_CENTER
				and stock.modulate.a >= 0.80 and stock.modulate.a <= 0.90
				and stock.mouse_filter == Control.MOUSE_FILTER_IGNORE and meter.mouse_filter == Control.MOUSE_FILTER_IGNORE,
				"%s centers the translucent count inside the energy bar without taking touch input" % prefix)
	_check(meters[0].size.is_equal_approx(meters[1].size), "both kingdoms have equal-sized energy bars")
	_check(meters[0].material != meters[1].material, "each side has independent flow and gain uniforms")
	for amount in range(11):
		model.crystals.assign([amount, 10 - amount])
		dock.refresh()
		for side in 2:
			var value := model.crystals[side]
			var stock := labels[side]
			var meter := meters[side]
			var size_of_font := stock.get_theme_font_size("font_size")
			var text_width := stock.get_theme_font("font").get_string_size(stock.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_of_font).x
			_check(meter.get("capacity") == 10 and meter.get("filled") == value
					and is_equal_approx(meter.material.get_shader_parameter(&"balance"), float(value))
					and stock.text == "%d/10" % value and stock.text == meter.accessibility_description
					and stock.is_visible_in_tree() and stock.get_line_count() == 1 and text_width <= stock.size.x,
					"team %d displays its exact balance %d, including the accessible count" % [side, value])

	# Exercise the signals that the real math panel and troop cards send. A purchase
	# during a glow must clear the spent segments immediately, on that side only.
	current_scene._restart()
	_check(model.crystals == [4, 4] and meters[0].get("_shine") == 0.0 and meters[1].get("_shine") == 0.0,
			"the initial four crystals carry no reward flash after restart")
	current_scene._physics_process(model.rules.collection_seconds)
	var question := model.active_questions[0]
	var answer := current_scene.panels[0].get_node("Choice%d" % question.answers.find(question.correct)) as Button
	var at := answer.get_global_transform_with_canvas() * (answer.size * 0.5)
	_touch(5, at, true)
	_touch(5, at, false)
	_check(model.crystals == [4, 4] and meters[0].get("filled") == 4 and meters[0].get("_shine") == 0.0,
			"answering starts the miner's return without lighting a segment")
	current_scene._physics_process(BattleModel.OreCollection.RETURN_SECONDS)
	_check(model.crystals == [6, 4] and meters[0].get("filled") == 6 and meters[0].get("_gain_start") == 4
			and float(meters[0].get("_shine")) > 0.0 and meters[1].get("_shine") == 0.0,
			"delivering a first-answer ore highlights only the two new blue crystal segments")
	var knight := dock.card_for(0, K.KNIGHT) as Button
	at = knight.get_global_transform_with_canvas() * (knight.size * 0.5)
	_touch(6, at, true)
	_touch(6, at, false)
	_check(model.units.size() == 1 and model.crystals == [3, 4] and meters[0].get("filled") == 3
			and meters[0].get("_shine") == 0.0 and labels[0].text == "3/10" and meters[1].get("_shine") == 0.0,
			"spending immediately removes three segments and cancels the gain highlight")
	model.step(model.preparation_left + BattleModel.Rules.PASSIVE_CRYSTAL_SECONDS)
	dock.refresh()
	for side in 2:
		_check(meters[side].get("filled") == 4 + side and meters[side].get("_gain_start") == 3 + side
				and float(meters[side].get("_shine")) > 0.0 and labels[side].text == "%d/10" % (4 + side),
				"the actual ten-second recovery highlights one new segment on team %d" % side)
	current_scene._restart()
	_check(meters[0].get("filled") == 4 and meters[1].get("filled") == 4
			and labels[0].text == "4/10" and labels[1].text == "4/10"
			and meters[0].get("_shine") == 0.0 and meters[1].get("_shine") == 0.0,
			"restarting during recovery clears both animations and restores the starting balance")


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
	_check(model.units.size() == 2 and model.crystals == [2, 1] and blue.disabled and red.disabled,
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
	var resource_strip := Rect2(0, 679, 960, 48)
	_check("答题" in feedback.text and feedback.is_visible_in_tree() and model.crystals[0] == 0
			and resource_strip.encloses(feedback.get_global_rect())
			and not population.get_global_rect().intersects(feedback.get_global_rect()),
			"the shortage suggestion fits beside its own stock above the quiz without reserving a portrait column")


func _check_inactive_cards() -> void:
	var model: BattleModel = current_scene.model
	var dock := current_scene.get_node("SummonDock")
	var catapult := dock.card_for(0, K.CATAPULT) as Slot
	var captain := dock.card_for(0, K.CAPTAIN) as Slot
	_assert_inactive(catapult, "crystal shortage")
	_assert_inactive(captain, "hero progress")
	model.crystals[0] = 10
	model.hero_progress[0] = BattleModel.Rules.HERO_PROGRESS_LIMIT
	dock.refresh()
	_check(catapult.material == null and captain.material == null, "affordable portraits and child content regain their color")
	var capacity_overrides := model.rules.population_limits_by_age.duplicate()
	model.rules.population_limits_by_age[0] = 1
	dock.refresh()
	_assert_inactive(catapult, "population shortage")
	model.rules.population_limits_by_age.assign(capacity_overrides)
	_check(model.summon(0, K.CAPTAIN), "deployed hero enters play through the real summon entry")
	model.hero_progress[0] = BattleModel.Rules.HERO_PROGRESS_LIMIT
	model.step(model.cooldown_duration(K.CAPTAIN) + 0.01)
	dock.refresh()
	_assert_inactive(captain, "same hero in play")
	current_scene._restart()
	model.summon(0, K.SWORDSMAN)
	dock.refresh()
	_assert_inactive(dock.card_for(0, K.SWORDSMAN), "summon cooldown")


func _assert_inactive(card: Slot, reason: String) -> void:
	card._feedback(1.0)
	card._pulse(1.0, 0.9)
	card.set_attention(1.0)
	var muted := card.material == Slot.INACTIVE_INK and bool(card._glass.get_shader_parameter("locked"))
	for item: CanvasItem in card.find_children("*", "CanvasItem", true, false):
		if item != card._plate:
			muted = muted and item.use_parent_material
	_check(muted and card._glass.get_shader_parameter("attention") in [null, 0.0]
			and is_zero_approx(float(card._glass.get_shader_parameter("edge_feedback"))),
			"%s disables portrait, frame and child ink even during hover, press and reminders" % reason)
