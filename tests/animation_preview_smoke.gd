extends "res://tests/smoke.gd"

const PreviewScene := preload("res://scenes/dev/unit_animation_preview.tscn")
const Viewer := preload("res://scripts/dev/unit_animation_preview.gd")
const Animator := preload("res://scripts/visuals/unit_animation.gd")
const Stats := preload("res://scripts/combat/unit_stats.gd")
const VisualClip := preload("res://scripts/visuals/unit_visual_clip.gd")
const SkillVisual := preload("res://scripts/visuals/unit_skill_visual.gd")
const Figures := preload("res://scripts/combat/battle_figures.gd")


func _run() -> void:
	var preview: Viewer = PreviewScene.instantiate()
	root.add_child(preview)
	preview.set_process(false)
	var units: OptionButton = preview.get_node("%Unit")
	var actions: OptionButton = preview.get_node("%Action")
	var sides: OptionButton = preview.get_node("%Team")
	var source: OptionButton = preview.get_node("%Source")
	var speed: OptionButton = preview.get_node("%Speed")
	var pause: Button = preview.get_node("%Pause")
	var progress: HSlider = preview.get_node("%Progress")
	var impact: Button = preview.get_node("%Impact")
	var readout: Label = preview.get_node("%Readout")
	_check(units.item_count == 28, "developer viewer lists all 28 combat-ready units")
	var seen := {}
	for i in units.item_count:
		_choose(units, i)
		var stats := preview.roster.unit_types[preview.kind]
		seen[stats.id] = true
		_check(units.get_item_text(i) == stats.display_name and preview.canvas.profile.unit_id == stats.id,
				"picker loads the battle visual profile for %s" % stats.id)
		if stats.id == &"wuji_sword_immortal":
			_check(stats.recruitable and not preview.canvas.airborne and _action_index(actions, &"fly") < 0,
				"the sword immortal hovers visually and uses the ground combat profile")
		var casts := stats.id in [&"archmage", &"elf_queen", &"templar", &"phoenix", &"star_queen", &"wuji_sword_immortal"]
		var skills: bool = stats.id in [&"sharpshooter", &"magic_swordsman", &"thunder_giant", &"star_cannon", &"dragon_king"]
		var extra_cast := stats.id in [&"mage", &"priest", &"magic_swordsman", &"frost_mage", &"fire_spirit", &"thunder_giant", &"dragon_king"]
		var extra_skill := stats.id in [&"fire_spirit", &"archmage", &"elf_queen", &"templar", &"phoenix", &"star_queen", &"wuji_sword_immortal"]
		_check(_action_matches(actions, &"cast", casts, extra_cast or preview.canvas.profile.artwork(&"cast") != null),
				"%s offers and labels its live and test-only spell poses correctly" % stats.id)
		_check(_action_matches(actions, &"skill", skills, extra_skill or preview.canvas.profile.artwork(&"skill") != null),
				"%s offers and labels its live and test-only special attacks correctly" % stats.id)
		for key in [&"idle", &"walk", &"attack", &"hit", &"die"]:
			if not _check(_action_index(actions, key) >= 0, "%s can preview %s" % [stats.id, key]):
				continue
			_choose(actions, _action_index(actions, key))
			preview._process(0.05)
			var expected: StringName = &"idle" if key == &"attack" and not stats.attack_timing else key
			_check(preview.canvas.action == expected and preview.elapsed > 0, "%s plays %s" % [stats.id, key])
	_check(seen.size() == 28, "unit choices are unique")
	_choose(units, units.get_item_index(Stats.Kind.SWORDSMAN))
	_check(not preview.canvas.airborne and _action_index(actions, &"fly") == -1, "ground swordsman has no flight option")
	_choose(actions, _action_index(actions, &"attack"))
	var stats := preview.roster.unit_types[preview.kind]
	_check(is_equal_approx(preview.cycle, 1.0), "viewer reads the swordsman's actual attack period")
	_check("原画动作" in readout.text and "第 1 帧" in readout.text and preview.canvas.profile.active_motion(),
			"default uses the formal sword illustration with the pilot's initial pose")
	_choose(source, 3)
	_check("静态原图" in readout.text and not preview.canvas.profile.active_motion()
			and preview.canvas.profile.standee_for(0) == Animator.profile_for(&"swordsman").standee_for(0),
			"the same formal painting can be compared directly, without mesh deformation")
	_choose(source, 0)
	impact.pressed.emit()
	_check("原画动作" in readout.text and "第 5 帧" in readout.text and "命中 0.30 秒" in readout.text,
			"the formal sword swing reaches its fifth pose at real contact")
	var archive := source.get_item_index(2)
	if not _check(source.item_count >= 3, "the original sword artwork remains available as a separate preview source"):
		preview.free()
		_finish()
		return
	_choose(source, archive)
	var shared_hit := stats.attack_timing.hit_ratio
	impact.pressed.emit()
	_check(not preview.playing and pause.button_pressed, "jump to contact pauses the viewer")
	_check(is_equal_approx(preview.elapsed, 0.3) and is_equal_approx(preview.canvas.progress, shared_hit),
			"contact button seeks to simulation contact time")
	var contact_readout := readout.text
	_check("旧版素材" in contact_readout and "第 11 帧" in contact_readout and "命中 0.30 秒" in contact_readout,
			"swordsman contact reports frame eleven of the imported sprite attack at 0.30 seconds")
	_choose(sides, 1)
	_check(preview.canvas.side == 1 and is_equal_approx(preview.elapsed, 0.3) and readout.text == contact_readout,
			"red team preserves the imported contact pose and time")
	preview._process(3.0)
	_check(is_equal_approx(preview.elapsed, 0.3) and readout.text == contact_readout,
			"paused viewer holds the imported sprite pose")
	progress.value = 0.2999
	_check("第 10 帧" in readout.text and "前摇" in readout.text,
			"scrubbing before contact shows the final imported windup frame")
	progress.value = 0.52
	_check(is_equal_approx(preview.elapsed, 0.52), "paused viewer scrubs to chosen progress")
	_choose(source, 1)
	impact.pressed.emit()
	_check(preview.canvas.force_vector and "矢量绘制" in readout.text and "第 5 帧" in readout.text
			and "命中 0.30 秒" in readout.text, "forced vector attack keeps its fifth pose at the same impact time")
	_choose(source, archive)
	_check(not preview.canvas.force_vector and "旧版素材" in readout.text, "imported sword attack can be restored")
	for action: StringName in [&"idle", &"walk"]:
		_choose(actions, _action_index(actions, action))
		_check("旧版素材" in readout.text and "第 1 帧" in readout.text,
				"swordsman %s shows the single imported rest pose" % action)
	for action: StringName in [&"hit", &"die"]:
		_choose(actions, _action_index(actions, action))
		_check("静态原图" in readout.text and "第 1 帧" in readout.text,
				"swordsman %s uses the existing rest image without inventing frames" % action)
		_choose(source, 1)
		_check("矢量绘制" in readout.text, "swordsman %s retains the forced vector fallback" % action)
		_choose(source, archive)
	_choose(source, 0)
	_choose(actions, _action_index(actions, &"attack"))
	var engine_speed := Engine.time_scale
	_choose(speed, 0)
	pause.button_pressed = false
	preview._process(0.4)
	_check(is_equal_approx(preview.elapsed, 0.1) and Engine.time_scale == engine_speed, "quarter speed affects only preview time")
	_check(is_equal_approx(stats.attack_timing.hit_ratio, shared_hit) and preview.roster.units.is_empty()
			and preview.roster.match_time == 0.0, "no simulated combat or shared resource changes from preview controls")
	_choose(units, units.get_item_index(Stats.Kind.LIGHT_CAVALRY))
	_check(_action_index(actions, &"charge") >= 0, "cavalry exposes charge preview")
	_choose(units, units.get_item_index(Stats.Kind.DRAGON_KING))
	_check(preview.canvas.airborne and _action_index(actions, &"fly") >= 0 and _action_index(actions, &"skill") >= 0, "flying hero exposes supported special actions")
	_choose(units, units.get_item_index(Stats.Kind.THUNDER_GIANT))
	_check(_action_index(actions, &"skill") >= 0, "chain lightning exposes the supported skill pose")
	_choose(units, units.get_item_index(Stats.Kind.PRIEST))
	_check(_action_index(actions, &"cast") >= 0, "healer exposes casting")
	_choose(actions, _action_index(actions, &"attack"))
	_check(is_equal_approx(preview.cycle, preview.roster.unit_types[Stats.Kind.PRIEST].interval),
			"preview inherits the healer interval exception")
	# An artist can still inspect a clip even if the shipped unit has no such event.
	_choose(units, units.get_item_index(Stats.Kind.SWORDSMAN))
	var authored := VisualClip.new()
	authored.action = &"cast"
	authored.animation = &"cast"
	authored.frames = SpriteFrames.new()
	authored.frames.add_animation(&"cast")
	authored.frames.add_frame(&"cast", GradientTexture2D.new())
	preview.canvas.profile.clips.push_front(authored)
	preview._select_unit(Stats.Kind.SWORDSMAN)
	var artist_option := _action_index(actions, &"cast")
	if _check(artist_option >= 0, "an explicitly authored extra action stays available for isolated inspection"):
		_choose(actions, artist_option)
		_check(preview.canvas.profile.artwork(preview.canvas.action) == authored
				and actions.get_item_text(artist_option).ends_with("（测试用）")
				and "（测试用）" in preview.get_node("%Readout").text, "the configured SpriteFrames play and remain labeled as test-only")
	preview.canvas.profile.clips.erase(authored)
	await _test_skill_choices(preview)
	await _test_skill_artwork(preview)
	_choose(units, units.get_item_index(Stats.Kind.DRAGON_KING))
	_choose(actions, _action_index(actions, &"breath"))
	for resolution in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = resolution
		await process_frame
		await process_frame
		var bounds := preview.get_global_rect()
		_check(preview.canvas.effect.type == Figures.Effect.BREATH and bounds.encloses(preview.canvas.get_global_rect())
				and bounds.encloses(actions.get_global_rect()) and bounds.encloses(impact.get_global_rect())
				and bounds.encloses(preview.get_node("%Readout").get_global_rect()),
				"named skill viewer, timeline and controls fit %s" % resolution)
	preview.free()
	_finish()


