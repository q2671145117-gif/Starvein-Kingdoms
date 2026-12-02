shader_type canvas_item;
render_mode unshaded;

uniform sampler2D illustration : source_color, filter_linear_mipmap, repeat_disable;
uniform bool has_art = false;
uniform vec2 art_size = vec2(1.0);
uniform vec2 focus = vec2(0.5);
uniform float magnification = 1.0;
uniform vec2 card_size = vec2(112.0, 206.0);
uniform float slant = 30.0;
uniform vec4 team_color : source_color;
uniform bool hero = false;
uniform sampler2D frame_art : source_color, filter_linear, repeat_disable;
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
	vec4 pane = vec4(mix(glint, night, UV.y * 0.88), mix(0.57, 0.74, UV.y));
	if (has_art) {
		float artwork_scale = max(card_size.x / art_size.x, card_size.y / art_size.y) * magnification;
		vec2 art_uv = (pixel - card_size * vec2(0.50, 0.43)) / (art_size * artwork_scale) + focus;
		if (all(greaterThanEqual(art_uv, vec2(0.0))) && all(lessThanEqual(art_uv, vec2(1.0)))) {
			vec4 actor = texture(illustration, art_uv);
			float opacity = actor.a + pane.a * (1.0 - actor.a);
			pane = vec4(mix(pane.rgb, actor.rgb, actor.a / opacity), opacity);
		}
	}
	// Keep the portrait luminous where the eye lands. The base softly recedes.
	pane.rgb = mix(pane.rgb, night, 0.31 * smoothstep(0.66, 0.99, UV.y));
	if (cooldown > 0.0) {
		float boundary = 1.0 - cooldown;
		float mask = smoothstep(boundary - 0.007, boundary + 0.007, UV.y);
		pane.rgb = mix(pane.rgb, night, 0.48 * mask);
	}
	vec4 frame = texture(frame_art, UV);
	vec3 lit = mix(pane.rgb, frame.rgb, frame.a);
	float opacity = mix(pane.a, 1.0, frame.a);
	if (locked || waiting) {
		float ink = dot(lit, vec3(0.2126, 0.7152, 0.0722));
		lit = vec3(ink * 0.55);
		opacity = 1.0;
	} else {
		float emphasis = max(max(edge_feedback, attention), hero ? 0.22 : 0.0);
		lit = mix(lit, vec3(1.0, 0.94, 0.72), frame.a * 0.65 * emphasis);
	}
	COLOR = vec4(lit, cover * opacity);
}
