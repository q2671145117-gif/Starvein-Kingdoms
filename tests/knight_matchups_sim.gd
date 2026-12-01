extends SceneTree
## Fixed armies isolate combat from the economy. Actual movement, timing, targeting,
## damage, support and deaths still go through the production simulation.
const Sim = preload("res://scripts/combat/simulation.gd")
const K = Sim.Stats.Kind
const DEFAULT_RULES = preload("res://resources/combat/battle_rules.tres")
const TRIALS := 8

var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if "--v3" in OS.get_cmdline_user_args():
		_v3_matchups()
	else:
		_historical_matchups()
	_finish()


func _v3_matchups() -> void:
	var knight := [K.KNIGHT, K.SPEARMAN, K.ARCHER, K.ARCHER]
	var magic := [K.GOLEM, K.MAGE, K.PRIEST]
	var legend := [K.FROST_GIANT, K.SKY_WARRIOR, K.WYVERN]
	var support_opponent := [K.GOLEM, K.FROST_MAGE, K.MAGIC_SWORDSMAN, K.GRIFFIN]
	_duel("symmetric-knights", knight, knight)
	_duel("spear-cavalry", _many(K.SPEARMAN, 4), _many(K.LIGHT_CAVALRY, 3))
	_duel("shield-cavalry", _many(K.KNIGHT, 4), _many(K.LIGHT_CAVALRY, 3))
	_duel("spear-golem", _many(K.SPEARMAN, 5), _many(K.GOLEM, 3))
	_duel("shield-golem", _many(K.KNIGHT, 5), _many(K.GOLEM, 3))
	_duel("crossbow-shield", _many(K.CROSSBOWMAN, 3), _many(K.KNIGHT, 5))
	_duel("archer-shield", _many(K.ARCHER, 5), _many(K.KNIGHT, 5))
	_duel("sword-crossbow", _many(K.SWORDSMAN, 5), _many(K.CROSSBOWMAN, 2))
	_duel("sword-catapult", _many(K.SWORDSMAN, 3), [K.CATAPULT])
	_duel("knight-magic", knight, magic)
	_duel("magic-legend", magic, legend)
	_duel("knight-legend", knight, legend)
	_duel("sword-spellblade", [K.SWORDSMAN], [K.MAGIC_SWORDSMAN])
	_duel("spellblade-templar", [K.MAGIC_SWORDSMAN], [K.TEMPLAR])
	_duel("archer-griffin", _many(K.ARCHER, 4), _many(K.GRIFFIN, 3))
	_duel("spear-griffin", _many(K.SPEARMAN, 4), _many(K.GRIFFIN, 3))
	_duel("priest-support", [K.GOLEM, K.GOLEM, K.PRIEST], support_opponent)
	_duel("priest-control", [K.GOLEM, K.GOLEM, K.GRIFFIN], support_opponent)
	_duel("screened-crossbow", [K.KNIGHT, K.CROSSBOWMAN, K.CROSSBOWMAN], _many(K.KNIGHT, 4))
	_duel("screened-bow", [K.KNIGHT, K.ARCHER, K.ARCHER, K.ARCHER], _many(K.KNIGHT, 4))
	_duel("fire-frost", [K.FIRE_SPIRIT, K.FROST_MAGE], _many(K.MAGIC_SWORDSMAN, 4))
	_duel("mixed-eras", [K.KNIGHT, K.MAGE, K.WYVERN], [K.TEMPLAR, K.ARCHER, K.GOLEM])
	_siege("catapult", [K.CATAPULT], Sim.Rules.Age.KNIGHT)
	_siege("three-swords", _many(K.SWORDSMAN, 3), Sim.Rules.Age.KNIGHT)


