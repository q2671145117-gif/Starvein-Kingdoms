extends "res://tests/smoke.gd"
## Record requests before the mixer's room-wide rate limiter. Every impact
## assertion steps the production simulator through its actual release frame.

const K := BattleModel.Stats.Kind
const DT := 1.0 / 60.0

var model: BattleModel
var router
var audio_manager
var events: Array[Array] = []
var audible: Array[Array] = []


func _run() -> void:
	var rules := BattleModel.Rules.new()
	rules.preparation_seconds = 0
	rules.castle_defense_enabled = false
	rules.reminders_enabled = false
	model = BattleModel.new(rules)
	audio_manager = root.get_node("AudioManager")
	router = load("res://scripts/audio/battle_audio.gd").new()
	router.bind(model)
	audio_manager.event_requested.connect(_on_event)
	audio_manager.event_started.connect(_on_started)
	for side in 2:
		_melee(side, K.SWORDSMAN, &"sword_hit")
		_melee(side, K.KNIGHT, &"shield_block")
		_release(side, K.SPEARMAN, &"spear_attack", &"sword_hit")
		_release(side, K.ARCHER, &"", &"bow_shot")
		_release(side, K.CROSSBOWMAN, &"", &"crossbow_release")
		_release(side, K.CAPTAIN, &"sword_attack", &"sword_hit")
		_release(side, K.SHARPSHOOTER, &"", &"bow_shot")
		_release(side, K.CATAPULT, &"siege_fire", &"siege_impact")
		_release(side, K.STAR_CANNON, &"magic_charge", &"siege_impact")
		_release(side, K.MAGE, &"magic_charge", &"magic_hit")
		_release(side, K.FROST_GIANT, &"", &"heavy_impact")
		_release(side, K.THUNDER_GIANT, &"magic_charge", &"heavy_impact")
		_heal(side)
		_sword_flight(side)
		_castle(side)
		_royal_judgment(side)
		_star_piercing(side)
	_cancelled(K.SWORDSMAN, &"sword_hit")
	_cancelled(K.ARCHER, &"bow_shot")
	_cancelled(K.CROSSBOWMAN, &"crossbow_release")
	_cancelled(K.CATAPULT, &"siege_impact")
	_cancelled(K.MAGE, &"magic_hit")
	_simultaneous_piercing()
	audio_manager.event_requested.disconnect(_on_event)
	audio_manager.event_started.disconnect(_on_started)
	await audio_manager.drain()
	_finish()


func _on_event(cue: StringName, side: int) -> void:
	events.append([cue, side])


func _on_started(cue: StringName, side: int) -> void:
	audible.append([cue, side])


func _reset() -> void:
	model.reset()
	router.begin_match()
	events.clear()
	audible.clear()


func _fighter(side: int, kind: int, x: float) -> BattleModel.Unit:
	var unit := BattleModel.Unit.new(model.units.size() + 1, side, kind, model.unit_types[kind], Vector2(x, 590))
	unit.stats.speed = 0.0
	unit.cooldown = 300
	model.units.append(unit)
	return unit


func _tick() -> void:
	model.step(DT)
	router.update()


func _melee(side: int, defending_kind: int, expected: StringName) -> void:
	_reset()
	var attacker := _fighter(side, K.SWORDSMAN, 900)
	var defender := _fighter(1 - side, defending_kind, 940)
	attacker.cooldown = 0
	var hp := defender.hp
	_tick()
	_check(events.count([&"sword_attack", side]) == 1 and defender.hp == hp,
			"swing begins at wind-up before touching the defender")
	events.clear()
	for frame in 90:
		_tick()
		if attacker.attack_phase != BattleModel.Unit.AttackPhase.WINDUP:
			break
	var sound_side := 1 - side if expected == &"shield_block" else side
	var damage := 6 if defending_kind == K.KNIGHT else 8
	_check(events == [[expected, sound_side]] and hp - defender.hp == damage,
			"a real cut resolves one matching flesh/armoured contact on side %d" % side)


func _release(side: int, kind: int, windup: StringName, release: StringName) -> void:
	_reset()
	var attacker := _fighter(side, kind, 900)
	var defender := _fighter(1 - side, K.SWORDSMAN, 942)
	if kind == K.CAPTAIN:
		attacker.effects.judgment_left = 12.0
	var hp := defender.hp
	attacker.cooldown = 0
	_tick()
	var expected := [] if windup == &"" else [[windup, side]]
	var spent := events.filter(func(event): return event[0] != &"mine_strike")
	_check(spent == expected and defender.hp == hp, "%s wind-up has no early impact" % attacker.stats.id)
	events.clear()
	var sounded_early := false
	for frame in 100:
		_tick()
		if defender.hp < hp:
			break
		sounded_early = sounded_early or events.has([release, side])
	_check(not sounded_early, "%s has no release before impact" % attacker.stats.id)
	_check(defender.hp < hp and events.count([release, side]) == 1,
			"%s emits one committed release on its true damage frame" % attacker.stats.id)


