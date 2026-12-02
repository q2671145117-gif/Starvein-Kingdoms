extends "res://tests/smoke.gd"
## Run with godot --headless --path . --script res://tests/combat_smoke.gd.

const Simulation = preload("res://scripts/combat/simulation.gd")
const ARENA := "res://scenes/combat/kingdom_battle.tscn"
const BLUE := 0
const RED := 1
const KNIGHT := 0
const ARCHER := 1
const MAGE := 2
const TICK := 1.0 / 60.0


func _run() -> void:
	create_timer(30.0).timeout.connect(_timeout)
	_test_economy_and_pause()
	_test_reach_and_defense()
	_test_targeting()
	_test_engagement()
	_test_siege(BLUE)
	_test_siege(RED)
	await _test_match_controls()
	_finish()


func _funded_match(preparation := 0.0) -> Simulation:
	var rules := Simulation.Rules.new()
	rules.preparation_seconds = preparation
	var model := Simulation.new(rules)
	model.crystals.fill(Simulation.Rules.CRYSTAL_LIMIT)
	return model


func _test_economy_and_pause() -> void:
	var model := _funded_match()
	for kind in [KNIGHT, ARCHER, MAGE]:
		var balance := model.crystals[BLUE]
		if kind == MAGE:
			model._gain_experience(BLUE, model.rules.magic_experience, &"math")
		var cost: int = model.unit_types[kind].cost
		_check(model.summon(BLUE, kind) and model.crystals[BLUE] == balance - cost,
			"blue pays the cost for type %d" % kind)
	_check(model.crystals[RED] == 10, "red balance is independent of blue purchases")
	model._gain_experience(RED, model.rules.magic_experience, &"math")
	model.summon(RED, MAGE)
	var position: Vector2 = model.units[0].position
	model.paused = true
	_advance(model, 360)
	_check(model.crystals == [1, 7] and model.units[0].position == position,
		"pause freezes both accounts and units")
	_check(not model.summon(RED, KNIGHT), "pause rejects a summon")
	model.paused = false
	_advance(model, 360)
	_check(model.crystals == [1, 7], "six seconds of resumed battle cannot yet award a ten-second crystal")
	model.reset()
	_check(model.crystals == [4, 4] and model.units.is_empty(), "reset restores the four starting crystals")


func _test_reach_and_defense() -> void:
	var model := _funded_match()
	var reach: float = model.unit_types[ARCHER].reach
	_check(reach > model.unit_types[KNIGHT].reach, "archer outranges knight")
	model.summon(BLUE, ARCHER)
	model.summon(RED, KNIGHT)
	var archer = model.units[0]
	var knight = model.units[1]
	archer.position = Vector2(650, 600)
	knight.position = archer.position + Vector2(reach + 200.0, 0)
	var archer_hp: float = archer.hp
	var knight_hp: float = knight.hp
	model.step(TICK)
	_check(knight.hp == knight_hp and archer.position.x > 650,
		"outside range the archer advances without hitting")
	var gap := (float(model.unit_types[KNIGHT].reach) + reach) * 0.5
	knight.position = archer.position + Vector2(gap, 0)
	for tick in 180:
		model.step(TICK)
		if knight.hp < knight_hp:
			break
	_check(knight.hp < knight_hp and archer.hp == archer_hp, "ranged attack lands before melee")
	var impact: float = knight_hp - knight.hp
	var expected := model.unit_types[ARCHER].damage * 0.75
	_check(impact == expected, "knight defense reduces each incoming archer hit")
	var after_hit: float = knight.hp
	_advance(model, floori(model.unit_types[ARCHER].interval * model.rules.attack_interval_scale / TICK) - 1)
	_check(knight.hp == after_hit, "attack cooldown prevents an early second hit")


