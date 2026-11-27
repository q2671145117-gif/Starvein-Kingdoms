extends SceneTree
## Mirrored, fixed-roster trials. Run through the actual movement, damage and death model.
const Sim = preload("res://scripts/combat/simulation.gd")
const K = Sim.Stats.Kind

var failures := 0

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# These two-army field experiments isolate the exchange before either side reaches a castle.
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
	# Equal crystal budgets across eras and between magic armies; both deployment orientations.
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
	quit(1 if failures else 0)


func _form(group_a: Array, group_b: Array, swapped: bool, defense: bool) -> Sim:
	var rules := Sim.Rules.new()
	rules.ordinary_summon_experience = 0
	rules.spring_enabled = false
	rules.castle_defense_enabled = defense
	rules.preparation_seconds = 120.0
	var model := Sim.new(rules)
	var groups := [group_b, group_a] if swapped else [group_a, group_b]
	for side in 2:
		var budget := 0
		for kind: int in groups[side]:
			budget += model.unit_types[kind].cost
		model.crystals[side] = budget
		for kind: int in groups[side]:
			var age := model.unit_types[kind].minimum_age
			if model.ages[side] < age:
				model._gain_experience(side, rules.experience_for_age(age) - model.experience[side], &"math")
			model.step(model.cooldown_left(side, kind))
			if not model.summon(side, kind):
				failures += 1
		if model.crystals[side] != 0:
			failures += 1
	model.step(model.preparation_left)
	return model


func _duel(label: String, a: Array, b: Array) -> Vector3i:
	var wins := 0
	var losses := 0
	var percent := [0.0, 0.0]
	# Two approach distances and two widths expose first-strike and alignment sensitivity.
	for i in 8:
		var side := i % 2
		var model := _form(a, b, side == Sim.RED, false)
		var budget := [0, 0]
		for unit in model.units:
			budget[unit.side] += unit.stats.cost
		if budget[0] != budget[1]:
			push_error("Unequal field budget: " + label)
			failures += 1
		var ranks := [0, 0]
		var initial_hp := [0.0, 0.0]
		for u in model.units:
			var forward := 1 if u.side == Sim.BLUE else -1
			var depth := 125 if (i & 2) else 235
			var spacing := 48 if (i & 4) else 82
			var column: int = ranks[u.side]
			u.position = Vector2(960 - forward * (depth + 24 * (column % 2)), 590 + ((column + 1) % 3 - 1) * spacing)
			initial_hp[u.side] += u.hp
			ranks[u.side] += 1
		var hp := [0.0, 0.0]
		for tick in 240:
			model.step(0.25)
			hp.assign([0.0, 0.0])
			for u in model.units:
				hp[u.side] += u.hp
			if hp.has(0.0):
				break
		wins += int(hp[side] > 0 and hp[1 - side] == 0)
		losses += int(hp[1 - side] > 0 and hp[side] == 0)
		percent[0] += hp[side] / initial_hp[side]
		percent[1] += hp[1 - side] / initial_hp[1 - side]
	print("%s W/L/unresolved=%d/%d/%d remaining original HP%% %.1f/%.1f" % [
		label, wins, losses, 8 - wins - losses, percent[0] * 12.5, percent[1] * 12.5])
	return Vector3i(wins, losses, 8 - wins - losses)


func _siege(label: String, group: Array) -> void:
	for side in 2:
		var model := _form(group, [], side == Sim.RED, true)
		var start := model.match_time
		while model.match_time < start + 180 and model.winner < 0 and not model.units.is_empty():
			model.step(0.25)
		print("siege %s side=%d remaining castle=%d winner=%d duration=%.1fs damage by defending archers=%.1f" % [
			label, side, model.castle_hp[1 - side], model.winner, model.match_time - start, model.defense_damage[1 - side]])
