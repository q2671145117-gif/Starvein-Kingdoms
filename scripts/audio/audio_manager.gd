extends Node

signal event_requested(event: StringName, side: int)
signal event_started(event: StringName, side: int)

const Catalog := preload("res://scripts/audio/audio_catalog.gd")
const DEFAULT_CATALOG := preload("res://resources/audio/audio_catalog.tres")
const QuestionPanel := preload("res://scripts/math/question_panel.gd")
const RecruitSlot := preload("res://scripts/ui/recruit_slot.gd")
const BUS_NAMES: Array[StringName] = [&"Master", &"BGM", &"Combat", &"UI", &"Voice"]
const VOICE_LIMIT := 10
const COMBAT_LIMIT := 3
const COMBAT_INTERVAL := 0.085
const MUSIC_FADE := 2.0
const DUCK_ATTACK := 0.08
const DUCK_RELEASE := 0.45
const HERO_DUCK_DB := {&"BGM": -7.0, &"Combat": -5.0}
const MIXER_DRAIN := 0.24
const SILENCE_DB := -80.0

class EffectVoice:
	var player := AudioStreamPlayer.new()
	var priority := 0
	var scope: StringName
	var hero_intro := false
	var gain_db := 0.0

var catalog: Catalog
var _players: Array[EffectVoice] = []
var _effects: Dictionary = {}
var _hero_streams: Dictionary = {}
var _tracks: Dictionary = {}
var _last_played: Dictionary = {}
var _last_combat := -INF
var _pitch_random := RandomNumberGenerator.new()
var _duck_effects: Dictionary[StringName, AudioEffectAmplify] = {}
var _duck_weight := 0.0
var _in_match := false
var _match_paused := false
var _match_finished := false
var _music: Array[AudioStreamPlayer] = []
var _music_target := -1
var _music_cue: StringName
var _music_fade: Tween
var _speech_started := false
var _quitting := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	for bus: StringName in HERO_DUCK_DB:
		var index := AudioServer.get_bus_index(bus)
		if index >= 0 and AudioServer.get_bus_effect_count(index) > 0:
			var effect := AudioServer.get_bus_effect(index, 0) as AudioEffectAmplify
			if effect:
				_duck_effects[bus] = effect
	_pitch_random.randomize()
	for index in VOICE_LIMIT:
		var voice := EffectVoice.new()
		add_child(voice.player)
		_players.append(voice)
	for index in 2:
		var player := AudioStreamPlayer.new()
		player.bus = &"BGM"
		add_child(player)
		_music.append(player)
	install_catalog(DEFAULT_CATALOG)
	get_tree().node_added.connect(_watch_button)
	get_tree().scene_changed.connect(_on_scene_changed)
	get_tree().set_auto_accept_quit(false)
	get_tree().root.close_requested.connect(request_quit)


func _exit_tree() -> void:
	stop_all()


func request_quit() -> void:
	if _quitting:
		return
	_quitting = true
	get_tree().paused = true
	await drain()
	get_tree().quit()


func drain() -> void:
	stop_all()
	# Allow two mix buffers to release decoder references on exit.
	await get_tree().create_timer(MIXER_DRAIN, true, false, true).timeout


func stop_all() -> void:
	_in_match = false
	_match_finished = false
	stop_voice()
	_stop_effects(false)
	_stop_music()


func install_catalog(replacement: Catalog) -> void:
	_stop_effects(false)
	_stop_music()
	catalog = replacement
	_effects.clear()
	_hero_streams.clear()
	_tracks.clear()
	_reset_limits()
	for key: StringName in catalog.events:
		var entry: Dictionary = catalog.events[key]
		_effects[key] = _stream(entry)
	for key: StringName in catalog.heroes:
		_hero_streams[key] = _stream({"path": catalog.heroes[key]})
	for cue: StringName in catalog.music:
		var entry: Dictionary = catalog.music[cue]
		var stream := _stream(entry)
		if stream:
			_tracks[cue] = _set_loop(stream, entry.get("loop", true))


func apply_settings(volumes: Dictionary, mutes: Dictionary) -> void:
	for bus in BUS_NAMES:
		var index := AudioServer.get_bus_index(bus)
		if index == -1:
			continue
		if volumes.has(bus):
			var gain := clampf(float(volumes[bus]), 0.0, 1.0)
			AudioServer.set_bus_volume_db(index, linear_to_db(gain) if gain > 0.0 else SILENCE_DB)
		if mutes.has(bus):
			AudioServer.set_bus_mute(index, bool(mutes[bus]))
	if _speech_gain() == 0:
		stop_voice()


func begin_match() -> void:
	if _in_match:
		_stop_music()
	_stop_effects(true)
	stop_voice()
	_reset_limits()
	_in_match = true
	_match_finished = false
	_unpause_music()
	play_music(&"knight")


