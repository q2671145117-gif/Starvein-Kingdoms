extends "res://tests/smoke.gd"
## Uses the five shipped recordings and real mixer playback, including crossings
## of their actual file boundaries. No synthetic stream is used in this suite.


var sound
var capture := AudioEffectCapture.new()
var bgm_bus: int
var capture_slot: int


func _run() -> void:
	create_timer(45.0).timeout.connect(_timeout)
	sound = root.get_node("AudioManager")
	var settings := root.get_node("GameSettings")
	var preferences: Dictionary = settings.default_audio_preferences()
	sound.apply_settings(preferences.volumes, preferences.mutes)
	bgm_bus = AudioServer.get_bus_index(&"BGM")
	capture_slot = AudioServer.get_bus_effect_count(bgm_bus)
	capture.buffer_length = 1.0
	AudioServer.add_bus_effect(bgm_bus, capture)
	var model := BattleModel.new()
	var bridge = load("res://scripts/audio/battle_audio.gd").new()
	change_scene_to_file(MAIN_MENU)
	await scene_changed
	await _check_track(&"menu")
	bridge.bind(model)
	await _check_track(&"knight")
	model._gain_experience(1, model.rules.magic_experience, &"study")
	await _check_track(&"magic")
	var magic := _incoming()
	model._gain_experience(0, model.rules.magic_experience, &"study")
	_check(_incoming() == magic and sound.current_music_cue() == &"magic", "the second kingdom reaching Magic keeps the playing recording")
	model._gain_experience(0, model.rules.legendary_experience, &"study")
	await _check_track(&"legendary")
	model.winner = BattleModel.BLUE
	bridge.update()
	await _check_track(&"victory")
	model.reset()
	bridge.begin_match()
	_check(sound.current_music_cue() == &"knight" and _incoming() != null and _incoming().get_playback_position() < 0.5,
			"a match restart opens the Knight recording from its beginning")
	await _check_heroes(preferences)
	await sound.drain()
	sound.end_match() # The real battle scene makes this call when it leaves the tree.
	_check(_incoming() == null and sound.current_music_cue().is_empty(), "late scene teardown cannot resurrect a drained menu decoder")
	AudioServer.remove_bus_effect(bgm_bus, capture_slot)
	_finish()


func _incoming() -> AudioStreamPlayer:
	return sound._music[sound._music_target] if sound._music_target >= 0 else null


func _check_track(cue: StringName) -> void:
	var incoming := _incoming()
	if not _check(sound.current_music_cue() == cue and incoming != null and incoming.playing, "real playback starts for %s" % cue):
		return
	var track := incoming.stream as AudioStreamOggVorbis
	var loops := cue != &"victory"
	if not _check(track and track.loop == loops and track.get_length() > 5.0, "%s Vorbis file has the configured duration/loop policy" % cue):
		return
	await create_timer(2.15).timeout
	_check(incoming.playing and is_equal_approx(incoming.volume_db, 0.0), "%s has completed its two-second fade" % cue)
	incoming.seek(track.get_length() * 0.4)
	await create_timer(0.17).timeout
	capture.clear_buffer()
	await create_timer(0.22).timeout
	var peak := 0.0
	for frame in capture.get_buffer(capture.get_frames_available()):
		peak = maxf(peak, maxf(absf(frame.x), absf(frame.y)))
	_check(peak > 0.001 and peak < 1.0, "%s decoded non-silent music on the BGM bus" % cue)
	incoming.seek(track.get_length() - 0.12)
	await create_timer(0.46).timeout
	if loops:
		_check(incoming.playing and incoming.get_playback_position() < 1.5, "%s crosses the end and plays the start of the same loop" % cue)
	else:
		_check(not incoming.playing, "the victory cadence finishes once")


func _check_heroes(preferences: Dictionary) -> void:
	var hashes := {}
	for hero_id: StringName in sound.catalog.heroes:
		var path: String = sound.catalog.heroes[hero_id]
		var stream := load(path) as AudioStreamOggVorbis if ResourceLoader.exists(path) else null
		if not _check(stream != null and stream.get_length() >= 1.9 and stream.get_length() <= 4.2, "%s has its own full introduction" % hero_id):
			continue
		hashes[FileAccess.get_sha256(path)] = true
		sound.begin_match()
		_check(sound.play_event(&"hero_summon", 0, hero_id), "%s has a playable hero event" % hero_id)
		var matches: int = 0
		for voice in sound._players:
			if voice.player.playing and voice.player.stream == stream:
				matches += 1
		_check(matches == 1, "%s event starts the correct recording exactly once" % hero_id)
	_check(hashes.size() == 7, "all seven introductions have distinct file content")
	sound.begin_match()
	if not _check(sound.play_event(&"hero_summon", 0, &"captain") and sound.play_event(&"hero_summon", 1, &"star_queen"),
			"two simultaneous legal hero introductions both start"):
		return
	await create_timer(0.16).timeout
	var introductions := 0
	for voice in sound._players:
		if voice.hero_intro and voice.player.playing:
			introductions += 1
			_check(is_equal_approx(voice.player.volume_db, voice.gain_db + linear_to_db(0.5)), "simultaneous introductions share foreground headroom")
	_check(introductions == 2, "both hero recordings remain audible after the duck attack")
	var combat := AudioServer.get_bus_index(&"Combat")
	var bgm_duck := AudioServer.get_bus_effect(bgm_bus, 0) as AudioEffectAmplify
	var combat_duck := AudioServer.get_bus_effect(combat, 0) as AudioEffectAmplify
	_check(is_equal_approx(bgm_duck.volume_db, -7.0) and is_equal_approx(combat_duck.volume_db, -5.0),
			"hero introductions attenuate both backgrounds while leaving UI and Voice independent")
	var requested := preferences.duplicate(true)
	requested.volumes[&"BGM"] = 0.22
	requested.mutes[&"Combat"] = true
	sound.apply_settings(requested.volumes, requested.mutes)
	await create_timer(4.8).timeout
	_check(is_zero_approx(bgm_duck.volume_db) and is_zero_approx(combat_duck.volume_db),
			"natural endings release ducking after the longer hero recording")
	_check(is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(bgm_bus)), 0.22) and AudioServer.is_bus_mute(combat),
			"changes to teacher level/mute during a hero introduction survive recovery")
	sound.apply_settings(preferences.volumes, preferences.mutes)
	sound.play_event(&"hero_summon", 1, &"archmage")
	await create_timer(0.12).timeout
	sound.set_match_paused(true)
	_check(is_zero_approx(bgm_duck.volume_db) and is_zero_approx(combat_duck.volume_db),
			"pausing a live introduction restores both transient gains")
	sound.end_match()
