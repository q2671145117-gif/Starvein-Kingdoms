extends "res://tests/smoke.gd"

const Sim = preload("res://scripts/combat/simulation.gd")
const Bank = preload("res://scripts/math/question_bank.gd")
const QuestionPanel = preload("res://scripts/math/question_panel.gd")
const Settings = preload("res://scripts/settings/game_settings.gd")
const MATCH := "res://scenes/combat/kingdom_battle.tscn"
const TEACHER := "res://scenes/ui/teacher_settings.tscn"


func _run() -> void:
	create_timer(25.0).timeout.connect(_timeout)
	_test_question_types()
	_test_accounts()
	_test_computer()
	_test_continuous_solo()
	_test_settings_file()
	await _test_ui()
	_finish()


func _test_question_types() -> void:
	var bank := Bank.new()
	var digits := RegEx.new()
	digits.compile("[0-9]+")
	var equation := RegEx.new()
	equation.compile("^([0-9]+|[?]) ([+−]) ([0-9]+|[?]) = ([0-9]+|[?])$")
	for level in 3:
		var seen := {}
		var correct_slots := {}
		var valid := true
		var forms := {}
		var recent: Array[String] = []
		for sample in 240:
			var q := bank.make_question(level)
			seen[q.kind] = true
			correct_slots[q.answers.find(q.correct)] = true
			var numbers: Array[int] = []
			for match_value in digits.search_all(q.visual):
				numbers.append(int(match_value.get_string()))
			var expected := -1
			match q.kind:
				"count": expected = q.visual.count("●")
				"match": expected = numbers[0]
				"compare": expected = maxi(numbers[0], numbers[1]) if "大" in q.prompt else mini(numbers[0], numbers[1])
				"add", "subtract":
					var parsed := equation.search(q.visual)
					if parsed == null or q.visual.count("?") != 1:
						valid = false
						continue
					var operation := parsed.get_string(2)
					var unknown := -1
					var values := [parsed.get_string(1), parsed.get_string(3), parsed.get_string(4)]
					for i in values.size():
						if values[i] == "?":
							unknown = i
							values[i] = q.correct
						else:
							values[i] = int(values[i])
						valid = valid and values[i] >= (1 if level == 0 else 0) and values[i] <= Bank.MAX_VALUES[level]
					forms[[operation, unknown]] = true
					for option: int in q.answers:
						var trial := values.duplicate()
						trial[unknown] = option
						if (trial[0] + trial[1] if operation == "+" else trial[0] - trial[1]) == trial[2]:
							valid = valid and expected == -1
							expected = option
				"sequence": expected = numbers[2] + numbers[2] - numbers[1]
				"combine": expected = 2 * numbers[0] + numbers[1]
			var signature: String = q.prompt + "|" + q.visual
			valid = valid and not recent.has(signature)
			recent.append(signature)
			if recent.size() > Bank.RECENT_LIMIT:
				recent.pop_front()
			var distinct := {}
			for option: int in q.answers:
				distinct[option] = true
				valid = valid and option >= (1 if level == 0 else 0) and option <= [5, 10, 20][level]
			valid = valid and distinct.size() == 3 and q.answers.size() == 3
			valid = valid and q.correct == expected and q.answers.has(expected) and not q.speech.is_empty()
		_check(seen.size() == [5, 2, 4][level] and forms.size() == 6 and valid, "240 questions cover six legal forms without recent duplicates at level %d" % level)
		_check(correct_slots.size() == 3, "each answer slot is used at level %d" % level)

	var configured := Bank.new()
	for _sample in 10:
		var q := configured.make_question(1, Bank.Form.SUB_FIRST)
		_check(q.visual.begins_with("? − ") and not q.visual.ends_with("?"), "teacher selects a single equation form")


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
	m.castle_hp[0] -= 25
	m.paused = true
	m.reset()
	var next := m.begin_question(1)
	_check(m.crystals == [2, 2] and m.castle_hp == [500, 500] and not m.paused and m.winner == -1 and m.units.is_empty(), "new match restores all gameplay values")
	_check(next.token != red.token and m.answer_question(1, red.token, red.correct) == &"invalid", "stale reward after restart rejected")
	for n in 11:
		var q := m.begin_question(0)
		if not _check(not q.is_empty() and m.answer_question(0, q.token, q.correct) == &"correct"
			and m.crystals[0] == 3 + n, "every correct answer pays past ten crystals"):
			return
	_check(m.crystals == [13, 2] and not m.begin_question(0).is_empty(), "human reward continues beyond ten")
	m.winner = 0
	_check(m.answer_question(1, next.token, next.correct) == &"invalid" and m.begin_question(1).is_empty(), "game over locks questions")


