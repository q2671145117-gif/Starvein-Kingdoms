extends SceneTree
## Offline Godot 4 Compatibility bake. Run with a real graphical renderer.
## The two source files are excluded from Godot imports and game exports.
const SOURCES := "res://art_sources/wyvern/wind_breath/"
const OUTPUT := "res://assets/art/vfx/wyvern_wind/gale.png"
const CELL := Vector2i(192,84)


func _initialize() -> void:
	call_deferred(&"_bake")


func _bake() -> void:
	var source := Image.load_from_file(SOURCES + "registered_paintings.png")
	var text := FileAccess.get_file_as_string(SOURCES + "flow.gdshader")
	if source == null or text.is_empty() or DisplayServer.get_name() == "headless":
		push_error("The VFX bake requires its painted source, shader, and a graphical display.")
		quit(1)
		return
	var shader := Shader.new()
	shader.code = text
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter(&"paintings", ImageTexture.create_from_image(source))
	var viewport := SubViewport.new()
	viewport.size = CELL * Vector2i(16, 3)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var print_surface := ColorRect.new()
	print_surface.size = viewport.size
	print_surface.material = material
	viewport.add_child(print_surface)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var atlas := viewport.get_texture().get_image()
	if atlas == null or not atlas.get_used_rect().has_area() or atlas.save_png(OUTPUT) != OK:
		push_error("Could not render and write the VFX atlas.")
		quit(1)
		return
	print("Wyvern wind atlas baked at ", atlas.get_size())
	quit(0)
