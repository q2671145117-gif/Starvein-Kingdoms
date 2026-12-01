extends "res://tests/smoke.gd"
## Exercises real Godot scenes and AudioStreamPlayers. A silent WAV is used only
## for deterministic test scheduling and never installed in the production catalog.

const MATCH := "res://scenes/combat/kingdom_battle.tscn"
const DT := 1.0 / 60.0
const K := BattleModel.Stats.Kind
const CATALOG := preload("res://scripts/audio/audio_catalog.gd")

var _audio
var _requests: Array = []
var _starts: Array = []
var _battle: Control
var _model: BattleModel


func _run() -> void:
	create_timer(40.0).timeout.connect(_timeout)
	_audio = root.get_node_or_null("AudioManager")
	if not _check(_audio != null, "the configured AudioManager autoload is present"):
		_finish()
		return
	_audio.event_requested.connect(_record_request)
	_audio.event_started.connect(_record_start)
	var original: CATALOG = _audio.catalog
	_check(original.heroes.size() == 7, "the resource catalog reserves seven independent hero introductions")
	for cue: StringName in [&"menu", &"knight", &"magic", &"legendary", &"victory"]:
		_check(original.music.has(cue), "the catalog reserves the %s melody" % cue)
	if change_scene_to_file(MAIN_MENU) == OK and await _expect_scene(MAIN_MENU):
		_check(_audio.current_music_cue() == &"menu", "the real startup scene selects the menu music slot")
		if _click_button("%StartButton") and await _expect_scene(MODE_SELECT):
			_check(_count(&"button_click") == 1, "one actual menu click queues one click event")
	await _test_mixer(original)
	_audio.install_catalog(original)
	if "--measure-mix" in OS.get_cmdline_user_args():
		await _measure_shipped_mix()
	await _test_dual_match()
	await _test_computer()
	await _test_combat()
	await _test_passive_crystals()
	_audio.end_match()
	# The audio driver clears stopped playbacks on its next mixing cycle.
	await create_timer(0.10).timeout
	_finish()


func _record_request(event: StringName, side: int) -> void:
	_requests.append([event, side])


func _record_start(event: StringName, side: int) -> void:
	_starts.append([event, side])


func _count(event: StringName, side: int = -2, started := false) -> int:
	var log := _starts if started else _requests
	var total := 0
	for entry: Array in log:
		if entry[0] == event and (side == -2 or entry[1] == side):
			total += 1
	return total


func _silence() -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	var data := PackedByteArray()
	data.resize(wav.mix_rate * 4)
	wav.data = data
	return wav


func _active_music_players() -> Array[AudioStreamPlayer]:
	var active: Array[AudioStreamPlayer] = []
	for child in _audio.get_children():
		if child is AudioStreamPlayer and child.bus == &"BGM" and child.stream and (child.playing or child.stream_paused):
			active.append(child)
	return active