func _historical_matchups() -> void:
	# Preserve the earlier roster scenarios and report their actual V3 prices.
	_duel("spear/cavalry", [K.SPEARMAN, K.SPEARMAN, K.SPEARMAN], [K.LIGHT_CAVALRY, K.LIGHT_CAVALRY])
	_duel("shield/cavalry", [K.KNIGHT, K.KNIGHT, K.KNIGHT], [K.LIGHT_CAVALRY, K.LIGHT_CAVALRY])
	_duel("crossbow/shields", [K.CROSSBOWMAN, K.CROSSBOWMAN], [K.KNIGHT, K.KNIGHT, K.KNIGHT])
	_duel("bows/shields", [K.ARCHER, K.ARCHER, K.ARCHER], [K.KNIGHT, K.KNIGHT, K.KNIGHT])
	_duel("shield+crossbows/shields", [K.KNIGHT, K.CROSSBOWMAN, K.CROSSBOWMAN], [K.KNIGHT, K.KNIGHT, K.KNIGHT, K.KNIGHT])
	_duel("shield+bows/shields", [K.KNIGHT, K.ARCHER, K.ARCHER, K.ARCHER], [K.KNIGHT, K.KNIGHT, K.KNIGHT, K.KNIGHT])
	_duel("shield+crossbows/captain", [K.KNIGHT, K.CROSSBOWMAN, K.CROSSBOWMAN], [K.CAPTAIN])
	_duel("catapult/swords", [K.CATAPULT], [K.SWORDSMAN, K.SWORDSMAN, K.SWORDSMAN, K.SWORDSMAN])
	_duel("captain/bows", [K.CAPTAIN], [K.ARCHER, K.ARCHER, K.ARCHER, K.ARCHER])
	_duel("sharpshooter/cavalry", [K.SHARPSHOOTER], [K.LIGHT_CAVALRY, K.LIGHT_CAVALRY, K.SPEARMAN])
	_duel("captain+shield/sharpshooter+spear", [K.CAPTAIN, K.KNIGHT], [K.SHARPSHOOTER, K.SPEARMAN])
	_duel("golem/spear", [K.GOLEM], [K.SPEARMAN])
	_duel("golem/shield", [K.GOLEM], [K.KNIGHT])
	_duel("golem/archer", [K.GOLEM], [K.ARCHER])
	_duel("golem/mage", [K.GOLEM], [K.MAGE])
	_duel("golems/spears", [K.GOLEM, K.GOLEM, K.GOLEM], [K.SPEARMAN, K.SPEARMAN, K.SPEARMAN])
	_duel("golems/mixed", [K.GOLEM, K.GOLEM, K.GOLEM], [K.KNIGHT, K.ARCHER, K.SPEARMAN])
	_duel("golem/cavalry", [K.GOLEM, K.GOLEM, K.GOLEM], [K.LIGHT_CAVALRY, K.LIGHT_CAVALRY])
	_duel("archer+shield/golem+mage", [K.KNIGHT, K.ARCHER], [K.GOLEM, K.MAGE])
	# Earlier cross-era and magic rosters, tested in both deployment orientations.
	_duel("spellblades/shields", [K.MAGIC_SWORDSMAN, K.MAGIC_SWORDSMAN], [K.KNIGHT])
	_duel("griffins/spears", [K.GRIFFIN, K.GRIFFIN], [K.SPEARMAN, K.SPEARMAN, K.SPEARMAN])
	_duel("griffins/crossbows", [K.GRIFFIN, K.GRIFFIN], [K.CROSSBOWMAN, K.CROSSBOWMAN])
	_duel("griffins/bows", [K.GRIFFIN, K.GRIFFIN], [K.ARCHER, K.ARCHER, K.ARCHER])
	_duel("griffins/frost", [K.GRIFFIN, K.GRIFFIN], [K.FROST_MAGE, K.FROST_MAGE, K.FROST_MAGE])
	_duel("griffins/screen+frost", [K.GRIFFIN,K.GRIFFIN,K.GRIFFIN],
		[K.KNIGHT,K.ARCHER,K.SWORDSMAN,K.FROST_MAGE,K.FROST_MAGE])
	_duel("griffins/storm+frost", [K.GRIFFIN,K.GRIFFIN,K.GRIFFIN,K.GRIFFIN], [K.ARCHMAGE,K.FROST_MAGE,K.FROST_MAGE])
	_duel("spellblades/griffin", [K.MAGIC_SWORDSMAN, K.MAGIC_SWORDSMAN, K.MAGIC_SWORDSMAN], [K.GRIFFIN])
	_duel("frost+golems/cavalry", [K.FROST_MAGE, K.GOLEM, K.GOLEM], [K.LIGHT_CAVALRY, K.LIGHT_CAVALRY])
	_duel("fire+frost/spellblades", [K.FIRE_SPIRIT, K.FROST_MAGE], [K.MAGIC_SWORDSMAN, K.MAGIC_SWORDSMAN, K.MAGIC_SWORDSMAN, K.MAGIC_SWORDSMAN, K.MAGIC_SWORDSMAN, K.MAGIC_SWORDSMAN])
	_duel("archmage+golem/queen+golem", [K.ARCHMAGE, K.GOLEM], [K.ELF_QUEEN, K.GOLEM])
	_duel("queen+front/storm+front", [K.ELF_QUEEN,K.GOLEM,K.GOLEM], [K.ARCHMAGE,K.GOLEM,K.GOLEM])
	_siege("sword", [K.SWORDSMAN])
	_siege("normal siege escort", [K.KNIGHT, K.ARCHER, K.CATAPULT])
	_siege("catapult", [K.CATAPULT])


func _many(kind: int, count: int) -> Array:
	var group := []
	group.resize(count)
	group.fill(kind)
	return group


