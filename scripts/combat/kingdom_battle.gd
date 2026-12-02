extends Control

const Simulation = preload("res://scripts/combat/simulation.gd")
const EraArt = preload("res://scripts/combat/kingdom_eras.gd")
const PlayGuide := preload("res://scripts/ui/play_guide.gd")
const QuestionPanel = preload("res://scripts/math/question_panel.gd")
const MatchResults := preload("res://scripts/combat/match_results.gd")
const CombatText := preload("res://scripts/visuals/combat_text.gd")
const BattleAudio := preload("res://scripts/audio/battle_audio.gd")
signal guide_voice_requested(side: int, text: String)
signal reminder_voice_requested(side: int, text: String)
## Consumers may play a local voice or sound without blocking input or advancing the model.
signal age_voice_requested(side: int, text: String)
signal age_sound_requested(side: int, age: int)

const XP_CAPTIONS := {
	&"math": "学习", &"learning_bonus": "积累", &"study": "学习", &"summon": "召唤",
	&"combat": "击败", &"growth": "成长",
}
var _xp_notices: Array[Label] = []
var _xp_batch_start := [-INF, -INF]
var _xp_batch_amount := [0, 0]
var _xp_batch_source: Array[StringName] = [&"", &""]
var _guides: Array[PlayGuide] = []
var model: Simulation
var _results := MatchResults.new()
var _audio := BattleAudio.new()
var _combat_text := CombatText.new()
@onready var panels: Array[QuestionPanel] = [$Questions/BlueQuestion, $Questions/RedQuestion]
var _last_health: Array[int] = []
var _last_experience := [-1, -1]
@onready var _age_labels: Array[Label] = [%BlueAge, %RedAge]
@onready var _experience_labels: Array[Label] = [%BlueExperience, %RedExperience]
@onready var _xp_bars: Array[ProgressBar] = [%BlueXPBar, %RedXPBar]
var _flash := PackedFloat32Array([0.0, 0.0])
@onready var _notices: Array[Label] = [%BlueNotice, %RedNotice]


func _ready() -> void:
	model = Simulation.new(GameSettings.make_match_rules(), GameSettings.solo)
	_audio.bind(model)
	add_child(_results)
	_results.replay_requested.connect(_restart)
	_results.menu_requested.connect(_main_menu)
	for side in 2:
		var notice := Label.new()
		notice.name = "BlueXPGain" if side == 0 else "RedXPGain"
		notice.position = Vector2(456 if side == 0 else 1352, 74)
		notice.size = Vector2(134, 36)
		notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		notice.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
		notice.add_theme_color_override("font_color", Color("#886025"))
		notice.add_theme_font_size_override("font_size", 20)
		notice.hide()
		add_child(notice)
		_xp_notices.append(notice)
	model.experience_gained.connect(_on_experience_gained)
	model.recruited.connect(_on_recruited)
	model.age_advanced.connect(_on_age_advanced)
	model.reminder_requested.connect(_on_reminder)
	model.refinement_finished.connect(_on_refinement_finished)
	for panel in panels:
		panel.answer_chosen.connect(_answer)
		panel.visible = model.is_human(panel.side)
		panel.read_requested.connect(_read_question)
	$BattleView/CastleDefense.bind(model)
	$BattleView/Figures.bind(model)
	_combat_text.name = "CombatText"
	$BattleView.add_child(_combat_text)
	_combat_text.bind(model, $BattleView/Figures.visual_caption_anchor)
	$SummonDock.bind(model)
	$BattleView/CollectionVisuals.bind(model, $SummonDock.crystal_feedback_position, $CollectionFlights)
	$SummonDock.summon_requested.connect(_summon)
	%PauseButton.pressed.connect(_toggle_pause)
	%RestartButton.pressed.connect(_restart)
	%BackButton.pressed.connect(_back)
	$PauseMenu/Resume.pressed.connect(_toggle_pause)
	$PauseMenu/Restart.pressed.connect(_restart)
	$PauseMenu/Return.pressed.connect(_back)
	var pause_actions := [$PauseMenu/Resume, $PauseMenu/Restart, $PauseMenu/Return]
	for i in pause_actions.size():
		var action: Button = pause_actions[i]
		var next := action.get_path_to(pause_actions[(i + 1) % pause_actions.size()])
		var previous := action.get_path_to(pause_actions[(i + 2) % pause_actions.size()])
		action.focus_next = next
		action.focus_previous = previous
		action.focus_neighbor_left = previous
		action.focus_neighbor_top = previous
		action.focus_neighbor_right = next
		action.focus_neighbor_bottom = next
	InputRouter.back_requested.connect(_back)
	if model.rules.guide_enabled:
		for side in 2:
			if model.is_human(side):
				var guide := PlayGuide.new()
				guide.name = "BlueGuide" if side == 0 else "RedGuide"
				add_child(guide)
				guide.bind(model, side, panels[side], $SummonDock, _xp_bars[side])
				guide.voice_requested.connect(guide_voice_requested.emit)
				_guides.append(guide)
	_start_questions()
	_refresh(0.0)