func set_match_paused(paused: bool) -> void:
	if not _in_match or _match_finished or paused == _match_paused:
		return
	if not paused:
		_unpause_music()
		return
	_match_paused = true
	_stop_effects(true)
	stop_voice()
	for player in _music:
		player.stream_paused = true
	if _music_fade and _music_fade.is_valid():
		_music_fade.pause()


func finish_match(winner: int) -> void:
	if not _in_match or _match_finished:
		return
	_stop_effects(true)
	stop_voice()
	_match_finished = true
	_unpause_music()
	if winner in [0, 1]:
		play_music(&"victory")
		play_event(&"victory", winner)
	else:
		play_music(&"")


func end_match() -> void:
	# A scene leaving the tree after shutdown must not restart the menu score.
	if not _in_match:
		return
	_stop_effects(true)
	stop_voice()
	_reset_limits()
	_in_match = false
	_match_finished = false
	_unpause_music()
	play_music(&"menu")


func play_event(event: StringName, side: int = -1, hero_id: StringName = &"") -> bool:
	if _quitting or not catalog.events.has(event):
		return false
	var entry: Dictionary = catalog.events[event]
	var scope: StringName = entry.get("scope", &"match")
	if scope == &"match" and (not _in_match or _match_paused or _match_finished):
		return false
	if scope == &"result" and not _match_finished:
		return false
	event_requested.emit(event, side)
	var stream: AudioStream = _hero_streams.get(hero_id) if event == &"hero_summon" else null
	if stream == null:
		stream = _effects.get(event)
	if stream == null:
		return false
	var bus: StringName = entry["bus"]
	if _bus_silent(&"Master") or _bus_silent(bus):
		return false
	var priority: int = entry["priority"]
	var group: StringName = entry.get("group", event)
	if event == &"hero_summon":
		group = StringName("hero_%s_%d" % [hero_id, side])
	var now := Time.get_ticks_msec() * 0.001
	if now - float(_last_played.get(group, -INF)) < float(entry["interval"]):
		return false
	if bus == &"Combat" and priority < 2 and now - _last_combat < COMBAT_INTERVAL:
		return false
	var voice := _free_voice(bus, priority)
	if voice == null:
		return false
	var player := voice.player
	player.stop()
	player.stream = stream
	player.bus = bus
	voice.gain_db = entry["gain_db"]
	player.volume_db = voice.gain_db
	voice.hero_intro = event == &"hero_summon"
	var variation := float(entry.get("pitch", 0.0))
	player.pitch_scale = 1.0 + _pitch_random.randf_range(-variation, variation) if variation > 0.0 else 1.0
	voice.priority = priority
	voice.scope = scope
	player.play()
	if voice.hero_intro:
		_balance_hero_voices()
		set_process(true)
	_last_played[group] = now
	if bus == &"Combat" and priority < 2:
		_last_combat = now
	event_started.emit(event, side)
	return true


## Duck the music/foley mix after the teacher's independent gain controls.
## Follow the real players so overlapping arrivals, pauses and retries cannot
## leave an attenuated bus behind or restore a bus that a teacher has muted.
func _process(delta: float) -> void:
	var active := _balance_hero_voices()
	var target := 1.0 if active > 0 else 0.0
	var ramp := DUCK_ATTACK if active > 0 else DUCK_RELEASE
	_set_duck_weight(move_toward(_duck_weight, target, delta / ramp))
	if active == 0 and _duck_weight == 0.0:
		set_process(false)


func _balance_hero_voices() -> int:
	var count := 0
	for voice in _players:
		if voice.hero_intro:
			voice.hero_intro = voice.player.playing
			count += int(voice.hero_intro)
	if count > 0:
		var trim := linear_to_db(1.0 / count)
		for voice in _players:
			if voice.hero_intro:
				voice.player.volume_db = voice.gain_db + trim
	return count


func _set_duck_weight(weight: float) -> void:
	_duck_weight = weight
	for bus: StringName in _duck_effects:
		_duck_effects[bus].volume_db = weight * HERO_DUCK_DB[bus]


func active_voice_count(bus: StringName = &"") -> int:
	var count := 0
	for voice in _players:
		if voice.player.playing and (bus.is_empty() or voice.player.bus == bus):
			count += 1
	return count


func current_music_cue() -> StringName:
	return _music_cue


