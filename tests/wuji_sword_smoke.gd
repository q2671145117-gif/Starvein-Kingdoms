extends "res://tests/magic_units_smoke.gd"
## Flight, impact and casting use the same 60 Hz simulation as a live match. Targets
## hold position and ordinary attacks unless a case explicitly opens the attack clock.
const WUJI := K.WUJI_SWORD_IMMORTAL


func _run() -> void:
	_recruitment()
	_sword_art_alone()
	_ordinary(0, K.ARCHER)
	_ordinary(1, K.GRIFFIN)
	_range_and_lifetime()
	_phoenix_and_swords()
	_natural_charge()
	_wave_assignment()
	_cap_with_outstanding_flights()
	_replacement_during_formation()
	_empty_waves_and_lost_caster()
	_shield_and_redeployment()
	_two_casters()
	_castle_and_restart()
	_last_swords_at_both_gates()
	_compare_profiles()
	_finish()


func _hero(m: Sim, side: int, x: float) -> U:
	return _place(m, side, WUJI, x)


func _dummy(m: Sim, side: int, x: float, kind := K.ARCHER, y := 585.0) -> U:
	var unit := _place(m, side, kind, x, y)
	unit.stats.max_hp = 5000
	unit.hp = unit.stats.max_hp
	return unit


func _wait_shot(m: Sim) -> bool:
	for frame in 240:
		m.step(DT)
		if not m.sword_flight.shots.is_empty():
			return true
	return _check(false, "expected a real projectile within four seconds")


func _landed(m: Sim) -> Array:
	var log := []
	m.sword_landed.connect(func(shot): log.append(shot))
	return log


func _recruitment() -> void:
	var m := _battle()
	var s := m.unit_types[WUJI]
	_check(s.max_hp == 300 and s.damage == 28 and is_equal_approx(s.interval, 1.2)
			and is_equal_approx(s.reach, 280.0) and is_equal_approx(s.volley_damage, 20.0)
			and s.volley_target_limit == 3, "the V3 hero preserves sword reach and caps each enemy at three 20-damage blades")
	_check(m.unit_types.size() == 28 and s.recruitable and s.is_hero() and s.minimum_age == Sim.Rules.Age.LEGENDARY
			and s.cost == 0 and s.population_cost == 7, "the tenth legendary seat uses seven population and zero crystals")
	_check(s.layer == GROUND and s.can_target(GROUND) and s.can_target(AIR) and s.attack_timing != null,
			"hovering art leaves the combat layer grounded; both enemy layers are valid")
	m.crystals[0] = 0
	m.hero_progress[0] = 6
	_check(not m.summon(0, WUJI), "knight age cannot recruit the sword immortal")
	m._gain_experience(0, 150, &"study")
	m.hero_progress[0] = 5
	_check(not m.summon(0, WUJI) and m.cooldown_left(0, WUJI) == 0, "five perfect answers preserve the opportunity and cooldown")
	m.hero_progress[0] = 6
	_check(m.summon(0, WUJI) and m.crystals[0] == 0 and m.population_used(0) == 7 and m.hero_progress[0] == 0,
			"a successful manual summon spends the six-answer opportunity")
	m.hero_progress[0] = 6
	m.preparation_left = 55
	m.step(s.summon_cooldown + DT)
	_check(not m.summon(0, WUJI) and m.hero_progress[0] == 6 and not m.is_auto_eligible(0, WUJI),
			"the existing same-hero and ordinary-only auto rules remain active")