func _test_mixer(original: CATALOG) -> void:
	var fixture: CATALOG = original.duplicate(true)
	var stream := _silence()
	fixture.music[&"menu"] = {"stream": stream, "loop": true}
	fixture.music[&"knight"] = {"stream": stream, "loop": true}
	fixture.music[&"magic"] = {"path": "", "loop": true}
	var attack: Dictionary = fixture.events[&"sword_attack"].duplicate()
	attack.stream = stream
	attack.interval = 0.001
	fixture.events[&"sword_attack"] = attack
	var answer: Dictionary = fixture.events[&"answer_correct"].duplicate()
	answer.stream = stream
	fixture.events[&"answer_correct"] = answer
	var missing := attack.duplicate()
	missing.erase("stream")
	missing.path = "res://assets/audio/combat/missing_audio_foundation_test.ogg"
	fixture.events[&"missing_test"] = missing
	for i in 11:
		fixture.events[StringName("mix_test_%d" % i)] = {
			"stream": stream, "bus": &"UI", "priority": 0,
			"interval": 0.0, "gain_db": -10.0, "scope": &"match",
		}
	_audio.install_catalog(fixture)
	_audio.end_match()
	_requests.clear()
	_starts.clear()
	_check(not _audio.play_event(&"sword_attack", 0), "a match-only command is rejected in the menu")
	_check(not _audio.play_event(&"undefined_audio_test"), "an unknown optional event is harmless")
	_audio.play_music(&"menu")
	var menu_players := _active_music_players()
	_check(_audio.current_music_cue() == &"menu" and menu_players.size() == 1
			and menu_players[0].stream.loop_mode == AudioStreamWAV.LOOP_FORWARD,
			"the menu starts a configured looping stream")
	await create_timer(0.12).timeout
	_check(not menu_players.is_empty() and menu_players[0].volume_db > -50.0
			and menu_players[0].volume_db < -3.0, "the menu is audible within the fade, before reaching its steady gain")
	_audio.begin_match()
	_audio.play_music(&"knight")
	_check(_audio.current_music_cue() == &"knight" and _active_music_players().size() == 2,
			"the Knight score and outgoing menu overlap at the start of a crossfade")
	await create_timer(2.18).timeout
	_check(_active_music_players().size() == 1 and _active_music_players()[0].volume_db > -1.0,
			"crossfade finishes with just the new music stream at its normal gain")
	_audio.set_match_paused(true)
	_check(_active_music_players().size() == 1 and _active_music_players()[0].stream_paused,
			"pause freezes the score as well as the battle")
	_audio.set_match_paused(false)
	_check(_active_music_players().size() == 1 and not _active_music_players()[0].stream_paused,
			"resuming continues the same score")
	_audio.play_music(&"magic")
	_check(_audio.current_music_cue() == &"magic", "an optional missing BGM cue is still selected safely")
	await create_timer(2.18).timeout
	_check(_active_music_players().is_empty(), "missing music fades the previous cue to silence cleanly")
	_check(not _audio.play_event(&"missing_test", 0) and _count(&"missing_test", 0) == 1,
			"a missing optional stream queues no audio and does not interrupt the running match")
	# Pressure both sides on one wall-clock tick, then repeat near the combat
	# rate cap. Files cannot affect expected voice counts with this fixed stream.
	for window in 4:
		var before := _count(&"sword_attack", -2, true)
		for swing in 120:
			_audio.play_event(&"sword_attack", swing % 2)
		_check(_count(&"sword_attack", -2, true) - before <= 1,
				"simultaneous sword attacks share one limiter across both sides")
		_check(_audio.active_voice_count(&"Combat") <= 3 and _audio.active_voice_count() <= 10,
				"normal combat stays inside combat and total voice budgets")
		await create_timer(0.10).timeout
	_check(_count(&"sword_attack", -2, true) >= 1, "the stress workload really started combat voices")
	_check(_audio.play_event(&"answer_correct", 0) and _count(&"answer_correct", 0, true) == 1,
			"a foreground reward plays despite pressure from low-priority combat")
	_audio.set_match_paused(true)
	_check(_audio.active_voice_count(&"Combat") == 0 and not _audio.play_event(&"sword_attack", 0),
			"pause removes residual combat and rejects new battle noises")
	_audio.set_match_paused(false)
	_audio.end_match()
	_check(_audio.active_voice_count(&"Combat") == 0 and not _audio.play_event(&"sword_attack", 1),
			"leaving a match clears combat and rejects stale events")
	_audio.begin_match()
	for i in 10:
		_audio.play_event(StringName("mix_test_%d" % i), i % 2)
	_check(_audio.active_voice_count() == 10 and not _audio.play_event(&"mix_test_10", 1),
			"a saturated mixer rejects an equal-priority eleventh effect")
	_check(_audio.play_event(&"answer_correct", 0) and _audio.active_voice_count() == 10,
			"the foreground answer preempts a background voice without raising the maximum")
	_audio.end_match()
	_audio.begin_match()
	seed(21107)
	var expected := randi()
	seed(21107)
	_audio.play_event(&"sword_attack", 0)
	_check(randi() == expected, "combat pitch variation does not consume the simulation random number stream")
	_audio.end_match()


