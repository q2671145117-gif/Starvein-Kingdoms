extends "res://tests/knight_matchups_sim.gd"
## Equal-budget field exchanges plus a three-minute reinforced model benchmark.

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
		print("12 crystals %s W/L/unresolved %s" % [label, records[label]])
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
	_benchmark()
	quit(1 if failures else 0)


func _benchmark() -> void:
	var rules := Sim.Rules.new()
	# Keep castles standing while reinforcements continue. Damage and soldier stats stay at match defaults.
	rules.castle_health = 10000
	var model := Sim.new(rules)
	model.crystals.assign([1000, 1000])
	var attacks := [0, 0]
	model.attacked.connect(func(side, _kind, _from, _to): attacks[side] += 1)
	var seen := {}
	var peak := 0
	var occupancy := 0
	var tick_averages: Array[float] = []
	var start := Time.get_ticks_usec()
	for second in 180:
		for side in 2:
			if second == 8 or second == 16:
				var age := Sim.Rules.Age.MAGIC if second == 8 else Sim.Rules.Age.LEGENDARY
				model._gain_experience(side, rules.experience_for_age(age) - model.experience[side], &"math")
			for kind in model.unit_types.size():
				if model.summon(side, kind):
					seen[kind] = true
		peak = maxi(peak, model.units.size())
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
	if not is_equal_approx(model.match_time, 180.0) or seen.size() != 27 or peak < 60 or mini(attacks[0], attacks[1]) < 100:
		failures += 1
		push_error("The reinforced three-age benchmark did not sustain a crowded, active match.")
