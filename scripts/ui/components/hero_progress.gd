extends Control
## Keep answered stars discernible even when an unavailable hero is desaturated.
const STAR := preload("res://starvein-ui/stage4_hud/icon_hero_progress.png")
var capacity := 1
var filled := 0


func _ready() -> void:
	accessibility_description = "%d/%d" % [filled, capacity]


func sync(amount: int) -> void:
	var count := clampi(amount, 0, capacity)
	if count != filled:
		filled = count
		accessibility_description = "%d/%d" % [filled, capacity]
		queue_redraw()


func _draw() -> void:
	var pitch := size.x / capacity
	var width := minf(pitch, size.y)
	for index in capacity:
		var rect := Rect2(index * pitch + (pitch - width) * 0.5, (size.y - width) * 0.5, width, width)
		draw_texture_rect(STAR, rect, false, Color.WHITE if index < filled else Color(0.38, 0.38, 0.38, 0.8))
