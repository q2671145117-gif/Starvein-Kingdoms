shader_type canvas_item;
render_mode unshaded;

uniform float daylight : hint_range(0.0, 1.0) = 0.5;

void fragment() {
	// The light follows the painted warm sky and water. Cool silhouettes retain their value.
	vec4 pigment = COLOR;
	float warm_pigment = smoothstep(0.01, 0.29,
		pigment.r - dot(pigment.gb, vec2(0.52, 0.48)));
	float horizon = smoothstep(0.16, 0.49, UV.y) * (1.0 - smoothstep(0.62, 0.96, UV.y));
	vec3 light = vec3(0.060, 0.033, 0.012) * warm_pigment * horizon * daylight;
	COLOR = vec4(pigment.rgb + light * (vec3(1.0) - pigment.rgb), pigment.a);
}
