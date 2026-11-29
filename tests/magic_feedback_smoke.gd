extends "res://tests/smoke.gd"
## Exercise the same partial and complete settlements used by the battle scene.
const Figures := preload("res://scripts/combat/battle_figures.gd")
const Animator := preload("res://scripts/visuals/unit_animation.gd")
const U := BattleModel.Unit
const K := BattleModel.Stats.Kind
const STEP := 1.0 / 60.0

var model: BattleModel
var view: Figures
var serial := 0


func _run() -> void:
	var settings := BattleModel.Rules.new()
	settings.preparation_seconds = 0.0
	settings.castle_defense_enabled = false
	model = BattleModel.new(settings)
	view = Figures.new()
	root.add_child(view)
	view.bind(model)
	for side in 2:
		_cleave(side)
		_chill(side)
		_burn(side)
		_restoration(side)
		_hero_casts(side)
	view.free()
	_finish()


func _clear() -> void:
	model.reset()
	model.auto_enabled.assign([false, false])
	view.reset_visuals()


func _unit(kind: int, side: int, x: float) -> U:
	serial += 1
	var unit := U.new(serial, side, kind, model.unit_types[kind], Vector2(x, 600))
	model.units.append(unit)
	return unit


func _resolve(source: U, target: U) -> Dictionary[U, float]:
	var teams: Array[Array] = [[], []]
	for unit in model.units:
		teams[unit.side].append(unit)
	var hits: Dictionary[U, float] = {}
	var heals: Dictionary[U, float] = {}
	model._resolve_normal_attack(source, target, target.position, teams, hits, heals)
	return hits


func _cleave(side: int) -> void:
	_clear()
	var blade := _unit(K.MAGIC_SWORDSMAN, side, 900)
	var first := _unit(K.GOLEM, 1-side, 940)
	var second := _unit(K.GOLEM, 1-side, 970)
	for charge in 3:
		view._effects.clear()
		var hits := _resolve(blade, first)
		_check(blade.effects.sword_hits == charge + 1 and hits.size() == 1 and hits[first] == 18,
				"three ordinary blade strikes build the real count")
		_check(view._effects.size() == 1 and not view._effects[0].ground_burst.is_finite(), "no false splash on a charging hit")
	view._effects.clear()
	var hits := _resolve(blade, first)
	_check(blade.effects.sword_hits == 0 and hits[second] == 12 and hits[first] == 18, "fourth strike applies secondary once")
	var events := view._effects.filter(func(effect): return effect.skill_key == &"cleave")
	_check(events.size() == 1 and view._effects.size() == 2, "one resolved slash and one bounded secondary effect")
	if events.size() == 1:
		var event: Figures.VisualEffect = events[0]
		_check(event.radius == blade.stats.secondary_radius and event.end == view._ground_foot(first)
				and event.motion == Animator.profile_for(blade.stats.id).active_motion() and event.motion != null,
				"secondary ink is centred on the model footprint")


func _chill(side: int) -> void:
	_clear()
	var frost := _unit(K.FROST_MAGE, side, 880)
	var titan := _unit(K.FROST_GIANT, side, 917)
	var victim := _unit(K.GOLEM, 1-side, 959)
	_resolve(frost, victim)
	var pose := view._state_for(victim)
	var artist := Animator.profile_for(frost.stats.id).active_motion()
	_check(pose.frost_motion != null and pose.frost_motion == artist and artist.has_method(&"draw_frost_status"),
			"accepted mage chill selects its crystal texture on the right enemy")
	_check(victim.effects.frost_left == 3 and victim.effects.frost_speed == 0.75 and victim.effects.frost_interval == 1.2,
			"crystals correspond to a slow; both model clocks retain their original values")
	victim.effects.advance(0.6)
	_resolve(titan, victim)
	_check(is_equal_approx(victim.effects.frost_left, 2.4) and pose.frost_motion == artist,
			"rejected weaker attack cannot repaint or refresh the mage chill")
	victim.effects.advance(2.41)
	_resolve(titan, victim)
	var titan_artist := Animator.profile_for(titan.stats.id).active_motion()
	_check(victim.effects.frost_left == 2.0 and titan_artist != null and titan_artist != artist
			and pose.frost_motion == titan_artist and titan_artist.has_method(&"draw_frost_status"),
			"new titan-only slow after expiry selects its own painter")


func _burn(side: int) -> void:
	_clear()
	var dragon := _unit(K.FIRE_SPIRIT, side, 825)
	var victim := _unit(K.KNIGHT, 1-side, 920)
	var nearby := _unit(K.KNIGHT, 1-side, 950)
	var flyer := _unit(K.GRIFFIN, 1-side, 940)
	var distant := _unit(K.KNIGHT, 1-side, 1015)
	var result := _resolve(dragon, victim)
	var event := view._effects.back() as Figures.VisualEffect
	_check(result.size() == 2 and not result.has(flyer) and not result.has(distant),
			"low-flying artwork keeps the real ground target list")
	_check(victim.effects.burn_left == 3 and nearby.effects.burn_left == 3 and flyer.effects.burn_left == 0
			and distant.effects.burn_left == 0, "only the actual burn recipients have embers")
	var artist := Animator.profile_for(dragon.stats.id).active_motion()
	_check(view._effects.size() == 1 and event.motion != null and event.motion == artist
			and artist.has_method(&"draw_burn_status") and event.ground_burst == view._ground_foot(victim),
			"one painted ground burst is registered for a real fire impact")
	var profile := Animator.profile_for(dragon.stats.id)
	var timing := dragon.stats.attack_timing
	var mouth := Animator.weapon_point(profile, 0, timing.hit_ratio, timing.hit_ratio, timing.follow_through_end_ratio)
	_check(event.start.is_equal_approx(view._unit_attachment(dragon) * mouth)
			and event.end == view.visual_hit_point(victim), "flame connects the red/blue painted mouth to the struck body")
	dragon.hp = 0
	_check(victim.effects.advance(1.0) == 0 and victim.effects.burn_left == 0,
			"the remaining ember timer ends with its true source")