func _test_targeting() -> void:
	for attacker_kind in [ARCHER, MAGE]:
		var model := _funded_match(20.0)
		if attacker_kind == MAGE:
			model._gain_experience(BLUE, model.rules.magic_experience, &"math")
		model.summon(BLUE, attacker_kind)
		for count in 3:
			model.step(model.cooldown_left(RED, KNIGHT))
			model.summon(RED, KNIGHT)
		model.step(model.preparation_left)
		var attacker = model.units[0]
		var near = model.units[1]
		var neighbor = model.units[2]
		var far_target = model.units[3]
		attacker.position = Vector2(700, 600)
		near.position = Vector2(820, 600)
		neighbor.position = near.position + Vector2(10, 15)
		far_target.position = near.position + Vector2(model.unit_types[MAGE].splash + 170, 0)
		var hp: float = near.hp
		for tick in 180:
			model.step(TICK)
			if near.hp < hp:
				break
		_check(near.hp < hp, "type %d hits its nearest enemy" % attacker_kind)
		_check((neighbor.hp < hp) == (attacker_kind == MAGE),
			"only the mage hits an adjacent secondary target")
		_check(far_target.hp == hp, "distant unit is outside attack area")


func _test_engagement() -> void:
	var model := _funded_match()
	model.summon(BLUE, KNIGHT)
	model.summon(RED, KNIGHT)
	var left = model.units[0]
	var right = model.units[1]
	left.position = Vector2(700, 600)
	right.position = Vector2(940, 600)
	var hp_before: float = left.hp
	var attacks: Array[int] = []
	var deaths: Array[int] = []
	model.attacked.connect(func(side, _kind, _origin, _target): attacks.append(side))
	model.defeated.connect(func(side, _at): deaths.append(side))
	var crossed := false
	for tick in 3600:
		model.step(TICK)
		if model.units.size() < 2:
			break
		if left.position.x >= right.position.x:
			crossed = true
			break
	_check(not crossed and left.hp < hp_before and model.units.size() < 2,
		"opposing knights engage and take losses before either can pass")
	_check(attacks.has(BLUE) and attacks.has(RED), "both formations emit attack feedback")
	_check(not deaths.is_empty() and deaths.size() == 2 - model.units.size(),
		"each defeated unit emits one removal event")


func _test_siege(side: int) -> void:
	var model := _funded_match()
	model.rules.castle_defense_enabled = false # Isolate a soldier damaging a castle and ending a match.
	model.reset()
	var enemy := 1 - side
	var intact: Array = model.castle_hp.duplicate()
	model.summon(side, KNIGHT)
	var soldier = model.units[0]
	soldier.position = Vector2(1650 if side == BLUE else 270, 590)
	for tick in 36000:
		model.step(TICK)
		if model.winner >= 0:
			break
	_check(model.winner == side and model.castle_hp[enemy] == 0
		and model.castle_hp[side] == intact[side], "side %d wins by destroying the enemy castle" % side)
	var last_position: Vector2 = soldier.position
	_advance(model, 180)
	_check(soldier.position == last_position and not model.summon(side, KNIGHT),
		"finished battle rejects gameplay input")
	model.reset()
	_check(model.winner == -1 and not model.paused and model.castle_hp == intact
		and model.crystals == [4, 4] and model.units.is_empty(), "reset restores the full match")


