extends "res://tests/smoke.gd"

const M := BattleModel
const K := M.Stats.Kind
const Stats := M.Stats
const U := M.Unit
const Frost := preload("res://scripts/combat/abilities/frost_on_hit.gd")
const Parameters := preload("res://tests/fixtures/ability_parameters.gd")
const Burn := preload("res://scripts/combat/abilities/burn_on_hit.gd")
const Animator := preload("res://scripts/visuals/unit_animation.gd")
const Profile := preload("res://scripts/visuals/unit_visual_profile.gd")
const VisualClip := preload("res://scripts/visuals/unit_visual_clip.gd")
const Figures := preload("res://scripts/combat/battle_figures.gd")
const AUTHORED_FROST := preload("res://resources/units/frost_mage.tres")
const STEP := 1.0 / 60.0

# V3's approved basic values, plus the ordinary card order from the audio candidate.
# The archive remains authoritative for every other pre-existing field.
const ROSTER_FIELDS := ["cost", "population_cost", "max_hp", "damage", "interval", "display_order"]
const ROSTER_V3 := {
	"swordsman": [2, 1, 44, 8, 0.8, 0], "knight": [3, 2, 110, 6, 1.2, 1],
	"archer": [3, 2, 40, 10, 1.2, 2], "spearman": [3, 2, 65, 10, 1.1, 3],
	"light_cavalry": [4, 3, 85, 13, 1.2, 4], "crossbowman": [5, 3, 55, 22, 2.0, 5],
	"catapult": [6, 4, 75, 24, 3.0, 6],
	"magic_swordsman": [2, 1, 85, 14, 1.2, 0], "golem": [5, 4, 180, 18, 2.0, 1],
	"mage": [3, 2, 55, 15, 2.0, 2], "frost_mage": [3, 2, 75, 13, 1.8, 3],
	"griffin": [4, 3, 110, 18, 1.5, 4], "priest": [4, 2, 65, 0, 1.5, 5],
	"fire_spirit": [5, 3, 85, 17, 1.8, 6],
	"templar": [2, 1, 100, 12, 1.1, 0], "frost_giant": [5, 4, 230, 18, 1.8, 1],
	"wyvern": [4, 3, 125, 18, 1.4, 2], "sky_warrior": [3, 2, 100, 15, 1.25, 3],
	"thunder_giant": [5, 4, 185, 19, 1.9, 4], "phoenix": [5, 4, 100, 17, 1.7, 5],
	"star_cannon": [6, 4, 90, 23, 2.8, 6],
	"captain": [0, 5, 260, 22, 1.2, 0], "sharpshooter": [0, 5, 155, 24, 1.1, 0],
	"archmage": [0, 6, 235, 30, 1.8, 0], "elf_queen": [0, 6, 260, 18, 1.8, 0],
	"dragon_king": [0, 7, 300, 30, 2.0, 0], "star_queen": [0, 7, 290, 24, 1.7, 0],
	"wuji_sword_immortal": [0, 7, 300, 28, 1.2, 0],
}
const HERO_V3 := {
	"captain": {"aura_reduction": 0.18},
	"sharpshooter": {"piercing_damage": 32.0, "piercing_interval": 9.0, "piercing_targets": 4},
	"archmage": {"barrier_hp": 65.0, "storm_damage": 42.0, "storm_limit": 5, "storm_min_targets": 2, "storm_radius": 100.0},
	"elf_queen": {"blessing_heal": 42.0},
	"dragon_king": {"breath_cooldown": 11.0, "breath_damage": 45.0, "breath_limit": 5, "breath_radius": 150.0},
	"star_queen": {"blessing_charges": -1, "blessing_cooldown": 0.0, "blessing_heal": 0.0, "blessing_shield": 0.0,
		"blessing_shield_duration": 0.0, "blessing_threshold": 0.0, "support_limit": 4, "support_radius": 175.0},
}

enum RenderCase { MODEL_ONLY, DEFAULT_ART, FORCE_VECTOR, SPRITES }