func _measure_shipped_mix() -> void:
	var settings := root.get_node("GameSettings")
	var defaults: Dictionary = settings.default_audio_preferences()
	_audio.apply_settings(defaults.volumes, defaults.mutes)
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 1.0
	var master := AudioServer.get_bus_index(&"Master")
	var slot := AudioServer.get_bus_effect_count(master)
	AudioServer.add_bus_effect(master, capture)
	_audio.begin_match()
	await create_timer(0.10).timeout
	capture.clear_buffer()
	var began := [
		_audio.play_event(&"answer_correct", 0), _audio.play_event(&"answer_correct", 1),
		_audio.play_event(&"hero_summon", 0, &"captain"), _audio.play_event(&"era_advanced", 1),
		_audio.play_event(&"crystals_gained", 0), _audio.play_event(&"ore_delivered", 0),
		_audio.play_event(&"sword_attack", 1), _audio.play_event(&"heavy_impact", 0),
	]
	var peak := 0.0
	var frame_count := 0
	var stereo_square_sum := 0.0
	for window in 10:
		await create_timer(0.08).timeout
		var frames := capture.get_buffer(capture.get_frames_available())
		for frame in frames:
			peak = maxf(peak, maxf(absf(frame.x), absf(frame.y)))
			stereo_square_sum += frame.x * frame.x + frame.y * frame.y
		frame_count += frames.size()
	_audio.end_match()
	AudioServer.remove_bus_effect(master, slot)
	_check(began == [true, false, true, true, true, true, true, false],
			"the shipped tracks play, and overlapping same-answer and combat effects are rate-limited")
	_check(frame_count > 20000 and peak > 0.001 and peak < 1.0,
			"the real assets produced an audible digital mix without hitting full scale")
	print("Audio capture: %d stereo frames, peak %.2f dBFS, RMS %.2f dBFS"
			% [frame_count, linear_to_db(peak), linear_to_db(sqrt(stereo_square_sum / maxf(frame_count * 2.0, 1.0)))])


func _open_match(solo: bool) -> bool:
	var settings := root.get_node("GameSettings")
	settings.solo = solo
	settings.voice_enabled = false
	settings.ai_level = 2
	settings.battle_rules.assist_preset = BattleModel.Rules.AssistPreset.STANDARD
	settings.battle_rules.standard_auto_default = false
	settings.battle_rules.guide_enabled = false
	settings.battle_rules.castle_defense_enabled = false
	settings.battle_rules.evolution_enabled = true
	settings.battle_rules.collection_seconds = 5.0
	settings.battle_rules.first_error_lock_seconds = 1.0
	settings.preparation_seconds = 30.0
	if not _check(change_scene_to_file(MATCH) == OK, "the configured match scene loads"):
		return false
	if not await _expect_scene(MATCH):
		return false
	_battle = current_scene
	_battle.set_physics_process(false)
	_battle._restart()
	_model = _battle.model
	_requests.clear()
	_starts.clear()
	return true


func _step(ticks: int) -> void:
	for tick in ticks:
		_battle._physics_process(DT)


func _answer_center(side: int, answer: int) -> Vector2:
	var index: int = _model.active_questions[side].answers.find(answer)
	var button := _battle.panels[side].get_node("Choice%d" % index) as Button
	return button.get_global_transform_with_canvas() * (button.size * 0.5)


func _tap_answer(side: int, token: int, answer: int) -> void:
	var center := _answer_center(side, answer)
	_touch(token, center, true)
	_touch(token, center, false)


