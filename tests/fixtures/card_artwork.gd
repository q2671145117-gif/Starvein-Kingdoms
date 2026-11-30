extends RefCounted
## Measure the pixels displayed by an aspect-fitted summon portrait.

static func visible_rect(picture: TextureRect, source: Texture2D) -> Rect2:
	if not source or not picture.texture:
		return Rect2()
	var pixels := source.get_image()
	if not pixels:
		return Rect2()
	var ink: Rect2
	if picture.texture == source:
		ink = Rect2(pixels.get_used_rect())
	else:
		var crop := picture.texture as AtlasTexture
		if not crop or crop.atlas != source or not crop.region.has_area():
			return Rect2()
		ink = Rect2(pixels.get_region(Rect2i(crop.region)).get_used_rect())
		ink.position += crop.margin.position
	var frame := picture.texture.get_size()
	var fit := minf(picture.size.x / frame.x, picture.size.y / frame.y)
	var region := Rect2((picture.size - frame * fit) * 0.5 + ink.position * fit, ink.size * fit)
	if picture.flip_h:
		region.position.x = picture.size.x - region.end.x
	return region


## Sample authored UI ink through the knight card's actual material parameters
## and interactive shape. The dedicated recruit illustration is shared by both teams.
static func knight_ink_ratio(button: Button, id: StringName) -> float:
	var pane := button.get_child(0) as ColorRect
	if not pane or pane.mouse_filter != Control.MOUSE_FILTER_IGNORE or pane.size != button.size:
		return 0.0
	var material := pane.material as ShaderMaterial
	if not material or not material.get_shader_parameter("has_art"):
		return 0.0
	var texture := material.get_shader_parameter("illustration") as Texture2D
	if not texture or texture.resource_path != "res://assets/ui/recruit_portraits/knight/%s.png" % id:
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
			var pixel := Vector2i(((at - card_size * Vector2(0.44, 0.52)) / fit + focus * extent).floor())
			if Rect2i(Vector2i.ZERO, pixels.get_size()).has_point(pixel) and pixels.get_pixelv(pixel).a > 0.12:
				solid += 1
	return float(solid) / maxi(1, sampled)
