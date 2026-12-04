extends "res://scripts/visuals/registered_pose_sheet.gd"

const Crossbow := preload("res://scripts/visuals/knight_age/machine_crossbowman.gd")


func frame_for(action: StringName, elapsed: float, progress: float, hit: float, end: float) -> int:
	if action != &"attack":
		return super.frame_for(action, elapsed, progress, hit, end)
	if progress < hit:
		var windup := progress / maxf(hit, 0.001)
		if windup < 0.22:
			return 0 # Raise the loaded stock.
		return 1 if windup < Crossbow.LAUNCH else 2 # Sight, then recoil on separation.
	var recovery := (progress - hit) / maxf(end - hit, 0.001)
	if recovery < 0.11:
		return 2
	return 3 if recovery < 0.68 else 4 # Cock the string; recover into the loaded carry.