func _test_match_controls() -> void:
	root.get_node("GameSettings").evolution_enabled = true
	root.size = Vector2i(1920, 1080)
	var entry: String = ProjectSettings.get_setting("application/run/main_scene")
	if not _check(change_scene_to_file(entry) == OK, "configured entry loads"):
		return
	if not await _expect_scene(MAIN_MENU) or not _click_button("%StartButton"):
		return
	if not await _expect_scene(MODE_SELECT) or not _click_button("%DuelButton"):
		return
	if not await _expect_scene(ARENA):
		return
	var model = current_scene.model
	model.rules.preparation_seconds = 120.0 # Let both children fund the formation before any combat losses.
	for wave in [["Swordsman", "Knight", "Archer"], ["Mage", "Priest", "Golem"]]:
		if not _click_named("RestartButton"):
			return
		for side in ["Blue", "Red"]:
			if wave[0] == "Mage":
				model._gain_experience(BLUE if side == "Blue" else RED, model.rules.magic_experience, &"math")
			for kind: String in wave:
				var previous_count: int = model.units.size()
				if not _buy_from_dock(model, side, kind):
					return
				_check(model.units.size() == previous_count + 1, side + kind + " recruits one unit")
	if not _click_named("PauseButton"):
		return
	_check(model.paused, "pause button suspends the running match")
	var resume: Button = current_scene.get_node("PauseMenu/Resume")
	_check(resume.is_visible_in_tree() and root.gui_get_focus_owner() == resume
			and current_scene.get_node("ModalShade").visible,
			"opening pause reveals the formal modal and focuses the primary action")
	var previous_time: float = model.match_time
	model.step(1.0)
	_check(model.match_time == previous_time, "modal pause leaves the simulation clock stationary")
	if not _click_button(current_scene.get_path_to(resume)):
		return
	_check(not model.paused and not resume.is_visible_in_tree() and root.gui_get_focus_owner() == current_scene.get_node("%PauseButton"),
			"the modal resumes play and returns focus to the toolbar")
	if not _click_named("RestartButton"):
		return
	model = current_scene.model
	_check(model.units.is_empty() and model.crystals == [4, 4], "restart clears both rosters")
	# Play a complete battle from the gates with regular purchases. Advance only the clock.
	if not _buy_from_dock(model, "Blue", "Knight") or not _buy_from_dock(model, "Blue", "Archer") or not _buy_from_dock(model, "Blue", "Catapult") or not _buy_from_dock(model, "Red", "Knight"):
		return
	var red_eliminated := false
	var initial_health: int = model.castle_hp[RED]
	var damage_before_clear := false
	for tick in 14400:
		model.step(TICK)
		if not red_eliminated:
			red_eliminated = not model.units.any(func(unit): return unit.side == RED)
			if not red_eliminated and model.castle_hp[RED] < initial_health:
				damage_before_clear = true
		if model.winner >= 0:
			break
	_check(red_eliminated and not damage_before_clear and model.castle_hp[RED] == 0,
		"recruits engage across the field, clear enemies, then destroy the castle")
	await physics_frame
	await process_frame
	var status := current_scene.get_node_or_null("%StatusPanel") as Control
	_check(model.winner == BLUE and status != null and status.is_visible_in_tree()
		and _has_visible_label("蓝方获胜！"), "winning side is visible on the result panel")
	if not _click_named("RestartButton"):
		return
	model = current_scene.model
	_check(model.winner == -1 and model.units.is_empty(), "result controls can start a fresh match")
	if _click_named("BackButton"):
		await _expect_scene(MODE_SELECT)


func _buy_from_dock(model: Simulation, prefix: String, kind: String) -> bool:
	var side := BLUE if prefix == "Blue" else RED
	var card := current_scene.find_child(prefix + kind, true, false) as Button
	var price := int((card.get_node("CrystalCost") as Label).text)
	while model.crystals[side] < price:
		if model.begin_question(side).is_empty():
			model.step(model.rules.collection_seconds)
		var q := model.begin_question(side)
		if not _check(not q.is_empty(), "a real ore can fund the next recruit"):
			return false
		model.answer_question(side, q.token, q.correct)
		model.step(Simulation.OreCollection.RETURN_SECONDS)
	current_scene._refresh(0)
	return _click_named(prefix + kind)


func _has_visible_label(value: String) -> bool:
	for label: Label in current_scene.find_children("*", "Label", true, false):
		if label.is_visible_in_tree() and label.text == value:
			return true
	return false


func _click_named(node_name: String) -> bool:
	var button := current_scene.find_child(node_name, true, false) as Button
	if not _check(button != null, "combat button exists: " + node_name):
		return false
	return _click_button(current_scene.get_path_to(button))


func _advance(model: Simulation, ticks: int) -> void:
	for tick in ticks:
		model.step(TICK)