func _test_computer() -> void:
	var income: Array[int] = []
	for difficulty in 3:
		var rules := Sim.Rules.new()
		rules.castle_health = 1000
		rules.ai_level = difficulty
		var m := Sim.new(rules, true)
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


func _test_continuous_solo() -> void:
	var rules := Sim.Rules.new()
	rules.preparation_seconds = 0
	var sim := Sim.new(rules, true)
	sim.summon(0, 0)
	var knight := sim.units[0]
	var start := knight.position
	var q := sim.begin_question(0)
	sim.step(0.5)
	_check(not sim.paused and knight.position != start, "opening a solo question keeps combat running")
	var wrong: int = q.answers[(q.answers.find(q.correct) + 1) % 3]
	_check(sim.answer_question(0, q.token, wrong) == &"wrong" and sim.crystals[0] == 0,
		"wrong solo answer can be retried without penalty")
	start = knight.position
	sim.step(1.0)
	_check(knight.position != start and sim.answer_question(0, q.token, q.correct) == &"correct"
		and sim.crystals[0] == 1, "combat advances while the player considers a retry")


func _test_settings_file() -> void:
	var file := FileAccess.create_temp(FileAccess.READ_WRITE)
	var path := file.get_path_absolute()
	var original := Settings.new()
	var old_config := ConfigFile.new()
	old_config.set_value("teacher", "math_level", 0)
	old_config.set_value("teacher", "pause_on_solo_question", true)
	old_config.save(path)
	original.load_settings(path)
	_check(original.math_level == 0 and not ("pause_on_solo_question" in original),
		"legacy quiz-pause setting is ignored while other preferences load")
	var changes := {"math_level": 2, "ai_level": 0, "starting_crystals": 6,
		"voice_enabled": true, "hints_enabled": false}
	_check(original.save_settings(changes, path) == OK, "teacher preferences save")
	var loaded := Settings.new()
	loaded.load_settings(path)
	_check(loaded.math_level == 2 and loaded.ai_level == 0 and loaded.starting_crystals == 6
		and loaded.voice_enabled and not loaded.hints_enabled, "five preferences survive reload")
	original.free()
	loaded.free()


func _click_named(name_of_button: String) -> bool:
	var control := current_scene.find_child(name_of_button, true, false) as Button
	return _check(control != null, "found " + name_of_button) and _click_button(current_scene.get_path_to(control))


func _click_choice(panel: Control, question: Dictionary, correct: bool = true) -> bool:
	var index: int = question.answers.find(question.correct)
	if not correct:
		index = (index + 1) % 3
	return _click_button(current_scene.get_path_to(panel.get_node("Choice%d" % index)))


