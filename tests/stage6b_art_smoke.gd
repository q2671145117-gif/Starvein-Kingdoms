extends "res://tests/smoke.gd"
## Validate the supplied original art, production profiles and the extra legendary seat.

const Animator := preload("res://scripts/visuals/unit_animation.gd")
const Figures := preload("res://scripts/combat/battle_figures.gd")
const CardArtwork := preload("res://tests/fixtures/card_artwork.gd")
const FontFace := preload("res://assets/fonts/interface.otf")
const ARENA := "res://scenes/combat/kingdom_battle.tscn"
const K := BattleModel.Stats.Kind
const AGE := BattleModel.Rules.Age
const SWORD_IMMORTAL := K.WUJI_SWORD_IMMORTAL
const LEGENDARY_NAMES := ["圣谕骑士", "永冻泰坦", "苍穹翼龙", "神谕天卫", "雷霆泰坦",
	"曜日神凰", "天穹裁决者", "太古龙神", "永恒星神", "无极剑仙"]


func _run() -> void:
	var model := BattleModel.new()
	_test_catalog(model)
	_test_legendary_hero()
	for solo in [false, true]:
		for resolution in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
			await _test_bench(solo, resolution)
	_finish()


func _test_catalog(model: BattleModel) -> void:
	_check(model.unit_types.size() == 28, "the three age resources describe 28 units")
	var names: Array[String] = []
	var ids := {}
	var originals := {}
	var rendered := {}
	var pending: Array[StringName] = []
	for stats in model.unit_types:
		ids[stats.id] = true
		if stats.minimum_age == AGE.LEGENDARY:
			names.append(stats.display_name)
		if not stats.recruitable:
			pending.append(stats.id)
		var art := Animator.profile_for(stats.id)
		_check(art.unit_id == stats.id and ResourceLoader.exists("res://resources/visuals/units/%s.tres" % stats.id),
			"%s uses its own visual profile" % stats.id)
		var source_path := "res://art_sources/%s/phase6b_original.png" % stats.id
		var render_path := "res://assets/art/units/%s/formal.png" % stats.id
		var original_hash := FileAccess.get_sha256(source_path)
		var runtime_hash := FileAccess.get_sha256(render_path)
		if _check(not original_hash.is_empty() and not runtime_hash.is_empty() and not originals.has(original_hash)
				and not rendered.has(runtime_hash), "%s has one unique archived original and one unique runtime PNG" % stats.id):
			originals[original_hash] = stats.id
			rendered[runtime_hash] = stats.id
		_test_texture(model, stats, art, source_path, render_path)
	var covered := true
	for label: String in model.unit_types.map(func(stats): return stats.display_name) + ["待实现"]:
		for index in label.length():
			covered = covered and FontFace.has_char(label.unicode_at(index))
	_check(covered,
		"the bundled UI font covers every Chinese name and pending label")
	_check(ids.size() == 28 and originals.size() == 28 and rendered.size() == 28 and names == LEGENDARY_NAMES
			and pending.is_empty(), "the complete unique roster uses the approved legendary names")
	var sword := Animator.profile_for(&"swordsman")
	var attack := sword.artwork(&"attack")
	_check(attack and attack.frames.get_frame_count(&"attack") == 14 and attack.hit_frame == 10
			and model.unit_types[K.SWORDSMAN].attack_timing != null, "the original sword attack clip and timing stay mounted")
	_check(Animator.profile_for(&"frost_giant").standee_height > Animator.profile_for(&"archer").standee_height * 1.45
			and Animator.profile_for(&"thunder_giant").standee_height > Animator.profile_for(&"knight").standee_height * 1.35
			and Animator.profile_for(&"dragon_king").standee_rect().size.x > Animator.profile_for(&"wyvern").standee_rect().size.x,
		"titans and the dragon hero use distinctive sizes")
	_check(model.unit_types[K.WYVERN].layer == BattleModel.Stats.AIR and model.unit_types[K.PHOENIX].layer == BattleModel.Stats.AIR
			and model.unit_types[K.DRAGON_KING].layer == BattleModel.Stats.AIR and model.unit_types[K.SKY_WARRIOR].layer == BattleModel.Stats.GROUND
			and model.unit_types[K.SKY_WARRIOR].can_target(BattleModel.Stats.AIR), "airborne creatures and the ground anti-air guardian keep their targeting layers")


