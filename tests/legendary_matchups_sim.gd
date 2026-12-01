extends "res://tests/knight_matchups_sim.gd"
## A hero costs one special opportunity. Test the same hero without and with
## escorts against the identical enemy; its crystal cost must not proxy for power.
const HEROES := [K.CAPTAIN, K.SHARPSHOOTER, K.ARCHMAGE, K.ELF_QUEEN, K.DRAGON_KING,
	K.STAR_QUEEN, K.WUJI_SWORD_IMMORTAL]


const LINEUPS := {
	"screen+cannon": [K.TEMPLAR,K.TEMPLAR,K.FROST_GIANT,K.FROST_GIANT,K.SKY_WARRIOR,K.STAR_CANNON],
	"storm+anti-air": [K.THUNDER_GIANT,K.THUNDER_GIANT,K.SKY_WARRIOR,K.SKY_WARRIOR,K.FROST_GIANT],
	"wyverns+phoenixes": [K.WYVERN,K.WYVERN,K.WYVERN,K.PHOENIX,K.PHOENIX],
	"dragon+wyverns": [K.DRAGON_KING,K.WYVERN,K.WYVERN],
	"queen+screen": [K.STAR_QUEEN,K.TEMPLAR,K.TEMPLAR,K.FROST_GIANT],
	"knight archers": [K.CROSSBOWMAN,K.CROSSBOWMAN,K.ARCHER,K.ARCHER,K.ARCHER],
	"magic storm": [K.ARCHMAGE,K.FROST_MAGE,K.FROST_MAGE],
}


func _run() -> void:
	if "--benchmark" in OS.get_cmdline_user_args():
		_benchmark()
	elif "--v3" in OS.get_cmdline_user_args():
		_v3_matchups()
	else:
		_historical_matchups()
	_finish()


func _v3_matchups() -> void:
	_duel("sky-wyvern", _many(K.SKY_WARRIOR, 4), _many(K.WYVERN, 3))
	_duel("templar-wyvern", _many(K.TEMPLAR, 6), _many(K.WYVERN, 3))
	_duel("phoenix-sky", _many(K.PHOENIX, 3), _many(K.SKY_WARRIOR, 5), true)
	_duel("thunder-frost", _many(K.THUNDER_GIANT, 2), _many(K.FROST_GIANT, 2))
	var enemy := [K.FROST_GIANT, K.THUNDER_GIANT, K.SKY_WARRIOR, K.ARCHER]
	_duel("escorts-only", [K.SPEARMAN, K.ARCHER], enemy)
	var profiles := Sim.new().unit_types
	for kind: int in HEROES:
		var id := String(profiles[kind].id)
		_duel(id + "-solo", [kind], enemy)
		_duel(id + "-escorted", [K.SPEARMAN, K.ARCHER, kind], enemy)
	_duel("wuji-counter", [K.WUJI_SWORD_IMMORTAL], [K.WYVERN, K.WYVERN, K.SKY_WARRIOR, K.THUNDER_GIANT])
	_siege("star-cannon-guarded", [K.STAR_CANNON], Sim.Rules.Age.LEGENDARY, [K.TEMPLAR, K.TEMPLAR, K.TEMPLAR])
	_siege("star-cannon", [K.STAR_CANNON], Sim.Rules.Age.LEGENDARY)
	_siege("three-templars", _many(K.TEMPLAR, 3), Sim.Rules.Age.LEGENDARY)
	_siege("cannon-escorted", [K.FROST_GIANT, K.STAR_CANNON], Sim.Rules.Age.LEGENDARY)


