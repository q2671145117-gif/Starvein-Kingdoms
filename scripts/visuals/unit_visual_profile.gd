extends Resource
## Appearance only. Replacing this resource never changes a unit's battle stats.
const Clip = preload("res://scripts/visuals/unit_visual_clip.gd")
const SkillVisual := preload("res://scripts/visuals/unit_skill_visual.gd")

@export var unit_id: StringName
@export var template: StringName = &"sword_slash"
@export var pose_times := PackedFloat32Array([0, 6, 12, 16, 18, 24, 33, 39])
@export_range(1, 64, 1) var hit_pose := 4
@export_range(0.1, 2.0, 0.05) var amplitude := 1.0
@export_range(0.01, 10.0, 0.01) var scale_factor := 1.0
@export var foot_offset := Vector2.ZERO
@export var weapon_anchor := Vector2(15, -32)
@export var effect_anchor := Vector2(18, -35)
@export var effect_color := Color("#ffe8a2")
@export var blue_tint := Color("#2478b2")
@export var red_tint := Color("#b7494c")
@export var clips: Array[Clip] = []
## Production files can be independently replaceable .tres clips. Keeping these
## references soft isolates a damaged artwork dependency to its own action.
@export var clip_paths: Dictionary[StringName, String] = {}
## Keys are skill_performed IDs. Each visual may supply either or both clips.
@export var skill_visuals: Dictionary[StringName, SkillVisual] = {}
@export var summon_portrait: Texture2D
var _loaded_clips: Dictionary[String, Clip] = {}


func has_valid_poses() -> bool:
	if hit_pose <= 0 or hit_pose >= pose_times.size() - 1:
		return false
	for i in range(1, pose_times.size()):
		if pose_times[i] <= pose_times[i - 1]:
			return false
	return true


func artwork(action: StringName) -> Clip:
	for clip in clips:
		if clip and clip.action == action and clip.is_valid_for(action == &"attack"):
			return clip
	var path: String = clip_paths.get(action, "")
	if not path.is_empty():
		if not _loaded_clips.has(path):
			_loaded_clips[path] = load(path) as Clip if ResourceLoader.exists(path) else null
		var clip := _loaded_clips[path]
		if clip and clip.action == action and clip.is_valid_for(action == &"attack"):
			return clip
	return null


func skill_visual(skill: StringName) -> SkillVisual:
	return skill_visuals.get(skill)


func skill_body(skill: StringName) -> Clip:
	var visual := skill_visual(skill)
	if visual and visual.body_clip and visual.body_clip.is_valid_for(false):
		return visual.body_clip
	return null
