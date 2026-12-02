extends "res://tests/smoke.gd"
## The working contact and transport are driven solely by the active ore model.
## Run alongside resource_collection_ui_smoke for the actual two-player Controls.

const CollectionView := preload("res://scripts/visuals/collection_visuals.gd")
const CastleLayout := preload("res://scripts/visuals/castle_visual_layout.gd")
const DT := 1.0 / 60.0


func _run() -> void:
	for age in CollectionView.PROFILES.size():
		_test_age(age)
	_test_age_change()
	_finish()


func _test_age(age: int) -> void:
	var rules := BattleModel.Rules.new()
	rules.collection_seconds = 5.0
	rules.preparation_seconds = 120.0
	var model := BattleModel.new(rules)
	for side in 2:
		model._gain_experience(side, rules.experience_for_age(age), &"math")
	var view := CollectionView.new()
	var overlay := Node2D.new()
	root.add_child(view)
	root.add_child(overlay)
	view.bind(model, func(_side, _segment): return Vector2.ZERO, overlay)
	var profile := CollectionView.PROFILES[age]
	var frames := profile.mining_frames
	var frame_count := frames.get_frame_count(&"collect")
	var regions: Array[Rect2] = []
	for index in frame_count:
		var frame := frames.get_frame_texture(&"collect", index) as AtlasTexture
		if frame and not frame.region in regions:
			regions.append(frame.region)
	_check(frame_count == 8 and regions.size() == 8, "era %d has eight separate authored poses" % age)
	var era: String = ["knight", "magic", "legendary"][age]
	for art in [profile.mine, frames, profile.transport]:
		_check(art.resource_path.begins_with("res://assets/art/collectors/" + era + "/"),
				"era %d loads its own mine, mining and loaded transport resources" % age)
	for strip in [profile.walk_strip, profile.haul_strip]:
		_check(strip.resource_path.begins_with("res://assets/art/collectors/" + era + "/")
				and strip.get_width() == strip.get_height() * 8,
				"era %d owns an eight-pose square-cell travel strip" % age)
	var seen: Array[int] = []
	var outward: Dictionary = {}
	var mirrored := true
	for tick in 300:
		model.step(DT)
		view.advance_visuals(DT)
		if model.collection_phase(0) == &"outbound":
			outward[view.travel_frame_index(0)] = true
			mirrored = mirrored and view.travel_frame_index(0) == view.travel_frame_index(1)
		if model.collection_phase(0) != &"mining":
			continue
		var index := view.mining_frame_index(0)
		if not index in seen:
			seen.append(index)
		if tick == 150:
			_check_contact(view, age)
			model.paused = true
			model.step(0.75)
			view.advance_visuals(0.75)
			_check(view.mining_frame_index(0) == index, "pausing keeps the exact authored pose")
			model.paused = false
	_check(seen == [0, 1, 2, 3, 4, 5, 6, 7], "the model clock visits every mining pose in source order")
	_check(outward.size() == 8, "outbound travel shows the complete unladen gait")
	_check(mirrored, "both sides use the same outward pose at equal progress")
	_check(model.collection_phase(0) == &"question" and view.worker_has_ore(0)
			and model.crystals == [4, 4], "finishing the mining motion only creates an ore question")
	var q := model.begin_question(0)
	model.answer_question(0, q.token, q.correct, q.ore_id)
	var returning: Dictionary = {}
	for tick in 45:
		model.step(DT)
		view.advance_visuals(DT)
		returning[view.travel_frame_index(0)] = true
	_check(returning.size() == 8 and view.travel_frame_index(1) == 0,
			"loaded gait cycles independently while the other side awaits an answer")
	var loaded_pose := view.travel_frame_index(0)
	var loaded_foot := view.worker_foot(0)
	model.paused = true
	model.step(0.4)
	view.advance_visuals(0.4)
	_check(view.travel_frame_index(0) == loaded_pose and view.worker_foot(0).is_equal_approx(loaded_foot),
			"pause freezes both the transport pose and its ground position")
	model.paused = false
	var halfway := view.worker_foot(0)
	_check(view.worker_has_ore(0) and halfway.x < view.delivery_anchor(0).x
			and halfway.x > view.deposit_anchor(0).x and model.crystals[0] == 4,
			"loaded art traverses its own castle approach without paying early")
	model.step(0.75)
	_check(not view.worker_has_ore(0) and view.worker_foot(0).is_equal_approx(view.delivery_anchor(0))
			and model.crystals == [6, 4] and view._flights.size() == 2,
			"one real castle deposit removes the cargo and launches two crystal flights")
	view.free()
	overlay.free()