func _sword_art_alone() -> void:
	# A standalone Sword Art resource can keep firing and cap its meter even if
	# a designer has removed Sword Array and Sword Aegis from this profile.
	var m := _battle()
	var profile := load("res://resources/units/wuji_sword_immortal.tres").duplicate(false) as Sim.Stats
	var ordinary_only: Array[StarveinAbilityDefinition] = []
	for definition in profile.abilities:
		if definition.ability_id() == &"wuji_sword_art":
			ordinary_only.append(definition)
	profile.abilities = ordinary_only
	if not _check(profile.abilities.size() == 1 and profile.ability_errors().is_empty(), "ordinary sword art is independently configurable"): return
	profile.speed = 0.0
	var actor := U.new(0, 0, WUJI, profile, Vector2(770, 585))
	m.units.append(actor)
	var target := _dummy(m, 1, 945)
	var strikes := _landed(m)
	m.step(20)
	_check(strikes.size() > 6 and strikes.all(func(shot): return shot.wave == 0) and actor.sword_art.intent == 6
			and not actor.sword_art.casting and actor.sword_art.cooldown_left == 0
			and target.hp == 5000 - strikes.size() * profile.damage, "missing volley module never casts or interrupts basic projectiles")


func _ordinary(side: int, kind: int) -> void:
	var m := _battle()
	var actor := _hero(m, side, 950)
	var target := _dummy(m, 1 - side, 950 + (180 if side == 0 else -180), kind)
	var hits := _landed(m)
	var impacts := []
	m.attack_impact.connect(func(u, seq, did_hit):
		if u == actor: impacts.append([seq, did_hit]))
	actor.cooldown = 0
	m.preparation_left = 0.5
	m.step(0.5)
	_check(m.sword_flight.shots.is_empty() and actor.attack_sequence == 0, "preparation cannot launch a sword")
	m.step(DT)
	var windup_ticks := ceili(_windup_seconds(m, actor) / DT - 0.000001)
	m.step((windup_ticks - 1) * DT)
	_check(actor.attack_phase == U.AttackPhase.WINDUP and m.sword_flight.shots.is_empty() and target.hp == 5000,
			"windup completes before a real projectile is made")
	m.step(DT)
	if not _check(m.sword_flight.shots.size() == 1, "one basic sword leaves on the authored release frame"): return
	var shot = m.sword_flight.shots.front()
	_check(shot.wave == 0 and shot.target == target and impacts.is_empty() and actor.sword_art.intent == 0 and target.hp == 5000,
			"release locks its original target and gives neither damage nor sword intent")
	var p: float = shot.progress()
	m.paused = true
	m.step(8)
	_check(is_equal_approx(shot.progress(), p) and target.hp == 5000 and hits.is_empty(), "pausing freezes a launched sword")
	m.paused = false
	for frame in 120:
		m.step(DT)
		if not hits.is_empty(): break
	_check(hits == [shot] and impacts == [[1, true]] and target.hp == 5000 - actor.stats.damage and actor.sword_art.intent == 1,
			"one real landing produces one damage amount and one intent on the locked enemy layer")
	m.step(5 * DT)
	_check(hits == [shot] and actor.sword_art.intent == 1 and m.sword_flight.shots.is_empty(),
			"a consumed projectile cannot settle twice")


func _range_and_lifetime() -> void:
	var m := _battle()
	var actor := _hero(m, 0, 700)
	var first := _dummy(m, 1, 875)
	var other := _dummy(m, 1, 913)
	actor.cooldown = 0
	m.step(DT)
	first.position.x = 1400
	m.step(_windup_seconds(m, actor))
	_check(actor.attack_result == U.AttackResult.MISS and m.sword_flight.shots.is_empty()
			and first.hp == 5000 and other.hp == 5000 and actor.sword_art.intent == 0,
			"a target leaving before release is not replaced by a nearer enemy")
	if not _wait_shot(m): return
	var shot = m.sword_flight.shots.front()
	_check(shot.target == other, "a later cycle can acquire the other target")
	var hits := _landed(m)
	other.position.x = 1530
	for frame in 120:
		m.step(DT)
		if not hits.is_empty(): break
	_check(hits == [shot] and other.hp == 5000 - actor.stats.damage and actor.sword_art.intent == 1,
			"range limits launch; an already launched sword keeps its live moving target, like castle arrows")

	m = _battle()
	actor = _hero(m, 0, 700)
	first = _dummy(m, 1, 875)
	actor.cooldown = 0
	if not _wait_shot(m): return
	hits = _landed(m)
	m.units.erase(first)
	other = _dummy(m, 1, 875)
	m.step(0.8)
	_check(hits.is_empty() and m.sword_flight.shots.is_empty() and other.hp == 5000 and first.hp == 5000
			and actor.sword_art.intent == 0, "removal cancels in-flight damage without transferring it to a replacement")


