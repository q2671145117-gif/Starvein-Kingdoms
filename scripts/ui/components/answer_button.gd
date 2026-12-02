extends Button
## Semantic states reuse the same nine-patch margins as the input states in the Theme.
## Feedback is assigned only after the simulation accepts an attempt.
func _init() -> void:
	theme_type_variation = &"QuizAnswer"


func clear_verdict() -> void:
	remove_theme_stylebox_override("disabled")
	remove_theme_color_override("font_disabled_color")


func show_verdict(correct: bool) -> void:
	var role := &"correct" if correct else &"retry"
	add_theme_stylebox_override("disabled", get_theme_stylebox(role, &"QuizAnswer"))
	add_theme_color_override("font_disabled_color", Color("#285842") if correct else Color("#785427"))
