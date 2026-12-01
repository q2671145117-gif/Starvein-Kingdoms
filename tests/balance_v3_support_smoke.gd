extends "res://tests/magic_units_smoke.gd"
## Exercise the same fixed-step spell, mitigation and healing paths as normal matches.


func _run() -> void:
	_storm_and_barrier()
	_group_heal_and_ward()
	_stellar_protection()
	_finish()


func _storm_and_barrier() -> void:
	var m := _battle()
	var mage := _place(m, 0, K.ARCHMAGE, 800)
	var first := _place(m, 1, K.KNIGHT, 928, 500)
	var separate := _place(m, 1, K.KNIGHT, 928, 670)
	var ally := _place(m, 0, K.KNIGHT, 870, 535)
	mage.hp = 100
	m.step(DT)
	_check(first.hp == first.stats.max_hp and separate.hp == separate.stats.max_hp and mage.effects.storm_left == 0,
		"two enemies in cast range but in separate impact areas do not trigger the storm")
	_check(mage.effects.shield_hp == 65 and mage.effects.shield_left == 6 and mage.effects.barrier_left == 20,
		"threat below half health gives the archmage the authored barrier")
	mage.receive_hit(70)
	_check(mage.hp == 95 and mage.effects.shield_hp == 0, "65 barrier points absorb 65 actual damage")
	var pack: Array[U] = [first]
	for offset in [Vector2(40, 0), Vector2(0, 40), Vector2(40, 40), Vector2(80, 0), Vector2(80, 40)]:
		pack.append(_place(m, 1, K.KNIGHT, 928 + offset.x, 500 + offset.y))
	m.castle_hp[1] = 200
	m.step(DT)
	var struck := pack.filter(func(target: U): return target.hp == target.stats.max_hp - 42)
	_check(struck.size() == 5 and mage.effects.storm_left == 14, "five enemies receive 42 storm damage each")
	_check(separate.hp == separate.stats.max_hp and ally.hp == ally.stats.max_hp and m.castle_hp[1] == 200,
		"storm excludes distant units, allies and the gate")
	m.step(13.9)
	_check(struck.all(func(u: U): return u.hp == u.stats.max_hp - 42), "storm cannot hit again before fourteen seconds")
	m.step(0.11)
	_check(pack.any(func(u: U): return u.hp == u.stats.max_hp - 84) and mage.effects.storm_left > 13.9,
		"next storm is enabled when its fourteen-second timer expires")


func _group_heal_and_ward() -> void:
	var m := _battle()
	var queen := _place(m, 0, K.ELF_QUEEN, 900)
	var friends: Array[U] = []
	for offset in [Vector2(-55, -45), Vector2(0, -55), Vector2(55, -45),
			Vector2(-55, 45), Vector2(0, 55), Vector2(55, 45)]:
		var ally := _place(m, 0, K.KNIGHT, 900 + offset.x, 585 + offset.y)
		ally.hp = 10 + 5 * friends.size()
		ally.effects.engaged_left = 30
		friends.append(ally)
	var enemy := _place(m, 1, K.KNIGHT, 1005)
	enemy.hp = 22
	var distant := _place(m, 0, K.KNIGHT, 1200)
	distant.hp = 15
	m.castle_hp[0] = 160
	m.step(DT)
	for i in 6:
		_check(friends[i].hp == 10 + 5 * i + (42 if i < 5 else 0), "42 healing prioritizes wounded ally %d" % i)
	_check(queen.effects.blessing_left == 12 and queen.effects.shelter_left == 18, "two independent support clocks begin")
	_check(friends.all(func(u: U): return u.effects.ward_left == 5) and queen.effects.ward_left == 0,
		"five-second ward retains its six allied slots")
	friends[0].receive_hit(10)
	_check(friends[0].hp == 44, "forest ward reduces real incoming damage by twenty percent")
	_check(enemy.hp == 22 and distant.hp == 15 and m.castle_hp[0] == 160, "life hymn excludes enemies, distant units and castles")
	m.step(5)
	friends[0].receive_hit(10)
	_check(friends[0].hp == 34 and is_zero_approx(friends[0].effects.ward_left), "ward expires fully after five seconds")
	m.step(6.95)
	_check(friends[0].hp == 34, "life hymn cannot recast early")
	m.step(0.06)
	_check(friends[0].hp == 76 and queen.effects.shelter_left > 5.9, "second hymn resolves while forest ward is still on cooldown")


func _stellar_protection() -> void:
	var m := _battle()
	var queen := _place(m, 1, K.STAR_QUEEN, 900)
	var idle := _place(m, 1, K.KNIGHT, 940)
	var protected_ally := _place(m, 1, K.KNIGHT, 860)
	protected_ally.hp = 40
	protected_ally.effects.shield(65, 20)
	var threatened: Array[U] = []
	for offset in [Vector2(-90, -65), Vector2(95, 65), Vector2(-80, 95), Vector2(100, -80)]:
		var ally := _place(m, 1, K.GRIFFIN, 900 + offset.x, 585 + offset.y)
		if threatened.size() < 2:
			ally.hp = 34
		else:
			ally.effects.engaged_left = 20
		threatened.append(ally)
	var outsider := _place(m, 1, K.KNIGHT, 1135)
	outsider.hp = 1
	var enemy := _place(m, 0, K.KNIGHT, 900, 475)
	m.castle_hp[1] = 170
	var recipients: Array[U] = []
	m.blessing_shield_applied.connect(func(caster: U, recipient: U):
		if caster == queen:
			recipients.append(recipient))
	m.step(DT)
	_check(queen.stats.blessing_heal == 0 and threatened[0].hp == 34 and threatened[1].hp == 34,
		"stellar protection never heals its recipients")
	_check(recipients.size() == 4 and threatened.all(func(u: U): return recipients.has(u) and u.effects.shield_hp == 55 and u.effects.shield_left == 6),
		"four wounded or engaged allies get 55 shields for six seconds ahead of the nearer reserve")
	_check(protected_ally.effects.shield_hp == 65 and idle.effects.shield_hp == 0 and outsider.effects.shield_hp == 0
		and enemy.effects.shield_hp == 0 and queen.effects.shield_hp == 0 and m.castle_hp[1] == 170,
		"stronger shields persist; idle overflow, out-of-range, enemy, caster and castle are untouched")
	_check(queen.effects.dome_left == 12, "successful protection begins a twelve-second cooldown")
	threatened[0].receive_hit(40)
	_check(threatened[0].hp == 34 and threatened[0].effects.shield_hp == 15, "stellar protection absorbs actual incoming damage")
	m.step(6)
	_check(threatened.all(func(u: U): return u.effects.shield_hp == 0), "all unused shield points expire at six seconds")
	m.step(5.95)
	_check(recipients.size() == 4, "a vulnerable group cannot bypass the twelve-second cooldown")
	m.step(0.06)
	_check(recipients.size() == 8 and threatened.all(func(u: U): return u.effects.shield_hp == 55),
		"the next protection grants bounded shields without accumulating prior amounts")