class ConflictingFrost extends Frost:
	func ability_id() -> StringName:
		return &"conflict_fixture"


class AttackProbe extends Node2D:
	var caster: U
	var profile: Profile
	var force_vector := false
	var draws := 0
	var sprite_draws := 0

	func _draw() -> void:
		if not caster or Animator.action_for(caster) != &"attack":
			return
		var timing := caster.stats.attack_timing
		var used_sprite := Animator.draw_actor(self, profile, caster.kind, caster.side, &"attack",
			0.0, caster.attack_progress(), timing.hit_ratio, timing.follow_through_end_ratio, 0, force_vector)
		draws += 1
		sprite_draws += int(used_sprite)


func _run() -> void:
	_test_frozen_catalog()
	_test_resolution()
	_test_old_resource()
	_test_invalid()
	_test_independent_instances()
	_test_standalone_burn()
	_test_equipped_families()
	_test_chain_snapshot()
	await _test_art_parity()
	_finish()


func _model() -> M:
	var r := M.Rules.new()
	r.preparation_seconds = 0
	r.castle_defense_enabled = false
	return M.new(r)


func _pair(m: M, profile: Stats, side: int, y: float) -> Array[U]:
	var target_profile := m.unit_types[K.KNIGHT].duplicate() as Stats
	target_profile.speed = 0
	var caster := U.new(m.units.size(), side, K.FROST_MAGE, profile, Vector2(760, y))
	var victim := U.new(m.units.size() + 1, 1 - side, K.KNIGHT, target_profile, Vector2(900, y))
	victim.cooldown = 120.0
	m.units.append(caster)
	m.units.append(victim)
	return [caster, victim]


func _after_first_impact(profile: Stats) -> U:
	var m := _model()
	var pair := _pair(m, profile, 0, 590)
	var target := pair[1]
	for tick in 120:
		m.step(STEP)
		if target.hp < target.stats.max_hp:
			break
	_check(target.hp == target.stats.max_hp - profile.damage, "an ordinary magic hit reaches the test target")
	return target


func _test_resolution() -> void:
	var definition: Frost = AUTHORED_FROST.abilities[0]
	_check(AUTHORED_FROST.abilities.size() == 1 and definition.ability_id() == &"frost_on_hit"
		and AUTHORED_FROST.ability_errors().is_empty(), "authored frost mage loads exactly one valid ability by stable ID")
	var loaded := _model().unit_types[K.FROST_MAGE]
	_check(loaded.frost_duration == 3 and loaded.frost_speed_factor == 0.75 and loaded.frost_interval_factor == 1.2,
		"battle roster resolves the exact existing slow data")
	var actual := _after_first_impact(AUTHORED_FROST)
	_check(actual.effects.frost_left == 3 and actual.effects.frost_speed == 0.75 and actual.effects.frost_interval == 1.2,
		"ordinary release from a raw authored profile applies configured frost through the model")
	var alternate := Frost.new()
	alternate.frost_duration = 4.0
	alternate.frost_speed_factor = 0.8
	alternate.frost_interval_factor = 1.15
	var editable := AUTHORED_FROST.duplicate(false) as Stats
	editable.abilities = [alternate]
	actual = _after_first_impact(editable)
	_check(actual.effects.frost_left == 4.0 and actual.effects.frost_speed == 0.8 and actual.effects.frost_interval == 1.15,
		"replacing a single ability really changes the effect while retaining the normal attack")
	var already_resolved := editable.resolved_profile()
	editable.abilities = []
	actual = _after_first_impact(editable)
	_check(actual.effects.frost_left == 0 and actual.effects.frost_interval == 1 and actual.effects.frost_speed == 1,
		"removing the module keeps the hit and removes frost")
	_check(already_resolved.frost_duration == 4 and editable.frost_duration == 0 and AUTHORED_FROST.frost_duration == 0
		and AUTHORED_FROST.abilities == [definition] and definition.frost_duration == 3,
		"resolution and combat leave authored resources, shared definitions and earlier effective profiles independent")


