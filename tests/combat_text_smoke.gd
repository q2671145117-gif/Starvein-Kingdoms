extends "res://tests/magic_units_smoke.gd"
## The model fixtures go through the same attack steps, shield absorption and healing as a match.
const Overlay := preload("res://scripts/visuals/combat_text.gd")
const Mode := Sim.Rules.CombatTextMode
var _field: Control


func _run() -> void:
	_field = Control.new()
	_field.size = Vector2(1920,788)
	root.add_child(_field)
	_real_hits()
	_healing_and_shields()
	_specific_skills()
	_impact_presentation()
	_limits_and_layout()
	_observer_parity()
	_field.free()
	await _teacher()
	_finish()


func _view(m: Sim, mode := Mode.FULL) -> Overlay:
	var view := Overlay.new()
	_field.add_child(view)
	m.rules.combat_text_mode = mode
	view.bind(m, func(unit: U) -> Vector2: return unit.visual_position())
	return view


func _value(view: Overlay, target: int, kind: StringName) -> float:
	for entry in view.visible_entries():
		if entry.target == target and entry.kind == kind:
			return entry.amount
	return -1.0


func _real_hits() -> void:
	var m := _battle()
	var view := _view(m)
	_check(view._caption(&"heavy", 72.0) == "−72" and view._caption(&"heal", 2.5) == "+2.5", "integers and fractional gains stay legible")
	_check(view._caption(&"damage", 0.0016) == "<0.01", "a fractional chip never appears as zero damage")
	view.bind(m, func(unit: U) -> Vector2: return unit.visual_position())
	_check(view._pool.size() == Overlay.FULL_LIMIT and m.damage_settled.get_connections().size() == 1, "rebinding reuses the pool and a single settlement subscription")
	var sword := _place(m, 0, K.SWORDSMAN, 940)
	var knight := _place(m, 1, K.KNIGHT, 970)
	knight.hp = 4.25
	sword.cooldown = 0
	m.step(DT)
	_check(view.active_count() == 0, "windup creates no damage")
	m.step(_windup_seconds(m, sword))
	_check(knight.hp == 0 and is_equal_approx(_value(view, knight.serial, &"damage"), 4.25), "fatal overkill is capped to remaining HP after armor")
	_check(_value(view, knight.serial, &"block") == 0, "actual shield knight armor produces a shield icon")
	view.free()
	m = _battle()
	view = _view(m)
	var attacker := _place(m, 0, K.CROSSBOWMAN, 790)
	var victim := _place(m, 1, K.GOLEM, 920)
	_act(m, attacker)
	_check(_value(view, victim.serial, &"heavy") == victim.stats.max_hp - victim.hp, "crossbow uses heavy impact styling for real HP loss")
	view.free()
	m = _battle()
	view = _view(m)
	var siege := _place(m, 0, K.CATAPULT, 1550)
	m.castle_hp[1] = 3
	_act(m, siege)
	_check(m.castle_hp[1] == 0 and _value(view, -2, &"heavy") == 3, "gate hit reports only three remaining durability points")
	view.free()
	m = _battle()
	view = _view(m)
	var source := _place(m, 0, K.FIRE_SPIRIT, 450)
	var bearer := _place(m, 1, K.FROST_GIANT, 950)
	bearer.effects.shield(4, 10)
	bearer.effects.ignite(source, DT*3, DT, 3)
	m.step(DT)
	_check(_value(view, bearer.serial, &"damage") < 0 and _value(view, bearer.serial, &"block") == 0, "fully absorbed burn shows only a block")
	m.step(DT)
	m.step(DT)
	_check(_value(view, bearer.serial, &"damage") == 5 and bearer.stats.max_hp - bearer.hp == 5, "two nearby real DOT settlements merge after shield absorption")
	view.free()


