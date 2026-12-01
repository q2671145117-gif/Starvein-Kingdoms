extends RefCounted
## Translates authoritative battle events into audio cues. The model never waits for a sound.

const Sim := preload("res://scripts/combat/simulation.gd")
const MUSIC_BY_ERA: Array[StringName] = [&"knight", &"magic", &"legendary"]
const MINE_STRIKE_INTERVAL := 0.8
const CASTLE_DANGER_FRACTION := 0.3
# Wind-up can be heard even when contact is subsequently lost. Ranged bow and
# crossbow releases are emitted only when the simulation commits their shot.
const WINDUP_CUES := {
	&"swordsman": &"sword_attack", &"captain": &"sword_attack", &"templar": &"sword_attack",
	&"magic_swordsman": &"sword_attack", &"wuji_sword_immortal": &"sword_attack",
	&"spearman": &"spear_attack", &"light_cavalry": &"spear_attack",
	&"catapult": &"siege_fire", &"star_cannon": &"magic_charge",
}
const CONTACT_CUES := {
	&"swordsman": &"sword_hit", &"captain": &"sword_hit", &"templar": &"sword_hit",
	&"magic_swordsman": &"sword_hit", &"spearman": &"sword_hit", &"light_cavalry": &"sword_hit",
	&"knight": &"heavy_impact", &"golem": &"heavy_impact", &"frost_giant": &"heavy_impact",
	&"thunder_giant": &"heavy_impact", &"griffin": &"heavy_impact", &"wyvern": &"heavy_impact",
	&"archer": &"bow_shot", &"sharpshooter": &"bow_shot", &"crossbowman": &"crossbow_release",
	&"sky_warrior": &"spear_attack", &"catapult": &"siege_impact", &"star_cannon": &"siege_impact",
}


var _model: Sim
var _defense: Sim.Defense
var _castle_health: Array[int] = []
var _next_mine_strike: Array[float] = [-INF, -INF]
var _music_age := -1
var _paused := false
var _finished := false


func bind(model: Sim) -> void:
	_model = model
	model.answer_resolved.connect(_on_answer)
	model.ore_collected.connect(_on_ore_collected)
	model.refinement_finished.connect(_on_refinement_finished)
	model.crystals_credited.connect(_on_crystals_credited)
	model.recruited.connect(_on_recruited)
	model.hero_recruited.connect(_on_hero_recruited)
	model.age_advanced.connect(_on_age_advanced)
	model.attack_started.connect(_on_attack_started)
	model.attack_impact.connect(_on_attack_impact)
	model.skill_performed.connect(_on_skill_performed)
	model.sword_landed.connect(_on_sword_landed)
	begin_match()


func begin_match() -> void:
	if _defense:
		_defense.arrow_fired.disconnect(_on_arrow_fired)
	_defense = _model.defense
	if _defense:
		_defense.arrow_fired.connect(_on_arrow_fired)
	_castle_health.assign(_model.castle_hp)
	_next_mine_strike.fill(-INF)
	_music_age = -1
	_paused = false
	_finished = false
	AudioManager.begin_match()
	_sync_music()


func update() -> void:
	if _finished:
		return
	if _model.winner != -1:
		_finished = true
		AudioManager.finish_match(_model.winner)
		for side in 2:
			if _castle_health[side] > 0 and _model.castle_hp[side] == 0:
				AudioManager.play_event(&"castle_destroyed", side)
		return
	if _model.paused != _paused:
		_paused = _model.paused
		AudioManager.set_match_paused(_paused)
	if _paused:
		return
	for side in 2:
		var hp := _model.castle_hp[side]
		if hp < _castle_health[side]:
			AudioManager.play_event(&"castle_hit", side)
			var danger := _model.rules.castle_health * CASTLE_DANGER_FRACTION
			if hp <= danger and _castle_health[side] > danger:
				AudioManager.play_event(&"castle_danger", side)
		_castle_health[side] = hp
		if _model.collection_phase(side) != Sim.OreCollection.MINING:
			_next_mine_strike[side] = -INF
		elif _model.match_time >= _next_mine_strike[side]:
			_next_mine_strike[side] = _model.match_time + MINE_STRIKE_INTERVAL
			AudioManager.play_event(&"mine_strike", side)


