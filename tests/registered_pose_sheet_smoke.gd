extends "res://tests/smoke.gd"
## Fixed-canvas drawings and event timing through the battle's animation adapter.
const Animator := preload("res://scripts/visuals/unit_animation.gd")
const Sheet := preload("res://scripts/visuals/registered_pose_sheet.gd")
const Timing := preload("res://scripts/combat/attack_timing.gd")
const Crossbow := preload("res://scripts/visuals/knight_age/machine_crossbowman.gd")
const PILOTS := [&"swordsman", &"mage", &"wyvern"]


func _run() -> void:
	var seen := {}
	for file in DirAccess.get_files_at("res://resources/units"):
		if file.get_extension() != "tres":
			continue
		var id := StringName(file.get_basename())
		var profile := Animator.profile_for(id)
		if id in PILOTS:
			_check(profile.painted_actions.is_empty(), str(id) + " retains its accepted motion")
		for action in profile.painted_actions:
			var sheet: Sheet = profile.painted_actions[action]
			var name_ := "%s/%s" % [id, action]
			if not _check(sheet != null and sheet.texture != null, name_ + " loads its plate"):
				continue
			var count := sheet.frame_count
			var rows := ceili(float(count) / sheet.columns)
			_check(sheet.texture.get_width() % sheet.columns == 0 and sheet.texture.get_height() % rows == 0,
					name_ + " has integral cell boundaries")
			if sheet.red_texture:
				_check(sheet.red_texture.get_size() == sheet.texture.get_size(), name_ + " team registration matches")
			if not seen.has(sheet):
				for plate in [sheet.texture, sheet.red_texture]:
					if not plate:
						continue
					var ink: Image = plate.get_image()
					var size := Vector2i(sheet.cell_size())
					for key in count:
						@warning_ignore("integer_division")
						var pos := Vector2i(key % sheet.columns, key / sheet.columns) * size
						_check(ink.get_region(Rect2i(pos, size)).get_used_rect().has_area(), name_ + " painted cell " + str(key))
				seen[sheet] = true
			if action in [&"walk", &"charge"]:
				_check(Animator.frame_for(profile, action, 0.0, 0, 0.4, 0.7) == 0 and
						Animator.frame_for(profile, action, 0.99999, 0, 0.4, 0.7) == count - 1 and
						Animator.frame_for(profile, action, 1.0, 0, 0.4, 0.7) == 0,
						name_ + " completes the registered stride and wraps at the first key")
			if action == &"attack":
				var stats := load("res://resources/units/%s.tres" % id) as BattleModel.Stats
				var hit := stats.attack_timing.hit_ratio
				var end := stats.attack_timing.follow_through_end_ratio
				if id == &"crossbowman":
					var departure := hit * Crossbow.LAUNCH
					_check(Animator.frame_for(profile, action, 0, departure - 0.001, hit, end) == 1,
							"the bolt remains on the sighted rail until its departure")
					_check(Animator.frame_for(profile, action, 0, departure, hit, end) == 2
							and Crossbow.shot_origin(profile).is_equal_approx(sheet.release_point(1)),
							"at 68 percent of windup the bolt leaves the last painted arrow tip")
					_check(Animator.frame_for(profile, action, 0, hit - 0.001, hit, end) == sheet.contact_frame,
							"the empty rail remains in recoil while the quarrel travels to impact")
					_check(Animator.frame_for(profile, action, 0, lerpf(hit, end, 0.5), hit, end) == 3
							and Animator.frame_for(profile, action, 0, end, hit, end) == 4,
							"recovery recocks the string before returning to loaded carry")
				else:
					_check(Animator.frame_for(profile, action, 0, hit - 0.001, hit, end) < sheet.contact_frame,
							name_ + " stays in preparation before contact")
				_check(Animator.frame_for(profile, action, 0, hit - Timing.BOUNDARY_EPSILON * 0.5, hit, end) == sheet.contact_frame,
						name_ + " releases on the same floating-point boundary as the model")
				if sheet.release_uvs.size() > 0:
					_check(sheet.release_uvs.size() == count and
							Animator.weapon_point(profile, 0, hit, hit, end).is_equal_approx(sheet.release_point(sheet.contact_frame)),
							name_ + " release uses the landmark on the contact drawing")
	_check(seen.size() > 0, "battle profiles reference registered sheets")
	_finish()
