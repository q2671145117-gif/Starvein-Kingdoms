extends Button

const BACK := preload("res://starvein-ui/stage2_buttons/glyph_back.png")
const REPLAY := preload("res://starvein-ui/stage2_buttons/glyph_cancel.png")

@export_enum("Pause", "Restart", "Back") var command: int

func _ready() -> void:
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	expand_icon = true
	add_theme_constant_override("icon_max_width", 27)
	if command == 1:
		icon = REPLAY
	elif command == 2:
		icon = BACK
