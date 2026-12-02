extends "res://tests/smoke.gd"

const Sim := preload("res://scripts/combat/simulation.gd")
const Results := preload("res://scripts/combat/match_results.gd")
const MATCH := "res://scenes/combat/kingdom_battle.tscn"
const DT := 1.0 / 60.0


func _run() -> void:
	_test_questions()
	_test_recruits()
	await _test_result_screen()
	_finish()


func _wrong(q: Dictionary) -> int:
	for answer: int in q.answers:
		if answer != q.correct:
			return answer
	return -1


func _test_questions() -> void:
	var rules := Sim.Rules.new()
	rules.first_error_lock_seconds = 2.0
	rules.answer_reveal_seconds = 0.5
	var model := Sim.new(rules)
	model.step(rules.collection_seconds)
	var q := model.begin_question(Sim.BLUE)
	var zero := model.teaching_summary(Sim.BLUE)
	_check(zero.attempted == 0 and zero.first_percent == -1 and zero.finally_correct == 0, "displaying a question is not an attempt")
	_check(model.answer_question(Sim.BLUE, q.token, -100) == &"invalid" and model.teaching_summary(Sim.BLUE) == zero,
		"non-option input does not change statistics")
	_check(model.answer_question(Sim.BLUE, q.token, q.correct) == &"correct" and model.answer_question(Sim.BLUE, q.token, q.correct) == &"invalid",
		"first-try success is counted only once")
	model.step(Sim.OreCollection.RETURN_SECONDS + rules.collection_seconds)
	var next := model.begin_question(Sim.BLUE)
	model.paused = true
	_check(model.answer_question(Sim.BLUE, next.token, next.correct) == &"invalid"
		and model.teaching_summary(Sim.BLUE).attempted == 1, "pause prevents a new attempt")
	model.paused = false
	_check(model.answer_question(Sim.BLUE, next.token, _wrong(next)) == &"wrong"
		and model.answer_question(Sim.BLUE, next.token, next.correct) == &"locked", "wrong then rapid retry counts one attempt")
	var red := model.begin_question(Sim.RED)
	_check(model.answer_question(Sim.RED, red.token, _wrong(red)) == &"wrong" and model.teaching_summary(Sim.RED).first_percent == 0,
		"an attempted but unanswered correction is distinct from no answer")
	model.step(2.0)
	_check(model.answer_question(Sim.BLUE, next.token, next.correct) == &"corrected" and model.answer_question(Sim.BLUE, next.token, next.correct) == &"invalid",
		"successful correction is counted once, separately from first-try success")
	model.step(Sim.OreCollection.RETURN_SECONDS + rules.collection_seconds)
	next = model.begin_question(Sim.BLUE)
	model.answer_question(Sim.BLUE, next.token, _wrong(next))
	model.step(2.0)
	_check(model.answer_question(Sim.BLUE, next.token, _wrong(next)) == &"missed", "the second error retires the attempted question")
	model.step(rules.answer_reveal_seconds - DT)
	_check(model.begin_question(Sim.BLUE).is_empty(), "reveal remains until the configured duration")
	model.step(DT)
	_check(model.begin_question(Sim.BLUE).is_empty(), "the reveal ends before the next ore has been mined")
	model.step(rules.collection_seconds)
	var unattempted := model.begin_question(Sim.BLUE)
	var summary := model.teaching_summary(Sim.BLUE)
	_check(not unattempted.is_empty() and summary.attempted == 3 and summary.first_correct == 1 and summary.corrected == 1
		and summary.finally_correct == 2 and summary.first_percent == 33, "a fresh visible question leaves the exact 1/3 first-try rate and two final successes")
	_check(model.crystals == [7,4] and model.experience == [15,0] and model.hero_progress == [1,0]
		and model.teaching_summary(Sim.RED).attempted == 1 and model.teaching_summary(Sim.RED).finally_correct == 0,
		"statistics track the existing economy and each team independently")
	model.reset()
	_check(model.answer_question(Sim.BLUE, unattempted.token, unattempted.correct) == &"invalid" and model.teaching_summary(Sim.BLUE) == zero
		and model.teaching_summary(Sim.RED) == zero, "restart retires the old token and clears both summaries")


