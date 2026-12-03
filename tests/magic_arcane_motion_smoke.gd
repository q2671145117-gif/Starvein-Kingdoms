extends "res://tests/smoke.gd"
## Exercise the two registered actor sheets and actual release landmarks; effects keep real event timing.
const Animator := preload("res://scripts/visuals/unit_animation.gd")
const Ice := preload("res://resources/visuals/magic_age/arcane_frost_mage.tres")
const Hero := preload("res://resources/visuals/magic_age/arcane_archmage.tres")
const Storm := preload("res://resources/visuals/painted_actions/archmage/storm.tres")
const Barrier := preload("res://resources/visuals/painted_actions/archmage/barrier.tres")


func _run() -> void:
	for ink in [Ice, Hero]:
		var id := "archmage" if ink.hero else "frost_mage"
		var stats := load("res://resources/units/%s.tres" % id) as BattleModel.Stats
		var profile := Animator.profile_for(id)
		var effects := profile.active_motion()
		_check(effects.has_method(&"draw_approach") and effects.has_method(&"draw_impact"), id + " has release and contact effects")
		_check(not effects.has_method(&"draw_actor"), id + " retired its mesh and boot-cutout body painter")
		for action in [&"walk", &"idle", &"attack", &"hit", &"die"]:
			_check(profile.painted_actions.has(action), "%s uses full drawings for %s" % [id, action])
		var attack := profile.painted_actions[&"attack"]
		var hit := stats.attack_timing.hit_ratio
		var end := stats.attack_timing.follow_through_end_ratio
		var physical_steps := stats.interval * 1.25 * 60.0
		var step := ceili(hit * physical_steps)
		_check(step == (41 if ink.hero else 36), id + " retains its contact step")
		_check(Animator.frame_for(profile, &"attack", 0, (step - 1) / physical_steps, hit, end) < attack.contact_frame and
				Animator.frame_for(profile, &"attack", 0, step / physical_steps, hit, end) == attack.contact_frame,
				id + " crosses the contact drawing on the impact step")
		var image := attack.texture.get_image()
		var cell := Vector2i(attack.cell_size())
		for frame in attack.frame_count:
			var anchor := Vector2i(attack.release_uvs[frame] * Vector2(cell))
			var origin := Vector2i(frame % attack.columns, floori(float(frame) / attack.columns)) * cell
			_check(image.get_pixelv(anchor + origin).a > 0.15, "%s draws its staff under the socket on frame %s" % [id, frame])
		_check(attack.release_point(1).distance_to(attack.release_point(attack.contact_frame)) > 5,
				id + " brings its staff forward at contact")
		var walk := profile.painted_actions[&"walk"]
		_check(walk.frame_count == 8 and walk.frame_for(&"walk", 1, 0, 0, 1) == 0, id + " completes a full stride")
		_check(effects.has_method(&"draw_barrier_status") == ink.hero and effects.has_method(&"draw_frost_status") == not ink.hero,
				id + " keeps its specific status effect")
		for texture: Texture2D in [ink.projectile, ink.burst, ink.glyph, ink.veil]:
			var painted := texture.get_image()
			_check(texture.get_width() > 100 and texture.get_height() > 45 and painted.get_pixel(0, 0).a == 0
					and painted.get_used_rect().size.x > 90, id + " effect retains its painted silhouette and transparent margins")
	_check(Storm.texture != Barrier.texture and Storm.frame_count == 4 and Barrier.frame_count == 4,
			"the star storm and self barrier have separate full-body choreography")
	_check(Ice.burst != Hero.burst and Ice.glyph != Hero.glyph, "the two schools keep separate event artwork")
	_finish()
