extends "res://tests/smoke.gd"
## Native screenshot output is optional. All fixtures open the real local battle.

const MATCH := "res://scenes/combat/kingdom_battle.tscn"
const Bank := preload("res://scripts/math/question_bank.gd")
const Quiz := preload("res://scripts/math/question_panel.gd")
const DT := 1.0 / 60.0
const CASES := [
	["junior-count", Bank.Difficulty.BEGINNER, Bank.Form.COUNT, false],
	["junior-quantity", Bank.Difficulty.BEGINNER, Bank.Form.NUM_TO_GROUP, true],
	["junior-shapes", Bank.Difficulty.BEGINNER, Bank.Form.MATCH_SHAPE, true],
	["middle-symbols", Bank.Difficulty.INTERMEDIATE, Bank.Form.COMPARE, true],
	["middle-object-addition", Bank.Difficulty.INTERMEDIATE, Bank.Form.COMBINE, false],
	["senior-part-whole", Bank.Difficulty.ADVANCED, Bank.Form.PART_WHOLE, false],
	["senior-missing-left", Bank.Difficulty.ADVANCED, Bank.Form.PART_WHOLE, false, 117380],
	["senior-pattern", Bank.Difficulty.ADVANCED, Bank.Form.PATTERN, true],
]

var _capture_path := OS.get_environment("SV_PICTORIAL_QUIZ_CAPTURE")
var _battle: Control
var _model: BattleModel


func _run() -> void:
	var settings := root.get_node("GameSettings")
	settings.solo = false
	settings.battle_rules.assist_preset = BattleModel.Rules.AssistPreset.STANDARD
	settings.battle_rules.guide_enabled = false
	settings.battle_rules.collection_seconds = 5.0
	settings.battle_rules.first_error_lock_seconds = 1.0
	settings.preparation_seconds = 30.0
	_test_math_only_fallback()
	_test_expression_geometry()
	for resolution in _resolutions():
		root.size = resolution
		for fixture in CASES:
			settings.math_level = fixture[1]
			settings.battle_rules.question_forms = fixture[2]
			change_scene_to_file(MATCH)
			if not await _expect_scene(MATCH):
				continue
			_battle = current_scene
			_battle.set_physics_process(false)
			seed(fixture[4] if fixture.size() > 4 else 51839 + int(fixture[2]))
			_battle._restart()
			_model = _battle.model
			await _exercise(fixture, resolution)
	_finish()


func _resolutions() -> Array[Vector2i]:
	if not _capture_path.is_empty():
		return [DisplayServer.window_get_size()]
	return [Vector2i(1280, 720), Vector2i(1920, 1080)]


