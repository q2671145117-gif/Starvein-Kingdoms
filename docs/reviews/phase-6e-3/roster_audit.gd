extends SceneTree
## Read-only registry audit. Run after import using --script; ROW lines are tab-delimited.
const Arena := preload("res://scripts/combat/simulation.gd")
const Art := preload("res://scripts/visuals/unit_animation.gd")

func _initialize() -> void:
	var model := Arena.new()
	var artists := {}
	var valid := model.unit_types.size() == 28
	for stats in model.unit_types:
		var profile := Art.profile_for(stats.id)
		var motion := profile.active_motion()
		if not (stats.recruitable and motion and motion.has_method(&"draw_actor") and stats.attack_timing
				and profile.standee_for(0) and profile.standee_for(1) and not artists.has(motion)):
			push_error("Missing or duplicate live actor: %s" % stats.id)
			valid = false
			continue
		artists[motion] = true
		var ability_names := PackedStringArray()
		var authored := load("res://resources/units/%s.tres" % stats.id) as Arena.Stats
		for definition in authored.abilities:
			ability_names.append(definition.ability_id())
		var markers := PackedStringArray()
		for fn in [&"draw_impact", &"draw_skill_effect", &"draw_named_actor", &"draw_frost_status",
				&"draw_ground", &"draw_approach", &"draw_restored", &"draw_charged_impact"]:
			if motion.has_method(fn): markers.append(fn)
		var cycle := model.normal_attack_cycle(stats)
		var release := ceili(cycle * stats.attack_timing.hit_ratio * 60.0 - 0.000001)
		var contact := str(int(Art.frame_for(profile, &"attack", 0, stats.attack_timing.hit_ratio,
				stats.attack_timing.hit_ratio, stats.attack_timing.follow_through_end_ratio))) if motion.has_method(&"frame_for") else "internal"
		print("ROW\t%s\t%s\t%d\t%d\t%d\t%s\t%s\t%s\t%s" % [stats.id, stats.display_name,
				stats.minimum_age, int(stats.is_hero()), release, contact, motion.resource_path.trim_prefix("res://"),
				",".join(ability_names), ",".join(markers)])
	quit(0 if valid else 1)
