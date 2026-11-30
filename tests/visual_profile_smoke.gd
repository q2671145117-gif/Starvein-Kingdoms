extends "res://tests/smoke.gd"
## Synthetic clip edge cases and the imported swordsman artwork use the same renderer.
const Animator := preload("res://scripts/visuals/unit_animation.gd")
const Profile := preload("res://scripts/visuals/unit_visual_profile.gd")
const VisualClip := preload("res://scripts/visuals/unit_visual_clip.gd")
const SkillVisual := preload("res://scripts/visuals/unit_skill_visual.gd")
const Figures := preload("res://scripts/combat/battle_figures.gd")
const U := BattleModel.Unit
const S := BattleModel.Stats

class FormationProbe extends Figures:
	var painted: Array[U] = []

	func _draw() -> void:
		painted.clear()
		super()

	func _draw_unit(unit: U) -> void:
		painted.append(unit)
		super(unit)

class DrawProbe extends Node2D:
	var profile: Profile
	var sources: Array[bool] = []

	func _draw() -> void:
		sources.clear()
		for action: StringName in [&"idle", &"attack", &"walk"]:
			sources.append(Animator.draw_actor(self, profile, S.Kind.SWORDSMAN, 1, action, 0.1, 0.3, 0.3, 0.65))
		sources.append(Animator.draw_actor(self, profile, S.Kind.SWORDSMAN, 0, &"idle", 0, 0, 0.3, 0.65, 0, true))


func _picture() -> Texture2D:
	var image := Image.create_empty(16, 8, false, Image.FORMAT_RGBA8)
	image.fill(Color("#456789"))
	return ImageTexture.create_from_image(image)


func _clip(action: StringName, count: int, hit: int, texture: Texture2D) -> VisualClip:
	var clip := VisualClip.new()
	clip.action = action
	clip.animation = action
	clip.hit_frame = hit
	clip.frames = SpriteFrames.new()
	clip.frames.add_animation(action)
	clip.frames.set_animation_speed(action, 8)
	for i in count:
		# Unequal exposure times exercise the real SpriteFrames duration weights.
		clip.frames.add_frame(action, texture, 2.0 if i % 3 == 0 else 1.0)
	return clip


func _run() -> void:
	var profile := Profile.new()
	var original := _picture()
	var tile := AtlasTexture.new()
	tile.atlas = original
	tile.region = Rect2(8, 0, 8, 8)
	var idle := _clip(&"idle", 3, 0, original)
	profile.clips.append(idle)
	_check(profile.artwork(&"idle") == idle and profile.artwork(&"attack") == null,
			"one authored action replaces itself and leaves a missing attack procedural")
	_check(Animator.action_duration(&"idle", profile) == 0.5, "native clip uses relative frame lengths and fps")
	_check(Animator.frame_for(profile, &"idle", 0.25, 0, 0.3, 0.65) == 1
			and Animator.frame_for(profile, &"idle", 0.5, 0, 0.3, 0.65) == 0, "native sequence advances and loops at its configured speed")
	for pair: Vector2i in [Vector2i(8, 4), Vector2i(12, 6), Vector2i(16, 8)]:
		var clip := _clip(&"attack", pair.x, pair.y, tile)
		profile.clips.append(clip)
		_check(profile.artwork(&"attack") == clip, "%d atlas frames are usable" % pair.x)
		_check(Animator.frame_for(profile, &"attack", 100, 0.29999, 0.3, 0.65) == pair.y - 1,
				"%d frames keep the release out of the windup" % pair.x)
		_check(Animator.frame_for(profile, &"attack", 0, 0.3, 0.3, 0.65) == pair.y,
				"%d frames release on the simulation clock independently of elapsed wall time" % pair.x)
		_check(Animator.frame_for(profile, &"attack", 0, 0.65, 0.3, 0.65) == pair.x - 1,
				"%d frames finish their follow-through at movement recovery" % pair.x)
		profile.clips.erase(clip)
	var invalid := _clip(&"attack", 4, 9, original)
	profile.clips.append(invalid)
	_check(profile.artwork(&"attack") == null and profile.artwork(&"idle") == idle,
			"invalid native hit frame falls back only for the attack")
	invalid.hit_frame = 0
	_check(profile.artwork(&"attack") == null and profile.artwork(&"idle") == idle,
			"a clip starting on contact cannot display a hit during windup")
	invalid.hit_frame = 2
	var broken := AtlasTexture.new()
	broken.atlas = original
	broken.region = Rect2(15, 7, 8, 8)
	invalid.frames.set_frame(&"attack", 0, broken)
	_check(profile.artwork(&"attack") == null and not VisualClip.usable_texture(AtlasTexture.new()),
			"damaged atlas and empty sheet fall back before drawing")
	profile.clip_paths[&"walk"] = "res://resources/visuals/missing_walk.tres"
	_check(profile.artwork(&"walk") == null and profile.artwork(&"idle") == idle,
			"a missing external action does not invalidate another imported action")
	_check(idle.mask_for(0, original.get_size()) == null, "unmasked areas keep the original texture color")
	idle.team_mask = _clip(&"idle", 3, 0, original).frames
	_check(idle.mask_for(0, original.get_size()) == original and idle.mask_for(0, Vector2(1, 1)) == null,
			"only a correctly aligned separate team-color region is eligible for tinting")
	_test_external_clip()
	var probe := DrawProbe.new()
	probe.profile = profile
	root.add_child(probe)
	await process_frame
	await process_frame
	_check(probe.sources == [true, false, false, false],
			"CanvasItem uses the valid sprite, damaged/missing-action fallback and forced vector path")
	probe.free()
	await _test_standee()
	_test_departure_depth()
	await _test_dense_draw()
	_test_swordsman_artwork()
	_test_directions(profile)
	_test_skill_artwork()
	_test_live_state()
	_test_healing_feedback(false)
	_test_healing_feedback(true)
	_finish()


