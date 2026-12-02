shader_type canvas_item;
render_mode unshaded;

uniform float daylight : hint_range(0.0, 1.0) = 0.5;
uniform float wind_phase : hint_range(0.0, 1.0) = 0.0;
// Authored in the painting's coordinates. R = tip flexibility, G = wet interior,
// B = downstream angle (0..PI, since the river winds towards the viewer).
uniform sampler2D valley_motion : filter_linear, repeat_disable;

vec2 plant_bend(vec2 uv, float phase, float flexibility) {
	// A gust travels east. Local branch delays and finer blade oscillations ride it.
	float beat = phase * TAU;
	float gust = sin(beat * 17.0 - uv.x * 9.0 - uv.y * 2.1);
	float flutter = sin(beat * 29.0 - uv.x * 23.0 + uv.y * 10.0);
	float bend = 0.39 + 0.70 * gust + 0.19 * flutter;
	float sweep = mix(10.0, 14.0, step(0.60, uv.y));
	return vec2(sweep * bend, 2.4 * bend * bend + 1.5 * flutter) * flexibility;
}

void fragment() {
	vec4 pigment = COLOR;
	// Sky, rock, buildings and most of the hillside only sample the original painting.
	bool plants = (UV.x < 0.475 && UV.y < 0.47) || (UV.x < 0.55 && UV.y > 0.67);
	bool river = UV.x > 0.525 && UV.y > 0.64;
	if (plants || river) {
		vec3 motion = texture(valley_motion, UV).rgb;
		if (motion.r > 0.003) {
			pigment = texture(TEXTURE, UV - plant_bend(UV, wind_phase, motion.r) * TEXTURE_PIXEL_SIZE);
		} else if (motion.g > 0.003) {
			float wet = motion.g;
			float angle = PI * motion.b;
			vec2 direction = vec2(cos(angle), sin(angle));
			float depth = smoothstep(0.65, 0.98, UV.y);
			// Crossfade two downstream-moving copies of the original painted reflections.
			// Both have zero influence at either bank and are extinguished before resetting.
			float travel = fract(wind_phase * 24.0 + UV.y * 1.8);
			vec2 excursion = direction * TEXTURE_PIXEL_SIZE * wet * mix(4.0, 15.0, depth);
			vec3 a = texture(TEXTURE, UV - (travel - 0.5) * excursion).rgb;
			vec3 b = texture(TEXTURE, UV - (fract(travel + 0.5) - 0.5) * excursion).rgb;
			vec3 water = mix(a, b, abs(2.0 * travel - 1.0));
			float eddy = sin(UV.x * 43.0 + UV.y * 32.0 - TAU * wind_phase * 3.0);
			float roughness = 0.52 + 0.48 * sin(UV.x * 68.0 - UV.y * 37.0 + 2.1 * eddy);
			float ripple = roughness * sin(UV.y * 881.0 + UV.x * 76.0 + 2.4 * eddy
				- TAU * wind_phase * 19.0);
			float shimmer = smoothstep(0.20, 0.84, water.r) * wet * mix(0.022, 0.061, depth);
			pigment.rgb = water + vec3(1.0, 0.78, 0.65) * shimmer * ripple;
		}
	}
	float warm_pigment = smoothstep(0.01, 0.29,
		pigment.r - dot(pigment.gb, vec2(0.52, 0.48)));
	float horizon = smoothstep(0.16, 0.49, UV.y) * (1.0 - smoothstep(0.62, 0.96, UV.y));
	vec3 light = vec3(0.060, 0.033, 0.012) * warm_pigment * horizon * daylight;
	COLOR = vec4(pigment.rgb + light * (vec3(1.0) - pigment.rgb), pigment.a);
}