func _check_layout(blue: Control, red: Control, solo: bool) -> void:
	var battle: Control = current_scene.get_node("BattleView")
	var dock: Control = current_scene.get_node("SummonDock")
	var combat_bounds := battle.get_global_rect()
	var bench_bounds := dock.get_global_rect()
	var available: Rect2 = current_scene.get_global_rect()
	var left := blue.get_global_rect()
	_check(blue.is_visible_in_tree() and available.encloses(left) and not combat_bounds.intersects(left),
		"question row fits the game canvas below the battlefield")
	_check(left.position.y >= available.position.y + available.size.y * 0.70
		and left.end.y <= bench_bounds.position.y + 1 and bench_bounds.end.y <= available.end.y + 1,
		"the question row stays above recruitment controls")
	if solo:
		_check(not red.is_visible_in_tree() and left.size.x >= available.size.x * 0.92,
			"solo blue quiz uses the full row")
	else:
		var right := red.get_global_rect()
		_check(red.is_visible_in_tree() and available.encloses(right) and not left.intersects(right)
			and is_equal_approx(left.size.x, right.size.x) and left.end.y == right.end.y
			and left.size.x >= available.size.x * 0.44,
			"duel has two adjacent, equal-width question areas")
	for panel: Control in [blue, red]:
		if not panel.is_visible_in_tree():
			continue
		var previous := Rect2()
		var valid := true
		for i in 3:
			var option: Button = panel.get_node("Choice%d" % i)
			var bounds := option.get_global_rect()
			valid = valid and option.is_visible_in_tree() and not option.disabled and option.text.is_valid_int()
			valid = valid and panel.get_global_rect().encloses(bounds) and not previous.intersects(bounds)
			valid = valid and bounds.size.x >= 128 and bounds.size.y >= 100 and option.get_theme_font_size("font_size") == 64
			previous = bounds
		_check(valid, "three separate, tappable numeric choices fit the player's row")
		var visual: Label = panel.get_node("Visual")
		var prompt: Label = panel.get_node("Prompt")
		_check(not prompt.text.is_empty() and not visual.text.is_empty()
			and visual.get_theme_font_size("font_size") == 64
			and panel.get_global_rect().encloses(prompt.get_global_rect())
			and panel.get_global_rect().encloses(visual.get_global_rect()), "prompt and visual stay inside the question area")


func _test_ui() -> void:
	var settings := root.get_node("GameSettings")
	settings.starting_crystals = 2
	settings.math_level = 1
	settings.voice_enabled = false
	settings.hints_enabled = true
	root.size = Vector2i(1920, 1080)
	change_scene_to_file(MODE_SELECT)
	if not await _expect_scene(MODE_SELECT) or not _click_named("TeacherButton") or not await _expect_scene(TEACHER):
		return
	_check(current_scene.get_node("%Math").selected == 1 and current_scene.get_node("%Stock").selected == 2,
		"teacher form reflects active defaults")
	_check(current_scene.get_node_or_null("%SoloPause") == null, "retired solo pause control is absent")
	if not _click_named("Cancel") or not await _expect_scene(MODE_SELECT) or not _click_named("DuelButton") or not await _expect_scene(MATCH):
		return
	await _test_duel_ui()
	if not _click_named("BackButton") or not await _expect_scene(MODE_SELECT):
		return
	settings.starting_crystals = 10
	settings.math_level = 2
	settings.hints_enabled = false
	settings.voice_enabled = true
	if not _click_named("PlayButton") or not await _expect_scene(MATCH):
		return
	await _test_solo_ui()


