extends "res://tests/smoke.gd"

const Sim = preload("res://scripts/combat/simulation.gd")
const Bank = preload("res://scripts/math/question_bank.gd")
const Settings = preload("res://scripts/settings/game_settings.gd")
const MATCH := "res://scenes/combat/kingdom_battle.tscn"
const TEACHER := "res://scenes/ui/teacher_settings.tscn"


func _run() -> void:
	create_timer(25.0).timeout.connect(_timeout)
	_test_question_types()
	_test_accounts()
	_test_computer()
	_test_solo_question_pause()
	_test_settings_file()
	await _test_ui()
	_finish()


func _test_question_types() -> void:
	var bank := Bank.new()
	var digits := RegEx.new()
	digits.compile("[0-9]+")
	for level in 3:
		var seen := {}
		var valid := true
		for sample in 120:
			var q := bank.make_question(level)
			seen[q.kind] = true
			var numbers: Array[int] = []
			for match_value in digits.search_all(q.visual):
				numbers.append(int(match_value.get_string()))
			var expected := -1
			match q.kind:
				"count": expected = q.visual.count("●")
				"match": expected = numbers[0]
				"compare": expected = maxi(numbers[0], numbers[1]) if "大" in q.prompt else mini(numbers[0], numbers[1])
				"add": expected = numbers[0] + numbers[1]
				"subtract", "split": expected = numbers[0] - numbers[1]
				"sequence": expected = numbers[2] + numbers[2] - numbers[1]
				"combine": expected = 2 * numbers[0] + numbers[1]
			var distinct := {}
			for option: int in q.answers:
				distinct[option] = true
				valid = valid and option >= (1 if level == 0 else 0) and option <= [5, 10, 20][level]
			valid = valid and distinct.size() == 3 and q.answers.size() == 3
			valid = valid and q.correct == expected and q.answers.has(expected) and not q.speech.is_empty()
		_check(seen.size() == [3, 3, 4][level] and valid, "120 generated questions have unique valid choices at level %d" % level)


func _test_accounts() -> void:
	var m := Sim.new()
	_check(m.crystals == [2, 2], "default starting balance")
	var blue := m.begin_question(0)
	var red := m.begin_question(1)
	_check(blue.token != red.token and m.begin_question(0).token == blue.token, "one pending question per side")
	m.step(90.0)
	_check(m.crystals == [2, 2] and m.begin_question(0).token == blue.token, "no automatic income or question timeout")
	_check(m.answer_question(1, blue.token, blue.correct) == &"invalid", "other player cannot claim this reward")
	_check(m.answer_question(0, blue.token, -100) == &"invalid", "unknown option rejected")
	var wrong: int = blue.answers[(blue.answers.find(blue.correct) + 1) % 3]
	_check(m.answer_question(0, blue.token, wrong) == &"wrong" and m.crystals == [2, 2], "retry has no penalty")
	m.paused = true
	_check(m.answer_question(0, blue.token, blue.correct) == &"invalid", "global pause locks both wallets")
	m.paused = false
	_check(m.answer_question(0, blue.token, blue.correct) == &"correct" and m.crystals == [3, 2], "correct answer gives exactly one")
	_check(m.answer_question(0, blue.token, blue.correct) == &"invalid" and m.crystals == [3, 2], "reward cannot be replayed")
	_check(m.summon(0, 2) and m.crystals == [0, 2], "mage spends three earned crystals")
	_check(not m.summon(0, 0) and not m.summon(0, 1) and m.units.size() == 1, "unaffordable recruits refused atomically")
	m.cancel_question(1)
	_check(m.answer_question(1, red.token, red.correct) == &"invalid", "closed card cannot pay")
	red = m.begin_question(1)
	m.castle_hp[0] -= 25
	m.paused = true
	m.reset()
	var next := m.begin_question(1)
	_check(m.crystals == [2, 2] and m.castle_hp == [120, 120] and not m.paused and m.winner == -1 and m.units.is_empty(), "new match restores all gameplay values")
	_check(next.token != red.token and m.answer_question(1, red.token, red.correct) == &"invalid", "stale reward after restart rejected")
	for n in 8:
		var q := m.begin_question(0)
		m.answer_question(0, q.token, q.correct)
	_check(m.crystals[0] == 10 and m.begin_question(0).is_empty(), "full stock never offers an unpaid question")
	m.winner = 0
	_check(m.answer_question(1, next.token, next.correct) == &"invalid" and m.begin_question(1).is_empty(), "game over locks questions")