func _test_standee() -> void:
	var profile := Profile.new()
	var base := _picture()
	var red := _picture()
	var mask := _picture()
	profile.standee_texture = base
	profile.standee_team_mask = mask
	profile.standee_height = 40
	profile.standee_foot_anchor = Vector2(0.25, 0.75)
	_check(profile.standee_for(1) == base and profile.standee_mask_for(0) == mask and profile.standee_mask_for(1) == mask,
			"one illustration supports aligned, optional team masks on both sides")
	profile.standee_red_texture = red
	_check(profile.standee_for(1) == red and profile.standee_mask_for(1) == null and profile.standee_mask_for(0) == mask,
			"a dedicated red version has priority over its recoloring mask")
	profile.standee_red_texture = GradientTexture2D.new()
	_check(profile.standee_for(1) == base and profile.standee_mask_for(1) == mask,
			"a mismatched red canvas safely falls back to the matching base and mask")
	profile.standee_team_mask = AtlasTexture.new()
	_check(not profile.standee_mask_for(0) and profile.standee_rect() == Rect2(-20, -30, 80, 40),
			"bad optional mask leaves the proportional size and normalized foot unchanged")
	profile.clips.append(_clip(&"attack", 4, 2, base))
	var probe := DrawProbe.new()
	probe.profile = profile
	root.add_child(probe)
	await process_frame
	await process_frame
	_check(probe.sources == [true, true, true, false] and Animator.uses_standee(profile, &"idle")
			and not Animator.uses_standee(profile, &"attack") and not Animator.uses_standee(profile, &"walk", true),
			"live canvas prefers the attack clip, falls back to static art and respects forced-vector mode")
	probe.free()
	var foot := Vector2(540, 650)
	var mirrored := Transform2D(Vector2.LEFT, Vector2.DOWN, foot)
	for action: StringName in [&"walk", &"charge", &"hit", &"die"]:
		_check(Animator.actor_transform(profile, foot, -1, 1, action, 0.17).is_equal_approx(mirrored),
				"static %s keeps its anchored foot and silhouette while facing left" % action)
	_check(Animator.standee_tint(&"attack", 0.0, 1.0) != Color.WHITE
			and Animator.standee_tint(&"attack", 0.0, 0.0) == Color.WHITE,
			"taking a hit in an attack windup changes tint without changing the action")
	var duration := Animator.action_duration(&"die")
	_check(Animator.standee_tint(&"die", 0.0).a == 1.0 and is_equal_approx(Animator.standee_tint(&"die", duration / 2).a, 0.5)
			and Animator.standee_tint(&"die", duration).a == 0.0, "departure fades steadily on the presentation clock")
	profile.standee_texture = null
	profile.standee_texture_path = "res://resources/visuals/missing_static_art.png"
	_check(not profile.standee_for(0) and not Animator.uses_standee(profile, &"idle") and profile.artwork(&"attack") != null,
			"a lost optional illustration preserves valid sibling clips and the procedural fallback")
	_check(Figures.health_bar_rect(profile, 0, false, 0) == Rect2(-16, -68, 32, 5),
			"units without static art keep their established health bar")