func _exercise(fixture: Array, resolution: Vector2i) -> void:
	var blue: Quiz = _battle.panels[0]
	var red: Quiz = _battle.panels[1]
	_check(blue.collection_state() == &"outbound" and blue.get_node("CollectionCue").visible,
			"departure has a visible picture and no answer control can act")
	if fixture[0] == "junior-count":
		_check_collection_route(blue, &"outbound", "castle_blue.png", "pick_and_ore.png")
		_check_collection_route(red, &"outbound", "castle_red.png", "pick_and_ore.png")
		_step(100)
		_check_collection_route(blue, &"mining", "pick_and_ore.png", "icon_crystal.png")
		await _snapshot("mining-cue", resolution)
		_step(200)
	else:
		_step(300)
	for side in 2:
		var panel: Quiz = _battle.panels[side]
		var question := _model.active_questions[side]
		_check(not question.is_empty() and question.form == fixture[2] and panel.shows_question(question.token),
				"the configured template opens only after the side's real ore has been mined")
		if question.is_empty():
			return
		var art := panel.get_node("QuestionGraphic") as Control
		_check(art.visible and art.mouse_filter == Control.MOUSE_FILTER_IGNORE and panel.get_global_rect().encloses(art.get_global_rect())
				and panel.get_node("OreBadge").visible, "the structured question and ore icon fit inside the side's panel")
		_check(not panel.has_node("TeamLabel") and not panel.has_node("Prompt") and not panel.get_node("Visual").visible
				and panel.accessibility_description == question.speech, "the screen omits wording and still exposes the spoken question")
		if fixture[2] == Bank.Form.PART_WHOLE:
			_check(question.draw.layout == "part_whole" and art.size.y == Quiz.TREE_BOUNDS.size.y, "part-whole uses its full-height frame and connector area")
		if fixture[0] == "senior-missing-left" and side == 0:
			_check(question.draw.tokens[1].value == "?", "the blue tree actually asks for the missing left part")
		for index in 3:
			var option := _choice(side, index)
			var illustration := option.get_node("ChoiceGraphic") as Control
			_check(option.size == Vector2(136, 106) and not option.disabled and not option.get_node("CorrectMark").visible,
					"the answer hit area stays intact and no correct mark leaks before answering")
			_check(option.accessibility_name.contains(question.choice_speech[question.answers[index]])
					and illustration.mouse_filter == Control.MOUSE_FILTER_IGNORE,
					"a picture choice can be spoken without intercepting its touch target")
			_check((option.text.is_empty() and illustration.visible) if fixture[3] else (option.text.is_valid_int() and not illustration.visible),
					"an object or relation choice displays the picture instead of its internal numeric ID")
	await _snapshot(fixture[0], resolution)
	if fixture[0] != "junior-quantity":
		return

	var blue_correct: int = _model.active_questions[0].answers.find(_model.active_questions[0].correct)
	var red_correct: int = _model.active_questions[1].answers.find(_model.active_questions[1].correct)
	var red_wrong := (red_correct + 1) % 3
	_touch(3, _center(_choice(0, blue_correct)), true)
	_touch(8, _center(_choice(1, red_wrong)), true)
	_touch(8, _center(_choice(1, red_wrong)), false)
	_check(red.feedback_state() == &"retry_locked" and red.feedback_seconds() == 1 and blue.feedback_state() == &"none",
			"the picture choice activates its actual side only and shows a local retry clock")
	_touch(3, _center(_choice(0, blue_correct)), false)
	_check(blue.collection_state() == &"returning" and not blue.get_node("OreBadge").visible and blue.feedback_state() == &"none"
			and _model.crystals == [4, 4], "the ore return icon replaces the answer, without announcing an uncollected reward")
	_check_collection_route(blue, &"returning", "icon_crystal.png", "castle_blue.png")
	await _snapshot("object-answer-return-and-retry", resolution)
	_step(60)
	_check(red.feedback_state() == &"retry_ready" and not _choice(1, red_wrong).disabled,
			"the retry cue becomes available on the existing cooldown")
	_touch(8, _center(_choice(1, red_wrong)), true)
	_touch(8, _center(_choice(1, red_wrong)), false)
	_check(red.feedback_state() == &"revealed" and _choice(1, red_correct).get_node("CorrectMark").visible
			and not _choice(1, red_wrong).get_node("CorrectMark").visible and _choice(1, red_correct).get_node("ChoiceGraphic").visible,
			"only the true answer picture receives a visible check mark on reveal")
	_step(30)
	_check(blue.feedback_state() == &"perfect" and blue.feedback_rewards() == Vector3i(2, 1, 10)
			and red.feedback_rewards() == Vector3i.ZERO and _model.crystals == [6, 4],
			"the picture-based reward reports genuine deposit values and no failed-ore gain")
	await _snapshot("deposit-and-correct-reveal", resolution)


func _check_collection_route(panel: Quiz, phase: StringName, origin: String, destination: String) -> void:
	var plate := panel.get_node("CollectionCue/Plate") as Control
	var progress := plate.get_node("CollectionProgress") as TextureProgressBar
	_check(panel.collection_state() == phase and progress.is_visible_in_tree()
			and is_equal_approx(progress.value, _model.collection_phase_progress(panel.side)),
			"the visible route measures the real collection phase")
	_check(plate.get_node("Origin").texture.resource_path.get_file() == origin
			and plate.get_node("Destination").texture.resource_path.get_file() == destination,
			"the collection emblems show this side's actual task and destination")
	_check(panel.get_global_rect().encloses(plate.get_global_rect())
			and not plate.get_global_rect().intersects(panel.get_node("Choice0").get_global_rect()),
			"the whole activity plate fits beside the answer targets")
	for child: Control in plate.get_children():
		_check(child.mouse_filter == Control.MOUSE_FILTER_IGNORE, "collection presentation cannot capture a touch")


