extends "res://tests/smoke.gd"
## Real knight-era pictures, their optional clip overrides and the live summoning scene.
const Animator := preload("res://scripts/visuals/unit_animation.gd")
const Figures := preload("res://scripts/combat/battle_figures.gd")
const ViewScale := preload("res://resources/visuals/battle_view_scale.tres")
const CastleLayout := preload("res://scripts/visuals/castle_visual_layout.gd")
const CastleDefense := preload("res://scripts/combat/castle_defense_view.gd")
const CardArtwork := preload("res://tests/fixtures/card_artwork.gd")
const ARENA := "res://scenes/combat/kingdom_battle.tscn"
const IDS: Array[StringName] = [&"swordsman", &"knight", &"spearman", &"archer", &"light_cavalry",
	&"crossbowman", &"catapult", &"captain", &"sharpshooter"]
const DT := 1.0 / 60.0


func _run() -> void:
	var model := BattleModel.new()
	var roster: Array[StringName] = []
	for stats in model.unit_types:
		var art := Animator.profile_for(stats.id)
		if stats.minimum_age == BattleModel.Rules.Age.KNIGHT:
			roster.append(stats.id)
			_test_profile(stats, art)
		else:
			_check(art.standee_for(0) and art.standee_for(1), "%s has the formal other-era body on both teams" % stats.id)
	_check(roster.size() == IDS.size() and IDS.all(func(id): return roster.has(id)), "all nine knight seats have been exercised")
	await _test_arena()
	_finish()


func _test_profile(stats: BattleModel.Stats, art: Animator.Profile) -> void:
	var id := stats.id
	var blue := art.standee_for(0)
	var red := art.standee_for(1)
	if not _check(blue != null and red != null, "%s resolves imported body textures on both sides" % id):
		return
	if id == &"swordsman":
		var attack := art.artwork(&"attack")
		if _check(attack != null, "the original sword clip is still available independently of the new static body"):
			var original := load("res://resources/visuals/clips/swordsman/rest_texture.tres") as Texture2D
			var cloth := load("res://resources/visuals/clips/swordsman/rest_mask.tres") as Texture2D
			_check(attack.frames.get_frame_count(attack.animation) == 14 and attack.hit_frame == 10
					and original == attack.frames.get_frame_texture(attack.animation, 0)
					and cloth == attack.mask_for(0, original.get_size()),
					"the archived sword clip keeps its first-cell rest art, contact frame and original team mask")
	else:
		var archived_blue := load("res://assets/art/units/%s/standee.png" % id) as Texture2D
		var archived_red := load("res://assets/art/units/%s/standee_red.png" % id) as Texture2D
		_check(blue.resource_path == "res://assets/art/units/%s/formal.png" % id
				and red.resource_path == "res://assets/art/units/%s/formal_red.png" % id and blue != red
				and art.standee_mask_for(1) == null and archived_blue and archived_red,
				"%s has matching formal team images and both intact previous standees" % id)
		_test_source(id, archived_blue, archived_red)

	var rect := art.standee_rect()
	var anchor := rect.position + rect.size * art.standee_foot_anchor
	_check(anchor.is_zero_approx() and is_equal_approx(rect.size.aspect(), blue.get_size().aspect())
			and rect.size == blue.get_size() * (art.standee_height / blue.get_height()),
			"%s fits the entire image uniformly about its declared foot" % id)
	_test_ground_contact(art, blue.get_image())
	for side in 2:
		var foot := Vector2(895, 612)
		var facing := 1 if side == 0 else -1
		var body := art.standee_for(side).get_image()
		var top := (art.foot_offset.y + rect.position.y + rect.size.y * body.get_used_rect().position.y / body.get_height()) * art.scale_factor
		var bar := Figures.health_bar_rect(art, side, stats.is_hero(), 0)
		_check(is_equal_approx(bar.end.y, top - 6) and bar.size == (Vector2(44, 7) if stats.is_hero() else Vector2(32, 5)),
				"%s side %d health bar clears the visible ink and retains its hero/ordinary dimensions" % [id, side])
		for action: StringName in [&"idle", &"walk", &"attack", &"hit", &"die"]:
			var transform := Animator.actor_transform(art, foot, facing, 1, action, 0.13)
			var expected_foot := foot + Vector2(facing, 1) * art.foot_offset * art.scale_factor
			_check((transform * anchor).is_equal_approx(expected_foot)
					and transform.x.is_equal_approx(Vector2(facing * art.scale_factor, 0))
					and transform.y.is_equal_approx(Vector2(0, art.scale_factor)),
					"%s side %d uses a stable mirrored foot during %s" % [id, side, action])
			_check(Animator.uses_standee(art, action) and not Animator.uses_standee(art, action, true)
					and Animator.artwork_for(art, action) == null,
					"%s uses its new static body or explicitly forced vector source as selected" % id)


