extends "res://tests/smoke.gd"
## Indexed touches go through the scene viewport. Verify both ownership and resulting transactions.

const ARENA := "res://scenes/combat/kingdom_battle.tscn"
const Stats := preload("res://scripts/combat/unit_stats.gd")
const Rules := preload("res://scripts/combat/battle_rules.gd")

func _run() -> void:
	var settings := root.get_node("GameSettings")
	settings.voice_enabled = false
	settings.starting_crystals = 10
	settings.battle_rules.preschool_auto_default = false
	for preset in [Rules.AssistPreset.PRESCHOOL, Rules.AssistPreset.STANDARD]:
		settings.battle_rules.assist_preset = preset
		for solo in [false, true]:
			settings.solo = solo
			for resolution: Vector2i in [Vector2i(1280,720), Vector2i(1920,1080)]:
				root.size = resolution
				change_scene_to_file(ARENA)
				if not await _expect_scene(ARENA):
					continue
				current_scene.set_physics_process(false)
				_check_controls(resolution)
				if preset == Rules.AssistPreset.PRESCHOOL and not solo:
					await _check_device_stream()
					_check_fingers()
					_check_card_states()
	_finish()


func _center(control: Control) -> Vector2:
	return control.get_global_transform_with_canvas() * (control.size * 0.5)


func _button_named(id: String) -> Button:
	return current_scene.find_child(id, true, false) as Button


func _tap(index: int, button: Button) -> void:
	_touch(index, _center(button), true)
	_touch(index, _center(button), false)


func _drag(index: int, destination: Vector2) -> void:
	var drag := InputEventScreenDrag.new()
	drag.index = index
	drag.position = destination
	root.push_input(drag, true)


func _emulated_mouse(at: Vector2, down: bool) -> void:
	var mouse := InputEventMouseButton.new()
	mouse.device = InputEvent.DEVICE_ID_EMULATION
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.position = at
	mouse.global_position = at
	mouse.pressed = down
	root.push_input(mouse, true)


func _answer_button(side: int) -> Button:
	var q: Dictionary = current_scene.model.active_questions[side]
	return current_scene.panels[side].get_node("Choice%d" % q.answers.find(q.correct))


func _check_controls(resolution: Vector2i) -> void:
	var dock := current_scene.get_node("SummonDock")
	var battle := current_scene.get_node("BattleView") as Control
	var bounds := current_scene.get_global_rect() as Rect2
	var scale := float(resolution.x) / 1920
	var toolbar: Rect2 = current_scene.get_node("Toolbar").get_global_rect()
	var questions: Rect2 = current_scene.get_node("Questions").get_global_rect()
	var visible_height := minf(battle.get_global_rect().end.y, questions.position.y) - maxf(toolbar.end.y, battle.get_global_rect().position.y)
	_check(visible_height >= bounds.size.y * 0.60 and questions.end.y <= dock.get_global_rect().position.y
			and not questions.intersects(battle.get_global_rect()), "%s dedicates at least 60%% of the screen to the visible battlefield" % resolution)
	var header_ok := true
	for name_of_control in ["PauseButton", "BackButton", "RestartButton", "BlueHP", "RedHP", "BlueAge", "RedAge",
			"BlueExperience", "RedExperience", "BlueHealth", "RedHealth", "BlueXPBar", "RedXPBar"]:
		var control: Control = current_scene.get_node(name_of_control)
		header_ok = header_ok and control.is_visible_in_tree() and toolbar.encloses(control.get_global_rect())
	_check(header_ok, "castle status, age, experience and match controls fit inside the top bar")
	var card_rects: Array[Rect2] = []
	var preschool: bool = current_scene.model.rules.is_preschool()
	for side in 2:
		var panel: Control = current_scene.panels[side]
		var human: bool = current_scene.model.is_human(side)
		_check(panel.is_visible_in_tree() == human, "each child owns one permanent question panel")
		if human:
			_check_answers(panel, bounds, battle.get_global_rect(), scale)
		var prefix := "Blue" if side == 0 else "Red"
		for id in ["AutoTarget", "AutoToggle"]:
			_check(current_scene.find_child(prefix + id, true, false) == null,
					"%s%s has no battlefield control in either preset or mode" % [prefix, id])
		var valid := true
		var visible_count := 0
		for kind in current_scene.model.unit_types.size():
			var card: Button = dock.card_for(side, kind)
			if not card.is_visible_in_tree():
				continue
			visible_count += 1
			var region := card.get_global_rect()
			valid = valid and region.size.x * scale >= 100 and region.size.y * scale >= 70 and bounds.encloses(region)
			valid = valid and not region.intersects(panel.get_global_rect()) and not region.intersects(battle.get_global_rect())
			for other in card_rects:
				valid = valid and not region.intersects(other)
			if preschool:
				var state: Control = card.get_node("Status/StateSymbol")
				var auto: Control = card.get_node_or_null("Status/AutoSymbol")
				valid = valid and region.encloses(state.get_global_rect())
				if auto:
					valid = valid and auto.mouse_filter == Control.MOUSE_FILTER_IGNORE and region.encloses(auto.get_global_rect())
					valid = valid and not state.get_global_rect().intersects(auto.get_global_rect())
			else:
				var status: Label = card.get_node("CardStatus")
				valid = valid and card.get_node_or_null("Status/StateSymbol") == null
				valid = valid and region.encloses(status.get_global_rect())
			card_rects.append(region)
		_check(valid and visible_count == 9, "%s side %d has nine independent card targets with its preset's status indicators" % [resolution, side])


