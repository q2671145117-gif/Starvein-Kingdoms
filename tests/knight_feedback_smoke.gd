extends "res://tests/smoke.gd"
## Presentation-only correspondences. A model damage query verifies that the
## lily can only appear on a real beneficiary of the captain's protection aura.
const Figures := preload("res://scripts/combat/battle_figures.gd")
const Animator := preload("res://scripts/visuals/unit_animation.gd")
const K := BattleModel.Stats.Kind
const U := BattleModel.Unit


func _run() -> void:
	var model := BattleModel.new()
	_review_framing()
	for side in 2:
		_guard(model, side)
		_piercing(model, side)
		_mount(model, side)
	_finish()


func _guard(model: BattleModel, side: int) -> void:
	model.reset()
	var captain := U.new(1, side, K.CAPTAIN, model.unit_types[K.CAPTAIN], Vector2(720, 500))
	var ally := U.new(2, side, K.KNIGHT, model.unit_types[K.KNIGHT], captain.position)
	var opponent := U.new(3, 1 - side, K.CAPTAIN, captain.stats, captain.position)
	var bearers: Array[U] = [captain, opponent]
	model.units.assign([captain, ally, opponent])
	var damage_without := 100.0 * (1.0 - ally.stats.physical_reduction)
	var damage_with := damage_without * (1.0 - captain.stats.aura_reduction)
	var protection := Animator.profile_for(captain.stats.id).active_motion()
	_check(protection != null and protection.has_method(&"draw_protection"), "original shield badge can be drawn")
	_check(not BattleModel.Abilities.aura_source(captain, bearers), "captain's badge excludes its own aura and enemy captains")
	ally.position.x += captain.stats.aura_radius
	_check(BattleModel.Abilities.aura_source(ally, bearers) == captain and
			is_equal_approx(model._protected_damage(ally, damage_without, bearers), damage_with),
			"coverage includes exact radius and corresponds to real physical protection")
	_check(is_equal_approx(model._protected_damage(ally, 100, bearers), 82),
			"badge grants the same protection on a magic hit")
	ally.position.x += 0.01
	_check(not BattleModel.Abilities.aura_source(ally, bearers) and
			is_equal_approx(model._protected_damage(ally, damage_without, bearers), damage_without),
			"leaving real coverage removes the visual insignia")
	ally.position = captain.position
	_check(BattleModel.Abilities.aura_source(ally, bearers) == captain, "universal protection is independent of innate armor")
	captain.hp = 0
	_check(not BattleModel.Abilities.aura_source(ally, bearers) and
			is_equal_approx(model._protected_damage(ally, damage_without, bearers), damage_without),
			"deceased bearer cannot leave lingering protection")


func _piercing(model: BattleModel, side: int) -> void:
	model.reset()
	var figures := Figures.new()
	root.add_child(figures)
	figures.bind(model)
	var hero := U.new(1, side, K.SHARPSHOOTER, model.unit_types[K.SHARPSHOOTER], Vector2(860, 600))
	var direction := 1 if side == 0 else -1
	var enemies: Array[U] = []
	model.units.assign([hero])
	for i in 3:
		var foe := U.new(i + 2, 1 - side, K.GOLEM, model.unit_types[K.GOLEM],
				hero.position + Vector2(direction * (90 + i * 60), 0))
		model.units.append(foe)
		enemies.append(foe)
	var damage: Dictionary[U, float] = {}
	model._try_piercing_arrow(hero, enemies[0], enemies, damage)
	_check(damage.size() == 3 and figures._effects.size() == 1, "one actual shot crosses the three model victims")
	if not figures._effects.is_empty():
		var fx: Figures.VisualEffect = figures._effects[0]
		var profile := Animator.profile_for(hero.stats.id)
		var timing := hero.stats.attack_timing
		var origin := figures._unit_attachment(hero) * Animator.weapon_point(profile, 0.0, timing.hit_ratio,
				timing.hit_ratio, timing.follow_through_end_ratio)
		_check(fx.skill_key == &"piercing" and fx.motion != null and fx.motion == profile.active_motion()
				and fx.motion.has_method(&"draw_skill_effect"), "emitted piercing shot selects the marksman's dedicated painted effect")
		_check(fx.start.is_equal_approx(origin) and fx.end.is_equal_approx(figures.visual_hit_point(enemies.back())),
				"piercing effect spans current weapon point to last genuine contact")
		var frozen := fx.age
		model.paused = true
		figures.advance_visuals(0.12)
		_check(fx.age == frozen, "pause holds the shot's visual clock")
		model.paused = false
		figures.advance_visuals(fx.duration + 0.01)
		_check(figures._effects.is_empty(), "short visual expires with no residual trail")
	figures.free()


