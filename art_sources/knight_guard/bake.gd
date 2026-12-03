extends SceneTree
## Compatibility renderer bake of the original painted sword light.
## Six 128 px cells are sampled once per effect by the battle presentation.
const SOURCE := "res://assets/art/vfx/legendary_titans/blade_light.png"
const SHADER := "res://art_sources/knight_guard/captain_crescent.gdshader"
const OUTPUT := "res://assets/art/vfx/knight_guard/captain_crescent.png"
const ATLAS_SIZE := Vector2i(768, 128)


func _initialize() -> void:
	bake.call_deferred()


func bake() -> void:
	var painting := Image.new()
	var read_status := painting.load_png_from_buffer(FileAccess.get_file_as_bytes(SOURCE))
	var program := FileAccess.get_file_as_string(SHADER)
	if read_status != OK or program.is_empty() or DisplayServer.get_name() == "headless":
		printerr("The crescent bake needs its source painting and a graphical Compatibility renderer.")
		quit(1)
		return

	var shader := Shader.new()
	shader.code = program
	var ink := ShaderMaterial.new()
	ink.shader = shader
	ink.set_shader_parameter(&"painted_edge", ImageTexture.create_from_image(painting))

	var exposure := SubViewport.new()
	exposure.size = ATLAS_SIZE
	exposure.transparent_bg = true
	exposure.disable_3d = true
	exposure.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(exposure)
	var plate := ColorRect.new()
	plate.size = ATLAS_SIZE
	plate.material = ink
	exposure.add_child(plate)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw

	var atlas := exposure.get_texture().get_image()
	if not atlas or atlas.get_used_rect().size.x < 640 or atlas.save_png(OUTPUT) != OK:
		printerr("Could not bake the crescent exposures.")
		quit(1)
		return
	print("Captain crescent baked at ", atlas.get_size())
	quit()
