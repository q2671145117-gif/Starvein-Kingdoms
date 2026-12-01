extends "res://tests/smoke.gd"
## Exercise the production notifications and the feet / sockets used by F5 rendering.
const Figures := preload("res://scripts/combat/battle_figures.gd")
const Canvas := preload("res://scripts/dev/preview_canvas.gd")
const Art := preload("res://scripts/visuals/unit_animation.gd")
const K := BattleModel.Stats.Kind
const U := BattleModel.Unit
const DT := 1.0 / 60.0

var arena: BattleModel
var picture: Figures
var serial := 0
var accepted: Array = []


func _run() -> void:
	var rules := BattleModel.Rules.new()
	rules.castle_defense_enabled = false
	rules.preparation_seconds = 0.0
	arena = BattleModel.new(rules)
	arena.blessing_shield_applied.connect(func(caster, ally): accepted.append([caster, ally]))
	picture = Figures.new()
	root.add_child(picture)
	picture.bind(arena)
	for side in 2:
		_blessing(side, false)
		_blessing(side, true)
		_bird(side)
		_dragon(side)
		_gate(side)
		_aim(side)
		_preview_anchors(side)
	picture.free()
	_finish()


func _fresh() -> void:
	arena.reset()
	arena.auto_enabled.assign([false, false])
	accepted.clear()
	picture.reset_visuals()


func _add(kind: int, side: int, at: Vector2) -> U:
	serial += 1
	var u := U.new(serial, side, kind, arena.unit_types[kind], at)
	arena.units.append(u)
	return u


func _step() -> void:
	arena.step(DT)
	picture.advance_visuals(DT)


func _effect(key: StringName) -> Figures.VisualEffect:
	var matches := picture._effects.filter(func(e): return e.skill_key == key)
	if not _check(matches.size() == 1, "%s produces exactly one battlefield effect" % key):
		return null
	return matches.front()


func _blessing(side: int, stronger: bool) -> void:
	_fresh()
	var queen := _add(K.STAR_QUEEN, side, Vector2(900, 600))
	var patient := _add(K.GOLEM, side, Vector2(930, 600))
	var flyer := _add(K.PHOENIX, side, Vector2(900, 565))
	patient.hp = 40
	flyer.hp = 30
	if stronger:
		patient.effects.shield(65, 6)
	_step()
	var effect := _effect(&"blessing")
	if not effect:
		return
	var painter := Art.profile_for(queen.stats.id).active_motion()
	_check(queen.effects.dome_left == 12 and patient.hp == 40 and flyer.hp == 30,
			"successful star dome starts its cooldown without healing recipients")
	_check(effect.motion != null and effect.motion == painter and effect.end.is_equal_approx(picture._ground_foot(queen)),
			"one celestial cast at its real support area")
	if stronger:
		_check(accepted == [[queen, flyer]] and patient.effects.shield_hp == 65
				and picture._state_for(patient).blessing_shield_motion == null,
				"a stronger shield keeps its material and receives no false stellar shield")
	else:
		_check(accepted.has([queen, patient]) and patient.effects.shield_hp == 55
				and picture._state_for(patient).blessing_shield_motion == painter, "the true shield recipient receives its own mark")
		_check(accepted.has([queen, flyer]) and picture._state_for(flyer).blessing_shield_motion == painter and flyer.effects.shield_hp == 55,
				"the second real shield recipient also receives the stellar mark")
		picture.advance_visuals(DT)
		_check(accepted.size() == 2, "view time cannot repeat a grant")


func _strike(attacker: U, victim: U) -> void:
	var cycle := arena.normal_attack_cycle(attacker.stats)
	attacker.begin_attack(victim, -1, cycle)
	attacker.cooldown = cycle * (1.0 - attacker.stats.attack_timing.hit_ratio) + DT
	_step()


func _bird(side: int) -> void:
	_fresh()
	var bird := _add(K.PHOENIX, side, Vector2(940, 585))
	var archer := _add(K.SHARPSHOOTER, 1-side, Vector2(1030, 600))
	bird.hp = 1.0
	_strike(archer, bird)
	var flame := _effect(&"rebirth")
	if not flame:
		return
	_check(flame.rebirth_unit == bird and flame.motion != null and bird.reborn and bird.hp == roundi(bird.stats.max_hp * bird.stats.rebirth_ratio),
			"rebirth starts on the actual lethal hit while the bird is already alive")
	bird.position += Vector2(17, 8)
	picture.advance_visuals(DT)
	_check(flame.end.is_equal_approx(picture.visual_hit_point(bird)) and flame.start == flame.end,
			"the sunfire remains centred on the moving new life")
	var age := flame.age
	var clock := picture.presentation_seconds()
	arena.paused = true
	_step()
	_check(flame.age == age and picture.presentation_seconds() == clock, "pause freezes the sun and ambient orbits")
	arena.paused = false
	bird.hp = 1.0
	_strike(archer, bird)
	_check(bird.hp <= 0 and not arena.units.has(bird) and not picture._effects.has(flame) and picture._departing.has(bird),
			"final defeat cancels unfinished rebirth art and enters the true departure")


