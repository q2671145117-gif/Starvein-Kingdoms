shader_type canvas_item;
render_mode unshaded;

uniform float selected : hint_range(0.0, 1.0) = 0.0;
uniform float pressure : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 ink = texture(TEXTURE, UV);
	vec2 step_uv = TEXTURE_PIXEL_SIZE * 3.5;
	float near_alpha = min(
		min(texture(TEXTURE, UV + vec2(step_uv.x, 0.0)).a, texture(TEXTURE, UV - vec2(step_uv.x, 0.0)).a),
		min(texture(TEXTURE, UV + vec2(0.0, step_uv.y)).a, texture(TEXTURE, UV - vec2(0.0, step_uv.y)).a)
	);
	float rim = clamp((ink.a - near_alpha) * 1.6, 0.0, 1.0);
	ink.rgb = mix(ink.rgb, vec3(1.0, 0.88, 0.62), rim * selected * 0.92);
	ink.rgb *= (1.0 + 0.045 * selected) * (1.0 - 0.22 * pressure);
	COLOR = ink;
}
