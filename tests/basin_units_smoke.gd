extends "res://tests/smoke.gd"
## The same production attachments serve the ground, painted bodies, shadows, shots and fades.

const Figures := preload("res://scripts/combat/battle_figures.gd")
const Animator := preload("res://scripts/visuals/unit_animation.gd")
const Basin := preload("res://scripts/visuals/battlefield_projection.gd")
const CastleLayout := preload("res://scripts/visuals/castle_visual_layout.gd")
const K := BattleModel.Stats.Kind
const UNIT := BattleModel.Unit
const FIELD_VIEW := Rect2(0, 64 + 58, 1920, 666) # BattleView origin is above the screen.


func _run() -> void:
	var model := BattleModel.new()
	var figures := Figures.new()
	root.add_child(figures)
	figures.bind(model)
	_check(Basin.ground(UNIT.FIELD_MIN).is_equal_approx(Vector2(225, 402))
			and Basin.ground(UNIT.FIELD_MAX).is_equal_approx(Vector2(1695, 702)),
			"B maps the complete walkable depth into screen y=344..644")
	var footprints: Dictionary[StringName, Vector2] = {}
	for kind in model.unit_types.size():
		var stats := model.unit_types[kind]
		var profile := Animator.profile_for(stats.id)
		var zoom := Figures.battle_zoom(stats)
		var rect := profile.standee_rect()
		footprints[stats.id] = rect.size * (zoom * profile.scale_factor)
		for side in 2:
			var unit := UNIT.new(kind * 2 + side, side, kind, stats, Vector2.ZERO)
			var inside := true
			var undistorted := true
			var health_clear := true
			for x: float in [UNIT.FIELD_MIN.x, UNIT.FIELD_MAX.x]:
				for y: float in [UNIT.FIELD_MIN.y, UNIT.FIELD_MAX.y]:
					unit.position = Vector2(x, y)
					var body := figures._unit_attachment(unit)
					var art := body * rect
					inside = inside and FIELD_VIEW.encloses(art)
					undistorted = undistorted and is_equal_approx(body.x.length(), body.y.length())
					var hover := figures._bob(unit, profile, figures._swing(unit), zoom)
					var bar := Figures.health_bar_rect(profile, side, stats.is_hero(), hover, 1.0, zoom)
					bar.position += figures._body_foot(unit)
					health_clear = health_clear and FIELD_VIEW.encloses(bar) and bar.end.y <= art.position.y + 1.0
			_check(inside and undistorted and health_clear,
					"%s side %d full equipment, aspect and HP bar at all four field corners" % [stats.id, side])
			var ground := figures._ground_foot(unit)
			var flight := UNIT.AIR_HEIGHT if stats.layer == BattleModel.Stats.AIR else 0.0
			_check((ground - figures._body_foot(unit)).is_equal_approx(Vector2(0, flight))
					and figures.visual_hit_point(unit).is_equal_approx(figures._unit_attachment(unit) * profile.hit_anchor),
					"%s side %d keeps shadow on ground, altitude and own painted hit anchor" % [stats.id, side])
	_check(footprints.size() == 28 and footprints[&"frost_giant"].y > footprints[&"archer"].y * 1.45
			and footprints[&"thunder_giant"].y > footprints[&"knight"].y * 1.30
			and footprints[&"dragon_king"].x > footprints[&"wyvern"].x
			and footprints[&"light_cavalry"].y > footprints[&"swordsman"].y
			and footprints[&"light_cavalry"].x > footprints[&"swordsman"].x * 1.25,
			"foot soldiers, riders, both titans and winged heroes retain distinct silhouettes")
	_test_effects(model, figures)
	_test_apron()
	_test_departure(model, figures)
	figures.free()
	_finish()