func _test_texture(model: BattleModel, stats: BattleModel.Stats, art: Animator.Profile,
		source_path: String, expected_path: String) -> void:
	var blue := art.standee_for(0)
	var red := art.standee_for(1)
	if not _check(blue and red and blue.resource_path == expected_path and red.get_size() == blue.get_size(),
			"%s body resolves for both teams at the production path" % stats.id):
		return
	var image := blue.get_image()
	var red_image := red.get_image()
	var opaque := image.get_used_rect()
	var source := Image.load_from_file(source_path)
	if _check(source and not source.is_empty(), "%s original PNG is readable" % stats.id):
		if source.detect_alpha() != Image.ALPHA_NONE:
			var source_aspect := _silhouette_bounds(source).size.aspect()
			var normalized_aspect := _silhouette_bounds(image).size.aspect()
			_check(absf(normalized_aspect / source_aspect - 1.0) <= 0.02,
				"%s transparent silhouette maintains its aspect after trimming outer padding" % stats.id)
		else:
			_check(stats.id == &"archmage", "only the supplied archmage needs a matte from its solid original")
	var body_inset := Rect2i(Vector2i.ONE, image.get_size() - Vector2i(2, 2))
	_check(body_inset.encloses(opaque), "%s entire silhouette stays clear of the runtime PNG edge" % stats.id)
	var mask_ok := true
	for side in 2:
		var mask := art.standee_mask_for(side)
		mask_ok = mask_ok and (not mask or mask.get_size() == blue.get_size())
	_check(image.detect_alpha() == Image.ALPHA_BLEND and opaque.has_area() and image.has_mipmaps() and red_image.has_mipmaps() and mask_ok,
		"%s keeps transparent, filtered art and matching optional masks" % stats.id)
	if blue != red:
		image = image.duplicate()
		red_image = red_image.duplicate()
		image.clear_mipmaps()
		red_image.clear_mipmaps()
		image.convert(Image.FORMAT_RGBA8)
		red_image.convert(Image.FORMAT_RGBA8)
		var main_pixels := image.get_data()
		var variant_pixels := red_image.get_data()
		var alpha_equal := true
		var colored := 0
		var kept := 0
		for offset in range(0, main_pixels.size(), 4):
			alpha_equal = alpha_equal and main_pixels[offset + 3] == variant_pixels[offset + 3]
			if main_pixels[offset + 3] >= 192:
				if (main_pixels[offset] != variant_pixels[offset] or main_pixels[offset + 1] != variant_pixels[offset + 1]
						or main_pixels[offset + 2] != variant_pixels[offset + 2]):
					colored += 1
				else:
					kept += 1
		_check(alpha_equal and colored > 0 and kept > colored,
			"%s localized team edit retains the silhouette and most opaque colors" % stats.id)
	var rect := art.standee_rect()
	_check(rect.has_area() and is_equal_approx(rect.size.aspect(), blue.get_size().aspect())
			and (rect.position + rect.size * art.standee_foot_anchor).is_zero_approx()
			and Rect2(0, 0, 1, 1).grow(0.00001).has_point(art.standee_foot_anchor), "%s preserves aspect and a valid normalized origin" % stats.id)
	var wants_hover := stats.id in [&"star_cannon", &"star_queen", &"wuji_sword_immortal"]
	_check((art.hover_height > 0) == wants_hover and (not wants_hover or stats.layer == BattleModel.Stats.GROUND),
		"%s appearance lift leaves the gameplay layer independent" % stats.id)
	if wants_hover and stats.recruitable:
		var kind := model.unit_types.find(stats)
		var unit := BattleModel.Unit.new(42, 0, kind, stats, Vector2(900, 610))
		var figures := Figures.new()
		var lift := art.hover_height
		var lifted_hit := figures.visual_hit_point(unit)
		art.hover_height = 0.0
		var ground_hit := figures.visual_hit_point(unit)
		art.hover_height = lift
		figures.free()
		_check(unit.visual_position() == unit.position and unit.stats.layer == BattleModel.Stats.GROUND
				and lifted_hit.x == ground_hit.x and lifted_hit.y < ground_hit.y,
			"%s ground targeting origin stays planted while its rendered hit anchor is lifted" % stats.id)


func _silhouette_bounds(image: Image) -> Rect2i:
	# The archived PNGs contain nearly invisible fringe outside the authored
	# outline. Compare after applying the import's alpha cutoff to both images.
	var rgba := image.duplicate() as Image
	rgba.clear_mipmaps()
	rgba.convert(Image.FORMAT_RGBA8)
	var pixels := rgba.get_data()
	var width := rgba.get_width()
	var ink := rgba.get_used_rect()
	var left := ink.end.x
	var top := ink.end.y
	var right := ink.position.x
	var bottom := ink.position.y
	for y in range(ink.position.y, ink.end.y):
		for x in range(ink.position.x, ink.end.x):
			if pixels[(y * width + x) * 4 + 3] < 12:
				continue
			left = mini(left, x)
			top = mini(top, y)
			bottom = y + 1
			break
		for x in range(ink.end.x - 1, right - 1, -1):
			if pixels[(y * width + x) * 4 + 3] >= 12:
				right = x + 1
				break
	return Rect2i(left, top, right - left, bottom - top)


