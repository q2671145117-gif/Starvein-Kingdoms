extends Control
## F6-only viewer. The roster and visual resources are read-only; playback has its own clock.

const Simulation := preload("res://scripts/combat/simulation.gd")
const Stats := preload("res://scripts/combat/unit_stats.gd")
const Animator := preload("res://scripts/visuals/unit_animation.gd")
const Speeds := [0.25, 0.5, 1.0, 2.0]
const ActionNames := {
	&"idle": "待机", &"walk": "移动", &"attack": "普通攻击", &"hit": "受击",
	&"die": "退场", &"cast": "施法", &"skill": "特殊技能", &"charge": "冲锋", &"fly": "飞行",
}
# Positive resolved combat parameters identify the events dispatched by this unit.
const SkillFields := {
	&"piercing": &"piercing_interval", &"cleave": &"cleave_after", &"storm": &"storm_cooldown",
	&"barrier": &"barrier_cooldown", &"blessing": &"blessing_cooldown", &"ward": &"ward_cooldown",
	&"chain": &"chain_cooldown", &"rebirth": &"rebirth_ratio", &"siege": &"siege_charge_cooldown",
	&"breath": &"breath_cooldown", &"sword_guard": &"sword_shield_ratio", &"sword_array": &"volley_waves",
}

@onready var roster := Simulation.new()
@onready var canvas := %Canvas
var kind := Stats.Kind.SWORDSMAN
var action: StringName = &"attack"
var side := Simulation.BLUE
var playing := true
var playback_speed := 1.0
var elapsed := 0.0
var cycle := 1.0
var unit_skills: Array[StringName] = []
var body_duration := 1.0
var _legacy_appearance: Animator.Profile
var _original_painting: Animator.Profile


func _ready() -> void:
	var picker: OptionButton = %Unit
	# Group by the actual ages while preserving the roster IDs expected by the renderer.
	for age in range(3):
		for index in roster.unit_types.size():
			var stats := roster.unit_types[index]
			if stats.minimum_age == age:
				picker.add_item(stats.display_name, index)
	picker.get_popup().max_size = Vector2i(0, 480)
	picker.select(picker.get_item_index(kind))
	picker.item_selected.connect(func(index: int): _select_unit(picker.get_item_id(index)))
	%Team.add_item("蓝方")
	%Team.add_item("红方")
	%Team.item_selected.connect(func(index: int):
		side = index
		_prepare_sample()
		_refresh()
	)
	%Action.item_selected.connect(func(index: int): _select_action(%Action.get_item_metadata(index)))
	%Source.add_item("优先正式素材")
	%Source.add_item("强制矢量绘制")
	%Source.add_item("旧版素材")
	%Source.add_item("静态定稿对照")
	%Source.item_selected.connect(func(_index: int): _reset_clock())
	%Pause.toggled.connect(_set_paused)
	for speed: float in Speeds:
		%Speed.add_item("%s ×" % str(speed))
	%Speed.select(2)
	%Speed.item_selected.connect(func(index: int): playback_speed = Speeds[index])
	%Progress.value_changed.connect(func(value: float):
		elapsed = value * cycle
		_refresh()
	)
	%Impact.pressed.connect(_show_impact)
	_select_unit(kind)


