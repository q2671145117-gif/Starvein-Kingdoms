extends "res://tests/smoke.gd"

const Card := preload("res://scripts/ui/mode_card.gd")
const BlankCard := preload("res://scenes/ui/mode_card.tscn")
const MATCH := "res://scenes/combat/kingdom_battle.tscn"


func _run() -> void:
	var empty: Card = BlankCard.instantiate()
	root.add_child(empty)
	_check(empty.disabled and not empty._has_point(Vector2(10, 10)), "an unconfigured editor card stays inert")
	empty.free()

	var settings := root.get_node("GameSettings")
	settings.solo = true
	change_scene_to_file(MODE_SELECT)
	await scene_changed
	var solo := current_scene.get_node("%PlayButton") as Card
	var duel := current_scene.get_node("%DuelButton") as Card
	var solo_paint := solo.get_node("Face/Illustration") as TextureRect
	var duel_paint := duel.get_node("Face/Illustration") as TextureRect
	_check(solo.has_focus() and solo.is_selected() and not duel.is_selected(),
		"the initial keyboard target and remembered mode agree")
	_check(is_equal_approx(solo.get_node("SelectionSeal").modulate.a, 1.0)
			and is_zero_approx(duel.get_node("SelectionSeal").modulate.a),
		"only the remembered mode wears its sapphire seal")
	_check(solo_paint.material != duel_paint.material and solo.illustration != duel.illustration,
		"both modes own their art and highlight independently")
	for resolution in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		root.size = resolution
		await process_frame
		for card: Card in [solo, duel]:
			_check(card.size.y > 1.7 * card.size.x and card.size.x >= 300,
				"large portrait-shaped hit area at %s" % resolution)
			_check(card._has_point(card.size * 0.5) and card._has_point(card.size * Vector2(0.5, 0.8)),
				"emblem and caption both belong to the same card at %s" % resolution)
			_check(not card._has_point(Vector2(4, 4)) and not card._has_point(Vector2(card.size.x - 4, 4)),
				"transparent upper corners don't intercept a touch at %s" % resolution)
			for child in card.find_children("*", "Control", true, false):
				_check(child.mouse_filter == Control.MOUSE_FILTER_IGNORE, "decoration ignores input: %s" % child.name)
		_check(not solo.get_global_rect().intersects(duel.get_global_rect()), "the two inputs are disjoint")
	root.size = Vector2i(1920, 1080)
	await process_frame

	_key(KEY_RIGHT)
	await create_timer(0.20).timeout
	_check(duel.has_focus() and solo.is_selected() and not duel.is_selected(),
		"previewing a second choice leaves the committed selection intact")
	_check(is_zero_approx(duel.get_node("SelectionSeal").modulate.a), "focus alone does not show the selection seal")
	_check(is_equal_approx(duel_paint.material.get_shader_parameter("attention"), 1.0)
			and is_zero_approx(duel_paint.material.get_shader_parameter("selected")),
		"focus is visibly distinct from selection")

	var bounds := duel.get_global_rect()
	var center := bounds.get_center()
	_move_to(center)
	_mouse_button(center, true)
	await create_timer(0.11).timeout
	_check(is_equal_approx(duel_paint.material.get_shader_parameter("pressure"), 1.0)
			and duel.get_node("Face").scale.x < 1.0 and duel.get_global_rect() == bounds,
		"press compresses the painted face while preserving stable hit geometry")
	_move_to(Vector2(16, 16), MOUSE_BUTTON_MASK_LEFT)
	_mouse_button(Vector2(16, 16), false)
	await create_timer(0.20).timeout
	_check(is_zero_approx(duel_paint.material.get_shader_parameter("pressure")) and settings.solo
			and current_scene.scene_file_path == MODE_SELECT, "releasing outside cancels the turn")

	# Feed both touches at device level, including the primary touch's mouse emulation.
	_device_touch(0, duel, true)
	_device_touch(1, solo, true)
	await process_frame
	_device_touch(0, duel, false)
	_device_touch(1, solo, false)
	await process_frame
	await process_frame
	_check(not settings.solo and duel.is_selected() and not solo.is_selected(),
		"two fingers can commit only the first accepted mode")
	_check(_click_button("%PlayButton") and not settings.solo,
		"a second release during confirmation cannot replace the accepted mode")
	_key(KEY_ESCAPE)
	await create_timer(0.25).timeout
	_check(current_scene.scene_file_path == MATCH and not settings.solo, "a single tap entered the correct duel")

	if _click_button("%BackButton") and await _expect_scene(MODE_SELECT):
		duel = current_scene.get_node("%DuelButton")
		_check(duel.is_selected() and duel.has_focus(), "returning to the mode page restores the duel choice")
		_key(KEY_LEFT)
		_key(KEY_ENTER)
		await create_timer(0.25).timeout
		_check(current_scene.scene_file_path == MATCH and settings.solo, "one keyboard activation enters solo")
	_finish()


func _move_to(at: Vector2, mask := 0) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	event.button_mask = mask
	root.push_input(event, true)


func _device_touch(index: int, card: Control, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = root.get_final_transform() * card.get_global_rect().get_center()
	event.pressed = down
	Input.parse_input_event(event)
