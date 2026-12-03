shader_type canvas_item;
render_mode unshaded;

// R = painted gold, G = lapis facets, B = the top star. The two wordmarks are unmasked.
uniform sampler2D finish_mask : filter_linear, repeat_disable;
uniform float finish_strength : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 ink = COLOR;
	vec3 mask = texture(finish_mask, UV).rgb;
	float sweep_center = mix(-0.18, 1.23, fract(TIME / 6.4));
	float sweep = 1.0 - smoothstep(0.017, 0.095, abs(UV.x + UV.y * 0.095 - sweep_center));
	float jewel_flow = 0.5 + 0.5 * cos(TIME * 1.35 + UV.y * 18.0 - UV.x * 23.0);
	float star_glint = pow(0.5 + 0.5 * sin(TIME * 1.13), 3.0);

	vec3 finish = mix(ink.rgb, vec3(1.0, 0.96, 0.75), 0.80 * mask.r * sweep);
	finish = mix(finish, vec3(0.51, 0.85, 1.0), mask.g * (0.10 + 0.49 * jewel_flow));
	finish = mix(finish, vec3(0.98, 0.96, 1.0), mask.b * star_glint * 0.76);
	COLOR = vec4(mix(ink.rgb, finish, finish_strength), ink.a);
}
