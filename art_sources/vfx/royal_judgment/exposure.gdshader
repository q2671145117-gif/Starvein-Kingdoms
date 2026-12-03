shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D crescent : filter_linear, repeat_disable;
uniform sampler2D ground : filter_linear, repeat_disable;
uniform sampler2D contact : filter_linear, repeat_disable;
uniform float exposures = 10.0;

float grain_hash(vec2 p) {
	return fract(sin(dot(p, vec2(113.29, 274.73))) * 43758.5453);
}

float grain_field(vec2 p) {
	vec2 base = floor(p);
	vec2 mix_uv = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	float top = mix(grain_hash(base), grain_hash(base + vec2(1.0, 0.0)), mix_uv.x);
	float bottom = mix(grain_hash(base + vec2(0.0, 1.0)), grain_hash(base + 1.0), mix_uv.x);
	return mix(top, bottom, mix_uv.y);
}

void fragment() {
	vec2 atlas = UV * vec2(exposures, 3.0);
	vec2 pixel = fract(atlas);
	float t = floor(atlas.x) / (exposures - 1.0);
	float phase = floor(atlas.y);
	vec2 field = pixel;
	float reveal;
	vec4 ink;

	if (phase < 0.5) {
		// The hot front travels down the cut while the two tips detach into ribbons.
		field.x += (0.016 * sin(field.y * 15.0 - t * 9.5) + 0.009 * sin(field.y * 43.0 + t * 12.0)) * sin(t * 3.14159);
		field.y += (0.5 - field.x) * 0.18 * t;
		ink = texture(crescent, field);
		float along = pixel.x * 0.13 + pixel.y * 0.76;
		reveal = mix(0.36, 1.0, smoothstep(along - 0.13, along + 0.05, 0.45 + 2.6 * t));
	} else if (phase < 1.5) {
		// A radial expanding front crosses the sandy painting rather than scaling a ring.
		vec2 ray = (pixel - 0.5) * vec2(1.0, 2.5);
		float depth = length(ray);
		field.x += sign(ray.x) * (0.026 * cos(17.0 * depth - 9.0 * t) - 0.034 * t);
		field.y += 0.014 * sin(pixel.x * 28.0 - 10.0 * t);
		ink = texture(ground, field);
		reveal = mix(0.32, 1.0, smoothstep(depth - 0.10, depth + 0.13, 0.25 + 2.0 * t));
	} else {
		// Impact starts at contact and climbs towards the tips of the painted shards.
		field += (0.5 - field) * 0.17 * t;
		field.x += 0.009 * sin(field.y * 21.0 + t * 15.0);
		ink = texture(contact, field);
		float head = 0.79 - pixel.y;
		reveal = mix(0.31, 1.0, smoothstep(head - 0.04, head + 0.10, 0.26 + 2.0 * t));
	}

	float grain = mix(grain_field(field * 22.0), grain_field(field * 57.0), 0.58);
	float breakup = smoothstep(0.34, 1.0, t);
	float tissue = clamp(ink.a * 0.73 + grain * 0.27, 0.0, 1.0);
	float threshold = 0.02 + 1.10 * breakup;
	float remainder = smoothstep(threshold - 0.09, threshold + 0.07, tissue);
	float scorch = smoothstep(0.035, 0.14, tissue - threshold) * (1.0 - smoothstep(0.14, 0.26, tissue - threshold));
	vec3 last_light = mix(ink.rgb, vec3(1.0, 0.84, 0.59), scorch * breakup * 0.42);
	COLOR = vec4(last_light, ink.a * reveal * remainder);
}
