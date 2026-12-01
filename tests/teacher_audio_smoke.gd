extends "res://tests/smoke.gd"

const Settings := preload("res://scripts/settings/game_settings.gd")
const TEACHER := "res://scenes/ui/teacher_settings.tscn"


func _run() -> void:
	var file := FileAccess.create_temp(FileAccess.READ_WRITE)
	var path := file.get_path_absolute()
	var legacy := ConfigFile.new()
	legacy.set_value("teacher", "math_level", 2)
	legacy.set_value("teacher", "ai_level", 0)
	legacy.save(path)
	var settings := root.get_node("GameSettings") as Settings
	settings.load_settings(path)
	_test_legacy_audio(settings, path)
	var defaults := settings.default_audio_preferences()
	_check(defaults.volumes == {&"Master": 0.80, &"BGM": 0.35, &"Combat": 0.30, &"UI": 0.65, &"Voice": 0.70},
		"initial gains match the five requested levels")
	change_scene_to_file(TEACHER)
	if not await _expect_scene(TEACHER):
		_finish()
		return
	for resolution in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = resolution
		await process_frame
		_click_button("%AudioSettings")
		await process_frame
		_check_layout()
		for bus: StringName in defaults.volumes:
			_check(is_equal_approx(_slider(bus).value, 100.0 * defaults.volumes[bus]) and not _mute(bus).button_pressed,
				"the %s control shows its default gain and mute state" % bus)
			_check(_bus_matches(bus, defaults.volumes[bus], false), "the %s defaults reached the audio bus" % bus)
		await _capture_settings(resolution)
		var slider := _slider(&"Combat")
		var target := slider.get_global_transform_with_canvas() * Vector2(slider.size.x * 0.57, slider.size.y * 0.5)
		_mouse_button(target, true)
		_mouse_button(target, false)
		_check(slider.value >= 53.0 and slider.value <= 61.0 and _bus_matches(&"Combat", slider.value / 100.0, false),
			"clicking the visible combat slider immediately previews the actual bus gain")
		var mute := _mute(&"Combat")
		var center := mute.get_global_transform_with_canvas() * (mute.size * 0.5)
		_mouse_button(center, true)
		_mouse_button(center, false)
		_check(mute.button_pressed and mute.text == "已静音" and _bus_matches(&"Combat", slider.value / 100.0, true),
			"switching mute shows the selected state and preserves the adjusted gain")
		_check(settings.audio_preferences() == defaults, "dialog changes are still a draft")
		_click_button("%Save")
		_check(current_scene.scene_file_path == TEACHER and _dialog().visible,
			"the audio dialog blocks controls behind it")
		_key(KEY_ESCAPE)
		_check(not _dialog().visible and _bus_matches(&"Combat", 0.30, false),
			"Escape closes the dialog and restores the previous mix")
		_check(current_scene.get_node("%AudioSettings").has_focus(), "closing restores focus to the audio settings button")

	_click_button("%AudioSettings")
	_slider(&"Master").value = 54
	_mute(&"Voice").button_pressed = true
	_click_button("%AudioDone")
	_check(_bus_matches(&"Master", 0.54, false) and _bus_matches(&"Voice", 0.70, true),
		"completing the audio dialog keeps the preview in the teacher draft")
	_click_button("%Cancel")
	await _expect_scene(MODE_SELECT)
	_check(_bus_matches(&"Master", 0.80, false) and _bus_matches(&"Voice", 0.70, false),
		"canceling the teacher page restores the saved mix")

	change_scene_to_file(TEACHER)
	await _expect_scene(TEACHER)
	_click_button("%AudioSettings")
	_slider(&"Master").value = 54
	_slider(&"BGM").value = 0
	_slider(&"Combat").value = 41
	_slider(&"UI").value = 77
	_slider(&"Voice").value = 73
	_mute(&"BGM").button_pressed = true
	_mute(&"Voice").button_pressed = true
	_click_button("%AudioDone")
	current_scene._save(path)
	await _expect_scene(MODE_SELECT)
	var restored := Settings.new()
	restored.load_settings(path)
	var expected := {"volumes": {&"Master": 0.54, &"BGM": 0.0, &"Combat": 0.41, &"UI": 0.77, &"Voice": 0.73},
		"mutes": {&"Master": false, &"BGM": true, &"Combat": false, &"UI": false, &"Voice": true}}
	_check(restored.audio_preferences() == expected, "a new settings instance reloads all five levels and individual mutes")
	_check(restored.math_level == 2 and restored.ai_level == 0, "saving audio keeps the existing teacher profile")
	var preset := Settings.Rules.AssistPreset.PRESCHOOL
	_check(restored.save_profiles(preset, {preset: {"math_level": 0}}, path) == OK, "the other teacher preset can still be saved separately")
	restored.load_settings(path)
	_check(restored.audio_preferences() == expected and restored.math_level == 0,
		"changing an age preset still uses the single global audio mix")
	settings.load_settings(path)
	for bus: StringName in expected.volumes:
		_check(_bus_matches(bus, expected.volumes[bus], expected.mutes[bus]), "reloading applies the recorded %s setting to the mixer" % bus)
	restored.free()
	_finish()


