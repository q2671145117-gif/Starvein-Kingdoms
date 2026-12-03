extends RefCounted
## Read-only adapter shared by the battle and the developer preview.
## Canvas coordinates have the origin at the feet and face right before mirroring.
const Unit = preload("res://scripts/combat/unit.gd")
const Figure = preload("res://scripts/combat/unit_portrait.gd")
const Profile = preload("res://scripts/visuals/unit_visual_profile.gd")
const Clip = preload("res://scripts/combat/attack_clip.gd")
const ACTIONS: Array[StringName] = [&"idle", &"walk", &"attack", &"hit", &"die", &"cast", &"skill", &"charge", &"fly"]
static var _profiles: Dictionary[StringName, Profile] = {}


static func profile_for(id: StringName) -> Profile:
	if not _profiles.has(id):
		var path := "res://resources/visuals/units/%s.tres" % id
		var profile: Profile
		if ResourceLoader.exists(path):
			profile = load(path) as Profile
		if not profile:
			profile = Profile.new()
			profile.unit_id = id
		_profiles[id] = profile
	return _profiles[id]


static func artwork_for(profile: Profile, action: StringName, force_vector := false, skill: StringName = &"") -> Profile.Clip:
	if not profile or force_vector:
		return null
	if skill != &"" and action == skill_action(skill):
		var dedicated := profile.skill_body(skill)
		if dedicated:
			return dedicated
	if profile.prefers_standee(action):
		return null
	return profile.artwork(action)


## Coordinates in the right-facing painting. The caller applies the same foot
## anchor and team transform as the body. A missing rig uses the profile anchor.
static func weapon_point(profile: Profile, elapsed: float, progress: float, hit: float, end: float,
		local_target := Vector2.INF) -> Vector2:
	var attack := profile.painted_actions.get(&"attack") as Profile.RegisteredPoseSheet
	if attack and attack.release_uvs.size() == attack.frame_count:
		return attack.release_point(attack.frame_for(&"attack", elapsed, progress, hit, end))
	var motion := profile.active_motion()
	if motion:
		if local_target.is_finite() and motion.has_method(&"weapon_point_aimed"):
			return motion.weapon_point_aimed(profile, progress, hit, end, local_target)
		if motion.has_method(&"weapon_point"):
			return motion.weapon_point(profile, &"attack", elapsed, progress, hit, end)
		if motion.has_method(&"release_anchor"):
			return motion.release_anchor(profile)
		if motion.has_method(&"staff_anchor"):
			return motion.staff_anchor(profile, &"attack", elapsed, progress, hit, end)
	return profile.weapon_anchor


static func skill_release_point(profile: Profile, skill: StringName) -> Vector2:
	var motion := profile.active_motion()
	if motion and motion.has_method(&"skill_release_anchor"):
		return motion.skill_release_anchor(profile, skill)
	return profile.effect_anchor


static func uses_standee(profile: Profile, action: StringName, force_vector := false, skill: StringName = &"") -> bool:
	return not force_vector and profile.standee_for(0) != null and not artwork_for(profile, action, false, skill)


## Separate casts share one body but keep the released effects independent.
static func has_named_pose(profile: Profile, skill: StringName) -> bool:
	if profile.skill_body(skill):
		return true
	var motion := profile.active_motion()
	return motion != null and motion.has_method(&"draw_named_actor")


static func action_duration(action: StringName, profile: Profile = null, force_vector := false,
		skill: StringName = &"") -> float:
	if action != &"attack":
		var clip := artwork_for(profile, action, force_vector, skill)
		if clip:
			return clip.duration()
		if profile and not force_vector and action in [&"idle", &"fly"]:
			var sheet := profile.painted_actions.get(action) as Profile.RegisteredPoseSheet
			if sheet:
				return sheet.duration
	match action:
		&"hit": return 0.28
		&"die": return 0.63
		&"cast", &"skill": return 0.55
		&"charge": return 0.48
	return 1.0