func _test_departure_depth() -> void:
	var model := BattleModel.new()
	var profile := model.unit_types[S.Kind.KNIGHT]
	var front := U.new(1, 0, S.Kind.KNIGHT, profile, Vector2(630, 620))
	var back := U.new(2, 1, S.Kind.KNIGHT, profile, Vector2(630, 597))
	var flyer := U.new(3, 1, S.Kind.GRIFFIN, model.unit_types[S.Kind.GRIFFIN], Vector2(630, 570))
	model.units.assign([flyer, front])
	var figures := Figures.new()
	figures.bind(model)
	model.unit_removed.emit(back)
	_check(figures._drawing_order() == [back, front, flyer] and model.units == [flyer, front],
			"fading units remain sorted by layer and foot depth without altering simulation order")
	figures.free()


func _test_dense_draw() -> void:
	var model := BattleModel.new()
	var figures := FormationProbe.new()
	var kinds: Array[int] = []
	for kind in model.unit_types.size():
		if model.unit_types[kind].recruitable:
			kinds.append(kind)
	for i in 120:
		var kind := kinds[i % kinds.size()]
		var at := Vector2(840 + (i % 8) * 26, 650 - (i % 5) * 13)
		model.units.append(U.new(i + 1, i % 2, kind, model.unit_types[kind], at))
	var initial := model.units.duplicate()
	figures.bind(model)
	root.add_child(figures)
	figures.advance_visuals(1.0 / 60.0)
	await process_frame
	await process_frame
	var seen := {}
	var in_depth_order := true
	var previous: U
	for unit in figures.painted:
		seen[unit] = true
		if previous:
			if previous.stats.layer != unit.stats.layer:
				in_depth_order = in_depth_order and previous.stats.layer < unit.stats.layer
			elif previous.position.y != unit.position.y:
				in_depth_order = in_depth_order and previous.position.y < unit.position.y
			else:
				in_depth_order = in_depth_order and previous.serial < unit.serial
		previous = unit
	_check(figures.painted.size() == 120 and seen.size() == 120 and initial.all(func(u): return seen.has(u)),
			"all 120 live units pass through the normal draw call once, including the front row")
	_check(in_depth_order and model.units == initial, "crowded rows paint from rear to front and air last without reordering the simulation")
	figures.free()


func _test_external_clip() -> void:
	var folder := "user://visual-profile-test-%d" % OS.get_process_id()
	DirAccess.make_dir_absolute(folder)
	var path := folder.path_join("walk.tres")
	var clip := _clip(&"walk", 2, 0, GradientTexture2D.new())
	var profile := Profile.new()
	profile.clip_paths[&"walk"] = path
	_check(ResourceSaver.save(clip, path) == OK and profile.artwork(&"walk") != null,
			"a separately saved native clip can be mounted by action without changing the battle resource")
	_check(profile.artwork(&"walk").frames.get_frame_count(&"walk") == 2
			and profile.artwork(&"attack") == null, "disk clip preserves both frames and replaces only walk")
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(folder)