func _physics_process(delta: float) -> void:
	model.step(delta)
	var visual_delta := 0.0 if model.paused or model.winner != -1 else delta
	if visual_delta > 0.0:
		$BattleView/Figures.advance_visuals(visual_delta)
		_combat_text.advance(visual_delta)
	$BattleView/CollectionVisuals.advance_visuals(visual_delta)
	_refresh(visual_delta)


func _summon(side: int, kind: int) -> void:
	if model.summon(side, kind):
		_refresh(0.0)
	elif model.is_human(side) and not model.paused and model.winner == -1 and model.is_unlocked(side, kind):
		if not model.unit_types[kind].is_hero() and model.cooldown_left(side, kind) == 0.0 and model.crystals[side] < model.unit_types[kind].cost:
			$SummonDock.show_shortage(side)


func _on_recruited(side: int) -> void:
	$SummonDock.clear_feedback(side)
	$BattleView/Figures.queue_redraw()


func _on_experience_gained(side: int, amount: int, source: StringName) -> void:
	if not model.rules.evolution_enabled:
		return
	if model.match_time - _xp_batch_start[side] > 0.65:
		_xp_batch_start[side] = model.match_time
		_xp_batch_amount[side] = 0
		_xp_batch_source[side] = source
	elif source != _xp_batch_source[side]:
		_xp_batch_source[side] = &""
	_xp_batch_amount[side] += amount
	_xp_notices[side].text = "%s +%d" % [XP_CAPTIONS.get(_xp_batch_source[side], "经验"), _xp_batch_amount[side]]
	_xp_notices[side].show()


func _on_age_advanced(side: int, _from_age: int, to_age: int) -> void:
	$BattleView/CastleEras.advance(side, model.match_time)
	$SummonDock.show_new_era(side)
	_refresh_experience(side, true)
	age_voice_requested.emit(side, EraArt.announcement(to_age))
	age_sound_requested.emit(side, to_age)


func _on_reminder(side: int, text: String) -> void:
	_notices[side].text = "!  " + text
	reminder_voice_requested.emit(side, text)


func _start_questions() -> void:
	for panel in panels:
		if model.is_human(panel.side):
			_sync_question(panel.side, false)


func _sync_question(side: int, keep_reward := true) -> void:
	if model.answer_reveal_left(side) > 0.0:
		return
	var question := model.active_questions[side]
	var panel := panels[side]
	if question.is_empty():
		panel.wait_for_ore(model.collection_phase_progress(side), model.collection_phase(side), keep_reward)
	elif not panel.shows_question(question.token):
		panel.present(model.begin_question(side), GameSettings.hints_enabled, GameSettings.voice_enabled, keep_reward)


func _answer(side: int, token: int, choice: int, ore_id := -1) -> void:
	if not model.is_human(side):
		return
	var result := model.answer_question(side, token, choice, ore_id)
	match result:
		&"wrong":
			panels[side].wrong(model.question_lock_left(side), choice)
		&"missed":
			panels[side].reveal_answer(choice)
		&"correct", &"corrected":
			var slot: int = panels[side].answer_slot(choice)
			_sync_question(side)
			panels[side].show_success(slot)


func _on_refinement_finished(side: int, ore_id: int, result: StringName, crystals_added: int) -> void:
	if not model.is_human(side) or result not in [&"correct", &"corrected"]:
		return
	var corrected := result == &"corrected"
	var xp := Simulation.Rules.RETRY_ANSWER_EXPERIENCE if corrected else Simulation.Rules.FIRST_ANSWER_EXPERIENCE
	panels[side].reward(crystals_added, model.refinement_hero_added(side, ore_id), xp, corrected)
	if side < _guides.size():
		_guides[side].earned(crystals_added)
	if crystals_added > 0:
		$SummonDock.clear_feedback(side)


func _read_question(side: int, text: String) -> void:
	if GameSettings.voice_enabled and not AudioManager.speak_question(text):
		panels[side].voice_unavailable()


func _exit_tree() -> void:
	AudioManager.end_match()


func _toggle_pause() -> void:
	if model.winner == -1:
		model.paused = not model.paused
		_refresh(0.0)