func _healing_and_shields() -> void:
	var m := _battle()
	var view := _view(m)
	var priest := _place(m, 0, K.PRIEST, 900)
	var patient := _place(m, 0, K.KNIGHT, 970)
	patient.hp -= 2.5
	_act(m, priest)
	_check(patient.hp == patient.stats.max_hp and _value(view, patient.serial, &"heal") == 2.5, "green heal displays only the missing HP")
	view.reset()
	_act(m, priest)
	_check(view.active_count() == 0, "a full health target has no healing number")
	view.free()
	m = _battle()
	view = _view(m)
	var star := _place(m, 0, K.STAR_QUEEN, 720)
	var guard := _place(m, 0, K.KNIGHT, 800)
	guard.effects.shield(25,5)
	m.step(DT)
	_check(_value(view, guard.serial, &"shield") == 30 and guard.effects.shield_hp == 55, "celestial shield reports only 30 newly awarded points")
	view.reset()
	star.effects.dome_left = 0
	m.step(DT)
	_check(_value(view, guard.serial, &"shield") < 0, "duration-only refresh never claims more shield")
	view.free()


func _specific_skills() -> void:
	for kind in [K.CAPTAIN,K.SHARPSHOOTER,K.DRAGON_KING,K.ARCHMAGE]:
		var m := _battle()
		var view := _view(m)
		var hero := _place(m, 0, kind, 880)
		hero.skill_left = 0
		var first := _place(m, 1, K.GOLEM, 936)
		_place(m, 1, K.GOLEM, 970)
		m.step(DT)
		var loss := first.stats.max_hp - first.hp
		_check(loss > 0 and _value(view, first.serial, &"hero_skill") == loss, "landed hero skill reports its exact settlement %d" % kind)
		view.free()
	var m := _battle()
	var view := _view(m)
	var wuji := _place(m, 0, K.WUJI_SWORD_IMMORTAL, 860)
	var victim := _place(m, 1, K.SWORDSMAN, 940)
	m.sword_flight.launch(wuji, victim, -1, wuji.visual_position(), victim.visual_position(), wuji.stats.volley_damage, 1)
	_check(view.active_count() == 0, "flying volley sword displays no damage at launch")
	for tick in 30:
		m.step(DT)
	_check(_value(view, victim.serial, &"hero_skill") == victim.stats.max_hp - victim.hp and victim.hp < victim.stats.max_hp, "volley damage appears on landing")
	view.free()
	m = _battle()
	view = _view(m)
	var captain := _place(m, 0, K.CAPTAIN, 900)
	victim = _place(m, 1, K.GOLEM, 950)
	victim.effects.ignite(captain, DT, DT, 3)
	m.step(DT)
	_check(_value(view, victim.serial, &"damage") == 33 and _value(view, victim.serial, &"hero_skill") < 0, "combined burn and judgment do not misattribute 33 HP to a hero spell")
	view.free()


func _impact_presentation() -> void:
	var view := _view(_battle())
	var regular := view._impact_scale(&"damage", 0.055)
	var heavy := view._impact_scale(&"heavy", 0.085)
	var hero := view._impact_scale(&"hero_skill", 0.085)
	_check(1.0 < regular and regular < heavy and heavy < hero, "normal, heavy and hero hits have distinct peak weights")
	_check(view._impact_scale(&"hero_skill", 0.23) < 1.0 and is_equal_approx(view._impact_scale(&"hero_skill", 0.4), 1.0), "hero pop rebounds once and returns to rest")
	var point := Vector2(900,480)
	view._present(1, point, &"shield", 15.0)
	view._present(2, point, &"heal", 15.0)
	_check(view._pool[0].crest_size > 0 and view._pool[1].crest_size == 0.0, "shield has a visible emblem independent of blue or green tint")
	var held := view._pool[0].reservation
	view._present(1, point, &"shield", 120.25)
	_check(view._pool[0].reservation == held and view._pool[0].caption == "+135.25" and not held.intersects(view._pool[1].reservation), "merged text keeps exact digits and the original collision-safe lane")
	view.free()


