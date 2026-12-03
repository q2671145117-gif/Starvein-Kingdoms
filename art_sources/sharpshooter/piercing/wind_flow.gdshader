shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D ink : source_color, filter_linear, repeat_disable;
const float TAU_F = 6.283185307;
const vec2 gutter = vec2(0.003, 0.005);
const vec2 pivot = vec2(0.52, 0.50);

vec4 painting(int layer, vec2 point) {
	if (any(lessThan(point, vec2(0.0))) || any(greaterThan(point, vec2(1.0)))) {
		return vec4(0.0);
	}
	vec2 safe = clamp(point, gutter, 1.0 - gutter);
	return texture(ink, vec2(safe.x, (float(layer) + safe.y) / 3.0));
}

vec4 crest_over(vec4 far_ink, vec4 near_ink) {
	float a = near_ink.a + far_ink.a * (1.0 - near_ink.a);
	vec3 pigment = (near_ink.rgb * near_ink.a + far_ink.rgb * far_ink.a * (1.0 - near_ink.a));
	return vec4(pigment / max(a, 0.001), a);
}

vec4 helix(vec2 p, float t) {
	float phase = TAU_F * (1.50 * p.x + 1.35 * t);
	float margin = smoothstep(0.025, 0.16, p.x) * (1.0 - smoothstep(0.84, 0.975, p.x));
	vec2 bend = vec2(0.032 * cos(phase), 0.135 * sin(phase + (p.y - 0.5) * 2.0));
	vec4 front = painting(0, p + margin * bend);
	vec4 bank = painting(0, p + vec2(-0.055 * t, 0.10 - bend.y * 0.73) * margin);
	bank.rgb = mix(bank.rgb, vec3(0.08, 0.36, 0.84), 0.43);
	bank.a *= 0.55;
	front.rgb = mix(front.rgb, vec3(0.96, 0.99, 1.0),
			0.23 * smoothstep(0.45, 0.95, front.a) * (0.55 + 0.45 * cos(phase)));
	front.a *= 0.75 + 0.25 * cos(phase - p.y * 5.0);
	return crest_over(bank, front);
}

vec4 impact(vec2 p, float t) {
	vec2 ray = p - pivot;
	float radial = length(ray);
	float spread = mix(0.42, 1.15, smoothstep(0.0, 0.70, t));
	vec2 spiral = vec2(ray.y, -ray.x) * sin(radial * 16.0 - t * 8.0) * t * 0.25;
	vec4 front = painting(1, pivot + (ray + spiral) / spread);
	vec4 after_wave = painting(1, pivot + (ray - spiral) / (spread + 0.23)
			- vec2(0.05 * t, 0.0));
	after_wave.rgb = mix(after_wave.rgb, vec3(0.20, 0.69, 0.99), 0.55);
	after_wave.a *= smoothstep(0.03, 0.30, t) * (1.0 - smoothstep(0.50, 1.0, t)) * 0.64;
	float collapse = smoothstep(0.47, 1.0, t);
	float edges = smoothstep(0.13, 0.78, front.a);
	front.a *= 1.0 - collapse * (0.72 + 0.28 * edges);
	front.rgb = mix(front.rgb, vec3(1.0, 0.97, 0.86), (1.0 - smoothstep(0.03, 0.37, t)) * 0.30);
	return crest_over(after_wave, front);
}

vec4 converge(vec2 p, float t) {
	vec2 ray = p - pivot;
	vec2 twist = ray * vec2(1.5, 1.0);
	float angle = (t - dot(twist, twist) * 0.86) * 3.8;
	mat2 spin = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));
	vec2 drawn = (spin * twist) / vec2(1.5, 1.0);
	float pull = mix(1.12, 0.36, smoothstep(0.0, 1.0, t));
	vec4 brush = painting(2, pivot + drawn / pull);
	brush.rgb = mix(brush.rgb, vec3(1.0, 0.97, 0.82), smoothstep(0.44, 1.0, t) * 0.53);
	brush.a *= 0.45 + 0.55 * smoothstep(0.0, 0.65, t);
	return brush;
}

void fragment() {
	vec2 panel = UV * vec2(8.0, 3.0);
	vec2 p = fract(panel);
	float t = floor(panel.x) / 7.0;
	int layer = int(floor(panel.y));
	if (layer == 0) {
		COLOR = helix(p, t);
	} else if (layer == 1) {
		COLOR = impact(p, t);
	} else {
		COLOR = converge(p, t);
	}
}