func _test_dual_match() -> void:
	root.size = Vector2i(1280, 720)
	if not await _open_match(false):
		return
	_check(_audio.current_music_cue() == &"knight", "real two-player battles enter the Knight-era BGM slot")
	var blue := BattleModel.BLUE
	var red := BattleModel.RED
	_battle._summon(red, K.SWORDSMAN)
	_battle._summon(red, K.SWORDSMAN)
	_check(_count(&"unit_summon", red) == 1, "one real deployment, including an ignored cooldown tap, queues a single ordinary summon")
	_step(301)
	if not _check(not _model.active_questions[blue].is_empty() and not _model.active_questions[red].is_empty(),
			"both real miners produce an ore question"):
		return
	_check(_count(&"mine_strike", blue) > 0 and _count(&"mine_strike", red) > 0,
			"both real mining phases produce strike events")
	_check(_count(&"ore_mined", blue) == 1 and _count(&"ore_mined", red) == 1, "each ready ore sounds exactly once")
	_model.crystals[blue] = 8
	_model.hero_progress[blue] = 5
	_model.experience[red] = 65
	var q_blue := _model.active_questions[blue].duplicate()
	var q_red := _model.active_questions[red].duplicate()
	var wrong: int = q_red.answers[(q_red.answers.find(q_red.correct) + 1) % 3]
	var blue_position := _answer_center(blue, q_blue.correct)
	var red_position := _answer_center(red, wrong)
	_touch(4, blue_position, true)
	_touch(7, red_position, true)
	_touch(7, red_position, false)
	_touch(4, blue_position, false)
	_touch(4, blue_position, false)
	_check(_count(&"answer_correct", blue) == 1 and _count(&"answer_error", red) == 1,
			"two simultaneous player touches play one distinct accepted answer per side")
	_check(_count(&"ore_delivered") == 0 and _count(&"crystals_gained") == 0,
			"answering queues feedback but neither crystal nor delivery before castle arrival")
	_battle._toggle_pause()
	_step(200)
	_check(_count(&"ore_delivered") == 0 and not _audio.play_event(&"sword_attack", blue),
			"real battle pause freezes collection acoustics as well as combat")
	_battle._toggle_pause()
	_step(61)
	_tap_answer(red, 7, q_red.correct)
	_check(_count(&"answer_corrected", red) == 1 and _count(&"answer_correct", red) == 0,
			"correction has its own single event, independent of first-attempt success")
	_step(91)
	_check(_count(&"ore_delivered", blue) == 1 and _count(&"ore_delivered", red) == 1,
			"each miner returns and sounds exactly one actual delivery")
	_check(_count(&"crystals_gained", blue) == 1 and _count(&"crystals_gained", red) == 1 and _model.crystals == [10, 3],
			"post-delivery audio follows actual crystal deposits on independent sides")
	_check(_count(&"crystals_full", blue) == 1 and _count(&"hero_ready", blue) == 1,
			"crossing both fill thresholds sounds exactly once")
	_check(_count(&"era_advanced", red) == 1 and _model.experience[red] == 70
			and _audio.current_music_cue() == &"magic", "real correction advances the era and selects its new music")
	_battle._summon(blue, K.CAPTAIN)
	_battle._summon(blue, K.CAPTAIN)
	_check(_count(&"hero_summon", blue) == 1 and _count(&"unit_summon", blue) == 0,
			"hero arrival never layers the generic deployment sound or repeats after a duplicate tap")
	_step(300)
	if not _check(not _model.active_questions[red].is_empty(), "the corrected red ore was followed by a new real question"):
		return
	var next := _model.active_questions[red]
	wrong = next.answers[(next.answers.find(next.correct) + 1) % 3]
	_tap_answer(red, 7, wrong)
	_step(61)
	_tap_answer(red, 7, wrong)
	_battle._answer(red, next.token, next.correct, next.ore_id)
	_check(_count(&"answer_error", red) == 3 and _count(&"ore_delivered", red) == 1,
			"two errors yield two gentle cues and stale third input adds no playback or delivery")
	_battle._restart()
	_check(_audio.current_music_cue() == &"knight" and _audio.active_voice_count(&"Combat") == 0
			and _model.crystals == [4, 4], "restart clears active battle audio and resets the music cue and economy normally")
	_battle._back()
	if await _expect_scene(MODE_SELECT):
		_check(_audio.current_music_cue() == &"menu" and not _audio.play_event(&"sword_attack", blue),
				"returning via the real Back control revokes match voices and restores menu music")