func _test_old_resource() -> void:
	var old := AUTHORED_FROST.duplicate(false) as Stats
	old.abilities = []
	old.frost_duration = 2.5
	old.frost_speed_factor = 0.82
	old.frost_interval_factor = 1.08
	var path := "user://ability-legacy-%d.tres" % OS.get_process_id()
	if not _check(ResourceSaver.save(old, path) == OK, "write a legacy scalar-only profile"):
		return
	var reopened := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as Stats
	DirAccess.remove_absolute(path)
	if not _check(reopened != null and reopened.abilities.is_empty(), "old profile reloads without an ability list"):
		return
	var target := _after_first_impact(reopened)
	_check(target.effects.frost_left == 2.5 and target.effects.frost_speed == 0.82 and target.effects.frost_interval == 1.08,
		"old scalar-only .tres keeps its real effects after a save/reload")
	reopened.abilities = [AUTHORED_FROST.abilities[0]]
	target = _after_first_impact(reopened)
	_check(target.effects.frost_left == 3 and target.effects.frost_speed == 0.75 and target.effects.frost_interval == 1.2
		and reopened.frost_duration == 2.5, "a module takes precedence without mutating legacy fallback data")


func _test_invalid() -> void:
	var profile := AUTHORED_FROST.duplicate(true) as Stats
	var definition: Frost = profile.abilities[0]
	profile.abilities = [definition, definition.duplicate()]
	var errors := " ".join(profile.ability_errors())
	_check("frost_on_hit" in errors and String(profile.id) in errors, "distinct resources sharing an ability ID are rejected with unit and ability context")
	profile.abilities = [definition, ConflictingFrost.new()]
	_check("both define frost_duration" in " ".join(profile.ability_errors()), "different definitions cannot claim the same parameter")
	profile.abilities = [definition]
	for invalid in [[&"frost_duration", -1.0], [&"frost_duration", 61.0], [&"frost_speed_factor", 0.0],
			[&"frost_speed_factor", 1.01], [&"frost_interval_factor", 0.9], [&"frost_interval_factor", NAN]]:
		var field: StringName = invalid[0]
		var original: float = definition.get(field)
		definition.set(field, invalid[1])
		errors = " ".join(profile.ability_errors())
		_check(String(field) in errors and "frost_on_hit" in errors, "rejects invalid %s before entering combat" % field)
		definition.set(field, original)
	_check(profile.ability_errors().is_empty(), "restoring valid authoring values clears errors")


func _test_independent_instances() -> void:
	var m := _model()
	var a := _pair(m, AUTHORED_FROST, 0, 480)
	var b := _pair(m, AUTHORED_FROST, 1, 700)
	b[0].cooldown = 0.5
	for tick in 180:
		m.step(STEP)
		if b[1].effects.frost_left > 0:
			break
	_check(a[0].effects != b[0].effects and a[1].effects.frost_left < b[1].effects.frost_left
		and a[1].effects.frost_left > 0 and b[1].effects.frost_left == 3.0,
		"two staggered casts on opposite teams keep independent victim timers")
	_check(a[0].attack_sequence == 1 and b[0].attack_sequence == 1 and a[0].cooldown != b[0].cooldown,
		"sharing the same unevolved authored profile creates independent attack clocks")


