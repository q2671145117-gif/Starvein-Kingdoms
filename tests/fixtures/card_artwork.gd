extends RefCounted

const Slot := preload("res://scripts/ui/recruit_slot.gd")


## Adjacent slanted slots can share an AABB corner. At a given y their true
## horizontal spans have constant width. This holds for both sides and all ages.
static func distinct_row_slot(area: Rect2, previous: Array[Rect2]) -> bool:
	if area.size.y < 200.0 or (area.size.x - Slot.SLANT) * area.size.y < 150.0 * 105.0:
		return false
	for other in previous:
		if not is_equal_approx(area.position.y, other.position.y) or not area.size.is_equal_approx(other.size):
			return false
		if absf(area.position.x - other.position.x) < area.size.x - Slot.SLANT:
			return false
	return true


## Sample authored UI ink through the recruit card's actual material parameters
## and interactive shape. The dedicated recruit illustration is shared by both teams.
static func ink_ratio(button: Button, id: StringName, era := 0) -> float:
	var pane := button.get_child(0) as ColorRect
	if not pane or pane.mouse_filter != Control.MOUSE_FILTER_IGNORE or pane.size != button.size:
		return 0.0
	var material := pane.material as ShaderMaterial
	if not material or not material.get_shader_parameter("has_art"):
		return 0.0
	var texture := material.get_shader_parameter("illustration") as Texture2D
	var expected := "res://assets/ui/recruit_portraits/%s/%s.png" % [["knight", "magic", "legendary"][era], id]
	if not texture or texture.resource_path != expected:
		return 0.0
	var pixels := texture.get_image()
	var extent: Vector2 = material.get_shader_parameter("art_size")
	var focus: Vector2 = material.get_shader_parameter("focus")
	var zoom: float = material.get_shader_parameter("magnification")
	var card_size: Vector2 = material.get_shader_parameter("card_size")
	if not pixels or extent != Vector2(pixels.get_size()) or card_size != button.size or zoom <= 0:
		return 0.0
	var fit := maxf(card_size.x / extent.x, card_size.y / extent.y) * zoom
	var solid := 0
	var sampled := 0
	for y in range(3, int(card_size.y), 6):
		for x in range(3, int(card_size.x), 6):
			var at := Vector2(x, y)
			if not button._has_point(at):
				continue
			sampled += 1
			var pixel := Vector2i(((at - card_size * Vector2(0.50, 0.43)) / fit + focus * extent).floor())
			if Rect2i(Vector2i.ZERO, pixels.get_size()).has_point(pixel) and pixels.get_pixelv(pixel).a > 0.12:
				solid += 1
	return float(solid) / maxi(1, sampled)
