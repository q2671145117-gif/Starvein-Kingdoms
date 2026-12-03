extends "res://tests/smoke.gd"
## Capture or check the production single- and two-player collection rows.
## SV_COLLECTION_LAYOUT_CAPTURE may point to an existing directory on a graphical run.
const MATCH := "res://scenes/combat/kingdom_battle.tscn"
const DT := 1.0 / 60.0
var battle
var capture_dir := OS.get_environment("SV_COLLECTION_LAYOUT_CAPTURE")
var widths: Dictionary = {}
var records: Array[Dictionary] = []


func _run() -> void:
	var settings := root.get_node("GameSettings")
	settings.battle_rules.assist_preset = BattleModel.Rules.AssistPreset.STANDARD
	settings.battle_rules.guide_enabled = false
	settings.preparation_seconds = 30.0
	settings.battle_rules.collection_seconds = 5.0
	for solo in [false, true]:
		settings.solo = solo
		seed(7535)
		change_scene_to_file(MATCH)
		if not await _expect_scene(MATCH):
			continue
		battle = current_scene
		battle.set_physics_process(false)
		battle._restart()
		# Advance the normal controller, including collector and question feedback.
		_step(36)
		await _check_phase(solo, &"outbound")
		_step(84)
		await _check_phase(solo, &"mining")
		_step(180)
		for side in (1 if solo else 2):
			var q: Dictionary = battle.model.active_questions[side]
			var slot: int = q.answers.find(q.correct)
			var btn: Button = battle.panels[side].get_node("Choice%d" % slot)
			var at := btn.get_global_transform_with_canvas() * (btn.size * 0.5)
			_touch(side, at, true)
			_touch(side, at, false)
		_step(35)
		await _check_phase(solo, &"returning")
	var ratio: float = widths[true] / widths[false]
	_check(ratio >= 1.6 and ratio <= 2.0, "the solo track uses 1.6–2 times the compact track width")
	if not capture_dir.is_empty():
		var report := FileAccess.open(capture_dir.path_join("collection-layout.json"), FileAccess.WRITE)
		report.store_string(JSON.stringify(records, "\t") + "\n")
	_finish()


func _step(ticks: int) -> void:
	for i in ticks:
		battle._physics_process(DT)


func _check_phase(solo: bool, phase: StringName) -> void:
	for side in (1 if solo else 2):
		var panel: Panel = battle.panels[side]
		var cue: Control = panel.get_node("CollectionCue")
		var plate: Control = cue.get_node("Plate")
		var origin: TextureRect = plate.get_node("Origin")
		var destination: TextureRect = plate.get_node("Destination")
		var meter: TextureProgressBar = plate.get_node("CollectionProgress")
		var answer: Button = panel.get_node("Choice0")
		var paper: NinePatchRect = plate.get_node("Enamel")
		var plate_box := plate.get_global_rect()
		var track := meter.get_global_rect()
		widths[solo] = track.size.x
		var mode := "solo" if solo else "duo"
		var key := "%s/%s/side%d" % [mode, phase, side]
		_check(cue.is_visible_in_tree() and panel.collection_state() == phase
				and is_equal_approx(meter.value, battle.model.collection_phase_progress(side)), key + " actual phase and fraction")
		_check(panel.get_global_rect().encloses(plate_box) and plate_box.end.x < answer.get_global_rect().position.x,
				key + " plaque clears answers and adjacent team")
		_check(meter.nine_patch_stretch and paper.get_global_rect().is_equal_approx(plate_box)
				and origin.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				and destination.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED, key + " border and emblem proportions")
		_check(plate_box.encloses(track) and origin.get_global_rect().end.x <= track.position.x
				and track.end.x < destination.get_global_rect().position.x, key + " separated emblems and track")
		for child in plate.get_children():
			_check(child.mouse_filter == Control.MOUSE_FILTER_IGNORE, key + " " + child.name + " passes touches through")
		var question_region := Rect2(panel.global_position, Vector2(answer.global_position.x - panel.global_position.x, panel.size.y))
		if solo:
			_check(plate_box.get_center().is_equal_approx(question_region.get_center()),
					key + " plaque centered in available solo question area")
			_check(is_equal_approx(track.get_center().y, question_region.get_center().y),
					key + " track axis centered with the whole plate")
		else:
			_check(is_equal_approx(track.size.x, 170) and is_equal_approx(plate_box.size.x, 384),
					key + " dual-player width remains compact")
		records.append({"mode": mode, "side": side, "phase": phase, "meter": _coords(track),
				"plate": _coords(plate_box), "origin": _coords(origin.get_global_rect()),
				"destination": _coords(destination.get_global_rect()), "question_area": _coords(question_region),
				"answer0": _coords(answer.get_global_rect()), "model_fraction": meter.value})
	if not capture_dir.is_empty():
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		_check(image.get_size() == Vector2i(1920, 1080) and image.save_webp(capture_dir.path_join(
				"collection-%s-%s.webp" % ["solo" if solo else "duo", phase]), false, .94) == OK, "captured actual " + phase)


func _coords(box: Rect2) -> Array:
	return [box.position.x, box.position.y, box.size.x, box.size.y]
