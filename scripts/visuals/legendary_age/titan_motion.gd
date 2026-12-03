extends RefCounted
## The ordinary attack, gait, and reactions come from separately painted complete poses.
const Animator := preload("res://scripts/visuals/unit_animation.gd")
const Sheet := preload("res://scripts/visuals/registered_pose_sheet.gd")


static func frame_for(id: StringName, action: StringName, elapsed: float, progress: float, hit: float, end: float) -> int:
	var profile := Animator.profile_for(id)
	var sheet := profile.painted_actions.get(action) as Sheet
	return sheet.frame_for(action, elapsed, progress, hit, end) if sheet else 0


static func weapon_point(profile: Resource, action: StringName, elapsed: float, progress: float, hit: float, end: float) -> Vector2:
	var sheet := profile.painted_actions.get(action) as Sheet
	if sheet and sheet.release_uvs.size() == sheet.frame_count:
		return sheet.release_point(sheet.frame_for(action, elapsed, progress, hit, end))
	return profile.weapon_anchor