func _check_contact(view: CollectionView, age: int) -> void:
	var profile := CollectionView.PROFILES[age]
	var frame := profile.mining_frames.get_frame_texture(&"collect", profile.impact_frame)
	var size := frame.get_size() * (profile.mining_height / frame.get_height())
	for side in 2:
		var reach := (profile.mining_contact_uv - profile.mining_foot_uv) * size
		if side == BattleModel.BLUE:
			reach.x = -reach.x
		_check((view.worker_foot(side) + reach).distance_to(view.mine_contact(side)) < 0.05,
				"the mirrored contact pose lands directly on its exposed working face")
		var mine_size := profile.mine.get_size() * (profile.mine_width / profile.mine.get_width())
		var ground_uv := profile.mine_ground_uv
		if side == BattleModel.BLUE:
			ground_uv.x = 1.0 - ground_uv.x
		var bounds := Rect2(view.deposit_anchor(side) - ground_uv * mine_size, mine_size)
		_check(not bounds.grow(20).has_point(CastleLayout.gate_floor(side))
				and bounds.end.y < 729.0 and bounds.has_point(view.mine_contact(side))
				and (bounds.end.x < BattleModel.Unit.FIELD_MIN.x if side == BattleModel.BLUE else bounds.position.x > BattleModel.Unit.FIELD_MAX.x),
				"the grounded mine clears the castle gate and resource bar with its contact inside")
		_check(bounds.position.x < 0.0 if side == BattleModel.BLUE else bounds.end.x > CastleLayout.WIDTH,
				"the outer lip crops at the screen edge on both sides")
	var left := view.worker_foot(0)
	var right := view.worker_foot(1)
	_check(is_equal_approx(left.x, CastleLayout.WIDTH - right.x) and is_equal_approx(left.y, right.y),
			"both kingdoms use mirrored ground anchors")


func _test_age_change() -> void:
	var model := BattleModel.new(BattleModel.Rules.new())
	var overlay := Node2D.new()
	var view := CollectionView.new()
	root.add_child(view)
	root.add_child(overlay)
	view.bind(model, func(_side, _segment): return Vector2.ZERO, overlay)
	model.step(2.0)
	var harvest := model.collection_phase_progress(0)
	model._gain_experience(0, model.rules.experience_for_age(BattleModel.Rules.Age.MAGIC), &"math")
	_check(model.ages == [1, 0] and model.collection_phase(0) == &"mining"
			and is_equal_approx(model.collection_phase_progress(0), harvest)
			and view.deposit_anchor(0) == CollectionView.PROFILES[1].site_ground,
			"an independent age change swaps the art during the current mining cycle")
	model.step(3.0)
	var q := model.begin_question(0)
	model.answer_question(0, q.token, q.correct, q.ore_id)
	model.step(0.5)
	var progress := model.collection_phase_progress(0)
	model._gain_experience(0, model.rules.experience_for_age(BattleModel.Rules.Age.LEGENDARY) - model.experience[0], &"math")
	_check(model.ages == [2, 0] and view.worker_has_ore(0)
			and is_equal_approx(model.collection_phase_progress(0), progress) and model.crystals == [4, 4],
			"an age change en route keeps the same unpaid shipment at its fractional progress")
	model.step(1.0)
	_check(model.crystals == [6, 4] and model.hero_progress == [1, 0] and view._flights.size() == 2,
			"the upgraded shipment deposits once at the original deadline")
	view.free()
	overlay.free()