func _restart() -> void:
	var returning_from_result := _results.visible
	_results.hide()
	model.reset()
	_audio.begin_match()
	for guide in _guides:
		guide.reset()
	_start_questions()
	_last_health.clear()
	_last_experience.fill(-1)
	_xp_batch_start.fill(-INF)
	$BattleView/CastleDefense.bind(model)
	$BattleView/CastleEras.reset_effects()
	_flash.fill(0.0)
	$BattleView/Figures.reset_visuals()
	_combat_text.reset()
	$BattleView/CollectionVisuals.reset_visuals()
	$SummonDock.reset_feedback()
	_refresh(0.0)
	if returning_from_result:
		%PauseButton.grab_focus()


func _main_menu() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")


func _back() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/mode_select.tscn")


func _refresh(delta: float) -> void:
	_audio.update()
	var fresh := _last_health.is_empty()
	if fresh:
		_last_health.assign(model.castle_hp)
	for side in 2:
		_refresh_experience(side)
		if model.match_time - _xp_batch_start[side] > 1.8 or model.winner != -1:
			_xp_notices[side].hide()
		var hp := model.castle_hp[side]
		var bar: ProgressBar = %BlueHealth if side == Simulation.BLUE else %RedHealth
		var danger := model.danger_left[side] > 0.0 and model.winner == -1
		bar.modulate = Color.WHITE.lerp(Color("#ffe7a5"), 0.45 + 0.35 * sin(model.match_time * TAU / 2.5)) if danger else Color.WHITE
		_notices[side].visible = model.reminder_left[side] > 0.0 and not model.paused and model.winner == -1
		if fresh or hp != _last_health[side]:
			var number: Label = %BlueHP if side == Simulation.BLUE else %RedHP
			bar.max_value = model.rules.castle_health
			bar.value = hp
			number.text = "%d / %d" % [hp, model.rules.castle_health]
			if hp < _last_health[side]:
				_flash[side] = 1.0
			_last_health[side] = hp
		$BattleView/CastleEras.set_castle_state(side, float(hp) / model.rules.castle_health, _flash[side])
		_flash[side] = maxf(0.0, _flash[side] - delta * 3.0)
	if model.winner != -1 and not _results.visible:
		$BattleView/Figures.clear_hero_arrivals()
		_combat_text.reset()
		_results.show_result(model)
	var input_blocked := model.paused or model.winner != -1
	for panel in panels:
		if not input_blocked and model.is_human(panel.side):
			_sync_question(panel.side)
		panel.set_locked(input_blocked, model.question_lock_left(panel.side))
	$BattleView/CastleEras.refresh(model.ages, model.match_time, model.rules.evolution_enabled, model.winner != -1)
	if model.defense:
		$BattleView/CastleDefense.refresh()
	$SummonDock.refresh()
	for guide in _guides:
		guide.refresh(delta)
	%PauseButton.disabled = model.winner != -1
	$ModalShade.visible = input_blocked
	if $PauseMenu.visible != model.paused:
		$PauseMenu.visible = model.paused
		%PauseButton.text = "继续" if model.paused else "暂停"
		if model.paused:
			$PauseMenu/Resume.grab_focus()
		else:
			%PauseButton.grab_focus()
	%StatusPanel.visible = not model.paused and (model.winner != -1 or model.preparation_left > 0.0)
	if %StatusPanel.visible:
		match model.winner:
			Simulation.BLUE: %MatchStatus.text = "蓝方获胜！"
			Simulation.RED: %MatchStatus.text = "红方获胜！"
			Simulation.DRAW: %MatchStatus.text = "平局"
			_: %MatchStatus.text = "已暂停" if model.paused else "备战  %d" % ceili(model.preparation_left)


func _refresh_experience(side: int, changed_era := false) -> void:
	var experience := model.experience[side]
	if not changed_era and _last_experience[side] == experience:
		return
	_last_experience[side] = experience
	var enabled := model.rules.evolution_enabled
	_age_labels[side].visible = enabled
	_experience_labels[side].visible = enabled
	var bar := _xp_bars[side]
	bar.visible = enabled
	if not enabled:
		return
	var age := model.ages[side]
	var at_cap := age == Simulation.Rules.Age.LEGENDARY
	_age_labels[side].text = "%s  %s" % [EraArt.NUMERALS[age], EraArt.NAMES[age]]
	if at_cap:
		_experience_labels[side].text = "经验 %d" % experience
		bar.min_value = 0
		bar.max_value = 1
		bar.value = 1
	else:
		var next_threshold := model.rules.experience_for_age(age + 1)
		_experience_labels[side].text = "经验 %d / %d" % [experience, next_threshold]
		bar.max_value = next_threshold
		bar.min_value = model.rules.experience_for_age(age)
		bar.value = experience