func _test_legendary_hero() -> void:
	var model := BattleModel.new()
	var hero := model.unit_types[SWORD_IMMORTAL]
	_check(hero.id == &"wuji_sword_immortal" and hero.minimum_age == AGE.LEGENDARY and hero.is_hero()
			and hero.cost == 0 and hero.population_cost == 7 and hero.recruitable and hero.attack_timing != null
			and hero.intent_limit == 6, "the seven-population legendary hero keeps independent attacks and spends hero progress")
	for side in 2:
		model.crystals[side] = 0
		model.hero_progress[side] = BattleModel.Rules.HERO_PROGRESS_LIMIT
		_check(not model.is_unlocked(side, SWORD_IMMORTAL) and not model.summon(side, SWORD_IMMORTAL)
				and model.hero_progress[side] == BattleModel.Rules.HERO_PROGRESS_LIMIT, "the knight age cannot deploy this legendary hero")
		model._gain_experience(side, 150, &"study")
		var previous_kind := model.auto_kind[side]
		model.set_auto_kind(side, SWORD_IMMORTAL)
		_check(model.is_unlocked(side, SWORD_IMMORTAL) and not model.is_auto_eligible(side, SWORD_IMMORTAL)
				and model.auto_kind[side] == previous_kind, "the legendary hero follows the manual-only hero selection rule")
		_check(model.summon(side, SWORD_IMMORTAL) and model.units.back().kind == SWORD_IMMORTAL
				and model.crystals[side] == 0 and model.hero_progress[side] == 0 and model.population_used(side) == hero.population_cost
				and model.cooldown_left(side, SWORD_IMMORTAL) == model.cooldown_duration(SWORD_IMMORTAL)
				and model.experience[side] == 150 + model.rules.hero_summon_experience,
				"side %d spends its hero opportunity, occupies the configured population and earns the configured deployment experience" % side)
	var rules := BattleModel.Rules.new()
	rules.ai_level = 2 # Only the hard CPU has room for a seven-population hero.
	var opponent := BattleModel.new(rules, true)
	opponent._gain_experience(BattleModel.RED, rules.experience_for_age(AGE.LEGENDARY), &"study")
	opponent.crystals[BattleModel.RED] = 0
	var legal_sword := func(kind: int): return kind == SWORD_IMMORTAL and opponent.can_summon(BattleModel.RED, kind)
	var cpu := opponent._computer
	var decision := BattleModel.Computer.DECISION_SECONDS[2]
	_check(cpu.choose_recruit(decision, opponent.units, legal_sword, 0) == -1,
		"the legendary CPU cannot deploy a hero before earning its opportunity")
	opponent.hero_progress[BattleModel.RED] = BattleModel.Rules.HERO_PROGRESS_LIMIT
	_check(cpu.choose_recruit(decision, opponent.units, legal_sword, 0) == SWORD_IMMORTAL,
		"the hard legendary CPU can select its third hero without spending crystals")


func _test_bench(solo: bool, resolution: Vector2i) -> void:
	var settings := root.get_node("GameSettings")
	settings.solo = solo
	settings.evolution_enabled = true
	settings.preparation_seconds = 30
	settings.battle_rules.assist_preset = BattleModel.Rules.AssistPreset.PRESCHOOL if solo else BattleModel.Rules.AssistPreset.STANDARD
	root.size = resolution
	change_scene_to_file(ARENA)
	if not await _expect_scene(ARENA):
		return
	current_scene.set_physics_process(false)
	var model: BattleModel = current_scene.model
	var dock: Control = current_scene.get_node("SummonDock")
	for era in 3:
		model.crystals.fill(BattleModel.Rules.CRYSTAL_LIMIT)
		model.hero_progress.fill(BattleModel.Rules.HERO_PROGRESS_LIMIT)
		for side in 2:
			model._gain_experience(side, model.rules.experience_for_age(era) - model.experience[side], &"study")
		dock.refresh()
		await process_frame
		var seats: Array[Rect2] = []
		for side in 2:
			var shown := 0
			for kind in model.unit_types.size():
				var stats := model.unit_types[kind]
				var card: Button = dock.card_for(side, kind)
				if stats.minimum_age != era:
					_check(not card.is_visible_in_tree(), "%s is hidden outside its own age" % stats.id)
					continue
				shown += 1
				var area := card.get_global_rect()
				var fits := dock.get_global_rect().encloses(area) and CardArtwork.distinct_row_slot(area, seats)
				seats.append(area)
				var cost := card.get_node_or_null("CrystalCost") as Label
				var meter := card.get_node_or_null("HeroCharge")
				var payment_shown := false
				if stats.is_hero():
					payment_shown = cost == null and meter != null and meter.is_visible_in_tree() and meter.filled == BattleModel.Rules.HERO_PROGRESS_LIMIT
				else:
					payment_shown = meter == null and cost != null and cost.is_visible_in_tree() and cost.text == str(stats.cost)
				_check(fits and card.is_visible_in_tree() and CardArtwork.ink_ratio(card, stats.id, era) >= 0.40
						and stats.display_name in card.accessibility_name and payment_shown,
						"%s has prominent dedicated artwork, its summon requirement and a distinct single-row hit surface for side %d at %s" % [stats.id, side, resolution])
				if kind == SWORD_IMMORTAL:
					_check(card.disabled == (not model.is_human(side)) and stats.is_hero()
							and card.get_node("PopulationCost/Count").text == str(stats.population_cost),
							"the legendary hero is recruitable by humans and displays its population requirement")
			_check(shown == (10 if era == AGE.LEGENDARY else 9)
					and current_scene.panels[side].is_visible_in_tree() == model.is_human(side),
					"%s mode %s shows its age roster and gives math only to humans, team %d" % [resolution, solo, side])