func _select_unit(index: int) -> void:
	kind = index
	var stats := roster.unit_types[kind]
	var profile := Animator.profile_for(stats.id)
	_legacy_appearance = null
	_original_painting = null
	if profile.active_motion():
		_original_painting = profile.duplicate() as Animator.Profile
		_original_painting.pilot_motion = null
		_original_painting.painted_actions = {}
		_original_painting.clips = []
		_original_painting.clip_paths = {}
	%Source.set_item_disabled(3, _original_painting == null)
	if not profile.standee_preferred_actions.is_empty() and not profile.backup_standee_texture_path.is_empty():
		_legacy_appearance = profile.duplicate() as Animator.Profile
		_legacy_appearance.pilot_motion = null
		_legacy_appearance.painted_actions = {}
		_legacy_appearance.standee_texture = null
		_legacy_appearance.standee_texture_path = ""
	%Impact.text = "查看发射点" if stats.sword_speed > 0 else "查看命中点"
	%Source.set_item_disabled(1, not stats.recruitable)
	%Source.set_item_disabled(2, _legacy_appearance == null)
	if %Source.is_item_disabled(%Source.selected):
		%Source.select(0)
	unit_skills.clear()
	if stats.recruitable:
		for skill: StringName in SkillFields:
			if stats.get(SkillFields[skill]) > 0 or (skill == &"blessing" and stats.dome_cooldown > 0):
				unit_skills.append(skill)
	%Action.clear()
	for key: StringName in ActionNames:
		if not stats.recruitable and key != &"idle":
			continue
		var live_action := _supports(stats, key)
		if not live_action and not _has_preview_option(stats, key) and not (profile and profile.artwork(key)):
			continue
		%Action.add_item(ActionNames[key] if live_action else "%s（测试用）" % ActionNames[key])
		%Action.set_item_metadata(%Action.item_count - 1, key)
	for skill in unit_skills:
		# These are the same stable IDs an artist enters in the visual resource.
		%Action.add_item(skill)
		%Action.set_item_metadata(%Action.item_count - 1, skill)
	var chosen := 0
	for i in %Action.item_count:
		if %Action.get_item_metadata(i) == action:
			chosen = i
			break
	%Action.select(chosen)
	_select_action(%Action.get_item_metadata(chosen))


func _supports(stats: Stats, key: StringName) -> bool:
	match key:
		&"idle", &"walk": return stats.layer != Stats.AIR
		# Ordinary spell attacks and heals use "attack". Only skill_performed
		# events select a separate body action through Animator.skill_action().
		&"cast", &"skill":
			for skill in unit_skills:
				if Animator.skill_action(skill) == key:
					return true
			return false
		&"fly": return stats.layer == Stats.AIR
		&"charge": return stats.charge_distance > 0
		_: return true


func _has_preview_option(stats: Stats, key: StringName) -> bool:
	# Keep the existing art workbench poses even when combat uses a different slot.
	match key:
		&"idle", &"walk": return true
		&"cast": return stats.damage_type == Stats.Damage.MAGIC or stats.heal_amount > 0
		&"skill": return stats.secondary_damage > 0 or _supports(stats, &"cast")
		_: return false


func _select_action(key: StringName) -> void:
	action = key
	_reset_clock()


func _reset_clock() -> void:
	_prepare_sample()
	elapsed = 0.0
	_refresh()


func _prepare_sample() -> void:
	var stats := roster.unit_types[kind]
	var profile := _appearance(stats)
	var skill := action if action in unit_skills else &""
	var body := action if skill.is_empty() else Animator.skill_action(skill)
	var force_vector: bool = %Source.selected == 1
	body_duration = (roster.normal_attack_cycle(stats) if action == &"attack"
			else Animator.action_duration(body, profile, force_vector, skill))
	if body in [&"walk", &"charge"] and not force_vector and profile.active_motion() and profile.gait_cycle_distance > 0.0:
		body_duration = profile.gait_cycle_distance / maxf(0.001, stats.speed * roster.rules.movement_scale)
	canvas.prepare_effect(profile, stats, &"" if %Source.selected == 3 else skill, side, force_vector)
	cycle = maxf(body_duration, canvas.effect.duration) if canvas.effect else body_duration


func _appearance(stats: Stats) -> Animator.Profile:
	if %Source.selected == 3 and _original_painting:
		return _original_painting
	return _legacy_appearance if %Source.selected == 2 and _legacy_appearance else Animator.profile_for(stats.id)


func _set_paused(paused: bool) -> void:
	playing = not paused
	%Pause.text = "继续" if paused else "暂停"


