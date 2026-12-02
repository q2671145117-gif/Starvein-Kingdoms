extends SceneTree
## Run from the project root with godot --headless --path . --script res://tests/smoke.gd.

const BattleModel := preload("res://scripts/combat/simulation.gd")

const MAIN_MENU := "res://scenes/ui/main_menu.tscn"
const MODE_SELECT := "res://scenes/ui/mode_select.tscn"
const BATTLEFIELD := "res://scenes/battlefield/test_battlefield.tscn"

var _checks := 0
var _failures := 0
var _pointers: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	create_timer(15.0).timeout.connect(_timeout)
	var router := root.get_node_or_null("InputRouter")
	if not _check(router != null, "InputRouter is present as an autoload"):
		_finish()
		return
	router.connect(&"pointer_pressed", _record_pointer.bind(&"down"))
	router.connect(&"pointer_moved", _record_pointer.bind(&"move"))
	router.connect(&"pointer_released", _record_pointer.bind(&"up"))

	var resolution := Vector2i(
		ProjectSettings.get_setting("display/window/size/viewport_width"),
		ProjectSettings.get_setting("display/window/size/viewport_height")
	)
	_check(resolution == Vector2i(1920, 1080), "base resolution is 1920 x 1080")
	root.size = resolution
	var entry: String = ProjectSettings.get_setting("application/run/main_scene")
	if not _check(change_scene_to_file(entry) == OK, "configured entry scene loads"):
		_finish()
		return
	if not await _expect_scene(MAIN_MENU):
		_finish()
		return

	if not _click_button("%StartButton") or not await _expect_scene(MODE_SELECT):
		_finish()
		return
	_key(KEY_ESCAPE)
	if not await _expect_scene(MAIN_MENU):
		_finish()
		return

	var start := _button("%StartButton")
	if not _check(start != null and start.has_focus(), "main menu gives initial keyboard focus to Start"):
		_finish()
		return
	_key(KEY_ENTER)
	if not await _expect_scene(MODE_SELECT):
		_finish()
		return
	_key(KEY_F3)
	if not await _expect_scene(BATTLEFIELD):
		_finish()
		return
	_check(_pointers.is_empty(), "menu controls consume pointer presses")
	_test_field_input()

	_pointers.clear()
	if not _click_button("%BackButton") or not await _expect_scene(MODE_SELECT):
		_finish()
		return
	_check(_pointers.is_empty(), "battlefield Back consumes the click without a field event")
	_key(KEY_F3)
	if not await _expect_scene(BATTLEFIELD):
		_finish()
		return
	_key(KEY_ESCAPE)
	if not await _expect_scene(MODE_SELECT):
		_finish()
		return
	if _click_button("%BackButton"):
		await _expect_scene(MAIN_MENU)
	_finish()


func _test_field_input() -> void:
	var center := root.get_visible_rect().get_center()
	var offset := root.get_visible_rect().size * 0.04
	_pointers.clear()
	_mouse_button(center, true)
	var motion := InputEventMouseMotion.new()
	motion.position = center + offset
	motion.global_position = motion.position
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion, true)
	_mouse_button(motion.position, false)
	_check(_pointers == [
		[&"down", -1, center], [&"move", -1, motion.position], [&"up", -1, motion.position]
	], "mouse drag reports the full sequence in viewport coordinates")
	var coordinates := current_scene.get_node_or_null("%Coordinates") as Label
	_check(coordinates != null and coordinates.text.contains(str(roundi(motion.position.x)))
		and coordinates.text.contains(str(roundi(motion.position.y))),
		"battlefield displays the final mouse position")

	_pointers.clear()
	_touch(0, center - offset, true)
	_touch(1, center + offset, true)
	_touch(0, center - offset, false)
	var drag := InputEventScreenDrag.new()
	drag.index = 1
	drag.position = center
	root.push_input(drag, true)
	_touch(1, center, false)
	_check(_pointers == [
		[&"down", 0, center - offset], [&"down", 1, center + offset],
		[&"up", 0, center - offset], [&"move", 1, center], [&"up", 1, center]
	], "simultaneous touches keep independent IDs until release")


func _record_pointer(id: int, position: Vector2, kind: StringName) -> void:
	_pointers.append([kind, id, position])


func _button(path: NodePath) -> Button:
	return current_scene.get_node_or_null(path) as Button


func _click_button(path: NodePath) -> bool:
	var button := _button(path)
	if not _check(button != null and button.is_visible_in_tree(), "button is visible: %s" % path):
		return false
	var center := button.get_global_transform_with_canvas() * (button.size * 0.5)
	var motion := InputEventMouseMotion.new()
	motion.position = center
	motion.global_position = center
	root.push_input(motion, true)
	_mouse_button(center, true)
	_mouse_button(center, false)
	return true


func _mouse_button(position: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = position
	event.global_position = position
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	event.pressed = pressed
	root.push_input(event, true)


func _touch(index: int, position: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = position
	event.pressed = pressed
	root.push_input(event, true)


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		root.push_input(event, true)


func _expect_scene(path: String) -> bool:
	# Include the short mode-confirmation cue, regardless of the render frame rate.
	var deadline := Time.get_ticks_msec() + 1500
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if current_scene != null and current_scene.scene_file_path == path:
			await process_frame
			return _check(true, "arrived at %s" % path)
	return _check(false, "expected scene %s" % path)


## Time from a ready unit's attack start to its ordinary damage or healing event.
func _windup_seconds(model: BattleModel, unit: BattleModel.Unit) -> float:
	if not unit.stats.attack_timing:
		return 0.0
	var scale := 1.0 if unit.stats.role == BattleModel.Stats.Role.HEALER else model.rules.attack_interval_scale
	return unit.stats.interval * scale * unit.stats.attack_timing.hit_ratio * unit.effects.frost_interval


func _check(ok: bool, message: String) -> bool:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAIL ", message)
	return ok


func _timeout() -> void:
	_check(false, "smoke test timed out")
	_finish()


func _finish() -> void:
	var audio := root.get_node_or_null("AudioManager")
	if audio:
		await audio.drain()
	print("Smoke: %d passed, %d failed, %d checks" % [_checks - _failures, _failures, _checks])
	quit(1 if _failures else 0)