func _test_computer() -> void:
	if not await _open_match(true):
		return
	_step(810)
	_check(not _model.is_human(BattleModel.RED) and not _battle.panels[1].is_visible_in_tree(),
			"computer competition uses the hidden red question interface")
	_check(_count(&"ore_mined", 1) == 1 and _count(&"answer_correct", 1) == 1
			and _count(&"ore_delivered", 1) == 1 and _count(&"crystals_gained", 1) == 1,
			"AI study and delivery use the same once-only event path")
	_check(_count(&"unit_summon", 1) >= 1 and _model.experience[1] >= 10,
			"AI economy and its ordinary recruitment continue in a real match")


func _add_fighter(side: int, kind: int, position: Vector2) -> void:
	var stats := _model.unit_types[kind]
	_model.units.append(BattleModel.Unit.new(_model.units.size() + 100, side, kind, stats, position))


func _test_combat() -> void:
	if not await _open_match(false):
		return
	_model.preparation_left = 0.0
	_add_fighter(0, K.SWORDSMAN, Vector2(875, 580))
	_add_fighter(0, K.SPEARMAN, Vector2(885, 630))
	_add_fighter(0, K.ARCHER, Vector2(725, 575))
	_add_fighter(0, K.CATAPULT, Vector2(730, 650))
	_add_fighter(0, K.MAGE, Vector2(775, 610))
	_add_fighter(0, K.GOLEM, Vector2(886, 595))
	for i in 24:
		_add_fighter(0, K.SWORDSMAN, Vector2(862 - 17 * floori(i / 6.0), 536 + 23 * (i % 6)))
	for i in 30:
		_add_fighter(1, K.SWORDSMAN, Vector2(926 + 17 * floori(i / 6.0), 536 + 23 * (i % 6)))
	_check(_model.units.size() == 60, "the stress fixture starts 60 simultaneously fighting units")
	var peak_combat := 0
	var peak_total := 0
	for tick in 180:
		_step(1)
		peak_combat = maxi(peak_combat, _audio.active_voice_count(&"Combat"))
		peak_total = maxi(peak_total, _audio.active_voice_count())
	_check(_count(&"sword_attack") > 0 and _count(&"spear_attack") > 0 and _count(&"bow_shot") > 0,
			"normal model combat distinguishes sword swings, spear attacks and bow releases")
	_check(_count(&"heavy_impact") > 0 and _count(&"siege_fire") > 0
			and _count(&"magic_charge") > 0 and _count(&"magic_hit") > 0,
			"normal model combat dispatches heavy impacts, siege, magic cast and magic impact")
	_check(peak_combat <= 3 and peak_total <= 10,
			"the large encounter never needs to exceed the voice budgets")
	print("Audio workload: %d requests in the 60-unit fixture, peak Combat=%d, peak all effects=%d"
			% [_requests.size(), peak_combat, peak_total])
	_battle._restart()
	_requests.clear()
	_model.preparation_left = 0.0
	_model.castle_hp[1] = 38
	_add_fighter(0, K.SWORDSMAN, Vector2(1667, 591))
	_step(400)
	_check(_model.winner == 0, "the last blow destroys the red castle through normal combat")
	_check(_count(&"castle_hit", 1) > 0 and _count(&"castle_danger", 1) == 1,
			"the dangerous siege produces hits and a non-repeating castle warning")
	_check(_count(&"castle_destroyed", 1) == 1 and _count(&"victory", 0) == 1
			and _audio.current_music_cue() == &"victory", "castle destruction and the result are requested once")
	_step(120)
	_check(_count(&"castle_destroyed", 1) == 1 and _count(&"victory", 0) == 1,
			"keeping the results screen open does not repeat terminal audio")


func _test_passive_crystals() -> void:
	if not await _open_match(false):
		return
	_model.preparation_left = 0.0
	_model.crystals.assign([9, 10])
	_step(601)
	_check(_model.crystals == [10, 10] and _count(&"crystals_gained", 0) == 1
			and _count(&"crystals_full", 0) == 1, "passive restoration emits the actual gain and the one newly filled slot")
	_check(_count(&"crystals_gained", 1) == 0 and _count(&"crystals_full", 1) == 0,
			"the already full castle produces no phantom resource sound")