func _test_legacy_audio(settings: Settings, path: String) -> void:
	var original := ConfigFile.new()
	original.load(path)
	_check(settings.audio_preferences() == settings.default_audio_preferences(), "legacy configuration uses the five default audio gains")
	var invalid := ConfigFile.new()
	invalid.parse(original.encode_to_text())
	invalid.set_value("audio", "master_volume", 3.0)
	invalid.set_value("audio", "bgm_volume", -1.0)
	invalid.set_value("audio", "ui_volume", "1")
	invalid.set_value("audio", "combat_volume", NAN)
	invalid.set_value("audio", "voice_muted", "true")
	invalid.save(path)
	settings.load_settings(path)
	var result := settings.audio_preferences()
	_check(result.volumes == {&"Master": 1.0, &"BGM": 0.0, &"Combat": 0.30, &"UI": 0.65, &"Voice": 0.70}
			and result.mutes == settings.default_audio_preferences().mutes,
			"invalid types and nonfinite gains use safe defaults and numeric settings clamp to range")
	original.save(path)
	settings.load_settings(path)


func _capture_settings(resolution: Vector2i) -> void:
	var folder := OS.get_environment("SV_AUDIO_SETTINGS_CAPTURE")
	if folder.is_empty() or DisplayServer.get_name() == "headless":
		return
	for frame in 2:
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var file := "teacher-audio-%dx%d.png" % [resolution.x, resolution.y]
	_check(image.get_size() == resolution and image.save_png(folder.path_join(file)) == OK,
		"native audio settings screenshot saved at the requested resolution")


func _check_layout() -> void:
	var panel := _dialog().get_node("Panel") as Control
	_check(_dialog().is_visible_in_tree() and _slider(&"Master").has_focus(), "opening the dialog focuses the master slider")
	var bounds := panel.get_global_rect()
	_check(_dialog().get_global_rect().encloses(bounds), "audio dialog panel fits in the viewport")
	for bus: StringName in Settings.DEFAULT_AUDIO_VOLUMES:
		var slider := _slider(bus)
		var mute := _mute(bus)
		_check(bounds.encloses(slider.get_global_rect()) and bounds.encloses(mute.get_global_rect()) and
			slider.size.y >= 68 and mute.size.y >= 68 and not slider.get_global_rect().intersects(mute.get_global_rect()),
			"%s controls fit inside the dialog and have separate touch areas" % bus)


func _bus_matches(bus: StringName, gain: float, muted: bool) -> bool:
	var index := AudioServer.get_bus_index(bus)
	return index >= 0 and absf(db_to_linear(AudioServer.get_bus_volume_db(index)) - gain) < 0.001 and AudioServer.is_bus_mute(index) == muted


func _dialog() -> Control:
	return current_scene.get_node("%AudioDialog") as Control


func _slider(bus: StringName) -> HSlider:
	return _dialog().find_child(String(bus) + "Volume", true, false) as HSlider


func _mute(bus: StringName) -> Button:
	return _dialog().find_child(String(bus) + "Mute", true, false) as Button