func _dragon(side: int) -> void:
	_fresh()
	var dir := 1.0 if side == 0 else -1.0
	var dragon := _add(K.DRAGON_KING, side, Vector2(920, 600))
	var target := _add(K.GOLEM, 1-side, dragon.position + Vector2(dir*92, -19))
	_step()
	var ray := _effect(&"breath")
	if not ray:
		return
	var profile := Art.profile_for(dragon.stats.id)
	_check(ray.motion != null and ray.motion.has_method(&"skill_release_anchor") and target.hp == target.stats.max_hp - dragon.stats.breath_damage,
			"dragon uses a painted mouth for a real nonzero cone hit")
	# The unit can move/bob after the event, so compare against a second observation at the current pose.
	var origin := dragon.visual_position()
	var goal := origin + dragon.position.direction_to(target.position) * dragon.stats.breath_radius
	picture._effects.clear()
	arena.skill_effect.emit(dragon, &"breath", origin, goal, deg_to_rad(dragon.stats.breath_half_angle))
	ray = _effect(&"breath")
	if ray:
		var mouth := picture._unit_attachment(dragon) * Art.skill_release_point(profile, &"breath")
		_check(ray.start.is_equal_approx(mouth) and (ray.end - ray.start).is_equal_approx(Figures.Basin.ground(goal)-Figures.Basin.ground(origin)),
				"the true cone direction and reach are projected from the current painted mouth in either direction")


func _gate(side: int) -> void:
	_fresh()
	var engine := _add(K.STAR_CANNON, side, Vector2(1050, 602))
	var castle_side := 1-side
	var gate := arena._castle_edge(castle_side, engine.position.y)
	engine.position.x = gate.x + (-155 if side == 0 else 155)
	engine.effects.siege_left = 0
	engine.facing = 1 if side == 0 else -1
	engine.begin_attack(null, castle_side, arena.normal_attack_cycle(engine.stats))
	engine.cooldown = engine.attack_cycle * (1.0-engine.stats.attack_timing.hit_ratio) + DT
	_step()
	var beam := _effect(&"siege")
	if beam:
		var profile := Art.profile_for(engine.stats.id)
		var timing := engine.stats.attack_timing
		var core := Art.weapon_point(profile, 0, timing.hit_ratio, timing.hit_ratio, timing.follow_through_end_ratio)
		_check(beam.motion != null and arena.castle_hp[castle_side] == 300 - roundi(engine.stats.damage * engine.stats.castle_multiplier) - engine.stats.siege_charge_damage,
				"one charged beam accompanies the actual charged castle damage")
		_check(beam.start.distance_to(picture._unit_attachment(engine) * core) < 1 and
				beam.end == Figures.CastleLayout.gate_impact(castle_side,gate,arena.ages[castle_side]),
				"beam travels from the floating core to the correct door")


func _aim(side: int) -> void:
	_fresh()
	var guard := _add(K.SKY_WARRIOR, side, Vector2(960, 592))
	var dir := 1.0 if side == 0 else -1.0
	var flyer := _add(K.WYVERN, 1-side, guard.position + Vector2(dir*117, -23))
	_strike(guard, flyer)
	var profile := Art.profile_for(guard.stats.id)
	var state := picture._state_for(guard)
	if not _check(state.aimed_sequence == guard.attack_sequence and state.release_aim.is_finite(),
			"anti-air guard remembers only the current release direction"):
		return
	var timing := guard.stats.attack_timing
	var muzzle := Art.weapon_point(profile,0,timing.hit_ratio,timing.hit_ratio,timing.follow_through_end_ratio,state.release_aim)
	var shot: Figures.VisualEffect = picture._effects.back()
	_check(shot.start.distance_to(picture._unit_attachment(guard) * muzzle) < 1 and
			shot.end.distance_to(picture.visual_hit_point(flyer)) < 1 and flyer.hp == flyer.stats.max_hp - guard.stats.damage * guard.stats.air_multiplier,
			"the tilted golden spear reaches this flying target on the damaging frame")
	var upper := Art.weapon_point(profile,0,timing.hit_ratio,timing.hit_ratio,timing.follow_through_end_ratio,Vector2(100,-110))
	var lower := Art.weapon_point(profile,0,timing.hit_ratio,timing.hit_ratio,timing.follow_through_end_ratio,Vector2(100,18))
	_check(upper.y < lower.y, "both teams aim their original spear upwards for an airborne endpoint")

func _preview_anchors(side: int) -> void:
	var canvas := Canvas.new()
	var facing := 1.0 if side == 0 else -1.0
	for id: int in [K.TEMPLAR, K.PHOENIX, K.STAR_CANNON, K.DRAGON_KING, K.STAR_QUEEN]:
		var stats: BattleModel.Stats = arena.unit_types[id]
		var profile := Art.profile_for(stats.id)
		var skill: StringName = {K.TEMPLAR: &"barrier", K.PHOENIX: &"rebirth",
				K.STAR_CANNON: &"siege", K.DRAGON_KING: &"breath", K.STAR_QUEEN: &"blessing"}[id]
		canvas.prepare_effect(profile, stats, skill, side, false)
		var body := Art.actor_transform(profile, Vector2.UP * profile.hover_lift(0) * profile.scale_factor,
				facing, 1.0, Art.skill_action(skill), 0.0, false, skill)
		var socket := profile.hit_anchor
		if skill == &"siege":
			var timing := stats.attack_timing
			socket = Art.weapon_point(profile, 0.0, timing.hit_ratio, timing.hit_ratio, timing.follow_through_end_ratio)
		elif skill in [&"breath", &"blessing"]:
			socket = Art.skill_release_point(profile, skill)
		_check(canvas.effect and canvas.effect.start.is_equal_approx(body * socket),
				"F6 projects %s from the correct body socket including hover and facing" % skill)
	canvas.free()
