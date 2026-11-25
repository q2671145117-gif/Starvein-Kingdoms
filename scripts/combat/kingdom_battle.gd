extends Control

const Simulation = preload("res://scripts/combat/simulation.gd")
const QuestionPanel = preload("res://scripts/math/question_panel.gd")
var model: Simulation
@onready var panels: Array[QuestionPanel] = [$Questions/BlueQuestion, $Questions/RedQuestion]
var _last_health: Array[int] = []
var _flash := PackedFloat32Array([0.0, 0.0])


func _ready() -> void:
	var rules := preload("res://resources/combat/battle_rules.tres").duplicate() as Simulation.Rules
	rules.initial_crystals = GameSettings.starting_crystals
	model = Simulation.new(rules, GameSettings.solo, GameSettings.ai_level, GameSettings.math_level)
	model.pause_on_solo_question = GameSettings.pause_on_solo_question
	for panel in panels:
		panel.answer_chosen.connect(_answer)
		panel.closed.connect(_close_question)
		panel.read_requested.connect(_read_question)
	$Figures.bind(model)
	$SummonDock.bind(model)
	$SummonDock.summon_requested.connect(_summon)
	$SummonDock.harvest_requested.connect(_harvest)
	%PauseButton.pressed.connect(_toggle_pause)
	%RestartButton.pressed.connect(_restart)
	%BackButton.pressed.connect(_back)
	InputRouter.back_requested.connect(_back)
	_refresh(0.0)


func _physics_process(delta: float) -> void:
	model.step(delta)
	var visual_delta := 0.0 if model.is_battle_paused() else delta
	if visual_delta > 0.0:
		$Figures.advance_visuals(visual_delta)
	_refresh(visual_delta)


func _summon(side: int, kind: int) -> void:
	if model.summon(side, kind):
		$SummonDock.clear_feedback(side)
		_refresh(0.0)
		$Figures.queue_redraw()
	elif model.is_human(side) and model.winner == -1 and not model.is_battle_paused():
		$SummonDock.show_shortage(side)


func _harvest(side: int) -> void:
	if not model.is_human(side) or model.paused or model.winner != -1 or panels[side].visible:
		return
	var question := model.begin_question(side)
	if question.is_empty():
		$SummonDock.show_full(side)
		return
	$SummonDock.clear_feedback(side)
	panels[side].present(side, question.token, question, GameSettings.hints_enabled, GameSettings.voice_enabled)
	$SummonDock.refresh()


func _close_question(side: int) -> void:
	model.cancel_question(side)
	$SummonDock.refresh()


func _answer(side: int, token: int, choice: int) -> void:
	match model.answer_question(side, token, choice):
		&"wrong":
			panels[side].wrong()
		&"correct":
			panels[side].reward($SummonDock.crystal_destination(side))
			$SummonDock.clear_feedback(side)
			$SummonDock.refresh()


func _read_question(side: int, text: String) -> void:
	if not GameSettings.voice_enabled:
		return
	if DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		var voices := DisplayServer.tts_get_voices_for_language("zh")
		if not voices.is_empty():
			DisplayServer.tts_speak(text, voices[0], 80, 1.0, 0.92)
			return
	panels[side].voice_unavailable()


func _stop_reading() -> void:
	if GameSettings.voice_enabled and DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		DisplayServer.tts_stop()


func _toggle_pause() -> void:
	if model.winner == -1:
		model.paused = not model.paused
		_refresh(0.0)


func _restart() -> void:
	model.reset()
	for panel in panels:
		panel.dismiss()
	_stop_reading()
	_last_health.clear()
	_flash.fill(0.0)
	$Figures.reset_visuals()
	$SummonDock.reset_feedback()
	_refresh(0.0)


func _back() -> void:
	_stop_reading()
	get_tree().change_scene_to_file("res://scenes/ui/mode_select.tscn")


func _refresh(delta: float) -> void:
	var fresh := _last_health.is_empty()
	if fresh:
		_last_health.assign(model.castle_hp)
	for side in 2:
		var hp := model.castle_hp[side]
		if fresh or hp != _last_health[side]:
			var bar: ProgressBar = %BlueHealth if side == Simulation.BLUE else %RedHealth
			var number: Label = %BlueHP if side == Simulation.BLUE else %RedHP
			bar.max_value = model.rules.castle_health
			bar.value = hp
			number.text = "%d / %d" % [hp, model.rules.castle_health]
			if hp < _last_health[side]:
				_flash[side] = 1.0
			_last_health[side] = hp
		$Landscape.set_castle_state(side, float(hp) / model.rules.castle_health, _flash[side])
		_flash[side] = maxf(0.0, _flash[side] - delta * 3.0)
	$Questions.visible = not model.paused and model.winner == -1
	if model.winner != -1:
		for panel in panels:
			if panel.visible:
				panel.dismiss()
				_stop_reading()
	$SummonDock.refresh()
	%PauseButton.disabled = model.winner != -1
	if %PauseButton.resuming != model.paused:
		%PauseButton.resuming = model.paused
		%PauseButton.text = "继续" if model.paused else "暂停"
		%PauseButton.queue_redraw()
	%StatusPanel.visible = model.paused or model.winner != -1
	if %StatusPanel.visible:
		match model.winner:
			Simulation.BLUE: %MatchStatus.text = "蓝方获胜！"
			Simulation.RED: %MatchStatus.text = "红方获胜！"
			Simulation.DRAW: %MatchStatus.text = "平局"
			_: %MatchStatus.text = "已暂停"
