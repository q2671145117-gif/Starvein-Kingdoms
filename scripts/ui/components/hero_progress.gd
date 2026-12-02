extends Control
## One inset per earned hero answer. Both paid charges and the slot border read the model.
var capacity := 1
var filled := 0
var _well := StyleBoxFlat.new()
var _facet: StyleBox


func _ready() -> void:
	_well.bg_color = Color("#413c46")
	_well.border_color = Color("#9f8e76")
	_well.set_border_width_all(1)
	_well.set_corner_radius_all(3)
	_facet = get_theme_stylebox("fill", &"HeroProgress")
	accessibility_description = "%d/%d" % [filled, capacity]


func sync(amount: int) -> void:
	var count := clampi(amount, 0, capacity)
	if count == filled:
		return
	filled = count
	accessibility_description = "%d/%d" % [filled, capacity]
	queue_redraw()


func _draw() -> void:
	var pitch := size.x / capacity
	for index in capacity:
		var bounds := Rect2(index * pitch + 0.7, 0, pitch - 1.4, size.y)
		draw_style_box(_well, bounds)
		if index < filled:
			draw_style_box(_facet, bounds.grow(-0.6))