func _test_effects(model: BattleModel, figures: Figures) -> void:
	var caster := UNIT.new(70, 0, K.WUJI_SWORD_IMMORTAL, model.unit_types[K.WUJI_SWORD_IMMORTAL], Vector2(850, 532))
	var target := UNIT.new(71, 1, K.WYVERN, model.unit_types[K.WYVERN], Vector2(1050, 660))
	var mage := UNIT.new(72, 0, K.ARCHMAGE, model.unit_types[K.ARCHMAGE], Vector2(830, 630))
	model.units.assign([caster, target, mage])
	model.skill_effect.emit(mage, &"storm", target.visual_position(), target.visual_position(), 90)
	var storm := figures._effects.back() as Figures.VisualEffect
	_check(storm.end == figures._ground_foot(target) and storm.ground_depth_scale == Basin.DEPTH_SCALE,
			"storm marks the projected footprint under a flying target")
	model.skill_effect.emit(caster, &"sword_array", caster.visual_position(), target.position, 150)
	var ring := figures._effects.back() as Figures.VisualEffect
	_check(ring.end == figures._ground_foot(target) and ring.radius == 150 and ring.ground_depth_scale == 1.20,
			"the formation ground radius renders at 150 x 180 without stretching bodies")
	model.sword_flight.launch(caster, target, -1, caster.visual_position(), target.visual_position(), 24)
	var shot := model.sword_flight.shots.back() as BattleModel.SwordFlight.Shot
	_check(figures._sword_origin(shot).is_equal_approx(figures._unit_attachment(caster) * Animator.profile_for(caster.stats.id).weapon_anchor)
			and figures._sword_destination(shot) == figures.visual_hit_point(target)
			and shot.elapsed == 0.0 and target.hp == target.stats.max_hp,
			"ordinary sword launches from the floating caster's hand and arrives on the airborne victim")
	model.skill_effect.emit(mage, &"piercing", mage.visual_position(), target.visual_position(), 0)
	var path := figures._effects.back() as Figures.VisualEffect
	_check(path.start.is_equal_approx(figures._unit_attachment(mage) * Animator.profile_for(mage.stats.id).weapon_anchor)
			and path.end == figures.visual_hit_point(target), "projected piercing path joins its two painted anchors")
	var mage_kind := K.MAGE
	var ordinary := UNIT.new(73, 0, mage_kind, model.unit_types[mage_kind], Vector2(910, 610))
	model.units.append(ordinary)
	model.attacked.emit(0, mage_kind, ordinary.visual_position(), caster.visual_position())
	_check(not figures._effects.back().ground_burst.is_finite(), "a stale or friendly point cannot fabricate an enemy splash area")
	var guard := UNIT.new(74, 1, K.KNIGHT, model.unit_types[K.KNIGHT], Vector2(1000, 600))
	model.units.append(guard)
	model.attacked.emit(0, mage_kind, ordinary.visual_position(), guard.visual_position())
	var burst := figures._effects.back() as Figures.VisualEffect
	_check(burst.ground_burst == figures._ground_foot(guard) and burst.end == figures.visual_hit_point(guard)
			and burst.radius == ordinary.stats.splash, "ordinary splash and body impact use separate projected anchors")
	model.units.erase(ordinary)
	model.units.erase(guard)
	model.health_restored.emit(target, 1.0)
	_check(figures._effects.back().end == figures.visual_hit_point(target), "a real heal is drawn on the recipient")
	_check(figures._drawing_order() == [caster, mage, target] and model.units == [caster, target, mage],
			"ground before air, forward after rear, independent of model ordering")
	figures.reset_visuals()
	model.reset()


func _test_apron() -> void:
	var left_rear := Vector2(270, UNIT.FIELD_MIN.y)
	var left_front := Vector2(270, UNIT.FIELD_MAX.y)
	var rear := CastleLayout.ground_in_front_of_castles(left_rear)
	var front := CastleLayout.ground_in_front_of_castles(left_front)
	for age in 3:
		var left := CastleLayout.bounds(0, age)
		var red_rear := CastleLayout.ground_in_front_of_castles(Vector2(1920 - left_rear.x, left_rear.y))
		_check(rear.y > left.end.y and red_rear.y == rear.y and rear.y < front.y
				and front == Basin.ground(left_front), "deepest units of both sides plant in front of age %d walls" % age)
	var center := Vector2(960, UNIT.FIELD_MIN.y)
	_check(CastleLayout.ground_in_front_of_castles(center) == Basin.ground(center), "the full depth is unchanged in the midfield")
	var past_wall := Vector2(650, UNIT.FIELD_MIN.y)
	var transition := CastleLayout.ground_in_front_of_castles(past_wall)
	_check(transition.y < rear.y and transition.y > Basin.ground(past_wall).y and transition.x == past_wall.x,
			"depth gradually returns past the wall without a horizontal displacement")


func _test_departure(model: BattleModel, figures: Figures) -> void:
	for side in 2:
		_check(model.summon(side, K.SWORDSMAN), "a paid swordsman can enter from gate %d" % side)
		var unit := model.units.back() as UNIT
		var logical := unit.position
		var doorway := Figures.CastleLayout.gate_floor(side, model.ages[side])
		var arrival := CastleLayout.ground_in_front_of_castles(logical)
		_check(figures._ground_foot(unit).is_equal_approx(doorway) and logical == unit.position,
				"body and shadow originate at the era's doorway while the model holds its free spawn")
		figures.advance_visuals(0.12)
		var midway := figures._ground_foot(unit)
		_check(midway != doorway and midway.y > doorway.y and midway.distance_to(arrival) < doorway.distance_to(arrival),
				"gate exit advances outwards onto the grass instead of up into the door")
		model.paused = true
		figures.advance_visuals(1.0)
		_check(figures._ground_foot(unit) == midway, "pause freezes the visible exit at its current frame")
		model.paused = false
		if side == 0:
			figures.advance_visuals(0.4)
			_check(figures._ground_foot(unit) == arrival
					and unit.position == logical, "paid arrival converges without moving the simulated unit")
		else:
			model.units.erase(unit)
			model.unit_removed.emit(unit)
			figures.advance_visuals(0.10)
			_check(figures._ground_foot(unit) == midway and figures._drawing_order().has(unit),
					"death during an entrance keeps the fading body on its last visible ground point")
	figures.reset_visuals()
	_check(figures._gate_offsets.is_empty() and figures._gate_start.is_empty()
			and figures._departing.is_empty(), "restart clears doorway offsets and fading actors")