func _test_recruits() -> void:
	var rules := Sim.Rules.new()
	rules.assist_preset = Sim.Rules.AssistPreset.PRESCHOOL
	rules.preparation_seconds = 0
	rules.castle_defense_enabled = false
	var model := Sim.new(rules, true)
	var successes := [0,0]
	model.recruited.connect(func(team): successes[team] += 1)
	_check(model.summon(Sim.BLUE, Sim.Stats.Kind.SWORDSMAN) and not model.summon(Sim.BLUE, Sim.Stats.Kind.SWORDSMAN),
		"a failed purchase does not count as an extra summon")
	model.step(rules.collection_seconds)
	var budget := model.begin_question(Sim.BLUE)
	_check(model.answer_question(Sim.BLUE, budget.token, budget.correct) == &"correct",
		"a real first answer funds blue's automatic recruit")
	_check(not model.auto_enabled[Sim.BLUE] and successes[Sim.BLUE] == 1,
		"preschool starts in manual mode and has only counted the child's purchase")
	model.set_auto_enabled(Sim.BLUE, true)
	model.step(30.0)
	_check(successes[Sim.BLUE] >= 2 and successes[Sim.RED] >= 1 and model.teaching_summary(Sim.BLUE).summoned == successes[Sim.BLUE]
		and model.teaching_summary(Sim.RED).summoned == successes[Sim.RED], "manual, automatic and CPU purchases are counted from successful summons")
	var ai := model.teaching_summary(Sim.RED)
	_check(model.begin_question(Sim.RED).is_empty() and ai.attempted == 0 and ai.corrected == 0 and ai.first_percent == -1, "the computer contributes no answers to the child’s teaching statistics")
	var ally := model.units[0]
	var enemy: Sim.Unit = model.units.back()
	ally.effects.ignite(enemy, DT, DT, ally.hp + 200)
	model.step(DT)
	_check(ally.hp == 0 and model.teaching_summary(ally.side).summoned == successes[ally.side],
		"death releases population but keeps the number recruited")
	model._gain_experience(Sim.BLUE, rules.legendary_experience, &"math")
	_check(model.teaching_summary(Sim.BLUE).highest_age == Sim.Rules.Age.LEGENDARY, "highest age follows actual automatic advancement")
	model.reset()
	_check(model.teaching_summary(Sim.BLUE).summoned == 0 and model.teaching_summary(Sim.RED).summoned == 0
		and model.teaching_summary(Sim.BLUE).highest_age == Sim.Rules.Age.KNIGHT, "restart resets the army figures and ages")


func _test_result_screen() -> void:
	var settings := root.get_node("GameSettings")
	settings.battle_rules.assist_preset = Sim.Rules.AssistPreset.PRESCHOOL
	settings.battle_rules.show_teaching_stats = true
	settings.battle_rules.ai_level = 1
	settings.battle_rules.preparation_seconds = 30
	for solo in [false, true]:
		settings.solo = solo
		change_scene_to_file(MATCH)
		if not await _expect_scene(MATCH):
			return
		var model: Sim = current_scene.model
		var result: Results = current_scene.get_node("MatchResults")
		current_scene._restart()
		result.show_result(model)
		_check(not result.visible, "results stay hidden in an active game")
		for winner in [Sim.BLUE, Sim.RED, Sim.DRAW]:
			await _test_outcome(model, result, winner)
			if solo and winner == Sim.DRAW:
				if _click_button(current_scene.get_path_to(result.find_child("ResultMenu", true, false))):
					await _expect_scene(MAIN_MENU)
				return
			if not _click_button(current_scene.get_path_to(result.find_child("ResultReplay", true, false))):
				return
			_check(not result.visible and model.winner == -1 and model.rules.show_teaching_stats
				and model.teaching_summary(Sim.BLUE).attempted == 0 and model.teaching_summary(Sim.RED).summoned == 0,
				"play again clears both summaries and starts a clean match")