func play_music(cue: StringName) -> void:
	if _quitting or _music_cue == cue:
		return
	_music_cue = cue
	if _music_fade and _music_fade.is_valid():
		_music_fade.kill()
	var stream: AudioStream = _tracks.get(cue)
	_music_target = -1
	if stream:
		# Rapid age changes can arrive mid-fade. Keep the louder bed audible
		# and reverse an outgoing cue in place if it is requested again.
		for index in _music.size():
			var player := _music[index]
			if player.stream == stream and (player.playing or player.stream_paused):
				_music_target = index
				break
		if _music_target == -1:
			_music_target = 0
			for index in _music.size():
				var candidate := _music[index]
				if not candidate.playing and not candidate.stream_paused:
					_music_target = index
					break
				if candidate.volume_db < _music[_music_target].volume_db:
					_music_target = index
			var incoming := _music[_music_target]
			incoming.stop()
			incoming.stream = stream
			incoming.volume_db = SILENCE_DB
			incoming.play()
			incoming.stream_paused = _match_paused
	_music_fade = create_tween().set_parallel()
	for index in _music.size():
		var player := _music[index]
		if not player.playing:
			continue
		var target := 1.0 if index == _music_target else 0.0
		_music_fade.tween_method(_music_gain.bind(player), db_to_linear(player.volume_db), target, MUSIC_FADE)
	_music_fade.chain().tween_callback(_clear_faded_music)
	if _match_paused:
		_music_fade.pause()


## System speech is mixed by the OS, so follow both sliders explicitly.
func speak_question(phrase: String) -> bool:
	var volume := _speech_gain()
	if volume == 0 or not _in_match or _match_paused or _match_finished:
		return true
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		return false
	var voices := DisplayServer.tts_get_voices_for_language("zh")
	if voices.is_empty():
		return false
	DisplayServer.tts_speak(phrase, voices[0], volume, 1.0, 0.92)
	_speech_started = true
	return true


func stop_voice() -> void:
	if _speech_started:
		DisplayServer.tts_stop()
		_speech_started = false


func _bus_silent(bus: StringName) -> bool:
	var index := AudioServer.get_bus_index(bus)
	return index == -1 or AudioServer.is_bus_mute(index) or AudioServer.get_bus_volume_db(index) <= SILENCE_DB


func _speech_gain() -> int:
	var gain := 1.0
	for bus in [&"Master", &"Voice"]:
		var index := AudioServer.get_bus_index(bus)
		if index == -1 or AudioServer.is_bus_mute(index):
			return 0
		gain *= db_to_linear(AudioServer.get_bus_volume_db(index))
	return clampi(roundi(gain * 100.0), 0, 100)


func _free_voice(bus: StringName, priority: int) -> EffectVoice:
	var limit_combat := bus == &"Combat" and active_voice_count(bus) >= COMBAT_LIMIT
	var candidate: EffectVoice
	for voice in _players:
		if not voice.player.playing:
			if not limit_combat:
				return voice
			continue
		if limit_combat and voice.player.bus != bus:
			continue
		if voice.priority < priority and (candidate == null or voice.priority < candidate.priority):
			candidate = voice
	return candidate


func _stop_effects(match_only: bool) -> void:
	set_process(false)
	_set_duck_weight(0.0)
	for voice in _players:
		if match_only and voice.scope == &"global":
			continue
		voice.player.stop()
		voice.player.stream = null
		voice.hero_intro = false


func _stop_music() -> void:
	if _music_fade and _music_fade.is_valid():
		_music_fade.kill()
	for player in _music:
		player.stop()
		player.stream = null
	_music_target = -1
	_music_cue = &""


func _clear_faded_music() -> void:
	for index in _music.size():
		if index != _music_target:
			_music[index].stop()
			_music[index].stream = null


func _music_gain(gain: float, player: AudioStreamPlayer) -> void:
	player.volume_db = linear_to_db(gain) if gain > 0.0001 else SILENCE_DB


func _unpause_music() -> void:
	if not _match_paused:
		return
	_match_paused = false
	for player in _music:
		player.stream_paused = false
	if _music_fade and _music_fade.is_valid():
		_music_fade.play()


func _reset_limits() -> void:
	_last_played.clear()
	_last_combat = -INF


func _stream(entry: Dictionary) -> AudioStream:
	if entry.get("stream") is AudioStream:
		return entry["stream"]
	var path: String = entry.get("path", "")
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	return load(path) as AudioStream


func _set_loop(source: AudioStream, loop: bool) -> AudioStream:
	var track := source.duplicate()
	if track is AudioStreamOggVorbis or track is AudioStreamMP3:
		track.loop = loop
	elif track is AudioStreamWAV:
		track.loop_mode = AudioStreamWAV.LOOP_FORWARD if loop else AudioStreamWAV.LOOP_DISABLED
		if loop and track.loop_end <= track.loop_begin:
			track.loop_end = roundi(track.get_length() * track.mix_rate)
	return track


func _watch_button(node: Node) -> void:
	if not node is BaseButton or node.get_script() == RecruitSlot:
		return
	# Quiz choices and recruits already use the authoritative outcome cue.
	if node.get_parent().get_script() == QuestionPanel and String(node.name).begins_with("Choice"):
		return
	node.pressed.connect(_button_pressed.bind(node))


func _button_pressed(button: BaseButton) -> void:
	if button.is_visible_in_tree() and not button.disabled:
		play_event(&"button_click")


func _on_scene_changed() -> void:
	if not _in_match:
		play_music(&"menu")
