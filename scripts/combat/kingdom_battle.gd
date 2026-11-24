extends Control

const Simulation = preload("res://scripts/combat/simulation.gd")
var model := Simulation.new()
var _last_health: Array[int] = []
var _flash := PackedFloat32Array([0.0, 0.0])


func _ready() -> void:
	$Figures.bind(model)
	$SummonDock.bind(model)
	$SummonDock.summon_requested.connect(_summon)
	$SummonDock.pair_requested.connect(_summon_pair)
	%PauseButton.pressed.connect(_toggle_pause)
	%RestartButton.pressed.connect(_restart)
	%BackButton.pressed.connect(_back)
	InputRouter.back_requested.connect(_back)
	_refresh(0.0)


func _physics_process(delta: float) -> void:
	model.step(delta)
	if not model.paused:
		$Figures.advance_visuals(delta)
	_refresh(delta if not model.paused else 0.0)


func _summon(side: int, kind: int) -> void:
	var before := model.crystals[side]
	if model.summon(side, kind):
		_purchase_feedback(side, before)


func _summon_pair(side: int) -> void:
	var before := model.crystals[side]
	if model.summon_pair(side):
		_purchase_feedback(side, before)


func _purchase_feedback(side: int, before: int) -> void:
	var balance := model.crystals[side]
	$SummonDock.show_purchase(side, before, before - balance, balance)
	_refresh(0.0)
	$Figures.queue_redraw()


func _toggle_pause() -> void:
	if model.winner == -1:
		model.paused = not model.paused
		_refresh(0.0)


func _restart() -> void:
	model.reset()
	_last_health.clear()
	_flash.fill(0.0)
	$Figures.reset_visuals()
	$SummonDock.reset_feedback()
	_refresh(0.0)


func _back() -> void:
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