func _phoenix_and_swords() -> void:
	var m := _battle()
	var actor := _hero(m, 0, 700)
	var bird := _place(m, 1, K.PHOENIX, 900)
	bird.hp = 1
	actor.cooldown = 0
	if not _wait_shot(m): return
	var hits := _landed(m)
	_place(m, 0, K.DRAGON_KING, 815)
	m.step(DT)
	var reborn_hp := roundi(bird.stats.max_hp * bird.stats.rebirth_ratio)
	_check(bird.reborn and bird.hp == reborn_hp and m.sword_flight.shots.is_empty(), "rebirth immediately invalidates the former life's sword")
	m.step(0.8)
	_check(hits.is_empty() and actor.sword_art.intent == 0 and bird.hp == reborn_hp, "the returning phoenix cannot be hit by the stale flight")
	m = _battle()
	actor = _hero(m, 0, 700)
	var target := _dummy(m, 1, 895)
	actor.cooldown = 0
	if not _wait_shot(m): return
	hits = _landed(m)
	actor.effects.ignite(target, DT, DT, 10000)
	m.step(DT)
	_check(not m.units.has(actor), "a lethal strike removes the caster during flight")
	m.step(1)
	_check(hits.size() == 1 and target.hp == 5000 - actor.stats.damage and actor.sword_art.intent == 0,
			"a previously issued sword still lands after its owner's death, without posthumous intent")


func _natural_charge() -> void:
	var m := _battle()
	var actor := _hero(m, 0, 700)
	var target := _dummy(m, 1, 890)
	var hits := _landed(m)
	var casts := []
	m.skill_performed.connect(func(u, action):
		if action == &"sword_array": casts.append(u))
	actor.cooldown = 0
	var basics := 0
	for frame in 1200:
		m.step(DT)
		if hits.size() > basics:
			basics = hits.size()
			_check(actor.sword_art.intent == basics and basics <= 6 and target.hp == 5000 - basics * actor.stats.damage,
					"each ordinary landing builds exactly one intent (%d)" % basics)
		if not casts.is_empty(): break
	_check(basics == 6 and casts == [actor] and actor.sword_art.casting and actor.sword_art.intent == 6,
			"six actual normal impacts trigger one automatic array with the full meter held through the cast")