func _test_ground_contact(art: Animator.Profile, image: Image) -> void:
	var foot := art.standee_foot_anchor * Vector2(image.get_size())
	var bottom := -1
	var left := image.get_width()
	var right := -1
	# Ignore transparent/antialiased padding. The ground point may be between
	# feet, wheels or hooves, but must be inside their span and at sole height.
	for y in range(image.get_height() - 1, -1, -1):
		if bottom >= 0 and bottom - y > ceili(image.get_height() * 0.05):
			break
		for x in image.get_width():
			if image.get_pixel(x, y).a >= 0.4:
				bottom = maxi(bottom, y)
				left = mini(left, x)
				right = maxi(right, x + 1)
	var clearance := absf(bottom + 1 - foot.y) * art.standee_height / image.get_height()
	_check(left <= foot.x and foot.x <= right and clearance <= 2.0,
			"%s places its ground anchor among the visible supports, %.2f logical pixels from the sole" % [art.unit_id, clearance])


func _test_source(id: StringName, blue: Texture2D, red: Texture2D) -> void:
	var source := Image.load_from_file("res://art_sources/%s/standee_original.png" % id)
	if not _check(source != null and not source.is_empty(), "%s original is available for the full-weapon outline check" % id):
		return
	var base := blue.get_image()
	var other := red.get_image()
	if not _check(base != null and other != null and base.get_size() == other.get_size(), "%s team silhouettes use the same canvas" % id):
		return
	# The headless texture backend can return the same Image on later reads.
	# Resampling here must not change what the subsequent live crop and HUD see.
	base = base.duplicate()
	other = other.duplicate()
	_check(base.has_mipmaps() and other.has_mipmaps(), "%s has prefiltered versions for both small battlefield bodies and cards" % id)
	var projected_width := float(base.get_height()) * source.get_width() / source.get_height()
	var projected_height := float(base.get_width()) * source.get_height() / source.get_width()
	_check(minf(absf(projected_width - base.get_width()), absf(projected_height - base.get_height())) <= 1.0,
			"%s preserves the proportions of the full source canvas" % id)
	base.convert(Image.FORMAT_RGBA8)
	other.convert(Image.FORMAT_RGBA8)
	var blue_data := base.get_data()
	var red_data := other.get_data()
	var alpha_equal := true
	var changed := 0
	var unchanged := 0
	var warmer := 0
	for i in range(0, blue_data.size(), 4):
		if blue_data[i + 3] != red_data[i + 3]:
			alpha_equal = false
		if blue_data[i + 3] < 192:
			continue
		var dr := red_data[i] - blue_data[i]
		var dg := red_data[i + 1] - blue_data[i + 1]
		var db := red_data[i + 2] - blue_data[i + 2]
		if maxi(absi(dr), maxi(absi(dg), absi(db))) > 8:
			changed += 1
			warmer += int(dr > db)
		else:
			unchanged += 1
	_check(alpha_equal and changed > 0 and unchanged > changed and warmer > changed / 2,
			"%s preserves every alpha byte and the original materials outside a localized red team region" % id)

	# Normalize both complete canvases. A prominent pixel that has no nearby
	# counterpart detects a missing weapon tip as well as a crop, stretch or flip.
	const GRID := 112
	source.resize(GRID, GRID, Image.INTERPOLATE_LANCZOS)
	base.resize(GRID, GRID, Image.INTERPOLATE_LANCZOS)
	var lost := 0
	var added := 0
	for y in GRID:
		for x in GRID:
			if source.get_pixel(x, y).a > 0.70 and not _has_ink(base, x, y):
				lost += 1
			if base.get_pixel(x, y).a > 0.70 and not _has_ink(source, x, y):
				added += 1
	_check(lost == 0 and added == 0, "%s keeps the original facing and full outline, missing/added landmark pixels %d/%d" % [id, lost, added])


func _has_ink(image: Image, x: int, y: int) -> bool:
	for row in range(maxi(0, y - 1), mini(image.get_height(), y + 2)):
		for column in range(maxi(0, x - 1), mini(image.get_width(), x + 2)):
			if image.get_pixel(column, row).a > 0.3:
				return true
	return false


