extends Resource
## Independent native artwork for one action. A SpriteFrames may contain imported
## PNGs or AtlasTextures cut from a sheet. All indices start at zero.

@export var action: StringName = &"attack"
@export var frames: SpriteFrames
@export var animation: StringName = &"attack"
@export_range(0, 255, 1, "or_greater") var hit_frame := 4
@export var foot_anchor := Vector2(0.5, 1.0)
## Optional transparent overlay: paint only cloth/insignia in white or greyscale.
## Use precisely the same frames, dimensions and animation name as the base.
@export var team_mask: SpriteFrames


func is_valid_for(synchronize_hit: bool) -> bool:
	if not frames or not frames.has_animation(animation):
		return false
	var count := frames.get_frame_count(animation)
	if frames.get_animation_speed(animation) <= 0:
		return false
	# A positive battle windup needs at least one pre-contact image.
	if count == 0 or (synchronize_hit and (hit_frame <= 0 or hit_frame >= count)):
		return false
	for i in count:
		if not usable_texture(frames.get_frame_texture(animation, i)):
			return false
	return true


static func usable_texture(texture: Texture2D) -> bool:
	if not texture or texture.get_width() <= 0 or texture.get_height() <= 0:
		return false
	if texture is AtlasTexture:
		var atlas := texture as AtlasTexture
		if not atlas.atlas:
			return false
		if atlas.region.has_area() and not Rect2(Vector2.ZERO, atlas.atlas.get_size()).encloses(atlas.region):
			return false
	return true


func duration() -> float:
	var length := 0.0
	for index in frames.get_frame_count(animation):
		length += frames.get_frame_duration(animation, index)
	return length / frames.get_animation_speed(animation)


func mask_for(index: int, size: Vector2) -> Texture2D:
	if not team_mask or not team_mask.has_animation(animation):
		return null
	if team_mask.get_frame_count(animation) != frames.get_frame_count(animation):
		return null
	var texture := team_mask.get_frame_texture(animation, index)
	return texture if usable_texture(texture) and texture.get_size() == size else null


func frame_index(elapsed: float, progress: float, hit: float, end: float, synchronize_hit: bool) -> int:
	var count := frames.get_frame_count(animation)
	var total := 0.0
	var contact := 0.0
	for i in count:
		if i == hit_frame:
			contact = total
		total += frames.get_frame_duration(animation, i)
	var position: float
	if synchronize_hit:
		# Warp both sides separately. The first instant of the authored impact
		# frame is exactly the simulation's impact, for any fps or frame count.
		if progress + 1e-9 >= hit:
			position = lerpf(contact, total, clampf((progress - hit) / (end - hit), 0.0, 1.0))
		else:
			position = contact * clampf(progress / hit, 0.0, 1.0)
	else:
		position = maxf(0, elapsed) * frames.get_animation_speed(animation)
		if frames.get_animation_loop(animation):
			position = fposmod(position, total)
	var boundary := 0.0
	for i in count:
		boundary += frames.get_frame_duration(animation, i)
		if position < boundary:
			return i
	return count - 1
