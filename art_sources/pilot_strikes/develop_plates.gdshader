shader_type canvas_item;
render_mode unshaded, blend_disabled;

// The source is a 3 x 3 contact sheet. The output is one 8-frame strip for
// each original painting. The gameplay renderer only samples this baked atlas.
uniform sampler2D plates : source_color, filter_linear, repeat_disable;

void fragment() {
	vec2 grid = UV * vec2(8.0, 9.0);
	vec2 cell = fract(grid);
	float row = floor(grid.y);
	float t = floor(grid.x) / 7.0;
	vec2 source_cell = vec2(mod(row, 3.0), floor(row / 3.0));
	vec2 p = cell - vec2(0.5);

	// Uncoil the lunar ink and the two air ribbons by a few degrees with
	// the brighter core held in place. Straight steel keeps its rigid edge.
	if (row == 3.0 || row == 5.0 || row == 7.0) {
		float turn = (t - 0.32) * dot(p, p) * (row == 7.0 ? 0.74 : 1.5);
		p = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * p;
	}
	vec2 ink_uv = p + vec2(0.5);
	vec4 ink = texture(plates, (source_cell + clamp(ink_uv, vec2(0.002), vec2(0.998))) / 3.0);
	float luma = dot(ink.rgb, vec3(0.28, 0.56, 0.16));
	float edge = clamp(0.52*ink.a + 0.30*luma + 0.18*(1.0-cell.x), 0.0, 1.0);
	// Worn outer paint and the trailing end lift before the bright center.
	// A single smooth threshold keeps the soft alpha without screen noise.
	float erosion = smoothstep(0.23, 1.0, t) * 0.74;
	ink.a *= smoothstep(erosion-0.06, erosion+0.06, edge);
	float fringe = smoothstep(0.03, 0.16, edge-erosion) * (1.0-smoothstep(0.16, 0.36, edge-erosion));
	ink.rgb = mix(ink.rgb, vec3(1.0,0.97,0.87), fringe * (0.08 + 0.22*t));
	if (ink_uv.x < 0.0 || ink_uv.x > 1.0 || ink_uv.y < 0.0 || ink_uv.y > 1.0) {
		ink.a = 0.0;
	}
	COLOR = ink;
}