func _wave_assignment() -> void:
	var m := _battle()
	var actor := _hero(m, 0, 820)
	var targets: Array[U] = []
	for i in 4:
		targets.append(_dummy(m, 1, 980 + i * 43, K.ARCHER if i % 2 == 0 else K.GRIFFIN))
	var outside := _dummy(m, 1, 1200)
	var ally := _dummy(m, 0, 1010, K.ARCHER, 630)
	var hits := _landed(m)
	var waves := {}
	var launch_ticks := {}
	actor.sword_art.intent = 6
	m.step(DT)
	if not _check(actor.sword_art.casting and actor.sword_art.center.is_equal_approx(targets[0].position)
			and actor.sword_art.cooldown_left == 0 and m.sword_flight.shots.size() == 4,
			"cast immediately fixes the zone and assigns all four first-wave swords"): return
	for tick in range(109):
		for shot in m.sword_flight.shots:
			if not waves.has(shot.wave):
				waves[shot.wave] = []
				launch_ticks[shot.wave] = tick
			if not waves[shot.wave].has(shot): waves[shot.wave].append(shot)
		if tick == 18:
			var elapsed := actor.sword_art.elapsed
			var hp := targets[0].hp
			m.paused = true
			m.step(3)
			_check(actor.sword_art.elapsed == elapsed and targets[0].hp == hp, "pausing stops the array and every flying blade")
			m.paused = false
		if tick == 107:
			_check(actor.sword_art.casting and actor.sword_art.intent == 6 and actor.sword_art.cooldown_left == 0,
					"cast resources are not reset a physics tick early")
		if tick < 108: m.step(DT)
	_check(not actor.sword_art.casting and actor.sword_art.intent == 0 and is_equal_approx(actor.sword_art.cooldown_left, 14),
			"after precisely 1.8 combat seconds the array clears intent and begins the 14-second clock")
	_check(launch_ticks == {1: 0, 2: 36, 3: 72}, "the three real wave launches are 0.6 seconds apart")
	for wave in range(1, 4):
		var assigned := []
		for shot in waves.get(wave, []):
			if not assigned.has(shot.target): assigned.append(shot.target)
		_check(waves.get(wave, []).size() == 4 and assigned.size() == 4 and targets.all(func(t): return assigned.has(t)),
				"wave %d assigns distinct valid ground/air targets before reusing any" % wave)
	m.step(0.5)
	var unique := {}
	for shot in hits: unique[shot] = true
	_check(hits.size() == 12 and unique.size() == 12, "exactly twelve distinct projectiles actually settle once apiece")
	for target in targets:
		_check(target.hp == 5000 - 3 * actor.stats.volley_damage, "a target loses exactly one blade per wave")
	_check(outside.hp == 5000 and ally.hp == 5000 and actor.sword_art.intent == 0,
			"no ally/outside target, collateral damage or sword intent from the array itself")
	actor.sword_art.intent = 6
	m.paused = true
	var remaining := actor.sword_art.cooldown_left
	m.step(15)
	_check(actor.sword_art.cooldown_left == remaining, "pause freezes the independent ultimate cooldown")
	m.paused = false
	m.step(remaining - DT)
	_check(not actor.sword_art.casting and m.sword_flight.shots.is_empty(), "a fully charged hero waits the entire cooldown")
	m.step(DT)
	_check(actor.sword_art.casting and m.sword_flight.shots.size() == 4, "the next eligible tick starts a new three-wave cast")
	m.step(2.5)
	for target in targets:
		_check(target.hp == 5000 - 6 * actor.stats.volley_damage, "a second cast grants each enemy a fresh three-blade allowance")


func _cap_with_outstanding_flights() -> void:
	var m := _battle()
	var actor := _hero(m, 0, 1500)
	var target := _dummy(m, 1, 1620)
	actor.stats.sword_speed = 12.0 # All waves are airborne together, beside the enemy gate.
	actor.sword_art.intent = 6
	var hits := _landed(m)
	m.step(1.9)
	var blades := m.sword_flight.shots
	_check(not actor.sword_art.casting and blades.size() == 12 and hits.is_empty()
			and blades.filter(func(shot): return shot.target == target).size() == 3
			and blades.all(func(shot): return shot.castle_side == -1),
			"pending and later waves share a per-cast limit even after the channel ends")
	m.step(18.0)
	_check(hits.size() == 3 and target.hp == 4940 and m.castle_hp[1] == 300,
			"exactly three independent swords land for 60 total; surplus flights never damage the adjacent gate")


func _replacement_during_formation() -> void:
	var m := _battle()
	var actor := _hero(m, 0, 800)
	var retired := _dummy(m, 1, 985)
	var next := _dummy(m, 1, 1370)
	actor.sword_art.intent = 6
	var hits := _landed(m)
	m.step(DT)
	m.units.erase(retired)
	next.position = retired.position
	m.step(2.5)
	_check(retired.hp == 5000 and hits.size() == 3 and next.hp == 4940
			and hits.all(func(shot): return shot.wave > 1 and shot.target == next),
			"invalidated first-wave swords miss; later waves give a new arrival its own three-blade allowance")


