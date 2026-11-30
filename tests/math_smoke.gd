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
	var match_rules := Sim.Rules.new()
	match_rules.evolution_enabled = false
	match_rules.preparation_seconds = 120 # Isolate quiz settlement from the combat income clock.
	var m := Sim.new(match_rules)
	_check(m.crystals == [4, 4], "default starting balance")
	var blue := m.begin_question(0)
	var red := m.begin_question(1)
	_check(blue.token != red.token and m.begin_question(0).token == blue.token, "one pending question per side")
	m.step(90.0)
	_check(m.crystals == [4, 4] and m.begin_question(0).token == blue.token, "preparation has no passive income or question timeout")
	_check(m.answer_question(1, blue.token, blue.correct) == &"invalid", "other player cannot claim this reward")
	_check(m.answer_question(0, blue.token, -100) == &"invalid", "unknown option creates no failed attempt")
	var wrong: int = blue.answers[(blue.answers.find(blue.correct) + 1) % 3]
	_check(m.answer_question(0, blue.token, wrong) == &"wrong" and m.crystals == [4, 4]
		and m.question_lock_left(0) == 5.0, "first wrong attempt locks five seconds without deducting stock")
	_check(m.answer_question(0, blue.token, wrong) == &"locked"
		and m.answer_question(0, blue.token, blue.correct) == &"locked", "rapid attempts cannot bypass or extend the lock")
	m.set_auto_enabled(0, true)
	m.set_auto_enabled(0, false)
	_check(m.begin_question(0).token == blue.token and m.begin_question(0).errors == 1
		and m.question_lock_left(0) == 5.0, "refresh and auto switches cannot reset recovery")
	_check(m.question_lock_left(1) == 0 and m.answer_question(1, red.token, red.correct) == &"correct"
		and m.crystals == [4, 6] and m.hero_progress == [0, 1], "red earns a first answer while blue waits")
	m.paused = true
	m.step(20)
	_check(m.question_lock_left(0) == 5.0 and m.answer_question(0, blue.token, blue.correct) == &"invalid",
		"global pause freezes recovery and rejects answers")
	m.paused = false
	m.step(4.99)
	_check(m.answer_question(0, blue.token, blue.correct) == &"locked", "first retry has a full five-second boundary")
	m.step(0.01)
	_check(m.answer_question(0, blue.token, blue.correct) == &"corrected" and m.crystals == [5, 6],
		"correcting the first wrong answer pays exactly one")
	_check(m.answer_question(0, blue.token, blue.correct) == &"invalid" and m.crystals == [5, 6], "retired answers cannot be replayed")

	var missed := m.begin_question(0)
	wrong = missed.answers[(missed.answers.find(missed.correct) + 1) % 3]
	m.answer_question(0, missed.token, wrong)
	m.step(5.0)
	_check(m.answer_question(0, missed.token, wrong) == &"missed" and m.crystals == [5, 6]
		and m.question_lock_left(0) == 0, "second mistake closes the question without a reward or a new retry lock")
	_check(m.answer_question(0, missed.token, missed.correct) == &"invalid" and m.begin_question(0).is_empty(),
		"there is no third attempt or premature replacement while the answer is shown")
	red = m.begin_question(1)
	_check(m.answer_question(1, red.token, red.correct) == &"correct" and m.crystals == [5, 8],
		"the other side remains playable during the reveal")
	m.step(Sim.ANSWER_REVEAL_SECONDS - 0.01)
	m.paused = true
	m.step(10.0)
	m.paused = false
	_check(m.begin_question(0).is_empty(), "pausing freezes the short reveal")
	m.step(0.01)
	_check(m.begin_question(0).token != missed.token, "a fresh question is available when the answer reveal ends")
	var instant := m.match_time
	for n in 11:
		var q := m.begin_question(0)
		if not _check(not q.is_empty() and m.answer_question(0, q.token, q.correct) == &"correct"
			and m.crystals[0] == mini(7 + 2 * n, 10) and m.experience[0] == 1 + 10 * (n + 1)
			and m.hero_progress[0] == mini(n + 1, 4) and m.match_time == instant,
			"ungated first answers grant two crystals up to ten, experience and hero progress"):
			return
	_check(m.crystals == [10, 8], "full wallets discard excess while the other side keeps its own stock")
	_check(m.summon(0, Sim.Stats.Kind.ARCHER) and m.crystals == [8, 8], "an archer spends two earned crystals")
	var before_reset := m.begin_question(0)
	m.answer_question(0, before_reset.token, before_reset.answers[(before_reset.answers.find(before_reset.correct) + 1) % 3])
	m.castle_hp[0] -= 25
	m.paused = true
	m.reset()
	var next := m.begin_question(0)
	_check(m.crystals == [4, 4] and m.castle_hp == [300, 300] and not m.paused and m.winner == -1
		and m.units.is_empty() and next.errors == 0 and m.question_lock_left(0) == 0, "restart clears all quiz and match state")
	_check(next.token != before_reset.token and m.answer_question(0, before_reset.token, before_reset.correct) == &"invalid",
		"stale reward after restart rejected")
	m.winner = 0
	_check(m.answer_question(0, next.token, next.correct) == &"invalid" and m.begin_question(0).is_empty(), "game over locks questions")

	# The teacher may change recovery timing. Reward amounts are fixed for both sides.
	var rules := Sim.Rules.new()
	rules.first_error_lock_seconds = 0.5
	var configured := Sim.new(rules)
	for side in 2:
		var q := configured.begin_question(side)
		var bad: int = q.answers[(q.answers.find(q.correct) + 1) % 3]
		configured.answer_question(side, q.token, bad)
		_check(is_equal_approx(configured.question_lock_left(side), 0.5), "configured first error duration on either side")
	configured.step(0.5)
	for side in 2:
		var q := configured.begin_question(side)
		_check(configured.answer_question(side, q.token, q.correct) == &"corrected"
			and configured.crystals[side] == 5 and configured.experience[side] == 1 and configured.hero_progress[side] == 0,
			"correction pays one crystal and one experience without charging a hero")
		q = configured.begin_question(side)
		_check(configured.answer_question(side, q.token, q.correct) == &"correct"
			and configured.crystals[side] == 7 and configured.experience[side] == 11 and configured.hero_progress[side] == 1,
			"a fresh first answer pays two crystals, ten experience and one hero charge")


