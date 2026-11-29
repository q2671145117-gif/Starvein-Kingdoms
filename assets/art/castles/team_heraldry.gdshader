shader_type canvas_item;
render_mode unshaded;

uniform sampler2D heraldry_mask : filter_linear_mipmap, repeat_disable;

void fragment() {
	vec4 paint = COLOR;
	float coverage = texture(heraldry_mask, UV).r;
	vec3 red_pigment = vec3(paint.b, paint.r * 0.83, mix(paint.r, paint.g, 0.27));
	COLOR = vec4(mix(paint.rgb, red_pigment, coverage), paint.a);
}