func _test_skill_choices(preview: Viewer) -> void:
	var roster_events := {
		&"sharpshooter": [&"piercing"], &"magic_swordsman": [&"cleave"],
		&"archmage": [&"barrier", &"storm"], &"elf_queen": [&"blessing", &"ward"],
		&"templar": [&"barrier"], &"thunder_giant": [&"chain"], &"phoenix": [&"rebirth"],
		&"star_cannon": [&"siege"], &"dragon_king": [&"breath"], &"star_queen": [&"blessing"],
		&"wuji_sword_immortal": [&"sword_array", &"sword_guard"],
	}
	var units: OptionButton = preview.get_node("%Unit")
	var actions: OptionButton = preview.get_node("%Action")
	var teams: OptionButton = preview.get_node("%Team")
	for i in units.item_count:
		_choose(units, i)
		var unit_id := preview.roster.unit_types[preview.kind].id
		var expected: Array = roster_events.get(unit_id, [])
		var shown: Array[StringName] = []
		for j in actions.item_count:
			var key: StringName = actions.get_item_metadata(j)
			if not Viewer.ActionNames.has(key):
				shown.append(key)
		_check(shown.size() == expected.size() and shown.all(func(id): return id in expected),
				"%s offers its own named skill events" % unit_id)
		for skill: StringName in expected:
			var index := _action_index(actions, skill)
			if not _check(index >= 0, "%s can isolate event %s" % [unit_id, skill]):
				continue
			_choose(actions, index)
			_choose(teams, 0)
			preview._process(0.05)
			await process_frame
			var blue := preview.canvas.effect as Figures.VisualEffect
			_check(preview.canvas.body_skill == skill and preview.canvas.action == Animator.skill_action(skill)
					and blue != null and preview.get_node("%Impact").disabled, "%s samples the right body action and effect" % skill)
			_choose(teams, 1)
			await process_frame
			var red := preview.canvas.effect as Figures.VisualEffect
			_check(blue != null and red != null and blue.side == 0 and red.side == 1
					and is_equal_approx(blue.start.x, -red.start.x) and is_equal_approx(blue.end.x, -red.end.x),
					"%s previews the matching world geometry for both sides" % skill)
	_check(preview.roster.units.is_empty() and preview.roster.match_time == 0, "viewing all skills leaves battle time and state untouched")


