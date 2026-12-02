extends SceneTree
## Offline Godot 4 Compatibility bake. Run with a real graphical renderer.
## The two source files are excluded from Godot imports and game exports.
const SOURCES := "res://art_sources/pilot_strikes/"
const OUTPUT := "res://assets/art/vfx/pilot_strikes/strikes.png"
const CELL := 144


func _initialize() -> void:
	call_deferred(&"_bake")


func _bake() -> void:
	var source := Image.load_from_file(SOURCES + "paintings.png")
	var text := FileAccess.get_file_as_string(SOURCES + "develop_plates.gdshader")
	if source == null or text.is_empty() or DisplayServer.get_name() == "headless":
		push_error("The VFX bake requires its painted source, shader, and a graphical display.")
		quit(1)
		return
	var shader := Shader.new()
	shader.code = text
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter(&"plates", ImageTexture.create_from_image(source))
	var viewport := SubViewport.new()
	viewport.size = Vector2i(CELL * 8, CELL * 9)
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
	print("Pilot strike atlas baked at ", atlas.get_size())
	quit(0)
