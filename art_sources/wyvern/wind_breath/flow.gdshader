shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D paintings : source_color, filter_linear, repeat_disable;
const vec2 stages = vec2(16.0,3.0);
const float TAU_F = 6.283185307;

vec4 painting(int key, vec2 uv) {
	if (any(lessThan(uv,vec2(0.0))) || any(greaterThan(uv,vec2(1.0)))) {
		return vec4(0.0);
	}
	vec2 p = clamp(uv, vec2(0.0021,0.0046), vec2(0.9979,0.9954));
	vec4 ink = texture(paintings,(vec2(float(key%2),float(key/2)) + p) / vec2(2.0,4.0));
	return vec4(ink.rgb * ink.a, ink.a);
}

vec4 flow_sample(float key, vec2 uv) {
	return mix(painting(int(floor(key)), uv), painting(int(ceil(key)), uv),
			smoothstep(0.0, 1.0, fract(key)));
}

void fragment() {
	vec2 panel = UV * stages;
	vec2 p = fract(panel);
	float t = floor(panel.x) / 15.0;
	int row = int(floor(panel.y));
	float key;
	if (row == 0) {
		key = t;
	} else if (row == 1) {
		key = 2.0 + 3.0*t;
	} else {
		key = 6.0 + t;
	}

	// Twisting pressure follows the front. The inlet remains attached to the lips.
	float station = smoothstep(0.02,0.82,p.x);
	float wave = TAU_F * (p.x * 1.23 - 1.65*t);
	vec2 offset = vec2(0.017*cos(wave),0.044*sin(wave)) * station;
	if (row == 0) offset *= -0.55;
	if (row == 2) offset *= 1.55;
	vec2 uv = p + offset;
	vec4 ink = flow_sample(key, uv);
	// The lower bank of each painted ribbon is in shadow. An offset impression
	// of its own silhouette gives the pale upper crest contrast over white wings.
	float under = flow_sample(key, uv - vec2(0.002, 0.040)).a;
	float high = flow_sample(key, uv + vec2(0.001, 0.035)).a;
	float alpha = max(ink.a, 0.84 * under);
	float rim = smoothstep(0.07, 0.62, high - under);
	float crest = 0.5 + 0.5 * cos(wave*1.4 - p.y*4.2);
	float pearl = smoothstep(0.45, 0.91, ink.a) * (0.19 + 0.35 * crest) + 0.74 * rim;
	vec3 bank = mix(vec3(0.035, 0.29, 0.43), vec3(0.29, 0.32, 0.58), 0.25*crest);
	vec3 water = mix(vec3(0.10, 0.61, 0.72), vec3(0.43, 0.84, 0.91), 0.7*crest);
	vec3 pigment = mix(water, vec3(0.94, 0.98, 1.0), min(pearl, 1.0));
	float front = clamp(ink.a / max(alpha, 0.001), 0.0, 1.0);
	COLOR = vec4(mix(bank, pigment, front), alpha);
}
