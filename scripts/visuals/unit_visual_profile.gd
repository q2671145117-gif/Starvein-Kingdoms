extends Resource
## Appearance only. Replacing this resource never changes a unit's battle stats.
const Clip = preload("res://scripts/visuals/unit_visual_clip.gd")
const RegisteredPoseSheet := preload("res://scripts/visuals/registered_pose_sheet.gd")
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
@export var hit_anchor := Vector2(0, -27)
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
## Optional stateless painter for an approved flat illustration. The script only
## receives sampled visual data. A future authored clip can replace a single action.
@export var pilot_motion: Script
## Only completed, reviewed actions are bound here. An empty entry retains the existing action.
@export var painted_actions: Dictionary[StringName, RegisteredPoseSheet] = {}
## Foot-local envelope of moving equipment for the F6 workbench only.
@export var motion_preview_bounds := Rect2()
## World distance per full left/right gait cycle. Zero selects action time in seconds.
@export_range(0.0, 300.0, 1.0) var gait_cycle_distance := 0.0
## Right-facing body artwork for actions without a SpriteFrames clip.
@export_group("Static body")
@export var standee_texture: Texture2D
@export var standee_red_texture: Texture2D
@export var standee_team_mask: Texture2D
## Soft references also accept imported PNGs or standalone AtlasTextures.
## A missing optional file then leaves the rest of the profile loadable.
@export_file var standee_texture_path := ""
@export_file var standee_red_texture_path := ""
@export_file var standee_team_mask_path := ""
## Mounted feet, flight origin or floating base in normalized texture coordinates.
@export var standee_foot_anchor := Vector2(0.5, 1.0)
## Logical height of the entire texture, before the profile's scale_factor.
@export_range(1.0, 512.0, 1.0, "or_greater") var standee_height := 60.0
## Optional per-art framing for the large summon card. Negative keeps its default.
@export var standee_card_focus := Vector2(-1.0, -1.0)
@export_range(1.0, 2.0, 0.05) var standee_card_zoom := 1.6
## For artwork with painted charge blades, store hilt UV and tip UV in each entry.
@export var standee_charge_blades := PackedVector4Array()
## Visual lift only. The model owns flight and target masks.
@export_range(0.0, 40.0, 0.5) var hover_height := 0.0
@export_range(0.0, 6.0, 0.25) var hover_bob := 1.5
## Static poses can precede legacy sample clips that use a single still.
@export var standee_preferred_actions: Array[StringName] = []
## Retained artwork remains available when the optional new texture is missing.
@export_file var backup_standee_texture_path := ""
@export_file var backup_standee_red_texture_path := ""
@export_file var backup_standee_team_mask_path := ""
@export var backup_standee_foot_anchor := Vector2(0.5, 1.0)
@export_range(1.0, 512.0, 1.0, "or_greater") var backup_standee_height := 60.0
var _loaded_clips: Dictionary[String, Clip] = {}
var _loaded_textures: Dictionary[String, Texture2D] = {}
var _ink_bounds: Dictionary[Texture2D, Rect2] = {}


func _standee_asset(texture: Texture2D, path: String) -> Texture2D:
	if Clip.usable_texture(texture):
		return texture
	if path.is_empty():
		return null
	if not _loaded_textures.has(path):
		var asset := load(path) as Texture2D if ResourceLoader.exists(path) else null
		_loaded_textures[path] = asset if Clip.usable_texture(asset) else null
	return _loaded_textures[path]


func active_motion() -> Script:
	# An archived fallback texture has different anatomical landmarks.
	return pilot_motion if pilot_motion and _primary_standee() else null


func prefers_standee(action: StringName) -> bool:
	return action in standee_preferred_actions and _primary_standee() != null


func hover_lift(time: float, phase := 0.0) -> float:
	return maxf(0.0, hover_height + sin(time * 4.0 + phase) * hover_bob) if hover_height > 0 else 0.0


func _primary_standee() -> Texture2D:
	return _standee_asset(standee_texture, standee_texture_path) if standee_height > 0 else null


func standee_for(side: int) -> Texture2D:
	var base := _primary_standee()
	if not base:
		return _backup_standee_for(side)
	if side == 1:
		var red := _standee_asset(standee_red_texture, standee_red_texture_path)
		if red and red.get_size() == base.get_size():
			return red
	return base


func standee_mask_for(side: int) -> Texture2D:
	var body := standee_for(side)
	if not body:
		return null
	var mask: Texture2D
	if _primary_standee():
		if side == 1 and body == _standee_asset(standee_red_texture, standee_red_texture_path):
			return null
		mask = _standee_asset(standee_team_mask, standee_team_mask_path)
	else:
		if side == 1 and body == _standee_asset(null, backup_standee_red_texture_path):
			return null
		mask = _standee_asset(null, backup_standee_team_mask_path)
	return mask if mask and mask.get_size() == body.get_size() else null


func _backup_standee_for(side: int) -> Texture2D:
	var base := _standee_asset(null, backup_standee_texture_path)
	if base and side == 1:
		var red := _standee_asset(null, backup_standee_red_texture_path)
		if red and red.get_size() == base.get_size():
			return red
	return base


func standee_rect() -> Rect2:
	var base := standee_for(0)
	if not base:
		return Rect2()
	var primary := _primary_standee()
	var height := standee_height if primary else backup_standee_height
	var anchor := standee_foot_anchor if primary else backup_standee_foot_anchor
	var size := base.get_size() * (height / base.get_height())
	return Rect2(-anchor * size, size)


func preview_body_rect() -> Rect2:
	var bounds := standee_rect()
	if active_motion() and motion_preview_bounds.has_area():
		bounds = bounds.merge(motion_preview_bounds)
	return bounds


## The HUD and summon cards share a single alpha scan per source texture.
func visible_bounds(body: Texture2D) -> Rect2:
	if not body:
		return Rect2()
	if not _ink_bounds.has(body):
		var image := body.get_image()
		var bounds := Rect2(image.get_used_rect()) if image and not image.is_empty() else Rect2()
		_ink_bounds[body] = bounds if bounds.has_area() else Rect2(Vector2.ZERO, body.get_size())
	return _ink_bounds[body]


func standee_top(side: int) -> float:
	var body := standee_for(side)
	if not body:
		return 0
	var rect := standee_rect()
	var top := visible_bounds(body).position.y / body.get_height()
	return (foot_offset.y + rect.position.y + top * rect.size.y) * scale_factor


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
