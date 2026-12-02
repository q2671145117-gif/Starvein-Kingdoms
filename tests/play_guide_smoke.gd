extends "res://tests/smoke.gd"

const Guide := preload("res://scripts/ui/play_guide.gd")
const BATTLE := "res://scenes/combat/kingdom_battle.tscn"

var _voices: Array = []


func _arena(solo: bool, enabled: bool):
	var settings := root.get_node("GameSettings")
	settings.solo = solo
	settings.battle_rules = BattleModel.Rules.new()
	settings.battle_rules.assist_preset = BattleModel.Rules.AssistPreset.PRESCHOOL
	settings.battle_rules.guide_enabled = enabled
	settings.battle_rules.preparation_seconds = 0
	var arena = load(BATTLE).instantiate()
	arena.guide_voice_requested.connect(func(side, caption): _voices.append([side, caption]))
	root.add_child(arena)
	arena.set_physics_process(false)
	return arena


## Manual ticks can finish an entire fixture in one frame. Give outstanding
## stream starts a frame and detach this arena before opening the next match.
func _close_arena(arena: Node) -> void:
	await process_frame
	arena.queue_free()
	await arena.tree_exited
	await process_frame


func _question_sequence(level: int, preschool: bool) -> Array:
	var rules := BattleModel.Rules.new()
	rules.math_level = level
	if preschool:
		rules.assist_preset = BattleModel.Rules.AssistPreset.PRESCHOOL
	var model := BattleModel.new(rules)
	# Keep this a question-bank comparison, independent of each preset's armies.
	for side in 2:
		model.set_auto_enabled(side, false)
	var sequence := []
	seed(8124)
	for turn in 25:
		model.step(rules.collection_seconds)
		var q := model.begin_question(BattleModel.BLUE)
		sequence.append(q)
		model.answer_question(BattleModel.BLUE, q.token, q.correct)
		model.step(BattleModel.OreCollection.RETURN_SECONDS)
	return sequence