func _test_frozen_catalog() -> void:
	var fixture: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/unit_parameters_97b682f.json"))
	if not _check(fixture is Dictionary and fixture.get("revision") == "97b682fb7d9253acd90542d3712c104b3e6ad369",
			"frozen effective values have the original archive provenance"):
		return
	var defaults: Dictionary = fixture.defaults
	var rows: Array = fixture.units
	var m := _model()
	if not _check(defaults.size() == 90 and rows.size() == 27 and m.unit_types.size() == rows.size() + 1
			and m.unit_types.back().id == &"wuji_sword_immortal" and m.unit_types.back().recruitable,
			"complete baseline covers all original stored fields plus nested attack timings for 27 entries in order"):
		return
	# Keep the archived metadata and test the approved display-name replacements
	# separately from the original combat values.
	var renamed := {
		&"templar": "圣谕骑士", &"frost_giant": "永冻泰坦", &"wyvern": "苍穹翼龙",
		&"sky_warrior": "神谕天卫", &"thunder_giant": "雷霆泰坦", &"phoenix": "曜日神凰",
		&"star_cannon": "天穹裁决者", &"dragon_king": "太古龙神", &"star_queen": "永恒星神",
	}
	for i in m.unit_types.size():
		var profile := m.unit_types[i]
		var expected := {}
		if i < rows.size():
			expected = defaults.duplicate()
			expected.merge(rows[i], true)
		if renamed.has(profile.id):
			expected["display_name"] = Parameters.scalar(renamed[profile.id])
		for field in ROSTER_FIELDS.size():
			expected[ROSTER_FIELDS[field]] = Parameters.scalar(ROSTER_V3[profile.id][field])
		var ability_changes: Dictionary = HERO_V3.get(profile.id, {})
		for key in ability_changes:
			expected[key] = Parameters.scalar(ability_changes[key])
		_check(profile.recruitable, "%s remains recruitable" % profile.id)
		var actual := Parameters.parameters(profile)
		for key in expected:
			var value: String = actual.get(key, "<missing>")
			_check(value == expected[key], "catalog[%d] %s.%s expects %s, actual %s" % [i, profile.id, key, expected[key], value])


func _test_standalone_burn() -> void:
	var module: Burn = load("res://resources/units/fire_spirit.tres").abilities.filter(
		func(a): return a.ability_id() == &"burn_on_hit")[0]
	var profile := AUTHORED_FROST.duplicate(false) as Stats
	profile.abilities = [module]
	var m := _model()
	var pair := _pair(m, profile, 0, 590)
	var health := pair[1].hp
	for tick in 120:
		m.step(STEP)
		if pair[1].hp < health:
			break
	_check(pair[1].effects.burn_left == module.burn_duration and pair[1].effects.frost_left == 0,
		"an independently attached burn applies with no secondary-hit or frost definition")
	health = pair[1].hp
	m.step(module.burn_interval)
	_check(pair[1].hp == health - module.burn_damage, "the standalone burn deals its first scheduled tick")
	profile.abilities = []
	profile.burn_duration = module.burn_duration
	profile.burn_interval = module.burn_interval
	profile.burn_damage = module.burn_damage
	var historical := _after_first_impact(profile)
	_check(historical.effects.burn_left == 0.0,
		"old scalar-only burn without frost or secondary hits retains its original inactive behavior")


func _test_equipped_families() -> void:
	var seen := {}
	var m := _model()
	for indexed in m.unit_types:
		var raw := load("res://resources/units/%s.tres" % indexed.id) as Stats
		_check(raw.ability_errors().is_empty(), "authored definitions validate for " + String(raw.id))
		for ability in raw.abilities:
			var id := ability.ability_id()
			seen[id] = true
			for field in ability.parameters():
				_check(Parameters.scalar(indexed.get(field.name)) == Parameters.scalar(ability.get(field.name)),
					"%s.%s uses configured %s" % [raw.id, id, field.name])
	for id: StringName in [&"frost_on_hit", &"area_hit", &"secondary_hit", &"burn_on_hit", &"chain_lightning",
			&"charge", &"healing_attack", &"protection_aura", &"piercing_arrow", &"dragon_breath", &"barrier",
			&"arcane_storm", &"forest_blessing", &"forest_ward", &"siege_charge", &"rebirth",
			&"wuji_sword_art", &"sword_volley", &"sword_aegis", &"royal_judgment", &"star_dome"]:
		_check(seen.has(id), "authored roster actually equips " + String(id))


func _test_chain_snapshot() -> void:
	var authored := load("res://resources/units/thunder_giant.tres") as Stats
	var first := authored.resolved_profile()
	var second := authored.resolved_profile()
	first.chain_damage[0] = 99.0
	_check(second.chain_damage[0] == 9.0 and authored.abilities[0].get(&"chain_damage")[0] == 9.0,
		"changing an effective array does not edit the authored chain or another match")


