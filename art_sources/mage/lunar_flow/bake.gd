extends SceneTree
## Reproduce the animation atlas from the fifteen registered transparent paintings.
const SOURCE := "res://art_sources/mage/lunar_flow/"
const OUTPUT := "res://assets/art/vfx/lunar_flow/lunar_flow.png"
const CELL := 160

func _initialize() -> void:
	call_deferred(&"_bake")


func _bake() -> void:
	var keys := Image.load_from_file(SOURCE + "keys.png")
	if keys == null or DisplayServer.get_name() == "headless":
		push_error("Use an active Compatibility renderer to bake lunar ink.")
		quit(1)
		return
	var shader := Shader.new()
	shader.code = FileAccess.get_file_as_string(SOURCE + "weave.gdshader")
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter(&"keys", ImageTexture.create_from_image(keys))
	var viewport := SubViewport.new()
	viewport.transparent_bg = true
	viewport.size = Vector2i(17, 4) * CELL
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var plane := ColorRect.new()
	plane.material = material
	plane.size = viewport.size
	viewport.add_child(plane)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	if image == null or image.get_used_rect().size.x < CELL * 16 or image.save_png(OUTPUT) != OK:
		push_error("Lunar atlas rendering failed")
		quit(1)
		return
	print("Baked lunar flow ", image.get_size())
	quit()
