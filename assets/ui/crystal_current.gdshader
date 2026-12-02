shader_type canvas_item;
render_mode unshaded;

uniform sampler2D gemstone : source_color, filter_linear, repeat_disable;
uniform sampler2D bezel : source_color, filter_linear, repeat_disable;
uniform sampler2D grille : source_color, filter_linear, repeat_disable;
uniform vec4 glass_uv; // x, y, width, height of the native glass aperture
uniform float capacity;
uniform float balance;
uniform float gain_start;
uniform float gain_light;

varying vec4 canvas_tint;

void vertex() {
	canvas_tint = COLOR;
}

// Accumulate straight-alpha artwork into one premultiplied local pixel.
vec4 layer_over(vec4 beneath, vec4 art) {
	return vec4(art.rgb * art.a, art.a) + beneath * (1.0 - art.a);
}

void fragment() {
	vec4 track = texture(TEXTURE, UV);
	vec4 bar = vec4(track.rgb * track.a, track.a);
	vec2 inside = (UV - glass_uv.xy) / glass_uv.zw;
	float cell = inside.x * capacity;
	if (balance > 0.0 && (balance >= capacity || cell < balance)) {
		vec4 crystal = texture(gemstone, UV);
		float edge = smoothstep(0.01, 0.14, inside.y) * smoothstep(0.01, 0.14, 1.0 - inside.y);
		edge *= smoothstep(0.015, 0.065, abs(fract(cell + 0.5) - 0.5));
		edge *= smoothstep(0.0, 0.012, min(inside.x, 1.0 - inside.x));

		// A second moving reflection samples the painted facets. The aperture,
		// the blue base facets and all gold metalwork keep their registration.
		float phase = TAU * (inside.x - TIME / 9.0);
		float crest = 0.48 + 0.15 * sin(phase) + 0.065 * sin(phase * 2.0 + 1.7);
		float ribbon = 1.0 - smoothstep(0.015, 0.21, abs(inside.y - crest));
		float rolling = 0.5 - 0.5 * cos(phase + 1.6 * inside.y);
		vec2 reflection_uv = vec2(mix(0.07, 0.93, rolling),
				clamp(0.51 + 0.39 * (inside.y - 0.5) + 0.10 * sin(phase), 0.21, 0.78));
		vec3 facets = texture(gemstone, reflection_uv).rgb;
		vec3 current = mix(crystal.rgb, facets, 0.24);
		current = mix(current, vec3(0.67, 0.95, 1.0), ribbon * (0.23 + 0.25 * rolling));
		crystal.rgb = mix(crystal.rgb, current, edge);
		if (cell >= gain_start) {
			crystal.rgb = mix(crystal.rgb, vec3(0.85, 0.98, 1.0), 0.72 * gain_light * edge);
		}
		bar = layer_over(bar, crystal);
	}
	bar = layer_over(bar, texture(bezel, UV));
	bar = layer_over(bar, texture(grille, UV));
	COLOR = vec4(bar.rgb / max(bar.a, 0.00001), bar.a) * canvas_tint;
}