func _restoration(side: int) -> void:
	_clear()
	var priest := _unit(K.PRIEST, side, 900)
	var patient := _unit(K.KNIGHT, side, 988)
	patient.hp -= 3
	var cycle := model.normal_attack_cycle(priest.stats)
	priest.begin_attack(patient, -1, cycle)
	priest.cooldown = cycle * (1.0 - priest.stats.attack_timing.hit_ratio) + STEP
	model.step(STEP)
	var blooms := view._effects.filter(func(e): return e.type == Figures.Effect.HEAL)
	_check(patient.hp == patient.stats.max_hp and blooms.size() == 1, "one bloom for three net HP on a real capped heal")
	if blooms.size() != 1:
		return
	var bloom: Figures.VisualEffect = blooms[0]
	_check(bloom.patient == patient and bloom.motion != null and bloom.motion.has_method(&"draw_restored"),
			"healing uses a leaf texture bound to the recipient")
	patient.position.x += 12
	view.advance_visuals(STEP)
	_check(bloom.end.is_equal_approx(view.visual_hit_point(patient)), "recovery follows the moving recipient")
	model.paused = true
	var age := bloom.age
	view.advance_visuals(0.30)
	_check(bloom.age == age, "pause freezes the recipient bloom")
	model.paused = false
	patient.hp = 0
	view.advance_visuals(STEP)
	_check(not view._effects.has(bloom), "restoration disappears when its recipient dies")
	# Forest blessing can restore flying allies as well as ground units.
	_clear()
	var queen := _unit(K.ELF_QUEEN, side, 920)
	var bird := _unit(K.PHOENIX, side, 952)
	var ally := _unit(K.GOLEM, side, 890)
	queen.effects.blessing_left = 0
	bird.hp = 12
	ally.hp = 60
	model.step(STEP)
	var bird_effect := view._effects.filter(func(e): return e.patient == bird)
	if _check(bird_effect.size() == 1 and bird.hp == 42, "one genuine blessing on the wounded flyer"):
		bird.hp = 0
		_check(bird.try_rebirth(model.rules.attack_interval_scale), "fixture consumes the real one-time rebirth")
		view.advance_visuals(STEP)
		_check(not view._effects.has(bird_effect[0]), "old-life recovery does not follow a reborn patient")


func _hero_casts(side: int) -> void:
	_clear()
	var arch := _unit(K.ARCHMAGE, side, 875)
	var queen := _unit(K.ELF_QUEEN, side, 884)
	var ally := _unit(K.GOLEM, side, 926)
	var escort := _unit(K.MAGIC_SWORDSMAN, side, 921)
	var enemy := _unit(K.KNIGHT, 1-side, 969)
	_unit(K.KNIGHT, 1-side, 977)
	_unit(K.KNIGHT, 1-side, 983)
	arch.hp = 78
	arch.effects.barrier_left = 0
	arch.effects.storm_left = 0
	queen.effects.blessing_left = 0
	queen.effects.shelter_left = 0
	for pal in [ally, escort]:
		pal.hp = 32
		pal.effects.engaged_left = 1
	# A real normal attack occupies both bodies while the independent abilities settle.
	for hero in [arch, queen]:
		hero.begin_attack(enemy, -1, model.normal_attack_cycle(hero.stats))
	model.step(STEP)
	for key in [&"storm", &"barrier", &"blessing", &"ward"]:
		var effects := view._effects.filter(func(event): return event.skill_key == key)
		_check(effects.size() == 1 and effects[0].motion != null and effects[0].motion.has_method(&"draw_skill_effect"),
				"%s: enabled once by its genuine skill" % key)
	_check(ally.hp == 62 and escort.hp == 62 and ally.effects.ward_left == 5 and ally.effects.shield_hp == 0,
			"queen heals and wards without painting a fictitious absorb shield")
	_check(arch.effects.shield_hp == 60 and arch.effects.shield_left == 6, "archmage alone gains the absorb shield")
	for hero in [arch, queen]:
		var state := view._state_for(hero)
		_check(state.pending_skills.size() == 2 and hero.attack_phase == U.AttackPhase.WINDUP,
				"both simultaneous body cues wait for the normal windup")
		hero.clear_attack()
	view.advance_visuals(STEP)
	_check(view._state_for(arch).skill == &"barrier" and view._state_for(queen).skill == &"blessing",
			"each body presents its own first cast")
	view.advance_visuals(0.56)
	_check(view._state_for(arch).skill == &"storm" and view._state_for(queen).skill == &"ward",
			"second named poses are not lost when two skills resolve together")
	view.reset_visuals()
	_check(view._effects.is_empty() and view._actors.is_empty(), "reset discards bodies, recipient links and pending casts")