## Active windup and follow-through keep their own clock even when a skill or
## hit occurs. Those events still show their independent rings and hit flashes.
static func skill_action(skill: StringName) -> StringName:
	return &"cast" if skill in [&"barrier", &"ward", &"blessing", &"storm", &"rebirth", &"sword_array", &"sword_guard"] else &"skill"


static func action_for(unit: Unit, active_skill: StringName = &"") -> StringName:
	if unit.hp <= 0:
		return &"die"
	if unit.attack_phase == Unit.AttackPhase.WINDUP or unit.attack_phase == Unit.AttackPhase.FOLLOW_THROUGH:
		return &"attack"
	if active_skill != &"":
		return skill_action(active_skill)
	if unit.hurt_flash > 0:
		return &"hit"
	if unit.moving and unit.charge_run > 0:
		return &"charge"
	if unit.stats.layer == Unit.Stats.AIR:
		if unit.stats.id == &"wyvern" and not unit.moving:
			return &"idle"
		return &"fly"
	return &"walk" if unit.moving else &"idle"


static func _pose(profile: Profile, progress: float, hit: float, end: float) -> float:
	if not profile.has_valid_poses():
		return Figure.sword_pose_frame(progress, hit, end)
	var times: Array[float] = []
	times.assign(profile.pose_times)
	return Clip.sample_frame(progress, hit, end, times, profile.hit_pose)


static func frame_for(profile: Profile, action: StringName, elapsed: float, progress: float,
		hit_ratio: float, end_ratio: float, force_vector := false, skill: StringName = &"") -> float:
	var clip := artwork_for(profile, action, force_vector, skill)
	if clip:
		return clip.frame_index(elapsed, progress, hit_ratio, end_ratio, action == &"attack")
	if not force_vector and profile.standee_for(0):
		var sheet := profile.painted_actions.get(action) as Profile.RegisteredPoseSheet
		if sheet:
			return sheet.frame_for(action, elapsed, progress, hit_ratio, end_ratio)
		var motion := profile.active_motion()
		if motion and motion.has_method(&"frame_for"):
			return motion.frame_for(action, elapsed, progress, hit_ratio, end_ratio, 0.0)
		return 0.0
	if action == &"attack":
		return _pose(profile, progress, hit_ratio, end_ratio)
	if action in [&"skill", &"cast"]:
		return 7.0 * clampf(elapsed / action_duration(action), 0, 1)
	return 0.0


static func _template_frame(profile: Profile, progress: float, hit: float, end: float) -> float:
	var pose := _pose(profile, progress, hit, end)
	if not profile.has_valid_poses():
		return pose
	if pose <= profile.hit_pose:
		return 4.0 * pose / profile.hit_pose
	return 4.0 + 3.0 * (pose - profile.hit_pose) / (profile.pose_times.size() - 1 - profile.hit_pose)


static func actor_transform(profile: Profile, foot: Vector2, facing: float, zoom: float,
		action: StringName, elapsed: float, force_vector := false, skill: StringName = &"") -> Transform2D:
	var scale := zoom * profile.scale_factor
	var base := Transform2D(Vector2(facing * scale, 0), Vector2(0, scale), foot)
	base = base.translated_local(profile.foot_offset)
	if artwork_for(profile, action, force_vector, skill) or (not force_vector and profile.standee_for(0)):
		return base
	var fraction := clampf(elapsed / action_duration(action), 0, 1)
	match action:
		&"hit":
			return base.translated_local(Vector2(-3.0 * (1.0 - fraction), 0)).rotated_local(-0.12 * (1.0 - fraction))
		&"die":
			return base.translated_local(Vector2(0, -8.0 * fraction)).scaled_local(Vector2.ONE * maxf(0.01, 1.0 - fraction))
		&"charge":
			return base.rotated_local(0.09)
	return base