func _test_swordsman_artwork() -> void:
	var profile := Animator.profile_for(&"swordsman")
	var attack := profile.artwork(&"attack")
	var tile_size := Vector2(128, 96)
	var atlas_size := Vector2(896, 192)
	var anchor := Vector2(64, 80)
	if not _check(attack != null and attack.frames.get_frame_count(&"attack") == 14
			and attack.hit_frame == 10 and not attack.frames.get_animation_loop(&"attack"),
			"shipped sword attack has fourteen non-looping frames and contacts on frame eleven"):
		return
	_check((attack.foot_anchor * tile_size).is_equal_approx(anchor), "sword attack keeps the authored foot pivot")
	for index in 14:
		var column := index % 7
		var row := floori(index / 7.0)
		var cell := Rect2(Vector2(column, row) * tile_size, tile_size)
		var texture := attack.frames.get_frame_texture(&"attack", index) as AtlasTexture
		var mask := attack.mask_for(index, tile_size) as AtlasTexture
		_check(texture != null and mask != null and texture.filter_clip and mask.filter_clip
				and texture.region == cell and mask.region == cell
				and texture.atlas.get_size() == atlas_size and mask.atlas.get_size() == atlas_size,
				"sword attack frame %d and its team mask use the same clipped atlas cell" % (index + 1))
	for action: StringName in [&"idle", &"walk"]:
		var rest := profile.artwork(action)
		_check(rest != null and rest.frames.get_frame_count(action) == 1 and rest.frames.get_animation_loop(action)
				and (rest.foot_anchor * tile_size).is_equal_approx(anchor)
				and rest.frames.get_frame_texture(action, 0) == attack.frames.get_frame_texture(&"attack", 0)
				and rest.mask_for(0, tile_size) == attack.mask_for(0, tile_size),
				"sword %s reuses the first attack cell with its matching team color" % action)
	_check(Animator.uses_standee(profile, &"hit") and Animator.uses_standee(profile, &"die")
			and Animator.uses_standee(profile, &"attack") and Animator.artwork_for(profile, &"attack", true) == null,
			"the new character sheet stays consistent in battle while the archived animation remains separately mounted")
	var backup := profile.duplicate() as Profile
	backup.standee_texture = null
	backup.standee_texture_path = ""
	var archived := backup.standee_for(0)
	_check(archived == attack.frames.get_frame_texture(&"attack", 0) and backup.standee_mask_for(1) == attack.mask_for(0, tile_size)
			and backup.standee_rect() == Rect2(-anchor, tile_size), "the original static body, mask and feet survive an unavailable new texture")
	var body := profile.standee_for(0)
	var rect := profile.standee_rect()
	var ink_top := rect.position.y + body.get_image().get_used_rect().position.y * rect.size.y / body.get_height()
	_check(is_equal_approx(Figures.health_bar_rect(profile, 0, false, 0).end.y, ink_top - 6.0),
			"swordsman's bar clears the visible head rather than the transparent top of its cell")
	var timing := BattleModel.new().unit_types[S.Kind.SWORDSMAN].attack_timing
	var hit := timing.hit_ratio
	var recover := timing.follow_through_end_ratio
	_check(attack.frame_index(0, hit - 0.00001, hit, recover, true) == 9
			and attack.frame_index(0, hit, hit, recover, true) == 10
			and attack.frame_index(0, recover, hit, recover, true) == 13,
			"shipped art advances to frame eleven at impact and reaches its final pose by recovery")


func _test_directions(profile: Profile) -> void:
	profile.foot_offset = Vector2(2, -3)
	profile.scale_factor = 1.5
	var foot := Vector2(500, 600)
	var blue := Animator.actor_transform(profile, foot, 1, 2.0, &"attack", 0)
	var red := Animator.actor_transform(profile, foot, -1, 2.0, &"attack", 0)
	var blue_weapon := blue * profile.weapon_anchor - foot
	var red_weapon := red * profile.weapon_anchor - foot
	_check(blue_weapon.x == -red_weapon.x and blue_weapon.y == red_weapon.y and blue.origin.y == 591,
			"mirror is local to the foot including weapon anchors, display scale and offsets")


func _test_live_state() -> void:
	var model := BattleModel.new()
	var stats := model.unit_types[S.Kind.SWORDSMAN]
	var unit := U.new(90, 0, S.Kind.SWORDSMAN, stats, Vector2(600, 600))
	model.units.append(unit)
	var figures := Figures.new()
	figures.bind(model)
	unit.moving = true
	figures.advance_visuals(0.1)
	_check(figures._actors[unit].action == &"walk", "battle maps motion to the shared walk action")
	model.skill_performed.emit(unit, &"storm")
	figures.advance_visuals(0.05)
	_check(figures._actors[unit].action == &"cast", "a real independent spell event can select cast")
	unit.hurt_flash = 0.9
	unit.begin_attack(null, 1, 1.0)
	unit.cooldown = 0.7
	figures.advance_visuals(0.01)
	_check(figures._actors[unit].action == &"attack" and Figures.sword_pose_for(unit) == 4.0,
			"attack contact retains priority over simultaneous movement, pending skill and hit flash")
	var old_clock := figures._clock
	model.paused = true
	figures.advance_visuals(1.0)
	_check(figures._clock == old_clock and Figures.sword_pose_for(unit) == 4.0, "pause freezes clip and independent event clocks")
	model.paused = false
	figures.advance_visuals(0.1)
	_check(figures._clock > old_clock and unit.cooldown == 0.7 and unit.hp == stats.max_hp,
			"resuming advances the view without changing the combat clock or health")
	unit.hp = 0
	_check(Animator.action_for(unit, &"barrier") == &"die", "death has first priority")
	model.units.erase(unit)
	model.unit_removed.emit(unit)
	_check(figures._departing.has(unit) and not figures._actors.has(unit), "defeat removes the live attack and starts a death visual")
	figures.advance_visuals(0.7)
	_check(figures._departing.is_empty(), "finished death visual releases the removed unit")
	model.winner = 0
	old_clock = figures._clock
	figures.advance_visuals(1)
	_check(figures._clock == old_clock, "settlement freezes the presentation clock")
	figures.reset_visuals()
	_check(figures._clock == 0 and figures._actors.is_empty() and figures._departing.is_empty()
			and figures._effects.is_empty(), "restart removes every pending presentation action and effect")
	figures.free()