func _test_duel_ui() -> void:
	var model: Sim = current_scene.model
	var blue: Control = current_scene.get_node("Questions/BlueQuestion")
	var red: Control = current_scene.get_node("Questions/RedQuestion")
	var q := model.active_questions[0]
	var rq := model.active_questions[1]
	if not _check(not q.is_empty() and not rq.is_empty() and q.token != rq.token, "both questions start automatically"):
		return
	_check(current_scene.find_child("BlueHarvest", true, false) == null and blue.get_node_or_null("CloseButton") == null,
		"persistent question row needs no opening or closing action")
	_check_layout(blue, red, false)
	_check(blue.get_node("Feedback").text.is_empty(), "teacher hint waits for a wrong answer")
	var mage := current_scene.find_child("BlueMage", true, false) as Button
	var knight := current_scene.find_child("BlueKnight", true, false) as Button
	_check(mage.modulate != knight.modulate, "currently unaffordable mage is visibly dimmed")
	_click_named("BlueMage")
	var shortage := current_scene.find_child("BlueFeedback", true, false) as Label
	_check(model.units.is_empty() and model.active_questions[0].token == q.token and model.crystals == [2, 2]
		and shortage != null and shortage.is_visible_in_tree() and "答题" in shortage.text,
		"unaffordable purchase directs the player to the existing question and preserves funds")
	if not _click_named("RedArcher") or not _check(model.units.size() == 1, "red archer recruited with both quizzes open"):
		return
	var start: Vector2 = model.units[0].position
	model.step(model.preparation_left + 0.75)
	_check(model.crystals == [2, 0] and model.units[0].position != start, "opposing bench and combat operate during questions")
	root.size = Vector2i(1280, 720)
	await process_frame
	_check_layout(blue, red, false)
	_click_choice(blue, q, false)
	_check("再试" in blue.get_node("Feedback").text and model.active_questions[0].token == q.token
		and q.hint in blue.get_node("Feedback").text and model.crystals == [2, 0], "wrong choice gives a gentle retry on the same question")
	_click_choice(blue, q)
	_click_choice(blue, q)
	var color: Color = blue.get_node("Feedback").get_theme_color("font_color")
	_check(model.crystals == [3, 0] and color.g > color.r and not blue.get_node("Feedback").text.is_empty(),
		"double click pays once and the reward displays in green")
	_check(mage.modulate == knight.modulate and model.active_questions[1].token == rq.token,
		"new balance enables mage and leaves the other player's question intact")
	_click_named("BlueMage")
	_check(model.units.size() == 2 and model.crystals == [0, 0], "recruitment is available during reward feedback")
	await create_timer(0.9).timeout
	if not _check(not model.active_questions[0].is_empty() and model.active_questions[0].token != q.token
		and blue.is_visible_in_tree() and not blue.get_node("Choice0").disabled,
		"the next question is playable within 0.9 seconds"):
		return
	q = model.active_questions[0]
	_click_choice(red, rq)
	_check(blue.get_node("Feedback").text.is_empty(), "each new question clears the previous hint")
	_check(model.crystals == [0, 1] and model.active_questions[0].token == q.token, "red earns independently")
	_click_named("PauseButton")
	_click_choice(blue, q)
	await create_timer(0.9).timeout
	_check(model.paused and blue.is_visible_in_tree() and red.is_visible_in_tree()
		and blue.get_node("Choice0").disabled and red.get_node("Choice0").disabled and model.crystals == [0, 1],
		"explicit pause leaves both rows visible and locks rewards")
	_click_named("PauseButton")
	await create_timer(0.9).timeout
	_check(not model.paused and not blue.get_node("Choice0").disabled and not red.get_node("Choice0").disabled,
		"resume unlocks both players after a reward overlapped pause")
	q = model.active_questions[0]
	_click_choice(blue, q)
	_click_named("RestartButton")
	var fresh := model.active_questions[0]
	if not _check(not fresh.is_empty() and fresh.token != q.token and not model.active_questions[1].is_empty()
		and model.units.is_empty() and model.crystals == [2, 2], "restart during reward immediately deals fresh questions"):
		return
	await create_timer(0.9).timeout
	_check(model.active_questions[0].token == fresh.token and model.crystals == [2, 2],
		"stale reward animation cannot replace the restarted question or pay again")
	_click_named("RedKnight")
	model.step(240.0)
	await physics_frame
	await process_frame
	_click_choice(blue, fresh)
	_check(model.winner == 1 and blue.is_visible_in_tree() and red.is_visible_in_tree()
		and blue.get_node("Choice0").disabled and red.get_node("Choice0").disabled and model.crystals == [2, 0],
		"finished match leaves the question area visible and rejects answers")
	_click_named("RestartButton")
	await _test_two_touches()


