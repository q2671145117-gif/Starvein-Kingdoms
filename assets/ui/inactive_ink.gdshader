shader_type canvas_item;
render_mode unshaded;

void fragment() {
	// COLOR carries both the label / control tint and the original texture's alpha.
	COLOR.rgb = vec3(dot(COLOR.rgb, vec3(0.2126, 0.7152, 0.0722)) * 0.76);
}