func _test_healing_feedback(lethal: bool) -> void:
	var rules := BattleModel.Rules.new()
	rules.preparation_seconds = 0
	rules.castle_defense_enabled = false
	var model := BattleModel.new(rules)
	model.auto_enabled.assign([false, false])
	var priest := U.new(1, 0, S.Kind.PRIEST, model.unit_types[S.Kind.PRIEST], Vector2(630, 600))
	var patient := U.new(2, 0, S.Kind.SWORDSMAN, model.unit_types[S.Kind.SWORDSMAN], Vector2(710, 600))
	model.units.assign([priest, patient])
	patient.hp = 3 if lethal else patient.stats.max_hp - 3
	_ready_at_contact(model, priest, patient)
	if lethal:
		var enemy := U.new(3, 1, S.Kind.SWORDSMAN, model.unit_types[S.Kind.SWORDSMAN], Vector2(749, 600))
		model.units.append(enemy)
		_ready_at_contact(model, enemy, patient)
	var figures := Figures.new()
	figures.bind(model)
	var released: Array[int] = []
	var recipients: Array[U] = []
	var amounts: Array[float] = []
	model.attacked.connect(func(_side: int, kind: int, _start: Vector2, _end: Vector2):
		if kind == S.Kind.PRIEST: released.append(kind))
	model.health_restored.connect(func(unit: U, amount: float):
		recipients.append(unit)
		amounts.append(amount))
	model.step(1.0 / 60.0)
	var green := 0
	for effect in figures._effects:
		if effect.type == Figures.Effect.HEAL:
			green += 1
	_check(released.size() == 1, "ordinary release still fires once on the healing step (lethal=%s)" % lethal)
	if lethal:
		_check(patient.hp == 0 and not model.units.has(patient) and amounts.is_empty() and green == 0,
				"lethal damage on the healing step prevents both restoration and the green cross")
	else:
		_check(patient.hp == patient.stats.max_hp and recipients == [patient] and amounts == [3.0] and green == 1,
				"capped healing reports the actual three HP once and creates one green cross")
	figures.free()


func _ready_at_contact(model: BattleModel, source: U, target: U) -> void:
	var cycle := model.normal_attack_cycle(source.stats)
	source.begin_attack(target, -1, cycle)
	source.cooldown = cycle * (1.0 - source.stats.attack_timing.hit_ratio) + 1.0 / 60.0