func _empty_waves_and_lost_caster() -> void:
	var m := _battle()
	var actor := _hero(m, 0, 800)
	actor.sword_art.intent = 6
	m.step(2)
	_check(not actor.sword_art.casting and actor.sword_art.intent == 6 and actor.sword_art.cooldown_left == 0
			and m.sword_flight.shots.is_empty(), "six stacks wait without spending when no soldier can anchor the array")
	var target := _dummy(m, 1, 980)
	var hits := _landed(m)
	m.step(DT)
	if not _check(m.sword_flight.shots.size() == 4, "a single available enemy still triggers all four first-wave blades"): return
	target.position.x = 1550
	var harmless := {}
	for frame in 120:
		m.step(DT)
		for shot in m.sword_flight.shots:
			if shot.wave > 1 and not harmless.has(shot):
				harmless[shot] = shot.wave
		# Re-enter only after the last empty wave was fired. It must remain harmless.
		if frame == 72: target.position.x = 980
	_check(harmless.size() == 8 and harmless.values().count(2) == 4 and harmless.values().count(3) == 4
			and harmless.keys().all(func(shot): return shot.target == null and shot.castle_side == -1),
			"both empty waves display four ground-bound swords; none converts into a new lock or a siege shot")
	_check(hits.size() == 3 and hits.all(func(shot): return shot.wave == 1 and shot.target == target)
			and target.hp == 5000 - 3 * actor.stats.volley_damage and m.sword_flight.shots.is_empty(),
			"launched blades follow their locks; later empty waves cannot chase outside the fixed area")
	_check(not actor.sword_art.casting and actor.sword_art.intent == 0 and actor.sword_art.cooldown_left > 0,
			"an emptied casting zone cannot keep the hero channeling indefinitely")

	m = _battle()
	actor = _hero(m, 0, 800)
	target = _dummy(m, 1, 990)
	actor.sword_art.intent = 6
	hits = _landed(m)
	m.step(DT)
	var first_wave := m.sword_flight.shots.duplicate()
	actor.effects.ignite(target, DT, DT, 10000)
	m.step(DT)
	_check(not m.units.has(actor) and (not actor.sword_art or not actor.sword_art.casting),
			"lethal damage cancels the unfinished casting state")
	m.step(3)
	_check(first_wave.size() == 4 and hits.size() == 3 and hits.all(func(shot): return first_wave.has(shot))
			and target.hp == 5000 - 3 * actor.stats.volley_damage, "death cancels future waves; the three locked swords still land")


func _shield_and_redeployment() -> void:
	var m := _battle()
	var actor := _hero(m, 0, 900)
	var striker := _place(m, 1, K.SWORDSMAN, 940)
	var guards := []
	m.skill_performed.connect(func(u, action):
		if action == &"sword_guard": guards.append(u))
	var threshold := actor.stats.max_hp * 0.30
	var amount := actor.stats.max_hp * 0.25
	actor.hp = threshold + 16
	_act(m, striker)
	_check(actor.hp == threshold + 8 and guards.is_empty() and not actor.sword_art.shield_used,
			"a real non-threshold hit never consumes the once-per-life shield")
	# The prior sword is still recovering. Wait the whole cycle, then start one new hit.
	striker.position.x = 1080
	m.step(striker.cooldown + DT)
	striker.position.x = 940
	_act(m, striker)
	_check(is_equal_approx(actor.hp, threshold) and is_equal_approx(actor.effects.shield_hp, amount)
			and is_equal_approx(actor.effects.shield_left, 3.0) and guards == [actor] and actor.sword_art.shield_used,
			"crossing to exactly 30% raises one 25%-max-HP shield for three seconds after that hit")
	striker.position.x = 1080
	m.paused = true
	m.step(8)
	_check(is_equal_approx(actor.effects.shield_left, 3.0) and guards == [actor], "shield duration freezes during pause")
	m.paused = false
	var second := _place(m, 1, K.SWORDSMAN, 940)
	_act(m, second)
	_check(is_equal_approx(actor.hp, threshold) and is_equal_approx(actor.effects.shield_hp, amount - 8),
			"subsequent damage spends the active shield before health")
	second.position.x = 1150
	m.step(actor.effects.shield_left - DT)
	_check(actor.effects.shield_hp > 0, "shield remains on the final physics step before expiry")
	m.step(DT)
	_check(actor.effects.shield_hp == 0 and guards == [actor], "the shield expires at three combat seconds")
	actor.hp = threshold + 8
	var third := _place(m, 1, K.SWORDSMAN, 940)
	_act(m, third)
	_check(is_equal_approx(actor.hp, threshold) and actor.effects.shield_hp == 0 and guards == [actor],
			"healing above and recrossing 30% cannot trigger a second shield")
	actor.effects.ignite(third, DT, DT, 10000)
	m.step(DT)
	_check(not m.units.has(actor) and m.population_used(0) == 0, "true death releases the hero population")
	m._gain_experience(0, 150, &"study")
	m.hero_progress[0] = 6
	m.preparation_left = 55
	m.step(actor.stats.summon_cooldown + DT)
	if not _check(m.summon(0, WUJI), "a later special summon becomes legal after the normal hero cooldown"): return
	var fresh := m.units.back() as U
	_check(fresh != actor and fresh.sword_art != actor.sword_art and fresh.sword_art.intent == 0
			and not fresh.sword_art.shield_used and fresh.sword_art.cooldown_left == 0,
			"a later deployment owns a fresh shield, intent and skill clock")