func _limits_and_layout() -> void:
	for mode: int in [Mode.OFF, Mode.SIMPLE, Mode.FULL]:
		var m := _battle()
		var view := _view(m, mode)
		var source := _place(m, 0, K.FIRE_SPIRIT, 300)
		for i in 24:
			var bearer := _place(m, 1, K.KNIGHT, 520 + 95*(i%12), 480 + (i/12)*155)
			bearer.effects.ignite(source, DT, DT, 3)
		m.step(DT)
		var expected := [0, Overlay.SIMPLE_LIMIT, Overlay.FULL_LIMIT]
		_check(view.active_count() == expected[mode], "dense battle enforces mode cap %d" % mode)
		var entries := view.visible_entries()
		var clear := true
		for i in entries.size():
			clear = clear and Rect2(0,130,1920,658).encloses(entries[i].region)
			for j in i:
				clear = clear and not entries[i].region.intersects(entries[j].region)
		_check(clear, "occupied paths stay in battlefield and avoid neighbours %d" % mode)
		view.advance(1.0)
		_check(view.active_count() == 0, "all entries expire %d" % mode)
		view.free()


func _observer_parity() -> void:
	var baseline := _battle(true)
	var observed := _battle(true)
	var view := _view(observed, Mode.FULL)
	for m: Sim in [baseline, observed]:
		for side in 2:
			var facing := 1.0 if side == 0 else -1.0
			for i in 7:
				var roster := [K.WUJI_SWORD_IMMORTAL, K.DRAGON_KING, K.ARCHMAGE, K.CROSSBOWMAN, K.PRIEST, K.KNIGHT, K.STAR_QUEEN]
				var fighter := _place(m, side, roster[i], 960 - facing * (45 + 18 * i), 520 + i % 3 * 52)
				fighter.cooldown = 0.0
	for tick in 480:
		baseline.step(DT)
		observed.step(DT)
		view.advance(DT)
	var matching := observed.castle_hp == baseline.castle_hp and observed.units.size() == baseline.units.size() and observed.experience == baseline.experience
	for i in mini(observed.units.size(), baseline.units.size()):
		var a := baseline.units[i]
		var b := observed.units[i]
		matching = matching and a.serial == b.serial and a.hp == b.hp and a.effects.shield_hp == b.effects.shield_hp and a.cooldown == b.cooldown
	_check(matching, "eight seconds of dense combat resolves to identical HP, shields, roster, cooldowns, XP and gates with and without feedback")
	view.free()


func _teacher() -> void:
	var settings = root.get_node("GameSettings")
	var file := FileAccess.create_temp(FileAccess.READ_WRITE)
	var path := file.get_path_absolute()
	_check(settings.battle_rules.combat_text_mode == Mode.SIMPLE, "teacher default is simple")
	change_scene_to_file("res://scenes/ui/teacher_settings.tscn")
	if not await _expect_scene("res://scenes/ui/teacher_settings.tscn"):
		return
	_click_button("%MatchTab")
	var select := current_scene.get_node("%CombatTextMode") as OptionButton
	_check(select.item_count == 3 and select.selected == Mode.SIMPLE, "actual teacher control exposes off / simple / full")
	for mode: int in [0,1,2]:
		current_scene._change_class(mode)
		await process_frame
		_check(select.is_visible_in_tree() and not current_scene.get_node("%FormsPanel").is_visible_in_tree(),
			"display control stays outside the teacher form panel for grade %d" % mode)
	select.select(Mode.FULL)
	current_scene._save(path)
	settings.battle_rules.combat_text_mode = Mode.OFF
	settings.load_settings(path)
	_check(settings.make_match_rules().combat_text_mode == Mode.FULL, "teacher choice persists and enters new matches")
	var cfg := ConfigFile.new()
	cfg.load(path)
	cfg.set_value("teacher", "combat_text_mode", 55)
	cfg.save(path)
	settings.load_settings(path)
	_check(settings.make_match_rules().combat_text_mode == Mode.SIMPLE, "invalid stored value falls back to simple")
	await process_frame