func _test_arena() -> void:
	var settings := root.get_node("GameSettings")
	settings.solo = false
	settings.preparation_seconds = 0
	settings.castle_defense_enabled = true
	settings.battle_rules.assist_preset = BattleModel.Rules.AssistPreset.STANDARD
	for resolution: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = resolution
		change_scene_to_file(ARENA)
		if not await _expect_scene(ARENA):
			return
		current_scene.set_physics_process(false)
		var figures: Figures = current_scene.get_node("BattleView/Figures")
		var toolbar: Control = current_scene.get_node("Toolbar")
		var dock: Control = current_scene.get_node("SummonDock")
		var quiz: Control = current_scene.panels[0]
		var example_card := _card(&"swordsman", 0)
		_check(toolbar.get_global_rect().end.y == 64 and dock.global_position.y == 860
				and current_scene.get_node("PauseButton").size.y == 60
				and quiz.global_position.y == 732 and quiz.size == Vector2(952, 128)
				and quiz.get_node("Choice0").size.is_equal_approx(Vector2(136, 106))
				and CardArtwork.distinct_row_slot(example_card.get_global_rect(), []),
				"the original toolbar and quiz fit above the tall single-row knight slots at %s" % resolution)
		_check(figures.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS,
				"battlefield samples the filtered artwork at %s" % resolution)
		_check_castle_projection(figures, resolution)
		current_scene._restart()
		for stats in current_scene.model.unit_types:
			_check_battle_size(figures, stats, resolution)
		for id in IDS:
			for side in 2:
				var card := _card(id, side)
				_check(card.is_visible_in_tree() and CardArtwork.ink_ratio(card, id) >= 0.40,
					"%s team %d displays the dedicated large illustration at %s" % [id, side, resolution])
				_check_card_labels(card, side, id)
			if resolution.x == 1280:
				await _duel(id)


func _check_castle_projection(figures: Figures, resolution: Vector2i) -> void:
	var model: BattleModel = current_scene.model
	var guard: CastleDefense = current_scene.get_node("BattleView/CastleDefense")
	var projection := root.get_final_transform() * guard.get_global_transform_with_canvas()
	var playable := root.get_final_transform() * Rect2(0, 64, 1920, 666)
	var expected_scale := 2.85
	var blue := projection * CastleLayout.bounds(BattleModel.BLUE)
	var red := projection * CastleLayout.bounds(BattleModel.RED)
	var blue_visible := blue.intersection(playable)
	var red_visible := red.intersection(playable)
	_check(blue.size.is_equal_approx(red.size) and blue_visible.size.is_equal_approx(red_visible.size)
			and blue.position.x < playable.position.x and red.end.x > playable.end.x
			and blue.position.y < playable.position.y and red.position.y < playable.position.y
			and red_visible.position.x - blue_visible.end.x > playable.size.x * 0.4
			and blue.end.y < playable.end.y and red.end.y < playable.end.y,
			"both forts are clipped symmetrically and leave the center and touch controls clear at %s" % resolution)
	for side in 2:
		var facing := 1.0 if side == BattleModel.BLUE else -1.0
		var profile := CastleLayout.PROFILES[0]
		var fort := CastleLayout.art_transform(side)
		var bounds := CastleLayout.bounds(side)
		var flag := fort * profile.crest
		var badge := fort * Vector2(908, 712) # Crown above the knight gate.
		var pixel_scale := profile.base_width * expected_scale / profile.texture.get_width()
		_check(fort.x.is_equal_approx(Vector2(facing * pixel_scale, 0))
				and fort.y.is_equal_approx(Vector2(0, pixel_scale))
				and bounds.has_point(flag) and bounds.has_point(badge) and flag.y < badge.y,
				"castle %d enlarges both axes equally and keeps its pennant above its era badge at %s" % [side, resolution])
		# Bounds traced on the supplied 1402 × 1122 knight PNG.
		var near := model._castle_edge(side, 545.0)
		var far := model._castle_edge(side, 650.0)
		var from_gate := CastleLayout.gate_impact(side, near)
		var to_gate := CastleLayout.gate_impact(side, far)
		var door := fort * Rect2(806, 854, 196, 218)
		_check(is_equal_approx(from_gate.x, near.x) and is_equal_approx(to_gate.x, far.x) and from_gate.y < to_gate.y
				and door.has_point(from_gate) and door.has_point(to_gate),
				"siege contacts at either depth strike inside the visible gate, side %d" % side)
		for post in BattleModel.Defense.POSTS:
			var kind := BattleModel.Stats.Kind.KNIGHT if post == 0 else BattleModel.Stats.Kind.GRIFFIN
			var at := model._castle_edge(side, 602.0) + Vector2(facing * 126, 0)
			var target := BattleModel.Unit.new(model.units.size(), 1 - side, kind, model.unit_types[kind], at)
			model.units.append(target)
			model.defense._fire(side, post, 0, target)
			var arrow: BattleModel.Defense.Arrow = model.defense.arrows.back()
			var feet := CastleLayout.post_position(side, 0, post)
			var launch := feet + CastleDefense.ARCHER.weapon_anchor * Vector2(facing, 1) * CastleDefense.GUARD_SCALE
			var flight := arrow.duration
			var hp := target.hp
			var begins_on_bow := guard.arrow_tip(arrow).is_equal_approx(launch)
			target.position += Vector2(facing * 8, 5)
			var contact := figures.visual_hit_point(target)
			arrow.elapsed = flight * 0.5
			var midpoint := guard.arrow_tip(arrow)
			arrow.elapsed = flight
			var arrives := guard.arrow_tip(arrow).is_equal_approx(contact)
			_check(bounds.has_point(feet) and begins_on_bow and arrives and midpoint.y < (launch.y + contact.y) * 0.5
					and contact.y < figures._body_foot(target).y and arrow.duration == flight and target.hp == hp,
					"side %d post %d draws from its painted bow to its moving ground or flying target on the existing arc" % [side, post])
			model.attacked.emit(1 - side, kind, target.visual_position(), far)
			_check(figures._effects.back().end.is_equal_approx(to_gate), "a live troop siege effect ends inside castle %d's arch" % side)