func _test_outcome(model: Sim, result: Results, winner: int) -> void:
	model.set_auto_enabled(Sim.BLUE, false)
	model.set_auto_enabled(Sim.RED, false)
	model.step(model.rules.collection_seconds)
	for side in 2:
		if not model.is_human(side):
			continue
		_check(model.summon(side, Sim.Stats.Kind.SWORDSMAN), "a real paid purchase is recorded")
		for attempt in side + 1:
			var q := model.begin_question(side)
			_check(model.answer_question(side, q.token, q.correct) == &"correct", "real first-try math on side %d" % side)
			model.step(Sim.OreCollection.RETURN_SECONDS + model.rules.collection_seconds)
	if model.solo:
		model.step(10.0) # The computer recruits normally while the castles are preparing.
	var summaries := [model.teaching_summary(Sim.BLUE), model.teaching_summary(Sim.RED)]
	_check(summaries[0].summoned > 0 and summaries[1].summoned > 0
		and summaries[0].attempted == 1 and summaries[1].attempted == (0 if model.solo else 2),
		"both teams earn genuine summaries before the outcome")
	var fresh := model.begin_question(Sim.BLUE)
	var crystals := model.crystals.duplicate()

	# Set castle HP and let the model determine the actual outcome.
	model.preparation_left = 0.0
	for side in 2:
		if winner != side:
			model.castle_hp[side] = 0
	model.step(DT)
	current_scene._refresh(0.0)
	_check(model.winner == winner and result.visible and current_scene.get_node("%MatchStatus").text == ["蓝方获胜！", "红方获胜！", "平局"][winner],
		"the heading identifies the castle outcome in solo=%s" % model.solo)
	for side in 2:
		var shown := winner == Sim.DRAW or side == winner
		_check(result._cards[side].is_visible_in_tree() == shown and result._medals[side].is_visible_in_tree() == shown
			and result._encouragements[side].is_visible_in_tree() == shown and result._stats[side].is_visible_in_tree() == shown,
			"only the appropriate card, medal, encouragement and statistics are visible")
		_check(result._crown.is_visible_in_tree() == (winner != Sim.DRAW)
			and result._medals[side].texture == Results.CRESTS[side],
			"the visible royal crown is exclusive to a win and each medal carries the team crest")
		if not shown:
			continue
		var stats := result._stats[side].text
		_check(result._encouragements[side].text == ("一起完成挑战！" if winner == Sim.DRAW else "守护成功！")
			and stats.contains("召唤伙伴 %d" % summaries[side].summoned) and stats.contains("最高时代"),
			"shown teams receive their outcome message and actual army statistics")
		if model.is_human(side):
			_check(stats.contains("答题 %d" % summaries[side].attempted) and stats.contains("首答正确率 100%"),
				"the human card reports the shown team's genuine mathematical results")
		else:
			_check(result._team_titles[side].text.contains("电脑") and not stats.contains("答题"),
				"the computer card displays genuine army figures only")
	model.step(5.0)
	result.show_result(model)
	_check(model.teaching_summary(Sim.BLUE) == summaries[0] and model.teaching_summary(Sim.RED) == summaries[1]
		and model.crystals == crystals and model.answer_question(Sim.BLUE, fresh.token, fresh.correct) == &"invalid",
		"opening or rereading results preserves both summaries and grants no more resources")

	for window_size in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = window_size
		await _settle_layout()
		_check_layout(result, winner, window_size)
		var height_with_stats := result.size.y
		model.rules.show_teaching_stats = false
		result.show_result(model)
		await _settle_layout()
		_check(not result._stats[0].is_visible_in_tree() and not result._stats[1].is_visible_in_tree()
			and result.size.y < height_with_stats,
			"the teacher switch hides statistics and releases their space at %s" % window_size)
		_check_layout(result, winner, window_size)
		model.rules.show_teaching_stats = true
		result.show_result(model)
		await _settle_layout()


func _settle_layout() -> void:
	await process_frame
	await process_frame


func _check_layout(result: Results, winner: int, window_size: Vector2i) -> void:
	var bounds := result.get_global_rect()
	var canvas: Rect2 = current_scene.get_global_rect()
	var replay := result.find_child("ResultReplay", true, false) as Button
	var menu := result.find_child("ResultMenu", true, false) as Button
	_check(canvas.encloses(bounds) and is_equal_approx(bounds.get_center().x, canvas.get_center().x)
		and bounds.end.y <= current_scene.get_node("Questions").get_global_rect().position.y
		and bounds.position.y >= current_scene.get_node("%StatusPanel").get_global_rect().end.y,
		"result is centered between heading and math panels at %s" % window_size)
	_check(bounds.encloses(replay.get_global_rect()) and bounds.encloses(menu.get_global_rect())
		and not replay.get_global_rect().intersects(menu.get_global_rect()),
		"both result buttons remain visible and separate at %s" % window_size)
	if winner == Sim.DRAW:
		var blue := result._cards[Sim.BLUE].get_global_rect()
		var red := result._cards[Sim.RED].get_global_rect()
		_check(is_equal_approx(bounds.size.x, Results.DRAW_WIDTH) and blue.end.x < red.position.x
			and bounds.encloses(blue) and bounds.encloses(red), "draw preserves the two-card layout at %s" % window_size)
	else:
		var card := result._cards[winner].get_global_rect()
		_check(bounds.size.x < Results.DRAW_WIDTH * 0.65 and bounds.encloses(card)
			and is_equal_approx(card.get_center().x, canvas.get_center().x),
			"the winner card fills a compact centered result at %s" % window_size)