func _test_computer() -> void:
	var income: Array[int] = []
	for difficulty in 3:
		var rules := Sim.Rules.new()
		rules.preparation_seconds = 30.0
		rules.ai_level = difficulty
		var m := Sim.new(rules, true)
		var spent := [0]
		var roster := m.units
		m.recruited.connect(func(side):
			if side == Sim.RED:
				spent[0] += roster.back().stats.cost)
		_check(not m.is_human(1) and m.begin_question(1).is_empty() and not m.summon(1, 0), "computer side cannot be driven by human input")
		m.paused = true
		m.step(30.0)
		_check(m.crystals == [4, 4] and m.experience == [0, 0] and m.units.is_empty(), "paused computer waits")
		m.paused = false
		if difficulty == 0:
			m.step(19.9)
			_check(m.units.is_empty(), "easy AI gives beginners twenty seconds before recruiting")
		m.step(21.0 - m.match_time)
		income.append(spent[0] + m.crystals[1] - 4)
		var answers := difficulty + 1 # One at 14s, two at 10/20s, or three at 7/14/21s.
		var summon_experience := int(m.teaching_summary(Sim.RED).summoned) * rules.ordinary_summon_experience
		_check(income[difficulty] == 2 * answers and m.experience == [0, 10 * answers + summon_experience]
			and m.hero_progress == [0, answers], "all AI earnings reconcile to virtual first answers during preparation")
		_check(not m.units.is_empty() and m.population_used(Sim.RED) <= [3, 5, 7][difficulty]
			and m.crystals[0] == 4 and m.crystals[1] >= 0, "AI pays for a population-bounded army while the other wallet is independent")
		m.reset()
		m.step(1.0)
		_check(m.crystals == [4, 4] and m.experience == [0, 0] and m.hero_progress == [0, 0]
			and m.units.is_empty(), "AI study, decision and recruitment clocks restart")
	_check(income == [2, 4, 6], "study speeds are ordered by difficulty")

	var rules := Sim.Rules.new()
	rules.ai_level = 1
	rules.ai_study_seconds = Vector3(12, 6, 4)
	# Keep this single-clock fixture free of purchases; ordinary recruiting is covered above.
	for kind in Sim.new().unit_types:
		rules.locked_unit_ids.append(kind.id)
	var student := Sim.new(rules, true)
	student.step(5.99)
	_check(student.crystals == [4, 4] and student.hero_progress == [0, 0], "no income before the configured study boundary")
	student.step(0.01)
	_check(student.crystals == [4, 6] and student.experience == [0, 10] and student.hero_progress == [0, 1],
		"one virtual answer uses the same settlement as a human first answer")
	student.step(5.99)
	_check(student.crystals == [4, 6], "there is no second hidden income clock")
	student.step(0.01)
	_check(student.crystals == [4, 8] and student.experience == [0, 20], "the next interval settles exactly once")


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
	_check(sim.answer_question(0, q.token, wrong) == &"wrong" and sim.crystals[0] == 2,
		"wrong solo answer can be retried without penalty")
	start = knight.position
	sim.step(5.0)
	_check(knight.position != start and sim.answer_question(0, q.token, q.correct) == &"corrected"
		and sim.crystals[0] == 3, "combat advances while the player considers a retry")


