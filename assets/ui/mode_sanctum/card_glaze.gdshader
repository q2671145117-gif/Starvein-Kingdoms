shader_type canvas_item;
render_mode unshaded;

uniform float attention : hint_range(0.0, 1.0) = 0.0;
uniform float selected : hint_range(0.0, 1.0) = 0.0;
uniform float pressure : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 paint = COLOR;
	float tone = dot(paint.rgb, vec3(0.2126, 0.7152, 0.0722));
	float light = max(selected, 0.45 * attention);
	vec3 enamel = mix(vec3(tone), paint.rgb, mix(0.82, 1.04, light));
	enamel *= mix(vec3(0.92, 0.935, 0.955), vec3(1.04, 1.023, 0.995), light);

	// Warmth follows the painted gilding; cool enamel and the open arch keep their shape.
	float gold = smoothstep(0.045, 0.24, paint.r - paint.b)
			* smoothstep(0.01, 0.11, paint.g - paint.b);
	float reflection = 0.75 + 0.25 * cos(UV.y * 9.0 - UV.x * 3.0);
	enamel = mix(enamel, vec3(1.0, 0.88, 0.60), gold * reflection * light * 0.46);
	enamel *= mix(vec3(1.0), vec3(0.82, 0.805, 0.80), pressure);
	COLOR = vec4(enamel, paint.a);
}