func _test_expression_geometry() -> void:
	var expression := [{"kind":"number","value":10},{"kind":"symbol","value":"−"},{"kind":"symbol","value":"?"},
			{"kind":"symbol","value":"="},{"kind":"number","value":4}]
	var widths: Array[float] = []
	for width in [440.0, 900.0]:
		var box := Rect2(0, 0, width, 94)
		var cells := Quiz.Graphic._row_cells(expression, box, 0)
		var group := cells.front() as Rect2
		for cell in cells:
			group = group.merge(cell)
		_check(absf(group.get_center().x - box.get_center().x) < 0.1 and group.size.x < 370.0,
				"an arithmetic expression centers as a compact measured group")
		_check(cells[2].size.x >= 72, "an inline unknown has a prominent square")
		widths.append(group.size.x)
	_check(absf(widths[0] - widths[1]) < 4.0, "single-player width does not disperse the symbols")
	var frames := Quiz.Graphic._tree_frames(Rect2(0,0,440,118))
	_check(frames[0].size == frames[1].size and frames[1].size == frames[2].size
			and frames[0].size.x == frames[0].size.y and frames[0].size.x >= 48.0,
			"all tree positions share the same square tile")
	_check(is_equal_approx(frames[0].get_center().x, (frames[1].get_center().x + frames[2].get_center().x) * 0.5)
			and frames[1].position.y == frames[2].position.y and frames[1].position.y - frames[0].end.y >= 14.0,
			"tree connectors have equal mirrored spans and clear space")


func _test_math_only_fallback() -> void:
	var panel := Quiz.new()
	panel.size = Quiz.DESIGN_SIZE
	root.add_child(panel)
	var former_format := {"token": 1, "visual": "2 + ? = 5", "speech": "读题内容", "answers": [81, 84, 87]}
	panel.present(former_format, false)
	var graphic := panel.get_node("QuestionGraphic") as Quiz.Graphic
	_check(not panel.get_node("Visual").visible and graphic.visible and Quiz.Graphic._is_blank(graphic._document.tokens[2]),
			"legacy arithmetic uses the same boxed question renderer as the generated questions")
	for alternate in ["2+□=5", "2+▢=5", "2+?=5"]:
		former_format.visual = alternate
		panel.present(former_format, false)
		_check(not panel.get_node("Visual").visible and graphic.visible and Quiz.Graphic._is_blank(graphic._document.tokens[2]),
				"compact legacy arithmetic and former square markers have a boxed missing position")
	former_format.visual = "9 − 4 ? 5"
	panel.present(former_format, false)
	_check(not graphic.visible and panel.get_node("Visual").text.is_empty(), "a retired comparison cannot display through the legacy prompt")
	former_format.visual = "朗读 2 + ? = 5"
	panel.present(former_format, false)
	_check(panel.get_node("Visual").text.is_empty(), "unsupported textual fallback never renders a Chinese prompt")
	for index in 3:
		_check(panel.get_node("Choice%d" % index).text.is_empty(), "missing choice art does not expose an internal answer ID")
	panel.queue_free()


func _choice(side: int, index: int) -> Button:
	return _battle.panels[side].get_node("Choice%d" % index)


func _center(button: Button) -> Vector2:
	return button.get_global_transform_with_canvas() * (button.size * 0.5)


func _step(ticks: int) -> void:
	for tick in ticks:
		_battle._physics_process(DT)


func _snapshot(tag: String, resolution: Vector2i) -> void:
	if _capture_path.is_empty():
		return
	for frame in 2:
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image.get_size() == resolution and image.save_png(_capture_path.path_join("%s-%dx%d.png" % [tag, resolution.x, resolution.y])) == OK,
			"native screenshot for " + tag)
