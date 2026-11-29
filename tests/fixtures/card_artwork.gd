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
