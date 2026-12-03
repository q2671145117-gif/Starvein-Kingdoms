extends SceneTree
## A one-time Compatibility render keeps per-pixel reveal work out of the fight.
const SHADER_PATH := "res://art_sources/vfx/royal_judgment/exposure.gdshader"
const OUTPUT := "res://assets/art/vfx/royal_judgment/exposures.png"
const SHEET_SIZE := Vector2i(1600, 480)
const LAYERS: Array[StringName] = [&"crescent", &"ground", &"contact"]


func _initialize() -> void:
	bake.call_deferred()


func bake() -> void:
	var args := OS.get_cmdline_user_args()
	var source := FileAccess.get_file_as_string(SHADER_PATH)
	if args.size() != 1 or source.is_empty() or DisplayServer.get_name() == "headless":
		printerr("Provide the prepared plate directory and a graphical Compatibility renderer.")
		quit(1)
		return
	var shader := Shader.new()
	shader.code = source
	var ink := ShaderMaterial.new()
	ink.shader = shader
	for layer in LAYERS:
		var plate := Image.load_from_file(args[0].path_join(String(layer) + ".png"))
		if plate == null or plate.get_size() != Vector2i(160, 160):
			printerr("Missing registered artwork for ", layer)
			quit(1)
			return
		ink.set_shader_parameter(layer, ImageTexture.create_from_image(plate))
	var stage := SubViewport.new()
	stage.size = SHEET_SIZE
	stage.transparent_bg = true
	stage.disable_3d = true
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	var swatch := ColorRect.new()
	swatch.size = SHEET_SIZE
	swatch.material = ink
	stage.add_child(swatch)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var atlas := stage.get_texture().get_image()
	if not atlas or atlas.get_used_rect().size.x < 1280 or atlas.save_png(OUTPUT) != OK:
		printerr("Failed to bake three sets of ten exposures.")
		quit(1)
		return
	print("Royal Judgment VFX compiled and baked at ", atlas.get_size())
	quit()