func _test_two_touches() -> void:
	# Native touches include the emulated primary mouse press on desktop.
	root.size = Vector2i(1920, 1080)
	await process_frame
	var points: Array[Vector2] = []
	for side in 2:
		var question: Dictionary = current_scene.model.active_questions[side]
		var slot: int = question.answers.find(question.correct)
		var button: Button = current_scene.panels[side].get_node("Choice%d" % slot)
		points.append(button.get_global_transform_with_canvas() * (button.size * 0.5))
	for down: bool in [true, false]:
		for i in 2:
			var touch := InputEventScreenTouch.new()
			touch.index = i
			touch.position = points[i]
			touch.pressed = down
			Input.parse_input_event(touch)
		await process_frame
	await process_frame
	_check(current_scene.model.crystals == [3, 3], "simultaneous screen touches pay both players exactly once")


func _test_solo_ui() -> void:
	var model: Sim = current_scene.model
	var panel: Control = current_scene.get_node("Questions/BlueQuestion")
	var red: Control = current_scene.get_node("Questions/RedQuestion")
	var q := model.active_questions[0]
	if not _check(model.solo and model.rules.math_level == 2 and not q.is_empty() and model.active_questions[1].is_empty()
		and current_scene.find_child("RedKnight", true, false).disabled, "solo deals the configured level only to the human"):
		return
	root.size = Vector2i(1024, 768)
	await process_frame
	_check_layout(panel, red, true)
	var spoken: Array[String] = []
	panel.read_requested.connect(func(_side, words): spoken.append(words))
	var read_button: Button = panel.get_node("ReadButton")
	_check(read_button.is_visible_in_tree() and panel.get_node("Feedback").text != q.hint,
		"teacher voice and hint settings apply to the automatic question")
	_click_choice(panel, q, false)
	_check("再试" in panel.get_node("Feedback").text and not q.hint in panel.get_node("Feedback").text,
		"disabled numeric hints give only retry encouragement")
	if not read_button.disabled:
		_click_button(current_scene.get_path_to(read_button))
		_check(spoken == [q.speech], "read button requests the active question text")
	spoken.clear()
	_click_choice(panel, q)
	var balance := current_scene.find_child("BlueStock", true, false) as Label
	_check(model.crystals[0] == 11 and balance != null and balance.is_visible_in_tree() and balance.text == "11",
		"answer above ten updates the visible wallet to eleven")
	await create_timer(0.9).timeout
	var next := model.active_questions[0]
	if not _check(not next.is_empty() and next.token != q.token and not panel.get_node("Choice0").disabled,
		"quiz continues automatically beyond ten crystals"):
		return
	_check(spoken == [next.speech], "next automatic question respects voice preference")
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		_check(read_button.disabled and "语音" in read_button.tooltip_text and not "语音" in panel.get_node("Feedback").text,
			"unavailable voice is explained on the Listen button without replacing answer feedback")
	if not _click_named("BlueKnight") or not _check(not model.units.is_empty(), "solo recruits blue knight"):
		return
	var knight := model.units[0]
	var start := knight.position
	model.step(model.preparation_left + 0.5)
	_check(model.crystals[0] == 9 and knight.position != start and not model.paused,
		"solo can recruit and march while its automatic question stays open")
	if read_button.disabled:
		_test_read_request(next)


func _test_read_request(question: Dictionary) -> void:
	# Exercise the native Listen button independently of installed system voices.
	var panel := QuestionPanel.new()
	current_scene.add_child(panel)
	panel.size = Vector2(936, 155)
	var requests: Array[String] = []
	panel.read_requested.connect(func(_side, words): requests.append(words))
	panel.present(question, false, true)
	requests.clear()
	_click_button(current_scene.get_path_to(panel.get_node("ReadButton")))
	_check(requests == [question.speech], "native Listen button emits exactly the displayed question")
	panel.queue_free()