func _two_casters() -> void:
	var m := _battle()
	var blue := _hero(m, 0, 790)
	var red := _hero(m, 1, 1200)
	var left := _dummy(m, 1, 905)
	var right := _dummy(m, 0, 1110)
	blue.sword_art.intent = 5
	red.sword_art.intent = 6
	_check(blue.sword_art != red.sword_art and blue.sword_art.intent == 5, "summons do not share mutable sword intent")
	blue.sword_art.intent = 6
	var hits := _landed(m)
	m.step(DT)
	_check(blue.sword_art.casting and red.sword_art.casting and m.sword_flight.shots.size() == 8,
			"opposing heroes can start both volleys in the same physics tick")
	m.step(2.5)
	var blue_hits := hits.filter(func(shot): return shot.side == 0 and shot.target == left)
	var red_hits := hits.filter(func(shot): return shot.side == 1 and shot.target == right)
	_check(hits.size() == 6 and blue_hits.size() == 3 and red_hits.size() == 3
			and left.hp == 5000 - 3 * blue.stats.volley_damage and right.hp == 5000 - 3 * red.stats.volley_damage,
			"both formations independently resolve three projected hits on their own enemy")
	_check(blue.sword_art.intent == 0 and red.sword_art.intent == 0 and blue.sword_art.cooldown_left > 0
			and is_equal_approx(blue.sword_art.cooldown_left, red.sword_art.cooldown_left), "each simultaneous caster runs its own cooldown")


func _castle_and_restart() -> void:
	var m := _battle()
	var actor := _hero(m, 0, 1500)
	actor.cooldown = 0
	var hits := _landed(m)
	if not _wait_shot(m): return
	_check(m.sword_flight.shots.front().castle_side == 1 and m.castle_hp[1] == 300 and actor.sword_art.intent == 0,
			"an ordinary siege sword visibly flies before the castle loses health")
	m.step(0.7)
	_check(hits.size() == 1 and m.castle_hp[1] == 300 - actor.stats.damage and actor.sword_art.intent == 1,
			"a real gate hit contributes one intent and deducts castle HP once")
	actor.sword_art.intent = 6
	m.step(DT)
	_check(not actor.sword_art.casting and actor.sword_art.intent == 6, "the gate alone cannot start an area attack")
	m.castle_hp[1] = 1
	if not _wait_shot(m): return
	m.step(0.8)
	var end_time := m.match_time
	var count := hits.size()
	_check(m.winner == 0 and m.castle_hp[1] == 0 and m.sword_flight.shots.is_empty(), "only landing the fatal sword decides the gate result")
	m.step(5)
	_check(m.match_time == end_time and hits.size() == count, "post-match time cannot settle another sword")
	m.reset()
	var fresh := _hero(m, 0, 800)
	_check(m.sword_flight.shots.is_empty() and m.castle_hp[1] == 300 and m.winner == -1 and fresh.sword_art.intent == 0
			and not fresh.sword_art.casting and not fresh.sword_art.shield_used, "restart removes projectiles and grants fresh hero state")
	var target := _dummy(m, 1, 990)
	fresh.sword_art.intent = 6
	m.step(DT)
	_check(m.sword_flight.shots.size() == 4, "restart fixture has a live cast with four pending blades")
	m.reset()
	m.step(3)
	_check(m.units.is_empty() and m.sword_flight.shots.is_empty() and target.hp == 5000 and not fresh.sword_art.casting,
			"mid-cast reset leaves neither stale damage nor an active channel on the retired unit")