func _test_skill_artwork() -> void:
	var rules := BattleModel.Rules.new()
	rules.preparation_seconds = 0
	rules.castle_defense_enabled = false
	var model := BattleModel.new(rules)
	model.auto_enabled.assign([false, false])
	var caster := U.new(1, 0, S.Kind.ARCHMAGE, model.unit_types[S.Kind.ARCHMAGE], Vector2(650, 600))
	var guard := U.new(2, 0, S.Kind.TEMPLAR, model.unit_types[S.Kind.TEMPLAR], Vector2(690, 600))
	model.units.assign([caster, guard])
	for i in 3:
		model.units.append(U.new(i + 3, 1, S.Kind.KNIGHT, model.unit_types[S.Kind.KNIGHT], Vector2(746, 558 + i * 42)))
	caster.hp = 80
	guard.hp = 30
	for unit in model.units:
		unit.cooldown = 30.0
	var profile := Animator.profile_for(caster.stats.id)
	var saved_visuals := profile.skill_visuals.duplicate()
	var picture := _picture()
	var barrier := SkillVisual.new()
	barrier.body_clip = _clip(&"barrier", 2, 0, picture)
	var storm := SkillVisual.new()
	storm.body_clip = _clip(&"storm", 3, 0, picture)
	storm.effect_clip = _clip(&"storm", 4, 0, picture)
	barrier.effect_clip = _clip(&"barrier", 2, 0, picture)
	barrier.anchor = SkillVisual.Anchor.CASTER
	barrier.direction = SkillVisual.Direction.CASTER_FACING
	barrier.scale = Vector2(2.0, 3.0)
	barrier.offset = Vector2(14, -22)
	profile.skill_visuals[&"barrier"] = barrier
	profile.skill_visuals[&"storm"] = storm
	_check(Animator.artwork_for(profile, &"cast", false, &"barrier") == barrier.body_clip
			and Animator.artwork_for(profile, &"cast", false, &"storm") == storm.body_clip
			and Animator.artwork_for(profile, &"cast", true, &"storm") == null,
			"one caster resolves two independent action clips and permits forced vector preview")
	var figures := Figures.new()
	root.add_child(figures)
	figures.bind(model)
	# Both allied kinds trigger a barrier on the same step. Only the archmage has artwork.
	# Also lock its timed ordinary attack before the skill events arrive.
	_ready_at_contact(model, caster, model.units[2])
	model.step(1.0 / 60.0)
	var effects := figures._effects.filter(func(e): return e.type == Figures.Effect.MAGIC_RING)
	_check(effects.size() == 3 and effects[0].artwork == barrier.effect_clip
			and effects[1].artwork == storm.effect_clip and effects[2].artwork == null,
			"real concurrent effects resolve by caster and skill, with only the unconfigured templar drawing procedurally")
	if effects.size() == 3:
		var caster_zoom := Figures.battle_zoom(caster.stats) * profile.scale_factor
		var painted_foot := figures._body_foot(caster)
		_check(painted_foot.y > Figures.Basin.unit_foot(caster).y
				and effects[0].artwork_transform.origin.is_equal_approx(painted_foot + barrier.offset * caster_zoom)
				and effects[0].artwork_transform.x.is_equal_approx(Vector2(2, 0) * caster_zoom)
				and effects[0].artwork_transform.y.is_equal_approx(Vector2(0, 3) * caster_zoom)
				and effects[0].duration == barrier.effect_clip.duration(),
				"authored effect follows the castle frontage projection with its original local offset, scale and duration")
	figures.advance_visuals(0.01)
	var actor := figures._actors[caster]
	_check(actor.action == &"attack" and actor.pending_skills == [&"barrier", &"storm"],
			"immediate skill effects preserve ordinary contact and queue both dedicated body actions")
	var hp := model.units[2].hp
	model.paused = true
	var age := figures._effects[0].age
	figures.advance_visuals(3.0)
	_check(figures._effects[0].age == age and actor.pending_skills.size() == 2, "pause freezes both effect and body queue")
	model.paused = false
	caster.clear_attack()
	figures.advance_visuals(0.01)
	_check(actor.skill == &"barrier" and actor.action == &"cast" and actor.skill_since == figures._clock,
			"the first distinct body clip starts when the unit can leave the timed swing")
	figures.advance_visuals(barrier.body_clip.duration() + 0.01)
	_check(actor.skill == &"storm" and actor.action == &"cast" and actor.pending_skills.is_empty()
			and model.units[2].hp == hp, "the next authored cast plays without changing the already settled health")
	figures.reset_visuals()
	_check(figures._effects.is_empty() and figures._actors.is_empty(), "restart discards pending clips and world effects")
	figures.free()

	storm.anchor = SkillVisual.Anchor.PATH_CENTER
	storm.direction = SkillVisual.Direction.ALONG_PATH
	var at := storm.effect_transform(Vector2.ZERO, Vector2(80, 0), Vector2(80, 40), -1)
	_check(at.origin == Vector2(80, 20) and at.x.is_equal_approx(Vector2.DOWN),
			"path midpoint and heading follow the actual event endpoints")
	var mirrored := barrier.effect_transform(Vector2(200, 100), Vector2.ZERO, Vector2.RIGHT, -1)
	_check(mirrored.origin == Vector2(186, 78) and mirrored.x == Vector2(-2, 0),
			"caster-facing effects mirror both the offset and texture")
	storm.effect_clip.frames.set_frame(&"storm", 0, AtlasTexture.new())
	var missing := Figures.make_skill_effect(profile, &"storm", 0, Vector2.ZERO, Vector2.ZERO, 80.0, 1.0)
	var forced := Figures.make_skill_effect(profile, &"barrier", 0, Vector2.ZERO, Vector2.ZERO, 34.0, 1.0, true)
	_check(not missing.artwork and not forced.artwork and missing.type == Figures.Effect.MAGIC_RING,
			"damaged artwork and forced vector mode both use the existing procedural effect")
	profile.skill_visuals.assign(saved_visuals)