func _historical_matchups() -> void:
	var names := LINEUPS.keys()
	var records := {}
	for label: String in names:
		records[label] = Vector3i.ZERO
	for i in names.size():
		for j in range(i + 1, names.size()):
			var a: String = names[i]
			var b: String = names[j]
			var result := _duel(a + " / " + b, LINEUPS[a], LINEUPS[b])
			records[a] += result
			records[b] += Vector3i(result.y, result.x, result.z)
	for label: String in names:
		print("Roster %s W/L/unresolved %s" % [label, records[label]])
		if records[label].y == 0:
			print("Balance finding: %s was unbeaten in this field sample." % label)
	# Check low-cost ground responses and the support hero paired with damage dealers.
	var swords: Array = []
	var guards: Array = []
	for i in 12:
		swords.append(K.MAGIC_SWORDSMAN)
		guards.append(K.TEMPLAR)
	_duel("spellblades / storm+anti-air", swords, LINEUPS["storm+anti-air"])
	_duel("templars / storm+anti-air", guards, LINEUPS["storm+anti-air"])
	_duel("queen+sky / dragon+wyverns", [K.STAR_QUEEN,K.SKY_WARRIOR,K.SKY_WARRIOR], LINEUPS["dragon+wyverns"])
	_duel("queen+thunder+templar / magic storm", [K.STAR_QUEEN,K.THUNDER_GIANT,K.TEMPLAR], LINEUPS["magic storm"])


func _benchmark() -> void:
	var rules := Sim.Rules.new()
	# Keep castles standing while reinforcements continue. Damage and soldier stats stay at match defaults.
	rules.castle_health = 10000
	# Set the three sample windows explicitly; sustained summoning must not skip the middle era.
	rules.ordinary_summon_experience = 0
	rules.hero_summon_experience = 0
	rules.hero_defeat_experience = 0
	rules.ordinary_defeat_experience = 0
	rules.heavy_defeat_experience = 0
	var model := Sim.new(rules)
	model.auto_enabled.assign([false, false])
	var attacks := [0, 0]
	model.attacked.connect(func(side, _kind, _from, _to): attacks[side] += 1)
	var seen := {}
	var peak := 0
	var peak_weight := 0
	var occupancy := 0
	var tick_averages: Array[float] = []
	var start := Time.get_ticks_usec()
	for second in 180:
		for side in 2:
			if second == 55 or second == 115:
				var age := Sim.Rules.Age.MAGIC if second == 55 else Sim.Rules.Age.LEGENDARY
				model._gain_experience(side, rules.experience_for_age(age) - model.experience[side], &"math")
			var missing := false
			for kind in model.unit_types.size():
				if model.is_unlocked(side, kind) and not seen.has(kind):
					missing = true
					break
			for slot in model.unit_types.size():
				var kind := (slot + second) % model.unit_types.size()
				if missing and seen.has(kind):
					continue
				model.crystals[side] = Sim.Rules.CRYSTAL_LIMIT
				model.hero_progress[side] = Sim.Rules.HERO_PROGRESS_LIMIT
				if model.summon(side, kind):
					seen[kind] = true
		peak = maxi(peak, model.units.size())
		peak_weight = maxi(peak_weight, model.population_used(Sim.BLUE) + model.population_used(Sim.RED))
		occupancy += model.units.size()
		var sample_start := Time.get_ticks_usec()
		model.step(1.0)
		tick_averages.append((Time.get_ticks_usec() - sample_start) / 60000.0)
	var wall := (Time.get_ticks_usec() - start) / 1000000.0
	tick_averages.sort()
	var p95 := tick_averages[ceili(tick_averages.size() * 0.95) - 1]
	print("Sustained %.0f match seconds in %.3fs wall, %d unique kinds, peak/mean %.0f/%.1f units, " % [
		model.match_time, wall, seen.size(), peak, occupancy / 180.0],
		"attacks %s, p95 one-second-window mean %.3f ms/model tick (no rendering)" % [attacks, p95])
	_check(is_equal_approx(model.match_time, 180.0), "Incomplete load sample")
	_check(seen.size() == model.unit_types.size(), "Missing kinds in load sample")
	_check(peak_weight >= rules.army_limit * 2 - 2, "Weighted population below target in load sample")
	_check(mini(attacks[0], attacks[1]) >= 100, "Insufficient attacks in load sample")