func _on_answer(side: int, result: StringName) -> void:
	match result:
		&"correct": AudioManager.play_event(&"answer_correct", side)
		&"corrected": AudioManager.play_event(&"answer_corrected", side)
		&"wrong", &"missed": AudioManager.play_event(&"answer_error", side)


func _on_ore_collected(side: int, _ore_id: int) -> void:
	AudioManager.play_event(&"ore_mined", side)


func _on_refinement_finished(side: int, ore_id: int, result: StringName, _crystals_added: int) -> void:
	if result not in [&"correct", &"corrected"]:
		return
	AudioManager.play_event(&"ore_delivered", side)
	if _model.refinement_hero_added(side, ore_id) > 0 and _model.hero_progress[side] == Sim.Rules.HERO_PROGRESS_LIMIT:
		AudioManager.play_event(&"hero_ready", side)


func _on_crystals_credited(side: int, _amount: int) -> void:
	AudioManager.play_event(&"crystals_gained", side)
	if _model.crystals[side] == Sim.Rules.CRYSTAL_LIMIT:
		AudioManager.play_event(&"crystals_full", side)


func _on_recruited(side: int) -> void:
	# A successful purchase has just appended its unit. Hero theater has its own cue.
	var unit: Sim.Unit = _model.units.back()
	if not unit.stats.is_hero():
		AudioManager.play_event(&"unit_summon", side)


func _on_hero_recruited(unit: Sim.Unit) -> void:
	AudioManager.play_event(&"hero_summon", unit.side, unit.stats.id)


func _on_age_advanced(side: int, _previous: int, _age: int) -> void:
	AudioManager.play_event(&"era_advanced", side)
	_sync_music()


func _sync_music() -> void:
	# One music bed for the shared screen. The highest era reached controls its cue.
	var age := maxi(_model.ages[0], _model.ages[1])
	if _music_age != age:
		_music_age = age
		AudioManager.play_music(MUSIC_BY_ERA[age])


func _on_attack_started(unit: Sim.Unit, _sequence: int) -> void:
	var stats := unit.stats
	if WINDUP_CUES.has(stats.id):
		AudioManager.play_event(WINDUP_CUES[stats.id], unit.side)
	elif stats.damage_type == Sim.Stats.Damage.MAGIC or stats.role == Sim.Stats.Role.HEALER:
		AudioManager.play_event(&"magic_charge", unit.side)


func _on_attack_impact(unit: Sim.Unit, _sequence: int, did_hit: bool) -> void:
	var stats := unit.stats
	if not did_hit or stats.sword_speed > 0.0:
		return
	if stats.role == Sim.Stats.Role.HEALER:
		AudioManager.play_event(&"magic_cast", unit.side)
		return
	var target: Sim.Unit = unit.attack_target.get_ref() if unit.attack_target else null
	var cue: StringName = CONTACT_CUES.get(stats.id, &"magic_hit")
	# For a shield absorbing a physical contact blow, its thud is the impact.
	# Ranged weapons keep their release sound on the committed shot frame.
	if target and target.kind == Sim.Stats.Kind.KNIGHT and stats.damage_type == Sim.Stats.Damage.PHYSICAL \
			and stats.attack_timing.target_rule == Sim.Stats.AttackTiming.TargetRule.CONTACT:
		AudioManager.play_event(&"shield_block", target.side)
	elif target or cue in [&"bow_shot", &"crossbow_release", &"spear_attack"]:
		AudioManager.play_event(cue, unit.side)
	# The shared castle durability transition supplies the sound of striking stone.


func _on_skill_performed(unit: Sim.Unit, action: StringName) -> void:
	match action:
		&"piercing": AudioManager.play_event(&"bow_shot", unit.side)
		&"royal_judgment": AudioManager.play_event(&"sword_hit", unit.side)
		&"cleave", &"storm", &"breath", &"rebirth": AudioManager.play_event(&"magic_hit", unit.side)
		&"barrier", &"ward", &"blessing", &"sword_array", &"sword_guard":
			AudioManager.play_event(&"magic_cast", unit.side)
		# Chain and charged siege are already represented by their normal hit.


func _on_sword_landed(shot: Sim.SwordFlight.Shot) -> void:
	# A missed or unassigned sword has no landing signal. A gate uses castle_hit.
	if shot.target:
		AudioManager.play_event(&"sword_hit", shot.side)


func _on_arrow_fired(side: int) -> void:
	AudioManager.play_event(&"bow_shot", side)