## Both owners can leave the field before their equally distant gate shots arrive.
func _last_swords_at_both_gates() -> void:
	var m := _battle()
	var blue := _hero(m, 0, 1500)
	var red := _hero(m, 1, 420)
	for caster: U in [blue, red]:
		caster.begin_attack(null, 1 - caster.side, m.normal_attack_cycle(caster.stats))
	m.castle_hp.assign([blue.stats.damage, red.stats.damage])
	if not _wait_shot(m): return
	if not _check(m.sword_flight.shots.size() == 2, "both owners launch at the opposing gates on the same tick"): return
	blue.effects.ignite(red, DT, DT, 10000)
	red.effects.ignite(blue, DT, DT, 10000)
	m.step(DT)
	_check(m.units.is_empty() and m.sword_flight.shots.size() == 2 and m.winner == -1,
			"an empty field retains both previously launched gate swords")
	m.step(0.5)
	_check(m.winner == Sim.DRAW and m.castle_hp == [0, 0] and m.sword_flight.shots.is_empty(),
			"simultaneous fatal arrivals settle as a single draw even with no remaining units")


## Exercise authored and alternate tunings without touching a shared Resource.
func _compare_profiles() -> void:
	for tuning in [[300, 28, 1.2, 280, 20], [165, 18, 1.6, 230, 9]]:
		var m := _battle(true)
		var actor := _hero(m, 0, 1690 - int(tuning[3]))
		actor.stats.max_hp = tuning[0]
		actor.hp = actor.stats.max_hp
		actor.stats.damage = tuning[1]
		actor.stats.interval = tuning[2]
		actor.stats.reach = tuning[3]
		actor.stats.volley_damage = tuning[4]
		actor.cooldown = 0
		m.step(4.5)
		var hp_lost := actor.stats.max_hp - actor.hp
		var castle_lost := 300 - m.castle_hp[1]
		var expected_basic_hits := 3 if tuning[2] == 1.2 else 2
		_check(castle_lost == expected_basic_hits * actor.stats.damage and actor.sword_art.intent == expected_basic_hits,
				"four and a half seconds measure the proposed cadence and a single charge per gate hit")
		_check((is_zero_approx(hp_lost) if tuning[3] == 280 else hp_lost > 0.0),
				"the range comparison uses the real castle defender exposure at 280 and 230 px")
		var duel := _battle()
		var caster := _hero(duel, 0, 800)
		caster.stats.volley_damage = tuning[4]
		caster.sword_art.intent = 6
		var target := _dummy(duel, 1, 950)
		duel.step(2.5)
		var volley_total := 5000 - target.hp
		_check(volley_total == 3 * int(tuning[4]), "the three-blade cap applies independently of configured blade damage")
		print("Wuji tuning hp=%s basic=%s interval=%s reach=%s blade=%s | 4.5s gate damage=%s defender damage=%s | array damage=%s" %
				[tuning[0], tuning[1], tuning[2], tuning[3], tuning[4], castle_lost, hp_lost, volley_total])
