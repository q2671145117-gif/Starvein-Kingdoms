extends TextureRect
const ICON := preload("res://starvein-ui/stage4_hud/icon_crystal.png")

func _init() -> void:
	texture = ICON
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mouse_filter = Control.MOUSE_FILTER_IGNORE