func _cancelled(kind: int, impact: StringName) -> void:
	_reset()
	var attacker := _fighter(0, kind, 900)
	var defender := _fighter(1, K.KNIGHT, 942)
	var before := defender.hp
	attacker.cooldown = 0
	_tick()
	defender.position = Vector2(1300, 590)
	for frame in 105:
		_tick()
	_check(before == defender.hp and not events.has([impact, 0]) and not events.has([&"shield_block", 1]),
			"%s loses its moving target and never sounds an impact" % attacker.stats.id)


func _heal(side: int) -> void:
	_reset()
	var healer := _fighter(side, K.PRIEST, 900)
	var patient := _fighter(side, K.KNIGHT, 950)
	healer.cooldown = 0
	patient.hp = 60
	_tick()
	_check(events.count([&"magic_charge", side]) == 1 and patient.hp == 60, "healer gathers energy before release")
	for frame in 60:
		_tick()
		if patient.hp > 60:
			break
	_check(patient.hp == 68 and events.count([&"magic_cast", side]) == 1 and not events.has([&"magic_hit", side]),
			"actual restoration plays a gentle release without an offensive blast")


func _sword_flight(side: int) -> void:
	_reset()
	var caster := _fighter(side, K.WUJI_SWORD_IMMORTAL, 780)
	var target := _fighter(1 - side, K.KNIGHT, 1015)
	caster.cooldown = 0
	var hp := target.hp
	for frame in 100:
		_tick()
		if not model.sword_flight.shots.is_empty():
			break
	_check(not model.sword_flight.shots.is_empty() and target.hp == hp
			and not events.has([&"sword_hit", side]), "a flying sword is silent at the target while still in flight")
	for frame in 60:
		_tick()
		if target.hp < hp:
			break
	_check(target.hp == hp - 28 and events.count([&"sword_hit", side]) == 1
			and not events.has([&"shield_block", 1 - side]), "one independent sword lands once through physical armour")


func _castle(side: int) -> void:
	_reset()
	var siege := _fighter(side, K.CATAPULT, 1550 if side == 0 else 360)
	siege.cooldown = 0
	for frame in 100:
		_tick()
		if model.castle_hp[1 - side] < 300:
			break
	_check(model.castle_hp[1 - side] == 264 and events.count([&"siege_fire", side]) == 1
			and events.count([&"castle_hit", 1 - side]) == 1 and not events.has([&"siege_impact", side]),
			"one catapult launch and one masonry impact follow the castle HP change")


func _royal_judgment(side: int) -> void:
	_reset()
	_fighter(side, K.CAPTAIN, 930)
	for x in [885, 980, 998]:
		_fighter(1 - side, K.SPEARMAN, x)
	_tick()
	_check(events == [[&"royal_judgment", side]] and audible == events
			and model.units[1].hp == 35 and model.units[2].hp == 35 and model.units[3].hp == 35,
			"one actual royal judgment is heard once across three targets, independent of the basic attack clock")


func _star_piercing(side: int) -> void:
	_reset()
	var shooter := _fighter(side, K.SHARPSHOOTER, 900)
	shooter.skill_left = 2.0 * DT
	var direction := 1.0 if side == 0 else -1.0
	for distance in [45.0, 95.0, 145.0, 195.0]:
		_fighter(1 - side, K.SPEARMAN, 900.0 + distance * direction)
	_tick()
	_check(events.is_empty() and model.units[1].hp == 65, "piercing is silent before the actual skill is ready")
	_tick()
	var victims_after_hit := model.units.slice(1)
	_check(events == [[&"piercing", side]] and audible == events
			and victims_after_hit.all(func(victim): return victim.hp == 33),
			"one actual four-target piercing plays its unique cue and deals damage on the same model step")


func _simultaneous_piercing() -> void:
	_reset()
	var left := _fighter(0, K.SHARPSHOOTER, 900)
	var right := _fighter(1, K.SHARPSHOOTER, 1040)
	left.skill_left = 0.0
	right.skill_left = 0.0
	_tick()
	_check(audible == [[&"piercing", 0], [&"piercing", 1]] and left.hp == 123 and right.hp == 123,
			"both sides can play their real skill on one step without the ordinary shot throttle")