func _test_skill_artwork(preview: Viewer) -> void:
	var units: OptionButton = preview.get_node("%Unit")
	var actions: OptionButton = preview.get_node("%Action")
	var teams: OptionButton = preview.get_node("%Team")
	var source: OptionButton = preview.get_node("%Source")
	var progress: HSlider = preview.get_node("%Progress")
	_choose(units, units.get_item_index(Stats.Kind.ARCHMAGE))
	var profile := Animator.profile_for(&"archmage")
	var previous := profile.skill_visual(&"storm")
	var storm := SkillVisual.new()
	storm.body_clip = _one_frame_clip(4)
	storm.effect_clip = _one_frame_clip(1)
	storm.anchor = SkillVisual.Anchor.CASTER
	storm.direction = SkillVisual.Direction.CASTER_FACING
	profile.skill_visuals[&"storm"] = storm
	_choose(teams, 0)
	_choose(actions, _action_index(actions, &"storm"))
	await process_frame
	_check(Animator.artwork_for(profile, preview.canvas.action, false, preview.canvas.body_skill) == storm.body_clip
			and preview.canvas.effect.artwork == storm.effect_clip and is_equal_approx(preview.cycle, 1.0),
			"storm animates its dedicated 0.25s body and 1s effect on the same preview clock")
	_check(not preview.canvas.effect.start.is_zero_approx() and preview.canvas.effect.artwork_transform.origin.is_zero_approx(),
			"caster-anchored art stays at the caster while the sample storm lands on a remote target")
	progress.value = 0.75
	_choose(teams, 1)
	await process_frame
	_check(preview.canvas.action == &"idle" and preview.canvas.body_skill == &"" and preview.canvas.effect.age == 0.75
			and preview.canvas.effect.artwork_transform.x.x < 0, "longer effect keeps its time and mirrors after the body ends")
	_choose(source, 1)
	_check(preview.canvas.force_vector and not preview.canvas.effect.artwork and is_equal_approx(preview.cycle, 0.65),
			"forcing vector art also switches the world effect and its clock")
	_choose(source, 0)
	_choose(actions, _action_index(actions, &"barrier"))
	_check(preview.canvas.effect.artwork != storm.effect_clip
			and Animator.artwork_for(profile, preview.canvas.action, false, preview.canvas.body_skill) != storm.body_clip,
			"a second spell of this same unit does not borrow the first spell's art")
	_choose(actions, _action_index(actions, &"cast"))
	_check(preview.canvas.body_skill == &"" and preview.canvas.effect == null,
			"the original generic cast workbench remains available without a skill effect")
	if previous:
		profile.skill_visuals[&"storm"] = previous
	else:
		profile.skill_visuals.erase(&"storm")


func _one_frame_clip(fps: float) -> VisualClip:
	var clip := VisualClip.new()
	clip.frames = SpriteFrames.new()
	clip.frames.add_animation(clip.animation)
	clip.frames.set_animation_speed(clip.animation, fps)
	clip.frames.add_frame(clip.animation, GradientTexture2D.new())
	return clip


func _choose(picker: OptionButton, index: int) -> void:
	picker.select(index)
	picker.item_selected.emit(index)


func _action_index(picker: OptionButton, key: StringName) -> int:
	for index in picker.item_count:
		if picker.get_item_metadata(index) == key:
			return index
	return -1


func _action_matches(picker: OptionButton, key: StringName, live: bool, extra: bool) -> bool:
	var index := _action_index(picker, key)
	if not live and not extra:
		return index < 0
	var label: String = Viewer.ActionNames[key] if live else "%s（测试用）" % Viewer.ActionNames[key]
	return index >= 0 and picker.get_item_text(index) == label