func _check(ok: bool, context: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(context)


func _finish() -> void:
	print("Matchup fixture checks: %d passed, %d failed." % [checks - failures, failures])
	quit(1 if failures else 0)


func _form(a: Array, b: Array, swapped: bool, defense: bool) -> Sim:
	var rules: Sim.Rules = DEFAULT_RULES.duplicate(true)
	rules.castle_defense_enabled = defense
	rules.preparation_seconds = 0.0
	var model := Sim.new(rules)
	model.auto_enabled.assign([false, false])
	var groups := [b, a] if swapped else [a, b]
	for side in 2:
		for kind: int in groups[side]:
			var stats := model.unit_types[kind]
			var position := model._spawn_position(side)
			model.units.append(Sim.Unit.new(model.units.size(), side, kind, stats, position))
		_check(model.population_used(side) <= model.population_limit(side), "Illegal army population")
	return model


func _duel(label: String, a: Array, b: Array, expect_all_rebirths := false) -> Vector3i:
	var result := {"label": label, "wins": 0, "losses": 0, "unresolved": 0,
		"budget": [0, 0], "population": [0, 0], "hp_pct": [0.0, 0.0],
		"healed": [0.0, 0.0], "rebirths": 0, "phoenixes": 0, "mutual": 0, "castle_end": 0, "timeout": 0}
	for trial in TRIALS:
		var side := trial % 2
		var model := _form(a, b, side == Sim.RED, false)
		var ranks := [0, 0]
		var initial_hp := [0.0, 0.0]
		var costs := [0, 0]
		for u in model.units:
			var forward := 1 if u.side == Sim.BLUE else -1
			var gap := 125 if trial & 2 else 235
			var spacing := 48 if trial & 4 else 82
			var rank: int = ranks[u.side]
			u.position = Vector2(960 - forward * (gap + 40 * floori(rank / 3.0)),
				590 + int([0, -1, 1][rank % 3]) * spacing)
			initial_hp[u.side] += u.hp
			costs[u.side] += 0 if u.stats.is_hero() else u.stats.cost
			ranks[u.side] += 1
			result.phoenixes += int(u.kind == K.PHOENIX)
		if trial == 0:
			result.budget = costs
			result.population = [model.population_used(0), model.population_used(1)]
		var reborn := {}
		model.skill_performed.connect(func(unit: Sim.Unit, action: StringName):
			if action == &"rebirth":
				_check(not reborn.has(unit.serial), "Repeated rebirth in " + label)
				reborn[unit.serial] = true)
		model.health_restored.connect(func(unit: Sim.Unit, amount: float):
			result.healed[int(unit.side != side)] += amount / TRIALS)
		var hp := [0.0, 0.0]
		for tick in 240:
			model.step(0.25)
			hp.assign([0.0, 0.0])
			for unit in model.units:
				hp[unit.side] += unit.hp
			if hp.has(0.0) or model.winner >= 0:
				break
		_check(initial_hp[side] > 0 and initial_hp[1 - side] > 0 and model.match_time > 0,
			"Empty field trial in " + label)
		result.rebirths += reborn.size()
		if hp[side] > 0 and hp[1 - side] == 0:
			result.wins += 1
		elif hp[1 - side] > 0 and hp[side] == 0:
			result.losses += 1
		else:
			result.unresolved += 1
			if hp == [0.0, 0.0]:
				result.mutual += 1
			elif model.winner != -1:
				result.castle_end += 1
			else:
				result.timeout += 1
		for index in 2:
			var team := side if index == 0 else 1 - side
			result.hp_pct[index] += hp[team] / initial_hp[team] * 100 / TRIALS
	if expect_all_rebirths:
		_check(result.phoenixes > 0 and result.rebirths == result.phoenixes,
			"Every phoenix in the lethal counter sample must revive once")
	print("FIELD ", JSON.stringify(result))
	return Vector3i(result.wins, result.losses, result.unresolved)


func _siege(label: String, group: Array, castle_age: Sim.Rules.Age = Sim.Rules.Age.KNIGHT, defenders: Array = []) -> void:
	for side in 2:
		var model := _form(group, defenders, side == Sim.RED, true)
		var enemy := 1 - side
		model._gain_experience(enemy, model.rules.experience_for_age(castle_age), &"math")
		var first_hit := -1.0
		while model.match_time < 180 and model.winner < 0 and model.population_used(side) > 0:
			model.step(0.25)
			if first_hit < 0 and model.castle_hp[enemy] < model.rules.castle_health:
				first_hit = model.match_time
		_check(model.rules.castle_health == 300 and model.ages[enemy] == castle_age,
			"Incorrect castle for " + label)
		print("SIEGE ", JSON.stringify({"label": label, "side": side,
			"castle_hp": model.castle_hp[enemy], "first_hit_s": first_hit,
			"end_s": model.match_time, "castle_fell": model.winner == side,
			"guard_damage": model.defense_damage[enemy]}))