func _check_answers(panel: Control, screen: Rect2, battlefield: Rect2, scale: float) -> void:
	var voice: Button = panel.get_node("ReadButton")
	var visual: Label = panel.get_node("Visual")
	var panel_rect := panel.get_global_rect()
	var valid := screen.encloses(panel_rect) and not panel_rect.intersects(battlefield)
	var previous := Rect2()
	for i in 3:
		var button: Button = panel.get_node("Choice%d" % i)
		var region := button.get_global_rect()
		valid = valid and button.is_visible_in_tree() and panel_rect.encloses(region)
		valid = valid and region.size.x >= 136 and region.size.y >= 106 and button.get_theme_font_size("font_size") >= 64
		valid = valid and (i == 0 or region.position.x - previous.end.x >= 10)
		valid = valid and not voice.get_global_rect().intersects(region) and not visual.get_global_rect().intersects(region)
		previous = region
	_check(valid and visual.size.x >= 460 and visual.get_theme_font_size("font_size") >= 64
			and voice.size.y * scale >= 40 and panel_rect.encloses(voice.get_global_rect())
			and not voice.get_global_rect().intersects(visual.get_global_rect()),
			"three large choices, an equation and a separate listening target fit %s" % panel.name)


func _device_touch(finger: int, button: Button, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = root.get_final_transform() * _center(button)
	event.pressed = down
	Input.parse_input_event(event)


func _check_device_stream() -> void:
	var model: BattleModel = current_scene.model
	var tokens := [model.active_questions[0].token, model.active_questions[1].token]
	var coins := model.crystals.duplicate()
	var blue := _answer_button(0)
	var red := _answer_button(1)
	_device_touch(0, blue, true)
	_device_touch(1, red, true)
	await process_frame
	_device_touch(1, red, false)
	await process_frame
	await create_timer(0.8).timeout
	_check(model.active_questions[0].token == tokens[0] and model.active_questions[1].token != tokens[1],
		"a real device stream can hold one side through the other child's completed answer")
	_device_touch(0, blue, false)
	await process_frame
	await process_frame
	_check(model.active_questions[0].token != tokens[0] and model.crystals == [coins[0] + model.rules.correct_answer_reward, coins[1] + model.rules.correct_answer_reward],
		"native OS-position touches routed by Godot are paid exactly once per side")


func _check_fingers() -> void:
	var model: BattleModel = current_scene.model
	var dock := current_scene.get_node("SummonDock")
	var prices := model.unit_types
	var sword := Stats.Kind.SWORDSMAN
	var bow := Stats.Kind.ARCHER
	var blue := dock.card_for(0, sword) as Button
	var red := dock.card_for(1, sword) as Button
	var coins := model.crystals.duplicate()
	for down: bool in [true, false]:
		_touch(3, _center(blue), down)
		_touch(7, _center(red), down)
		_emulated_mouse(_center(blue), down)
	_check(model.units.size() == 2 and model.crystals[0] == coins[0] - prices[sword].cost
		and model.crystals[1] == coins[1] - prices[sword].cost,
		"simultaneous native summons plus emulated mouse produce exactly one paid recruit per side")
	var a := _answer_button(0)
	var b := _answer_button(1)
	coins = model.crystals.duplicate()
	var old_blue: int = model.active_questions[0].token
	var old_red: int = model.active_questions[1].token
	_touch(4, _center(a), true)
	_touch(8, _center(b), true)
	_emulated_mouse(_center(a), true)
	_touch(8, _center(b), false)
	_check(model.active_questions[0].token == old_blue and model.active_questions[1].token != old_red,
		"holding the blue answer does not delay the red child's release")
	_touch(4, _center(a), false)
	_emulated_mouse(_center(a), false)
	_check(model.active_questions[0].token != old_blue
		and model.crystals == [coins[0] + model.rules.correct_answer_reward, coins[1] + model.rules.correct_answer_reward],
		"each native answer pays once even when a synthetic mouse release follows")
	var blue_bow := dock.card_for(0, bow) as Button
	var red_bow := dock.card_for(1, bow) as Button
	var units := model.units.size()
	var current_token: int = model.active_questions[0].token
	_touch(5, _center(blue_bow), true)
	_drag(5, _center(red_bow))
	_drag(5, _center(blue_bow))
	_touch(5, _center(blue_bow), false)
	_touch(6, _center(_answer_button(0)), true)
	_drag(6, _center(red_bow))
	_touch(6, _center(red_bow), false)
	_check(units == model.units.size() and current_token == model.active_questions[0].token,
		"crossing to the other bench or dragging back to the start cannot trigger either action")
	_touch(9, _center(_answer_button(0)), true)
	_tap(10, red_bow)
	_touch(9, _center(_answer_button(0)), false)
	_check(model.units.size() == units + 1 and model.active_questions[0].token != current_token,
		"one child can recruit while the other is still holding an answer")
	model.set_auto_kind(0, bow)
	model.set_auto_enabled(0, true)
	dock.refresh()
	var marker: Control = blue_bow.get_node_or_null("Status/AutoSymbol")
	_check(model.auto_enabled == [true, false] and model.auto_kind == [bow, Stats.Kind.KNIGHT]
		and (not marker or (marker.is_visible_in_tree() and marker.mouse_filter == Control.MOUSE_FILTER_IGNORE)),
		"a configured target belongs to its side and its optional badge accepts no input")
	var blue_stock := model.crystals[0]
	var manual_card: Button = dock.card_for(0, Stats.Kind.LIGHT_CAVALRY)
	_tap(3, manual_card)
	_check(model.crystals[0] == blue_stock - prices[Stats.Kind.LIGHT_CAVALRY].cost
		and model.auto_kind[0] == bow and not model.auto_enabled[1],
		"a tap still purchases the named troop without retargeting automatic recruitment")
	model.set_auto_enabled(0, false)
	dock.refresh()
	_check(not model.auto_enabled[0] and (not marker or not marker.is_visible_in_tree()),
		"inactive automatic recruitment leaves no visible loop badge")
	var requests: Array = []
	var panel: Control = current_scene.panels[0]
	panel.read_requested.connect(func(side, words): requests.append([side, words]))
	# Exercise the visual input interface independently of the Linux machine's Chinese TTS voices.
	panel.read_requested.disconnect(current_scene._read_question)
	panel.present(model.active_questions[0], true, true)
	var speech: String = model.active_questions[0].speech
	var reader: Button = panel.get_node("ReadButton")
	requests.clear()
	for down: bool in [true, false]:
		_touch(11, _center(reader), down)
		_emulated_mouse(_center(reader), down)
	_check(requests == [[0, speech]], "native listening touch plus mouse emulation requests one reading of this question")


func _check_card_states() -> void:
	var model: BattleModel = current_scene.model
	var dock := current_scene.get_node("SummonDock")
	var bow: Button = dock.card_for(0, Stats.Kind.ARCHER)
	var status := bow.get_node("Status/StateSymbol")
	model.crystals[0] = 10
	dock.refresh()
	_check(status.symbol == &"ready", "available state shows a check mark")
	model.crystals[0] = 0
	dock.refresh()
	_tap(12, bow)
	_check(status.symbol == &"crystals" and model.crystals[0] == 0, "missing crystals have their own symbol and a tap leaves the wallet intact")
	model.crystals[0] = 10
	dock.refresh()
	_tap(12, bow)
	_check(status.symbol == &"cooldown" and bow.get_node("Status").seconds > 0 and bow.disabled,
		"successful summon changes its badge to a clock with a real countdown")
	var hero: Button = dock.card_for(0, Stats.Kind.CAPTAIN)
	model.crystals[0] = 10
	dock.refresh()
	_tap(12, hero)
	_check(hero.get_node("Status/StateSymbol").symbol == &"hero" and hero.disabled,
		"deployed hero has a distinct single-crown limit mark")
	model.rules.population_limits_by_age[model.ages[0]] = model.population_used(0)
	dock.refresh()
	var spear: Button = dock.card_for(0, Stats.Kind.SPEARMAN)
	_check(spear.get_node("Status/StateSymbol").symbol == &"population" and spear.disabled,
		"full population uses its own group mark")