static func draw_actor(canvas: CanvasItem, profile: Profile, kind: int, side: int, action: StringName,
		elapsed: float, progress: float, hit_ratio: float, end_ratio: float, stride := 0.0,
		force_vector := false, skill: StringName = &"", hurt_flash := -1.0, local_target := Vector2.INF) -> bool:
	var clip := artwork_for(profile, action, force_vector, skill)
	var texture: Texture2D
	var mask: Texture2D
	var rect := Rect2()
	var tint := Color.WHITE
	if clip:
		var index := clip.frame_index(elapsed, progress, hit_ratio, end_ratio, action == &"attack")
		texture = clip.frames.get_frame_texture(clip.animation, index)
		rect = Rect2(-texture.get_size() * clip.foot_anchor, texture.get_size())
		mask = clip.mask_for(index, rect.size)
		if hurt_flash > 0 and profile.standee_for(side):
			tint = standee_tint(&"", elapsed, hurt_flash)
	elif not force_vector:
		texture = profile.standee_for(side)
		if texture:
			rect = profile.standee_rect()
			mask = profile.standee_mask_for(side)
			tint = standee_tint(action, elapsed, hurt_flash)
			var sheet := profile.painted_actions.get(action) as Profile.RegisteredPoseSheet
			var motion := profile.active_motion()
			if sheet:
				var frame := sheet.frame_for(action, elapsed, progress, hit_ratio, end_ratio)
				sheet.draw_frame(canvas, side, frame, tint)
				if motion and motion.has_method(&"draw_registered_overlay"):
					motion.draw_registered_overlay(canvas, profile, side, action, elapsed, progress, frame, tint)
				return true
			if action == &"attack" and local_target.is_finite() and motion:
				if motion.has_method(&"draw_aimed_striding_actor"):
					if motion.draw_aimed_striding_actor(canvas, profile, side, elapsed, progress,
							hit_ratio, end_ratio, stride, tint, local_target):
						return true
				elif motion.has_method(&"draw_aimed_actor"):
					if motion.draw_aimed_actor(canvas, profile, side, elapsed, progress, hit_ratio, end_ratio, tint, local_target):
						return true
			if motion and not skill.is_empty() and action == skill_action(skill) and motion.has_method(&"draw_named_actor"):
				if motion.draw_named_actor(canvas, profile, side, skill, elapsed, tint):
					return true
			if motion and motion.has_method(&"draw_actor") and motion.draw_actor(canvas, profile, side, action, elapsed, progress, hit_ratio, end_ratio, stride, tint):
				return true
	if texture:
		canvas.draw_texture_rect(texture, rect, false, tint)
		if mask:
			canvas.draw_texture_rect(mask, rect, false, tint * (profile.blue_tint if side == 0 else profile.red_tint))
		return true
	if action == &"attack":
		var frame := _template_frame(profile, progress, hit_ratio, end_ratio)
		Figure.draw_attack(canvas, side, kind, stride, profile.template, frame, profile.amplitude)
	elif action in [&"skill", &"cast"]:
		var phase := clampf(elapsed / action_duration(action), 0, 1)
		Figure.draw_attack(canvas, side, kind, stride, profile.template, 7.0 * phase, profile.amplitude)
		canvas.draw_arc(profile.effect_anchor, 3.0 + 9.0 * phase, 0, TAU, 20, Color(profile.effect_color, 1.0 - phase), 2.0, true)
	else:
		Figure.draw_figure(canvas, side, kind, stride)
	return false


## The model's brief hit flash also reaches the body during a locked attack.
## Alpha/tint only; the static illustration keeps its silhouette and foot point.
static func standee_tint(action: StringName, elapsed: float, hurt_flash := -1.0) -> Color:
	if action == &"die":
		return Color(1, 1, 1, 1.0 - clampf(elapsed / action_duration(action), 0, 1))
	var flash := hurt_flash
	if hurt_flash < 0 and action == &"hit":
		flash = 1.0 - elapsed / action_duration(action)
	return Color.WHITE.lerp(Color(1.0, 0.87, 0.69, 0.73), clampf(flash, 0.0, 1.0))