func _run() -> void:
	for level in 3:
		_check(_question_sequence(level, false) == _question_sequence(level, true),
			"identical seeded questions, options, hints and answer order in both profiles for class %d" % level)
	var arena = _arena(false, true)
	var model: BattleModel = arena.model
	var blue := arena.get_node("BlueGuide") as Guide
	var red := arena.get_node("RedGuide") as Guide
	_check(not blue.visible and not red.visible and _voices.is_empty(), "the teaching arrows wait until the first ore question")
	model.set_auto_enabled(0, false)
	model.set_auto_enabled(1, false)
	arena._physics_process(model.rules.collection_seconds)
	_check(blue.visible and red.visible and blue.step == Guide.Step.ANSWER and red.step == Guide.Step.ANSWER,
		"both human players see their first cue without opening a tutorial")
	_check(_voices == [[0, Guide.CAPTIONS[0]], [1, Guide.CAPTIONS[0]]], "one optional speech request per side and step")
	_check(blue.mouse_filter == Control.MOUSE_FILTER_IGNORE and red.focus_mode == Control.FOCUS_NONE,
		"guides accept neither touch nor keyboard focus")
	var q: Dictionary = model.active_questions[0]
	var manual: Dictionary = model.active_questions[1]
	var incorrect: int = manual.answers.filter(func(n): return n != manual.correct)[0]
	arena._answer(1, manual.token, incorrect)
	arena._answer(0, q.token, q.correct)
	arena._answer(0, q.token, q.correct)
	arena._refresh(0)
	_check(blue.step == Guide.Step.ANSWER and model.crystals == [4,4], "the stock cue waits while the miner carries the ore")
	arena._physics_process(BattleModel.OreCollection.RETURN_SECONDS)
	_check(blue.step == Guide.Step.CRYSTAL and red.step == Guide.Step.ANSWER, "only a real positive answer advances its own player's cue")
	_check(model.crystals == [6, 4] and model.hero_progress == [1, 0], "changing the cue and pressing a retired answer produce no additional crystals")
	model.set_auto_enabled(0, true)
	var dt := 1.0 / 60.0
	arena._physics_process(dt)
	_check(model.units.size() == 1 and model.units[0].side == 0 and model.crystals == [6 - model.unit_types[BattleModel.Stats.Kind.KNIGHT].cost, 4],
		"only the explicitly enabled side makes a paid automatic purchase")
	arena._summon(1, BattleModel.Stats.Kind.SWORDSMAN)
	_check(model.units.size() == 2 and model.crystals[1] == 4 - model.unit_types[BattleModel.Stats.Kind.SWORDSMAN].cost, "red can manually buy a companion while correcting an answer")
	arena._toggle_pause()
	var frozen := blue._elapsed
	arena._physics_process(dt)
	_check(not blue.visible and blue._elapsed == frozen, "pause freezes the cue clock")
	arena._toggle_pause()
	model.reminder_left[0] = 2.0
	arena._refresh(0)
	_check(not blue.visible and red.visible, "danger notices take priority just on the affected side")
	model.reminder_left[0] = 0.0
	model.rules.reminders_enabled = false # The following timeline exercises uninterrupted cues.
	arena._refresh(0)
	_check(blue.visible and _voices.count([0, Guide.CAPTIONS[1]]) == 1, "resuming a cue does not repeat its voice")
	for tick in 130:
		arena._physics_process(dt)
	_check(blue.step == Guide.Step.RECRUIT, "the reward leads to the companion card or stock cue")
	for tick in 155:
		arena._physics_process(dt)
	_check(blue.step == Guide.Step.MARCH, "an actual recruit after preparation leads to the movement and battle illustration")
	for tick in 245:
		arena._physics_process(dt)
	_check(blue.step == Guide.Step.EVOLVE and not red.visible, "automatic evolution is illustrated and unanswered questions stay available")
	for tick in 245:
		arena._physics_process(dt)
	_check(not blue.visible and blue.step == Guide.Step.DONE, "the short tutorial retires for that player")
	_check(_voices.filter(func(pair): return pair[0] == 0).size() == 5, "exactly five blue cues in a complete guide")
	arena._answer(1, manual.token, manual.correct)
	arena._physics_process(BattleModel.OreCollection.RETURN_SECONDS)
	_check(red.visible and red.step == Guide.Step.CRYSTAL, "a slower player may resume their own guide on a correction")
	arena._restart()
	_check(blue.step == Guide.Step.ANSWER and red.step == Guide.Step.ANSWER and model.crystals == [4,4],
		"restart retains teacher guidance and clears all per-player milestones")
	model.set_auto_enabled(0, true) # Exercise the retained runtime target selection after a manual-default restart.
	var dock := arena.get_node("SummonDock") as Control
	arena._physics_process(model.rules.collection_seconds)
	var pending: Dictionary = model.active_questions[0].duplicate(true)
	for successor in [BattleModel.Stats.Kind.GOLEM, BattleModel.Stats.Kind.FROST_GIANT]:
		var threshold := model.rules.experience_for_age(model.unit_types[successor].minimum_age)
		model._gain_experience(0, threshold - model.experience[0], &"math")
		arena._refresh(0)
		var target_card: Button = dock.card_for(0, successor)
		var marker := target_card.get_node_or_null("Status/AutoSymbol")
		_check(model.auto_kind == [successor, BattleModel.Stats.Kind.KNIGHT]
			and target_card.is_visible_in_tree() and marker == null
			and model.auto_enabled == [true,false] and model.active_questions[0] == pending,
			"the unlabelled automatic target advances on blue only through both upgrades while its question stays open")
	await _close_arena(arena)
	var solo = _arena(true, true)
	_check(solo.has_node("BlueGuide") and not solo.has_node("RedGuide"), "computer opponents never receive the teaching overlay")
	await _close_arena(solo)
	_voices.clear()
	var disabled = _arena(false, false)
	_check(disabled._guides.is_empty() and _voices.is_empty(), "the teacher switch disables both visuals and speech requests")
	disabled._physics_process(disabled.model.rules.collection_seconds)
	_check(disabled.model.active_questions.all(func(question): return not question.is_empty()), "disabling cues keeps both permanent questions")
	await _close_arena(disabled)
	_finish()
