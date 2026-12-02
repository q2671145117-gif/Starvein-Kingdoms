extends ProgressBar
## Shared artwork for the HUD and for the durability bar positioned on a castle.
const Gauge := preload("res://scripts/ui/components/formal_gauge.gd")
const HP_TRACK := preload("res://starvein-ui/stage4_hud/castle_hp_track.png")
const HP_FILL := [preload("res://starvein-ui/stage4_hud/castle_hp_fill_blue.png"), preload("res://starvein-ui/stage4_hud/castle_hp_fill.png")]
const HP_FRAME := preload("res://starvein-ui/stage4_hud/castle_hp_frame.png")
const XP_TRACK := preload("res://starvein-ui/stage4_hud/civil_xp_track.png")
const XP_FILL := preload("res://starvein-ui/stage4_hud/civil_xp_fill.png")
const XP_FRAME := preload("res://starvein-ui/stage4_hud/civil_xp_frame.png")
const HP_WINDOW := Rect2(33, 9, 474, 42)
const XP_WINDOW := Rect2(27, 7, 715, 34)

@export_enum("Blue castle", "Red castle", "Civilization") var meter_kind: int

func _ready() -> void:
	var clear := StyleBoxEmpty.new()
	add_theme_stylebox_override("background", clear)
	add_theme_stylebox_override("fill", clear)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func _draw() -> void:
	var bounds := Rect2(Vector2.ZERO, size)
	if meter_kind == 2:
		Gauge.draw_meter(self, bounds, XP_TRACK, XP_FILL, XP_FRAME, XP_WINDOW, ratio)
	else:
		draw_castle(self, bounds, meter_kind, ratio)

static func draw_castle(canvas: CanvasItem, bounds: Rect2, side: int, fraction: float) -> void:
	Gauge.draw_meter(canvas, bounds, HP_TRACK, HP_FILL[side], HP_FRAME, HP_WINDOW, fraction)