func _test_art_parity() -> void:
	var ordinary := Animator.profile_for(&"frost_mage")
	var sample := ordinary.duplicate(true) as Profile
	var clip := VisualClip.new()
	clip.hit_frame = 1
	clip.frames = SpriteFrames.new()
	clip.frames.add_animation(clip.animation)
	var texture := GradientTexture2D.new()
	for i in 3:
		clip.frames.add_frame(clip.animation, texture)
	sample.clips = [clip]
	if not _check(sample.artwork(&"attack") == clip, "test uses a valid native SpriteFrames attack clip"):
		return
	var reference := await _rendered_duel(RenderCase.MODEL_ONLY, ordinary)
	for mode in [RenderCase.DEFAULT_ART, RenderCase.FORCE_VECTOR, RenderCase.SPRITES]:
		var mounted := sample if mode == RenderCase.SPRITES else ordinary
		Animator._profiles[&"frost_mage"] = mounted
		var actual := await _rendered_duel(mode, sample if mode == RenderCase.FORCE_VECTOR else mounted)
		_check(reference == actual, "every physics step and ordered combat event matches without/with visual subscriber %s" % RenderCase.keys()[mode])
	Animator._profiles[&"frost_mage"] = ordinary


func _rendered_duel(mode: RenderCase, art: Profile) -> Array[PackedByteArray]:
	seed(7290)
	var m := _model()
	var pair := _pair(m, AUTHORED_FROST, 0, 590)
	var events := []
	m.attack_started.connect(func(u,n): events.append(["start",u.serial,n]))
	m.attack_impact.connect(func(u,n,hit): events.append(["impact",u.serial,n,hit]))
	m.attack_finished.connect(func(u,n,cancelled): events.append(["end",u.serial,n,cancelled]))
	m.attacked.connect(func(side,kind,a,b): events.append(["hit",side,kind,a,b]))
	m.magic_cast.connect(func(side,spell,at,radius): events.append(["cast",side,spell,at,radius]))
	var figures: Figures
	var probe: AttackProbe
	if mode != RenderCase.MODEL_ONLY:
		figures = Figures.new()
		root.add_child(figures)
		figures.bind(m)
		probe = AttackProbe.new()
		probe.caster = pair[0]
		probe.profile = art
		probe.force_vector = mode == RenderCase.FORCE_VECTOR
		root.add_child(probe)
	var frames: Array[PackedByteArray] = []
	var saw_effect := false
	for tick in 155:
		if tick == 10:
			m._advance_miner(0, m.rules.collection_seconds)
			var q := m.begin_question(0)
			_check(not q.is_empty() and m.answer_question(0, q.token, q.correct, q.ore_id) == &"correct",
					"render comparison submits one real bound ore")
		m.step(STEP)
		if figures:
			figures.advance_visuals(STEP)
			saw_effect = saw_effect or not figures._effects.is_empty()
			if tick % 20 == 0:
				probe.queue_redraw()
				await process_frame
				await process_frame
		var frame := [m.match_time, m.crystals, m.experience, m.castle_hp, m.winner, m.population_used(0), m.population_used(1), events]
		for unit in m.units:
			frame.append([unit.serial, unit.hp, unit.position, unit.attack_sequence, unit.attack_phase, unit.attack_result,
				unit.cooldown, unit.skill_left, unit.effects.frost_left, unit.effects.frost_speed, unit.effects.frost_interval])
		frames.append(var_to_bytes(frame))
		events.clear()
	if figures:
		_check(saw_effect and probe.draws > 0, "battle subscriber received hits and the renderer drew real attack frames")
		if mode == RenderCase.FORCE_VECTOR:
			_check(art.artwork(&"attack") != null and probe.sprite_draws == 0, "forced vectors bypass the mounted valid native frames")
		if mode == RenderCase.SPRITES:
			_check(probe.sprite_draws == probe.draws, "the native SpriteFrames path was actually selected")
		probe.free()
		figures.free()
	return frames
