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
	var q := model.begin_question(Sim.BLUE)
	var zero := model.teaching_summary(Sim.BLUE)
	_check(zero.attempted == 0 and zero.first_percent == -1 and zero.finally_correct == 0, "displaying a question is not an attempt")
	_check(model.answer_question(Sim.BLUE, q.token, -100) == &"invalid" and model.teaching_summary(Sim.BLUE) == zero,
		"non-option input does not change statistics")
	_check(model.answer_question(Sim.BLUE, q.token, q.correct) == &"correct" and model.answer_question(Sim.BLUE, q.token, q.correct) == &"invalid",
		"first-try success is counted only once")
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
	next = model.begin_question(Sim.BLUE)
	model.answer_question(Sim.BLUE, next.token, _wrong(next))
	model.step(2.0)
	_check(model.answer_question(Sim.BLUE, next.token, _wrong(next)) == &"missed", "the second error retires the attempted question")
	model.step(rules.answer_reveal_seconds - DT)
	_check(model.begin_question(Sim.BLUE).is_empty(), "reveal remains until the configured duration")
	model.step(DT)
	var unattempted := model.begin_question(Sim.BLUE)
	var summary := model.teaching_summary(Sim.BLUE)
	_check(not unattempted.is_empty() and summary.attempted == 3 and summary.first_correct == 1 and summary.corrected == 1
		and summary.finally_correct == 2 and summary.first_percent == 33, "a fresh visible question leaves the exact 1/3 first-try rate and two final successes")
	_check(model.crystals == [6,4] and model.teaching_summary(Sim.RED).attempted == 1 and model.teaching_summary(Sim.RED).finally_correct == 0,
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
	model.crystals[Sim.BLUE] += rules.auto_crystal_reserve
	model.step(30.0)
	_check(successes[Sim.BLUE] >= 2 and successes[Sim.RED] >= 1 and model.teaching_summary(Sim.BLUE).summoned == successes[Sim.BLUE]
		and model.teaching_summary(Sim.RED).summoned == successes[Sim.RED], "manual, automatic and CPU purchases are counted from successful summons")
	var ai := model.teaching_summary(Sim.RED)
	_check(model.begin_question(Sim.RED).is_empty() and ai.attempted == 0 and ai.corrected == 0 and ai.first_percent == -1, "CPU study never fabricates math answers")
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
	settings.solo = false
	settings.battle_rules.assist_preset = Sim.Rules.AssistPreset.PRESCHOOL
	settings.battle_rules.show_teaching_stats = true
	change_scene_to_file(MATCH)
	if not await _expect_scene(MATCH):
		return
	var model: Sim = current_scene.model
	var result: Results = current_scene.get_node("MatchResults")
	current_scene._restart() # Discard any default auto-recruit during scene loading.
	_check(not result.visible, "results stay hidden in an active game")
	for winner in [Sim.BLUE, Sim.RED, Sim.DRAW]:
		# Exercise the model's real castle settlement, not a synthetic assignment of its winner.
		model.preparation_left = 0
		model.set_auto_enabled(Sim.BLUE, false)
		model.set_auto_enabled(Sim.RED, false)
		model.summon(Sim.BLUE, Sim.Stats.Kind.SWORDSMAN)
		var q := model.begin_question(Sim.BLUE)
		model.answer_question(Sim.BLUE, q.token, q.correct)
		var before := model.teaching_summary(Sim.BLUE)
		var crystals := model.crystals.duplicate()
		for side in 2:
			if winner != side:
				model.castle_hp[side] = 0
		model.step(DT)
		current_scene._refresh(0.0)
		_check(model.winner == winner and result.visible and current_scene.get_node("%MatchStatus").text == ["蓝方获胜！", "红方获胜！", "平局"][winner],
			"result heading identifies actual finishing side or draw")
		_check(result._medals[0].visible and result._medals[1].visible and result._medals[0].crowned == (winner == Sim.BLUE)
			and result._medals[1].crowned == (winner == Sim.RED) and result._encouragements.all(func(label): return not label.text.is_empty()),
			"both teams receive a medal and encouragement for either outcome")
		_check(result._stats[0].text.contains("首答正确率 100%") and result._stats[1].text.contains("未答题")
			and result._stats[0].text.contains("召唤伙伴 1"), "teacher display distinguishes real first attempts, unanswered questions and purchases")
		model.step(5)
		result.show_result(model)
		_check(model.teaching_summary(Sim.BLUE) == before and model.crystals == crystals
			and model.answer_question(Sim.BLUE, q.token, q.correct) == &"invalid", "opening or rereading results never grants money or changes counters")
		for window_size in [Vector2i(1280,720), Vector2i(1920,1080)]:
			root.size = window_size
			await process_frame
			await process_frame
			var bounds: Rect2 = result.get_global_rect()
			_check(current_scene.get_global_rect().encloses(bounds) and bounds.end.y <= current_scene.get_node("Questions").get_global_rect().position.y
				and bounds.position.y >= current_scene.get_node("%StatusPanel").get_global_rect().end.y,
				"result, winner heading and math panels fit at %s" % window_size)
		if winner == Sim.DRAW:
			model.solo = true
			result.show_result(model)
			_check(result._team_titles[1].text.contains("电脑") and not result._stats[1].text.contains("答题")
				and result._stats[1].text.contains("召唤伙伴"), "computer side shows only real army statistics")
			model.rules.show_teaching_stats = false
			result.show_result(model)
			_check(not result._stats[0].visible and not result._stats[1].visible, "teacher can hide statistics for both teams")
			if _click_button(current_scene.get_path_to(result.find_child("ResultMenu", true, false))):
				await _expect_scene(MAIN_MENU)
			return
		_click_button(current_scene.get_path_to(result.find_child("ResultReplay", true, false)))
		_check(not result.visible and model.winner == -1 and model.teaching_summary(Sim.BLUE).attempted == 0,
			"play again closes the result and starts a clean match")