func _mount(model: BattleModel, side: int) -> void:
	model.reset()
	var figures := Figures.new()
	var rider := U.new(1, side, K.LIGHT_CAVALRY, model.unit_types[K.LIGHT_CAVALRY], Vector2(900, 570))
	model.units.assign([rider])
	root.add_child(figures)
	figures.bind(model)
	var state := figures._state_for(rider)
	var dir := 1.0 if side == 0 else -1.0
	rider.facing = dir
	rider.charge_run = rider.stats.charge_distance
	rider.moving = true
	rider.voluntary_velocity = Vector2(100.0 * dir, 0)
	rider.position.x += dir * 2.0
	figures.advance_visuals(0.02)
	_check(state.action == &"charge" and state.gait_distance > 0 and is_equal_approx(state.gait_cycles, 2.0 / maxf(state.gait_distance, 1)),
			"real charge uses the same covered-distance hoof phase as approach")
	var before := state.gait_cycles
	rider.begin_attack(null, 1-side, model.normal_attack_cycle(rider.stats))
	rider.position.x += dir * 2.0
	figures.advance_visuals(0.02)
	_check(state.action == &"attack" and state.gait_cycles > before and rider.attack_progress() == 0,
			"horse moves while attacking without advancing lance hit clock")
	# Drive the real resolution path twice at the same position, with and without
	# charge distance. attacked is emitted *after* the multiplier is consumed.
	var victim := U.new(2, 1 - side, K.GOLEM, model.unit_types[K.GOLEM], rider.position + Vector2(dir * 38, 0))
	model.units.append(victim)
	var teams: Array[Array] = [[], []]
	teams[side].append(rider)
	teams[1-side].append(victim)
	var hits: Dictionary[U, float] = {}
	var heals: Dictionary[U, float] = {}
	model._resolve_normal_attack(rider, victim, victim.position, teams, hits, heals)
	var charged: Figures.VisualEffect = figures._effects.back()
	_check(charged.charged_contact and hits[victim] == rider.stats.damage * rider.stats.charge_multiplier and charged.motion.has_method(&"draw_charged_impact"),
			"only a consumed mounted charge selects the accented contact")
	rider.charge_left -= model.normal_attack_cycle(rider.stats)
	hits.clear()
	model._resolve_normal_attack(rider, victim, victim.position, teams, hits, heals)
	_check(not figures._effects.back().charged_contact and hits[victim] == rider.stats.damage, "ordinary thrust keeps its own feedback")
	figures.free()


func _review_framing() -> void:
	var profile := Animator.profile_for(&"catapult")
	var motion := profile.active_motion()
	var frame := profile.preview_body_rect()
	_check(frame.encloses(profile.standee_rect()) and frame.position.y < profile.standee_rect().position.y,
			"F6 frames the raised throwing arm above the still artwork")
	if motion and motion.has_method(&"shot_origin"):
		_check(frame.has_point(motion.shot_origin(profile)), "the real cup departure point fits inside that envelope")
	else:
		_check(false, "catapult has its own painted cup launch point")
	var photograph := profile.duplicate() as Animator.Profile
	photograph.pilot_motion = null
	_check(photograph.preview_body_rect() == photograph.standee_rect(), "original painting uses its own static framing")
