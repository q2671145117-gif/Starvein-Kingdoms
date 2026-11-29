extends "res://tests/smoke.gd"

const ARENA := "res://scenes/combat/kingdom_battle.tscn"
const Landscape := preload("res://scripts/combat/kingdom_landscape.gd")
const Settings := preload("res://scripts/settings/game_settings.gd")


func _run() -> void:
	var settings := root.get_node("GameSettings") as Settings
	settings.solo = false
	for size_px: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = size_px
		change_scene_to_file(ARENA)
		if not await _expect_scene(ARENA):
			break
		current_scene.set_physics_process(false)
		_check_field(size_px)
	_finish()


func _check_field(size_px: Vector2i) -> void:
	var landscape: Landscape = current_scene.get_node("BattleView/Landscape")
	var toolbar: Control = current_scene.get_node("Toolbar")
	var questions: Control = current_scene.get_node("Questions")
	var field: Control = current_scene.get_node("BattleView")
	var local_to_screen := landscape.get_global_transform_with_canvas()
	var target := local_to_screen * Landscape.PLAY_RECT
	_check(landscape.meadow_art != null and landscape.meadow_art.get_size() == Vector2(2172, 724),
		"the battle uses the supplied panoramic meadow at %s" % size_px)
	if not landscape.meadow_art:
		return
	var source := landscape.meadow_art.get_size()
	var crop := Landscape.source_crop(source, Landscape.PLAY_RECT.size)
	_check(Rect2(Vector2.ZERO, source).encloses(crop) and crop.get_center().is_equal_approx(source * 0.5)
			and is_equal_approx(crop.size.y, source.y) and is_equal_approx(crop.size.aspect(), target.size.aspect()),
		"the centered crop retains the whole sky-to-grass height and uses uniform scaling")
	_check(target == Rect2(0, 64, 1920, 666) and toolbar.get_global_rect().end.y == target.position.y
			and field.clip_contents and field.get_global_rect().end.y == target.end.y
			and questions.get_global_rect().position.y - target.end.y == 2.0,
		"the play window reaches both sides and hands off to the touch panels at y=730")
	var native_rect := root.get_final_transform() * target
	var scale_ratio := float(size_px.x) / 1920.0
	_check(native_rect.is_equal_approx(Rect2(target.position * scale_ratio, target.size * scale_ratio)),
		"the view uses the same framing at native resolution %s" % size_px)
	for side in 2:
		var panel: Control = current_scene.panels[side]
		_check(panel.get_global_rect().size == Vector2(952, 128) and panel.get_global_rect().position.y == 732
				and not target.intersects(panel.get_global_rect()) and panel.get_node("Choice0").size == Vector2(136, 106),
			"side %d keeps its full math panel and answer target outside the battlefield" % side)