func _check_battle_size(figures: Figures, stats: BattleModel.Stats, resolution: Vector2i) -> void:
	var art := Animator.profile_for(stats.id)
	var projection := root.get_final_transform() * figures.get_global_transform_with_canvas()
	var zoom := Figures.battle_zoom(stats)
	var broad := BattleModel.Stats.Tag.LARGE | BattleModel.Stats.Tag.CAVALRY | BattleModel.Stats.Tag.SIEGE
	var large := (stats.tags & broad) != 0 or stats.layer == BattleModel.Stats.AIR
	var expected_zoom := 1.30 * 1.22 if large else 1.45 * 1.35
	if stats.id == &"knight":
		expected_zoom = 1.45 * 1.30
	_check(is_equal_approx(ViewScale.troop_scale(stats), expected_zoom),
			"%s uses its configured infantry, shield or wide-unit scale" % stats.id)
	for side in 2:
		var foot := Vector2(550 if side == 0 else 1370, 610)
		var facing := 1.0 if side == 0 else -1.0
		var body := projection * figures.battle_body_transform(art, foot, facing, zoom, &"idle", 0.0)
		var relative_width := body.x.length() / (projection.x.length() * art.scale_factor)
		var expected_foot := foot + art.foot_offset * Vector2(facing, figures.body_height_scale()) * (art.scale_factor * zoom)
		_check(is_equal_approx(relative_width, expected_zoom)
				and is_equal_approx(body.x.length(), body.y.length()) and signf(body.x.x) == facing
				and body.origin.is_equal_approx(projection * expected_foot),
				"%s team %d at %s retains its foot and aspect at the intended on-screen size" % [stats.id, side, resolution])
		var bar := Figures.health_bar_rect(art, side, stats.is_hero(), 0, figures.body_height_scale(), zoom)
		var old_width := 44.0 if stats.is_hero() else 32.0
		_check(is_equal_approx(bar.size.x, old_width * 1.45) and is_zero_approx(bar.get_center().x),
				"%s team %d keeps its health bar centered and narrow enough for a crowded formation" % [stats.id, side])
		if art.standee_for(side):
			var artwork_inside := true
			var field: Rect2 = current_scene.get_node("BattleView").get_global_rect()
			var toolbar: Rect2 = current_scene.get_node("Toolbar").get_global_rect()
			var visible_field := Rect2(field.position.x, toolbar.end.y, field.size.x, field.end.y - toolbar.end.y)
			var screen_field := root.get_final_transform() * visible_field
			for x in [BattleModel.Unit.FIELD_MIN.x, BattleModel.Unit.FIELD_MAX.x]:
				for y in [BattleModel.Unit.FIELD_MIN.y, BattleModel.Unit.FIELD_MAX.y]:
					var edge := figures.battle_body_transform(art, Vector2(x, y), facing, zoom, &"idle", 0)
					artwork_inside = artwork_inside and screen_field.encloses(projection * edge * art.standee_rect())
			_check(artwork_inside, "%s team %d keeps its entire weapon and feet within the visible field at every boundary" % [stats.id, side])
			var gap := art.standee_top(side) * zoom * projection.x.length() - bar.end.y * projection.y.length()
			_check(is_equal_approx(gap, 6.0 * projection.x.length()),
					"%s team %d health bar clears the enlarged illustration at %s" % [stats.id, side, resolution])


