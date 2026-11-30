shader_type canvas_item;
render_mode unshaded;

uniform sampler2D illustration : source_color, filter_linear_mipmap, repeat_disable;
uniform bool has_art = false;
uniform vec2 art_size = vec2(1.0);
uniform vec2 focus = vec2(0.5);
uniform float magnification = 1.0;
uniform vec2 card_size = vec2(154.0, 104.0);
uniform float slant = 20.0;
uniform vec4 team_color : source_color;
uniform bool hero = false;
uniform bool waiting = false;
uniform bool locked = false;
uniform float cooldown : hint_range(0.0, 1.0) = 0.0;
uniform float edge_feedback : hint_range(0.0, 1.0) = 0.0;
uniform float attention : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 pixel = UV * card_size;
	float inset = slant * (1.0 - UV.y);
	float horizontal = min(pixel.x - inset, card_size.x - slant + inset - pixel.x);
	float edge = min(horizontal, min(pixel.y, card_size.y - pixel.y));
	float cover = smoothstep(0.0, 1.25, edge);

	vec3 night = mix(vec3(0.025, 0.037, 0.080), team_color.rgb * 0.47, 0.40);
	vec3 glint = mix(night, team_color.rgb, 0.40);
	vec4 pane = vec4(mix(glint, night, UV.y * 0.88), mix(0.68, 0.84, UV.y));
	if (has_art) {
		float artwork_scale = max(card_size.x / art_size.x, card_size.y / art_size.y) * magnification;
		vec2 art_uv = (pixel - card_size * vec2(0.44, 0.52)) / (art_size * artwork_scale) + focus;
		if (all(greaterThanEqual(art_uv, vec2(0.0))) && all(lessThanEqual(art_uv, vec2(1.0)))) {
			vec4 actor = texture(illustration, art_uv);
			float ink = dot(actor.rgb, vec3(0.299, 0.587, 0.114));
			float softening = waiting || locked ? 0.29 : 0.0;
			actor.rgb = mix(actor.rgb, vec3(ink), softening) * (1.0 - softening * 0.49);
			float opacity = actor.a + pane.a * (1.0 - actor.a);
			pane = vec4(mix(pane.rgb, actor.rgb, actor.a / opacity), opacity);
		}
	}
	// Footer shadow keeps the small upright name readable over any illustration.
	pane.rgb = mix(pane.rgb, night, 0.88 * smoothstep(0.67, 0.99, UV.y));
	if (cooldown > 0.0) {
		float boundary = 1.0 - cooldown;
		float mask = smoothstep(boundary - 0.007, boundary + 0.007, UV.y);
		pane.rgb = mix(pane.rgb, night, 0.48 * mask);
		pane.rgb += team_color.rgb * 0.17 * (1.0 - smoothstep(0.0, 0.012, abs(UV.y - boundary)));
	}
	vec3 pale = hero ? vec3(1.0, 0.88, 0.57) : mix(team_color.rgb, vec3(0.83, 0.92, 1.0), 0.52);
	vec3 metal = hero ? vec3(0.51, 0.32, 0.10) : team_color.rgb * 0.58;
	float lap = fract(UV.x * 1.22 + UV.y * 0.67);
	vec3 rim = mix(metal, pale, 0.37 + 0.63 * smoothstep(0.16, 0.84, abs(lap - 0.5) * 2.0));
	rim = mix(rim, vec3(1.0, 0.94, 0.72), 0.64 * max(edge_feedback, attention));
	float bevel = 1.0 - smoothstep(hero ? 2.2 : 1.5, hero ? 3.6 : 2.6, edge);
	vec3 lit = mix(pane.rgb, rim, bevel);
	COLOR = vec4(lit, cover * mix(pane.a, 0.99, bevel));
}
