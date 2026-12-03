extends "res://tests/magic_units_smoke.gd"
## The decorations must follow the recipients of accepted combat events.
const Figures := preload("res://scripts/combat/battle_figures.gd")

func _run() -> void:
	for side in 2:
		_offensive_spells(side, K.ARCHMAGE, &"storm_contact", 42)
		_offensive_spells(side, K.DRAGON_KING, &"breath_contact", 45)
		_flowering(side)
		_star_globe(side)
	_finish()

func _bind(m: Sim) -> Figures:
	var v := Figures.new()
	root.add_child(v)
	v.bind(m)
	return v

func _matching(v: Figures, key: StringName) -> Array:
	return v._effects.filter(func(e): return e.type == Figures.Effect.HERO_RECIPIENT and e.skill_key == key)

func _offensive_spells(side: int, kind: int, key: StringName, expected: float) -> void:
	var m := _battle()
	var v := _bind(m)
	var d := 1 if side == 0 else -1
	_place(m, side, kind, 900)
	var near := _place(m, 1-side, K.GOLEM, 900+d*93, 574)
	var next := _place(m, 1-side, K.GOLEM, 900+d*115, 599)
	var distant := _place(m, 1-side, K.GOLEM, 900+d*380)
	m.step(DT)
	var results := _matching(v,key)
	_check(results.size()==2 and near.hp==near.stats.max_hp-expected and next.hp==next.stats.max_hp-expected and distant.hp==distant.stats.max_hp,
			"%s paints exactly the two forward recipients of real damage" % key)
	for victim in [near,next]:
		_check(results.any(func(e): return e.end.is_equal_approx(v.visual_hit_point(victim))),
				"%s settled burst matches that victim's painted body" % key)
	v.free()

func _flowering(side: int) -> void:
	var m := _battle()
	var v := _bind(m)
	_place(m,side,K.ELF_QUEEN,900)
	var patient := _place(m,side,K.GOLEM,961)
	var full := _place(m,side,K.KNIGHT,852)
	var second := _place(m,side,K.KNIGHT,897,630)
	patient.hp=40
	second.hp=second.stats.max_hp-31.0
	m.step(DT)
	var flowers := _matching(v,&"queen_restored")
	_check(patient.hp==82 and second.hp==second.stats.max_hp and flowers.size()==2 and flowers.all(func(e): return e.patient in [patient,second]) and full.hp==full.stats.max_hp,
			"exactly the two patients who recovered HP receive life blossoms, including the capped heal")
	m.step(DT)
	_check(_matching(v,&"queen_restored").size()==2,"no second blossom during cooldown")
	v.free()

func _star_globe(side: int) -> void:
	var m := _battle()
	var v := _bind(m)
	_place(m,side,K.STAR_QUEEN,900)
	var chosen := _place(m,side,K.KNIGHT,942)
	var stronger := _place(m,side,K.GOLEM,862)
	stronger.effects.shield(76,20.0)
	chosen.hp-=10.0
	m.step(DT)
	var gifts:=_matching(v,&"star_arrived")
	_check(gifts.size()==1 and gifts[0].patient==chosen and chosen.effects.shield_hp==55 and stronger.effects.shield_hp==76,
			"only the accepted shield emits an arriving planet")
	# A real hostile sword hits the shield before expiry.
	var foe:=_place(m,1-side,K.SWORDSMAN,chosen.position.x+(19.0 if side==0 else -19.0),chosen.position.y)
	_act(m,foe)
	_check(chosen.effects.shield_hp<55 and _matching(v,&"star_blocked").size()==1,
			"one actual block produces one fracture")
	foe.cooldown=300.0
	m.step(6.05)
	v.advance_visuals(DT)
	_check(chosen.effects.shield_hp==0 and _matching(v,&"star_departed").size()==1,
			"the unchanged six-second expiry produces one celestial dissipation")
	v.free()
