extends "res://docs/reviews/phase-6e-0/capture.gd"
## Same 1080p timing/input fixture, with one magic mixed army per kingdom.
const MAGIC_LINEUP := [&"magic_swordsman", &"golem", &"frost_mage", &"griffin", &"priest", &"fire_spirit", &"mage"]

func _unit(id: StringName, side: int, at: Vector2) -> Unit:
	var slot := posmod(serial - 1000, 60)
	match slot:
		0: id = &"archmage"
		1: id = &"elf_queen"
		2: id = &"wuji_sword_immortal"
		_: id = MAGIC_LINEUP[(slot - 3) % MAGIC_LINEUP.size()]
	return super._unit(id, side, at)

var draw_calls := PackedInt32Array()

func _stress() -> void:
	RenderingServer.frame_post_draw.connect(_count_draw_calls)
	await super._stress()
	RenderingServer.frame_post_draw.disconnect(_count_draw_calls)
	# Base fixture warms twelve frames, then records one window draw per step.
	_check(draw_calls.size() >= 108, "108 renderer measurements available")
	var file := FileAccess.open(output.path_join("draw-calls.tsv"), FileAccess.WRITE)
	file.store_line("step\tdraw_calls")
	for i in 108:
		file.store_line("%d\t%d" % [i + 1, draw_calls[draw_calls.size() - 108 + i]])

func _count_draw_calls() -> void:
	draw_calls.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