func _test_settings_file() -> void:
	var file := FileAccess.create_temp(FileAccess.READ_WRITE)
	var path := file.get_path_absolute()
	var original := Settings.new()
	var old_config := ConfigFile.new()
	old_config.set_value("teacher", "math_level", 0)
	old_config.set_value("teacher", "pause_on_solo_question", true)
	old_config.save(path)
	original.load_settings(path)
	_check(original.math_level == 0 and original.make_match_rules().army_limit == 30
		and not ("pause_on_solo_question" in original) and not ("correct_answer_reward" in original),
		"legacy quiz-pause setting is ignored while other preferences load")
	var changes := {"math_level": 2, "ai_level": 0, "army_limit": 36,
		"voice_enabled": true, "hints_enabled": false}
	_check(original.save_settings(changes, path) == OK, "teacher preferences save")
	var loaded := Settings.new()
	loaded.load_settings(path)
	_check(loaded.math_level == 2 and loaded.ai_level == 0 and loaded.make_match_rules().army_limit == 36
		and loaded.voice_enabled and not loaded.hints_enabled, "teacher preferences survive reload")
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
	_check(left.position.y >= available.position.y + available.size.y * 0.64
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
	settings.evolution_enabled = false
	settings.castle_defense_enabled = false # Isolate the quiz settlement test with a single recruit.
	settings.math_level = 1
	settings.voice_enabled = false
	settings.hints_enabled = true
	root.size = Vector2i(1920, 1080)
	change_scene_to_file(MODE_SELECT)
	if not await _expect_scene(MODE_SELECT) or not _click_named("TeacherButton") or not await _expect_scene(TEACHER):
		return
	_check(current_scene.get_node("%Math").selected == 1 and current_scene.get_node("%Population").get_selected_id() == 30,
		"teacher form reflects active defaults")
	_check(current_scene.get_node("%Economy").text == "开局 4 · 首答正确 +2"
		and current_scene.get_node_or_null("%Stock") == null and current_scene.get_node_or_null("%Income") == null,
		"the teacher form shows the fixed economy and exposes no retired reward controls")
	_check(current_scene.get_node_or_null("%SoloPause") == null, "retired solo pause control is absent")
	if not _click_named("Cancel") or not await _expect_scene(MODE_SELECT) or not _click_named("DuelButton") or not await _expect_scene(MATCH):
		return
	await _test_duel_ui()
	if not _click_named("BackButton") or not await _expect_scene(MODE_SELECT):
		return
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
	if not _click_named("BlueArcher") or not _check(model.units.size() == 1 and model.crystals == [2, 4],
		"an archer spends two of the four initial crystals"):
		return
	var cavalry := current_scene.find_child("BlueLightCavalry", true, false) as Button
	var knight := current_scene.find_child("BlueKnight", true, false) as Button
	var rider_face := (cavalry.get_child(0) as ColorRect).material as ShaderMaterial
	var knight_face := (knight.get_child(0) as ColorRect).material as ShaderMaterial
	_check(rider_face.get_shader_parameter("waiting") and not knight_face.get_shader_parameter("waiting"),
			"the unaffordable rider alone uses the softened portrait treatment")
	_click_named("BlueLightCavalry")
	var shortage := current_scene.find_child("BlueFeedback", true, false) as Label
	_check(model.units.size() == 1 and model.active_questions[0].token == q.token and model.crystals == [2, 4]
		and shortage != null and shortage.is_visible_in_tree() and "答题" in shortage.text,
		"unaffordable purchase directs the player to the existing question and preserves funds")
	if not _click_named("RedArcher") or not _check(model.units.size() == 2, "red archer recruited with both quizzes open"):
		return
	var start: Vector2 = model.units[1].position
	model.step(model.preparation_left + 0.75)
	_check(model.crystals == [2, 2] and model.units[1].position != start, "opposing bench and combat operate during questions")
	root.size = Vector2i(1280, 720)
	await process_frame
	_check_layout(blue, red, false)
	_click_choice(blue, q, false)
	_check("5" in blue.get_node("Feedback").text and model.active_questions[0].token == q.token
		and blue.get_node("HintDots").visible and blue.get_node("Choice0").disabled
		and model.crystals == [2, 2], "wrong answer shows countdown and visual hint beside the same question")
	_click_choice(blue, q)
	_click_choice(red, rq)
	_check(model.crystals == [2, 4] and model.active_questions[1].token != rq.token
		and not red.get_node("Choice0").disabled, "red earns two and can continue while blue waits")
	_click_named("PauseButton")
	var remaining := model.question_lock_left(0)
	model.step(10)
	_check(model.paused and is_equal_approx(model.question_lock_left(0), remaining)
		and blue.get_node("Choice0").disabled and red.get_node("Choice0").disabled,
		"pause freezes recovery and blocks even the unlocked side")
	_click_named("PauseButton")
	model.step(5.0)
	await physics_frame
	await process_frame
	_check(not blue.get_node("Choice0").disabled and "再试" in blue.get_node("Feedback").text,
		"answer buttons re-enable when recovery expires")
	_click_choice(blue, q)
	var next := model.active_questions[0]
	_check(model.crystals == [3, 4] and next.token != q.token and not blue.get_node("HintDots").visible
		and "星晶 +1" in blue.get_node("Feedback").text and "经验 +1" in blue.get_node("Feedback").text and not blue.get_node("Choice0").disabled,
		"correction immediately shows a fresh playable question and pays one crystal")
	_click_choice(blue, next)
	var color: Color = blue.get_node("Feedback").get_theme_color("font_color")
	_check(model.crystals == [5, 4] and color.g > color.r and "星晶 +2" in blue.get_node("Feedback").text
		and "经验 +10" in blue.get_node("Feedback").text and "英雄进度 +1" in blue.get_node("Feedback").text
		and model.active_questions[0].token != next.token and not blue.get_node("Choice0").disabled,
		"first attempt immediately deals a new question alongside the green reward")
	_click_named("BlueLightCavalry")
	_check(model.units.size() == 3 and model.crystals == [2, 4], "recruitment is available during reward feedback")
	var missed := model.active_questions[0]
	_click_choice(blue, missed, false)
	model.step(5.0)
	await physics_frame
	await process_frame
	_click_choice(blue, missed, false)
	var highlighted: Button = blue.get_node("Choice%d" % missed.answers.find(missed.correct))
	_check(model.active_questions[0].is_empty() and model.crystals == [3, 5] and highlighted.disabled
		and highlighted.get_theme_color("font_disabled_color") == QuestionPanel.SUCCESS
		and ("答案是 %d" % missed.correct) in blue.get_node("Feedback").text
		and not blue.get_node("HintDots").visible, "second error briefly reveals the correct answer without a reward")
	_click_choice(blue, missed)
	_click_choice(red, model.active_questions[1])
	_check(model.crystals == [3, 7] and model.active_questions[0].is_empty(),
		"repeated clicks cannot claim a reward during the reveal and red can still answer")
	model.step(Sim.ANSWER_REVEAL_SECONDS)
	await physics_frame
	await process_frame
	var after_reveal := model.active_questions[0]
	_check(not after_reveal.is_empty() and not blue.get_node("Choice0").disabled
		and blue.get_node("Feedback").text.is_empty(), "the reveal advances automatically and clears its feedback")
	_click_choice(blue, after_reveal, false)
	model.step(5.0)
	await physics_frame
	await process_frame
	_click_choice(blue, after_reveal, false)
	_check(model.active_questions[0].is_empty(), "second reveal is active before testing restart")
	_click_named("RestartButton")
	var fresh := model.active_questions[0]
	if not _check(not fresh.is_empty() and fresh.token != next.token and not model.active_questions[1].is_empty()
		and model.units.is_empty() and model.crystals == [4, 4] and not blue.get_node("Choice0").disabled
		and not blue.get_node("HintDots").visible, "restart clears the answer reveal and immediately deals fresh questions"):
		return
	# One real castle hit ends this fixture; the rule and the attack still decide the winner.
	model.castle_hp[Sim.BLUE] = 1
	_click_named("RedKnight")
	model.step(model.preparation_left + 45.0)
	var settled := model.crystals.duplicate()
	await physics_frame
	await process_frame
	_click_choice(blue, fresh)
	_check(model.winner == 1 and blue.is_visible_in_tree() and red.is_visible_in_tree()
		and blue.get_node("Choice0").disabled and red.get_node("Choice0").disabled and model.crystals == settled,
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
	_check(current_scene.model.crystals == [6, 6] and current_scene.model.hero_progress == [1, 1], "simultaneous screen touches pay both players exactly once")
	var q: Dictionary = current_scene.model.active_questions[0]
	var slot: int = q.answers.find(q.correct)
	var btn: Button = current_scene.panels[0].get_node("Choice%d" % slot)
	var point: Vector2 = btn.get_global_transform_with_canvas() * (btn.size * 0.5)
	for down: bool in [true, false]:
		for finger in 2:
			_touch(finger, point, down)
	_check(current_scene.model.crystals == [8, 6] and current_scene.model.hero_progress == [2, 1] and current_scene.model.active_questions[0].errors == 0,
		"two held fingers on one correct answer cannot also answer the newly generated question")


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
	# Reach the cap by answering three real questions, then answer once more at full stock.
	for expected_stock in [6, 8, 10]:
		_click_choice(panel, q)
		_check(model.crystals[0] == expected_stock, "successive first answers reach the ten-crystal cap")
		q = model.active_questions[0]
	var spoken: Array[String] = []
	panel.read_requested.connect(func(_side, words): spoken.append(words))
	var read_button: Button = panel.get_node("ReadButton")
	_check(read_button.is_visible_in_tree() and panel.get_node("Feedback").text != q.hint,
		"teacher voice and hint settings apply to the automatic question")
	if not read_button.disabled:
		_click_button(current_scene.get_path_to(read_button))
		_check(spoken == [q.speech], "read button requests the active question text")
	spoken.clear()
	_click_choice(panel, q)
	var next := model.active_questions[0]
	var balance := current_scene.find_child("BlueStock", true, false) as Label
	_check(model.crystals[0] == 10 and balance != null and balance.is_visible_in_tree() and balance.text == "10/10"
		and model.experience[0] == 40 and model.hero_progress[0] == 4,
		"at full stock, answering still fills hero charge and awards experience; the wallet displays ten of ten")
	_check(next.token != q.token and not panel.get_node("Choice0").disabled and spoken == [next.speech],
		"next question and voice request arrive without waiting for feedback")
	_click_choice(panel, next, false)
	_check("5" in panel.get_node("Feedback").text and not panel.get_node("HintDots").visible,
		"disabling hints hides graphics while keeping recovery countdown")
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		_check(read_button.disabled and "语音" in read_button.tooltip_text and not "语音" in panel.get_node("Feedback").text,
			"unavailable voice is explained on the Listen button without replacing answer feedback")
	if not _click_named("BlueKnight") or not _check(not model.units.is_empty(), "solo recruits blue knight"):
		return
	var knight := model.units[0]
	var start := knight.position
	model.step(model.preparation_left + 0.5)
	_check(model.crystals[0] == 8 and knight.position != start and not model.paused,
		"solo can recruit and march while its automatic question stays open")
	if read_button.disabled:
		_test_read_request(next)


func _test_read_request(question: Dictionary) -> void:
	# Exercise the native Listen button independently of installed system voices.
	var panel := QuestionPanel.new()
	current_scene.add_child(panel)
	panel.size = QuestionPanel.DESIGN_SIZE
	var requests: Array[String] = []
	panel.read_requested.connect(func(_side, words): requests.append(words))
	panel.present(question, false, true)
	requests.clear()
	_click_button(current_scene.get_path_to(panel.get_node("ReadButton")))
	_check(requests == [question.speech], "native Listen button emits exactly the displayed question")
	panel.queue_free()