func _check_card_labels(card: Button, side: int, id: StringName) -> void:
	var stats := load("res://resources/units/%s.tres" % id) as BattleModel.Stats
	if stats.is_hero():
		var meter := card.get_node("HeroCharge")
		_check(stats.display_name in card.accessibility_name and meter.is_visible_in_tree()
				and meter.capacity == BattleModel.Rules.HERO_PROGRESS_LIMIT and meter.rotation == 0.0
				and card.get_global_rect().encloses(meter.get_global_rect()) and not card.has_node("CrystalCost"),
				"%s team %d has its upright hero progress counter and accessible name" % [id, side])
		return
	var price := card.get_node("CrystalCost") as Label
	var crystal := card.get_node("CrystalIcon") as Control
	_check(stats.display_name in card.accessibility_name and card.get_node_or_null("UnitName") == null
			and price.text == str(stats.cost) and price.is_visible_in_tree() and price.rotation == 0.0
			and card.get_global_rect().encloses(price.get_global_rect()) and crystal.is_visible_in_tree()
			and card.get_global_rect().encloses(crystal.get_global_rect()) and not crystal.get_global_rect().intersects(price.get_global_rect()),
			"%s team %d has a prominent upright price and retains its accessible name" % [id, side])


func _card(id: StringName, side: int) -> Button:
	return current_scene.find_child(("Blue" if side == 0 else "Red") + String(id).to_pascal_case(), true, false) as Button


func _duel(id: StringName) -> void:
	current_scene._restart()
	var m: BattleModel = current_scene.model
	var figures: Figures = current_scene.get_node("BattleView/Figures")
	m.crystals.fill(BattleModel.Rules.CRYSTAL_LIMIT)
	m.hero_progress.fill(BattleModel.Rules.HERO_PROGRESS_LIMIT)
	current_scene.get_node("SummonDock").refresh()
	var budget := m.crystals.duplicate()
	for side in 2:
		var card := _card(id, side)
		var point := card.get_global_transform_with_canvas() * (card.size * 0.5)
		if side == 0:
			_mouse_button(point, true)
			_mouse_button(point, false)
		else:
			_touch(7, point, true)
			_touch(7, point, false)
	if not _check(m.units.size() == 2 and m.units[0].stats.id == id and m.units[1].stats.id == id,
			"%s enters the real battlefield once per side from mouse and touch" % id):
		return
	var pair: Array[BattleModel.Unit] = m.units.duplicate()
	for u in pair:
		_check(m.crystals[u.side] == budget[u.side] - u.stats.cost and figures._state_for(u).action == &"idle",
				"%s side %d is paid for and originally at rest" % [id, u.side])
		# Both troops begin just outside reach and wounded enough for a short duel.
		var distance := (u.stats.reach + 90.0) * 0.5
		u.position = Vector2(960 + (-distance if u.side == 0 else distance), 610)
		# The captain's opening judgment lands before his ordinary sword attack.
		u.hp = minf(8.0 + u.stats.judgment_damage, u.hp)
	var initial_hp := [pair[0].hp, pair[1].hp]
	var saw_walk := [false, false]
	var saw_attack := [false, false]
	var saw_damage := false
	for _tick in 900:
		m.step(DT)
		figures.advance_visuals(DT)
		for u in m.units:
			var state := figures._state_for(u)
			saw_walk[u.side] = saw_walk[u.side] or state.action in [&"walk", &"charge"]
			saw_attack[u.side] = saw_attack[u.side] or state.action == &"attack"
		saw_damage = saw_damage or pair[0].hp < initial_hp[0] or pair[1].hp < initial_hp[1]
		if not figures._departing.is_empty():
			break
	_check(saw_walk == [true, true] and saw_attack == [true, true] and saw_damage,
			"%s both sides move, enter a real attack and deal damage without appearance input" % id)
	if _check(not figures._departing.is_empty(), "%s actual death reaches the live presentation" % id):
		var fallen: BattleModel.Unit = figures._departing.keys()[0]
		_check(not m.units.has(fallen) and figures._drawing_order().has(fallen), "%s fades at its foot after leaving the army" % id)
		await process_frame
		figures.advance_visuals(Animator.action_duration(&"die") + DT)
		_check(not figures._drawing_order().has(fallen), "%s completes its disappearance on the presentation clock" % id)