func _test_computer() -> void:
	var income: Array[int] = []
	for difficulty in 3:
		var rules := Sim.Rules.new()
		rules.castle_health = 1000
		var m := Sim.new(rules, true, difficulty)
		_check(not m.is_human(1) and m.begin_question(1).is_empty() and not m.summon(1, 0), "computer side cannot be driven by human input")
		m.paused = true
		m.step(30.0)
		_check(m.crystals == [2, 2] and m.units.is_empty(), "paused computer waits")
		m.paused = false
		m.step(60.0)
		var spent := 0
		for unit in m.units:
			spent += unit.stats.cost
		income.append(spent + m.crystals[1] - 2)
		_check(not m.units.is_empty() and m.units.size() <= [3, 5, 7][difficulty] and m.crystals[0] == 2 and m.crystals[1] >= 0, "AI pays for a bounded army without generating human income")
		m.reset()
		m.step(1.0)
		_check(m.crystals == [2, 2] and m.units.is_empty(), "AI clocks restart")
	_check(income[0] < income[1] and income[1] < income[2], "income speeds are ordered by difficulty")


func _test_solo_question_pause() -> void:
	var sim := Sim.new(Sim.Rules.new(), true)
	sim.summon(0, 0)
	var knight := sim.units[0]
	var start := knight.position
	sim.begin_question(0)
	sim.step(0.5)
	_check(not sim.is_battle_paused() and knight.position != start, "solo quiz keeps battle moving by default")
	sim.cancel_question(0)
	sim.pause_on_solo_question = true
	var question := sim.begin_question(0)
	start = knight.position
	sim.step(30.0)
	_check(sim.is_battle_paused() and knight.position == start and sim.units.size() == 1 and sim.crystals == [0, 2], "teacher pause freezes soldiers and computer spending and income")
	var wrong: int = question.answers[(question.answers.find(question.correct) + 1) % 3]
	_check(sim.answer_question(0, question.token, wrong) == &"wrong" and sim.is_battle_paused() and sim.crystals[0] == 0, "wrong solo answer keeps the freeze and balance")
	_check(sim.answer_question(0, question.token, question.correct) == &"correct" and sim.crystals[0] == 1, "paused solo quiz accepts a retry and pays once")
	sim.step(0.5)
	_check(not sim.is_battle_paused() and knight.position != start, "correct answer resumes battle immediately")
	sim.begin_question(0)
	sim.paused = true
	sim.cancel_question(0)
	_check(sim.is_battle_paused(), "cancelling a quiz preserves an explicit pause")


func _test_settings_file() -> void:
	var file := FileAccess.create_temp(FileAccess.READ_WRITE)
	var path := file.get_path_absolute()
	var original := Settings.new()
	var old_config := ConfigFile.new()
	old_config.set_value("teacher", "math_level", 0)
	old_config.save(path)
	original.load_settings(path)
	_check(original.math_level == 0 and not original.pause_on_solo_question, "existing settings default to uninterrupted solo play")
	var changes := {"math_level": 2, "ai_level": 0, "starting_crystals": 6, "voice_enabled": true, "hints_enabled": false, "pause_on_solo_question": true}
	_check(original.save_settings(changes, path) == OK and original.starting_crystals == 6, "teacher settings save and apply")
	var loaded := Settings.new()
	loaded.load_settings(path)
	_check(loaded.math_level == 2 and loaded.ai_level == 0 and loaded.starting_crystals == 6 and loaded.voice_enabled and not loaded.hints_enabled, "five settings survive reload")
	_check(loaded.pause_on_solo_question, "solo question pause survives reload")
	original.free()
	loaded.free()


func _click_named(name_of_button: String) -> bool:
	var control := current_scene.find_child(name_of_button, true, false) as Button
	return _check(control != null, "found " + name_of_button) and _click_button(current_scene.get_path_to(control))


