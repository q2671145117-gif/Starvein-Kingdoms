extends RefCounted
## Maps the simulation's windup and follow-through onto a visual clip.
## Key times are authored in clip-local units, independent of simulation seconds.

const Timing := preload("res://scripts/combat/attack_timing.gd")


static func sample_frame(progress: float, hit_ratio: float, end_ratio: float,
		key_times: Array[float], hit_frame_index: int) -> float:
	var last := key_times.size() - 1
	assert(hit_frame_index > 0 and hit_frame_index < last)
	assert(hit_ratio > 0.0 and end_ratio > hit_ratio)
	# Use the same roundoff boundary as the simulation before selecting the hit frame.
	if absf(progress - hit_ratio) <= Timing.BOUNDARY_EPSILON:
		progress = hit_ratio
	elif absf(progress - end_ratio) <= Timing.BOUNDARY_EPSILON:
		progress = end_ratio
	var hit_time := key_times[hit_frame_index]
	var clip_time: float
	if progress <= hit_ratio:
		clip_time = lerpf(key_times[0], hit_time, clampf(progress / hit_ratio, 0.0, 1.0))
	else:
		clip_time = lerpf(hit_time, key_times[last], clampf((progress - hit_ratio) / (end_ratio - hit_ratio), 0.0, 1.0))
	for index in range(1, key_times.size()):
		if clip_time <= key_times[index]:
			return index - 1 + inverse_lerp(key_times[index - 1], key_times[index], clip_time)
	return float(last)
