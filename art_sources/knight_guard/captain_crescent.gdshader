shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D painted_edge : source_color, filter_linear, repeat_disable;
const float EXPOSURES = 6.0;

vec4 paint(vec2 p) {
	if (any(lessThan(p, vec2(0.0))) || any(greaterThan(p, vec2(1.0)))) {
		return vec4(0.0);
	}
	return texture(painted_edge, p);
}

void fragment() {
	float panel = UV.x * EXPOSURES;
	float phase = floor(panel) / (EXPOSURES - 1.0);
	vec2 uv = vec2(fract(panel), (UV.y - 0.1) / 0.8);
	vec4 blade = paint(uv);
	// The first glint catches near the tip. Light travels down the original
	// painted edge, then the broad feathered trail thins away.
	float along_edge = (uv.x + 1.0 - uv.y) * 0.5;
	float sweep = mix(0.70, -0.17, smoothstep(0.0, 0.65, phase));
	float reveal = smoothstep(sweep - 0.18, sweep + 0.03, along_edge);
	float spent = smoothstep(0.48, 1.0, phase);
	float crest = 1.0 - smoothstep(0.0, 0.19, abs(along_edge - sweep - 0.13));
	vec3 warm = mix(blade.rgb, vec3(1.0, 0.98, 0.90), 0.36 * crest);
	COLOR = vec4(warm, blade.a * reveal * (1.0 - 0.91 * spent));
}