func _show_impact() -> void:
	var timing := roster.unit_types[kind].attack_timing
	if action != &"attack" or not timing:
		return
	%Pause.button_pressed = true
	elapsed = timing.hit_ratio * cycle
	_refresh()


func _process(delta: float) -> void:
	if playing:
		elapsed = fposmod(elapsed + delta * playback_speed, cycle)
		_refresh()


func _refresh() -> void:
	var stats := roster.unit_types[kind]
	var timing := stats.attack_timing
	var progress := clampf(elapsed / cycle, 0.0, 1.0)
	var hit := timing.hit_ratio if timing else 0.0
	var end := timing.follow_through_end_ratio if timing else 1.0
	var profile := _appearance(stats)
	var force_vector: bool = %Source.selected == 1
	canvas.profile = profile
	canvas.kind = kind
	canvas.side = side
	canvas.airborne = stats.layer == Stats.AIR
	var skill := action if action in unit_skills else &""
	var displayed_action := action if skill.is_empty() else Animator.skill_action(skill)
	if not skill.is_empty() and elapsed >= body_duration:
		displayed_action = &"fly" if stats.layer == Stats.AIR else &"idle"
		skill = &""
	elif action == &"attack" and not timing:
		displayed_action = &"idle"
	canvas.action = displayed_action
	canvas.body_skill = skill
	canvas.elapsed = (progress if displayed_action in [&"walk", &"charge"] and not force_vector and profile.active_motion()
			and profile.gait_cycle_distance > 0.0 else elapsed)
	canvas.mounted_stride = (fposmod(elapsed * stats.speed * roster.rules.movement_scale / profile.gait_cycle_distance, 1.0)
			if timing and timing.move_during_swing and not force_vector and profile.gait_cycle_distance > 0 else -1.0)
	canvas.progress = progress
	canvas.hit_ratio = hit
	canvas.end_ratio = end
	canvas.force_vector = force_vector
	if canvas.effect:
		canvas.effect.age = elapsed
	canvas.queue_redraw()
	%Progress.set_value_no_signal(progress)
	%Impact.disabled = not timing or action != &"attack"
	var source := "矢量绘制"
	if Animator.artwork_for(profile, displayed_action, force_vector, skill):
		source = "旧版素材" if %Source.selected == 2 else "正式素材"
	elif not force_vector and profile.painted_actions.has(displayed_action):
		source = "整姿画稿"
	elif not force_vector and profile.standee_for(side):
		source = "原画动作" if profile.active_motion() else "静态原图"
	var frame := Animator.frame_for(profile, displayed_action, canvas.elapsed, progress, hit, end, force_vector, skill)
	var action_label: String = %Action.get_item_text(%Action.selected)
	var readout := "%s  ·  %s  ·  第 %d 帧  ·  %.0f%%" % [source, action_label, floori(frame) + 1, progress * 100.0]
	if source == "原画动作" and (displayed_action != &"attack" or not profile.pilot_motion.has_method(&"frame_for")):
		readout = "%s  ·  %s  ·  %.0f%%" % [source, action_label, progress * 100.0]
	if not stats.recruitable:
		readout += "     战斗设计待定"
	if action == &"attack" and timing:
		var phase := "前摇" if progress < hit else ("后摇" if progress < end else "恢复")
		var key_moment := "飞剑发射" if stats.sword_speed > 0 else "命中"
		readout += "     %s  %.2f / %.2f 秒     %s %.2f 秒（%.0f%%）" % [phase, elapsed, cycle, key_moment, hit * cycle, hit * 100.0]
	elif action == &"attack":
		readout += "     即时结算"
	elif canvas.effect:
		var fx := "SpriteFrames" if canvas.effect.artwork else "Vector"
		if canvas.effect.motion and not canvas.effect.artwork:
			fx = "技能贴图"
		if source == "原画动作" and action in [&"sword_array", &"sword_guard"]:
			fx = "剑纹贴图"
		readout += "     FX: %s" % fx
	%Readout.text = readout
