extends SceneTree
## Rebuild the three animated ink strips with the project renderer.
const SOURCES := "res://art_sources/sharpshooter/piercing/"
const OUTPUT := "res://assets/art/vfx/sharpshooter_piercing/wind_frames.png"
const CELL := Vector2i(192, 128)


func _initialize() -> void:
	call_deferred(&"_bake")


func _bake() -> void:
	var ink := Image.load_from_file(SOURCES + "registered_ink.png")
	var shader_text := FileAccess.get_file_as_string(SOURCES + "wind_flow.gdshader")
	if ink == null or shader_text.is_empty() or DisplayServer.get_name() == "headless":
		push_error("Wind ink needs its registered painting, shader, and a graphical renderer.")
		quit(1)
		return
	var shader := Shader.new()
	shader.code = shader_text
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter(&"ink", ImageTexture.create_from_image(ink))
	var buffer := SubViewport.new()
	buffer.size = CELL * Vector2i(8, 3)
	buffer.transparent_bg = true
	buffer.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(buffer)
	var plate := ColorRect.new()
	plate.size = buffer.size
	plate.material = material
	buffer.add_child(plate)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var atlas := buffer.get_texture().get_image()
	if atlas == null or not atlas.get_used_rect().has_area() or atlas.save_png(OUTPUT) != OK:
		push_error("Could not save the rendered wind animation.")
		quit(1)
		return
	print("Sharpshooter wind atlas baked at ", atlas.get_size())
	quit(0)