func _test_ui() -> void:
	root.size = Vector2i(1920, 1080)
	var settings := root.get_node("GameSettings")
	settings.starting_crystals = 2
	settings.math_level = 1
	settings.voice_enabled = false
	settings.hints_enabled = true
	settings.pause_on_solo_question = true
	change_scene_to_file(MODE_SELECT)
	if not await _expect_scene(MODE_SELECT) or not _click_named("TeacherButton") or not await _expect_scene(TEACHER):
		return
	_check(current_scene.get_node("%Math").selected == 1 and current_scene.get_node("%Stock").selected == 2, "teacher controls reflect active defaults")
	_check(current_scene.get_node("%SoloPause").button_pressed, "teacher form shows current solo pause preference")
	if not _click_named("Cancel") or not await _expect_scene(MODE_SELECT) or not _click_named("DuelButton") or not await _expect_scene(MATCH):
		return
	var model: Sim = current_scene.model
	var blue := current_scene.get_node("Questions/BlueQuestion")
	var red := current_scene.get_node("Questions/RedQuestion")
	var mage := current_scene.find_child("BlueMage", true, false) as Button
	var knight := current_scene.find_child("BlueKnight", true, false) as Button
	_check(mage.modulate != knight.modulate, "unaffordable mage is visibly dimmer")
	_click_named("BlueMage")
	_check(not blue.visible and model.units.is_empty() and "采集" in current_scene.find_child("BlueFeedback", true, false).text, "shortage invites harvest without opening a question")
	_click_named("BlueHarvest")
	_click_named("RedHarvest")
	_check(blue.is_visible_in_tree() and red.is_visible_in_tree() and not model.is_battle_paused(), "two local question panels stay playable with the solo pause preference on")
	var left: Rect2 = blue.get_global_rect()
	var right: Rect2 = red.get_global_rect()
	var dock: Rect2 = current_scene.get_node("SummonDock").get_global_rect()
	var scale_factor := left.size / Vector2(860, 455)
	_check(left.size.is_equal_approx(right.size) and absf(scale_factor.x - 0.6) < 0.02 and absf(scale_factor.y - 0.6) < 0.02, "both cards are about sixty percent of the original width and height")
	_check(left.position.x <= 32 and right.end.x >= dock.end.x - 32 and right.position.x - left.end.x >= 800, "cards leave the central combat area clear")
	_check(is_equal_approx(left.end.y, right.end.y) and dock.position.y - left.end.y > 0 and dock.position.y - left.end.y <= 24, "cards sit immediately above the summon benches")
	_click_named("RedArcher")
	var start: Vector2 = model.units[0].position
	model.step(0.75)
	_check(model.crystals == [2, 0] and model.units[0].position != start, "other bench and soldiers keep working while questions are open")
	var q := model.active_questions[0]
	var answer_index: int = q.answers.find(q.correct)
	for i in 3:
		var option: Button = blue.get_node("Choice%d" % i)
		_check(option.is_visible_in_tree() and left.encloses(option.get_global_rect()) and option.size.y >= 90 and option.size.x >= 150 and option.text.is_valid_int(), "large numeric option fits inside compact card")
	var wrong_path: NodePath = current_scene.get_path_to(blue.get_node("Choice%d" % ((answer_index + 1) % 3)))
	_click_button(wrong_path)
	_check("再试" in blue.get_node("Feedback").text and model.crystals[0] == 2 and blue.visible, "gentle retry stays on the same card")
	var correct_path: NodePath = current_scene.get_path_to(blue.get_node("Choice%d" % answer_index))
	_click_button(correct_path)
	_click_button(correct_path)
	_check(model.crystals == [3, 0] and blue.get_node("RewardCrystal").visible and blue.get_node("Feedback").get_theme_color("font_color").g > blue.get_node("Feedback").get_theme_color("font_color").r, "double click gives one crystal and green feedback")
	_check(mage.modulate == knight.modulate and red.is_visible_in_tree(), "mage lights up and opposite card stays open")
	var red_question := model.active_questions[1]
	var red_choice: NodePath = current_scene.get_path_to(red.get_node("Choice%d" % red_question.answers.find(red_question.correct)))
	_click_button(red_choice)
	_check(model.crystals == [3, 1], "red earns into its own wallet")
	await create_timer(1.15).timeout
	_check(not blue.visible and not red.visible, "completed cards close after the reward animation")
	_click_named("RedHarvest")
	_click_named("PauseButton")
	_check(not red.is_visible_in_tree() and model.paused, "explicit pause hides question controls")
	_click_named("RestartButton")
	_check(not blue.visible and not red.visible and model.active_questions == [{}, {}] and model.units.is_empty() and model.crystals == [2, 2], "restart clears both panels and wallets")
	if not _click_named("BackButton") or not await _expect_scene(MODE_SELECT) or not _click_named("PlayButton") or not await _expect_scene(MATCH):
		return
	_check(current_scene.model.solo and not current_scene.find_child("RedHarvest", true, false).visible and current_scene.find_child("RedKnight", true, false).disabled, "solo assigns red controls to the computer")
	settings.voice_enabled = true
	settings.hints_enabled = false
	var solo_card := current_scene.get_node("Questions/BlueQuestion")
	var spoken: Array[String] = []
	solo_card.read_requested.connect(func(_side, words): spoken.append(words))
	_click_named("BlueHarvest")
	_check(spoken.size() == 1 and spoken[0] == current_scene.model.active_questions[0].speech, "voice setting emits spoken question")
	_check(solo_card.get_node("Feedback").text != current_scene.model.active_questions[0].hint, "hint switch hides numeric scaffolding")
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		_check(solo_card.get_node("ReadButton").disabled and "语音" in solo_card.get_node("Feedback").text, "voice fallback preserves the three playable choices")
	_check(current_scene.model.is_battle_paused() and not current_scene.get_node("%StatusPanel").visible, "solo quiz pauses without covering the battlefield with a pause notice")
	_click_button(current_scene.get_path_to(solo_card.get_node("CloseButton")))
	_check(not solo_card.visible and not current_scene.model.is_battle_paused() and current_scene.model.crystals[0] == 2, "closing solo quiz resumes battle without a reward")
	_click_named("BlueHarvest")
	_check(solo_card.is_visible_in_tree() and current_scene.model.is_battle_paused(), "harvest can reopen a closed solo quiz")
	_click_named("RestartButton")
	_check(not solo_card.visible and current_scene.model.active_questions == [{}, {}] and not current_scene.model.is_battle_paused() and current_scene.model.crystals == [2, 2], "restarting during solo quiz clears the question, pause and balances")
