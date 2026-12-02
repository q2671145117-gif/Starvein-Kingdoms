extends Control


@onready var _start: Button = %StartButton
@onready var _inscription: Control = $StartButton/Inscription
@onready var _caption: Label = $StartButton/Inscription/Caption
@onready var _willow: ShaderMaterial = $StartButton/Inscription/Willow.material

var _press_motion: Tween
var _focus_light: Tween


func _ready() -> void:
	var logo: TextureRect = $Logo
	logo.modulate.a = 0.0
	create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).tween_property(logo, "modulate:a", 1.0, 0.86)
	_start.focus_entered.connect(_sync_attention)
	_start.focus_exited.connect(_sync_attention)
	_start.mouse_entered.connect(_sync_attention)
	_start.mouse_exited.connect(_sync_attention)
	_start.button_down.connect(_set_pressure.bind(true))
	_start.button_up.connect(_set_pressure.bind(false))
	_start.grab_focus()
	_start.pressed.connect(_open_mode_select)
	%TeacherButton.pressed.connect(_open_teacher)
	%QuitButton.pressed.connect(AudioManager.request_quit)


func _sync_attention() -> void:
	if _focus_light:
		_focus_light.kill()
	var emphasis := 1.0 if _start.has_focus() or _start.is_hovered() else 0.0
	_focus_light = create_tween().set_trans(Tween.TRANS_SINE)
	_focus_light.tween_property(_willow, "shader_parameter/emphasis", emphasis, 0.17)


func _set_pressure(down: bool) -> void:
	if _press_motion:
		_press_motion.kill()
	var duration := 0.075 if down else 0.14
	_press_motion = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
	_press_motion.tween_property(_inscription, "scale", Vector2.ONE * (0.95 if down else 1.0), duration)
	_press_motion.tween_property(_inscription, "position:y", 3.0 if down else 0.0, duration)
	_press_motion.tween_property(_caption, "modulate", Color(1.0, 0.82, 0.67) if down else Color.WHITE, duration)
	_press_motion.tween_property(_willow, "shader_parameter/pressure", 1.0 if down else 0.0, duration)


func _open_mode_select() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/mode_select.tscn")


func _open_teacher() -> void:
	get_tree().set_meta(&"settings_from_main", true)
	get_tree().change_scene_to_file("res://scenes/ui/teacher_settings.tscn")
