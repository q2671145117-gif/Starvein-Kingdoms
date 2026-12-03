extends Resource
## Full-body drawings registered to the same point on every cell.
## The battle owns the stride, facing, contact time and recovery time.
const Timing := preload("res://scripts/combat/attack_timing.gd")

@export var texture: Texture2D
@export var red_texture: Texture2D
@export_range(1, 64) var columns := 4
@export_range(1, 128) var frame_count := 8
@export var foot_uv := Vector2(0.5, 0.95)
@export_range(1.0, 512.0) var display_height := 60.0
@export_range(1, 127) var contact_frame := 1
## Per-cell position of the actual painted release landmark, if this attack has one.
@export var release_uvs := PackedVector2Array()
## End boundaries of unequal exposures as fractions of a complete idle loop.
@export var idle_boundaries := PackedFloat32Array()
@export_range(0.01, 20.0) var duration := 1.0


func frame_for(action: StringName, elapsed: float, progress: float, hit: float, end: float) -> int:
	var last := frame_count - 1
	if action == &"attack":
		if progress + Timing.BOUNDARY_EPSILON < hit:
			return mini(contact_frame - 1, floori(maxf(progress, 0.0) * contact_frame / maxf(hit, 0.001)))
		var recovery := clampf((progress - hit) / maxf(end - hit, 0.001), 0.0, 1.0)
		return mini(last, contact_frame + floori(recovery * (frame_count - contact_frame)))
	if action in [&"walk", &"charge"]:
		return floori(fposmod(elapsed, 1.0) * frame_count)
	var phase := elapsed / duration
	if action in [&"idle", &"fly"]:
		var cycle := fposmod(phase, 1.0)
		if idle_boundaries.size() == frame_count:
			for i in frame_count:
				if cycle < idle_boundaries[i]:
					return i
		return floori(cycle * frame_count)
	return clampi(floori(phase * frame_count), 0, last)


@warning_ignore("integer_division")
func cell_size() -> Vector2:
	var rows := ceili(float(frame_count) / columns)
	return Vector2(texture.get_width() / columns, texture.get_height() / rows)


func release_point(index: int) -> Vector2:
	var cell := cell_size()
	return (release_uvs[index] - foot_uv) * cell * (display_height / cell.y)


@warning_ignore("integer_division")
func draw_frame(canvas: CanvasItem, side: int, index: int, tint: Color) -> void:
	var atlas := red_texture if side == 1 and red_texture else texture
	var cell := cell_size()
	var size := cell * (display_height / cell.y)
	var region := Rect2(Vector2(index % columns, index / columns) * cell, cell)
	canvas.draw_texture_rect_region(atlas, Rect2(-foot_uv * size, size), region, tint)
