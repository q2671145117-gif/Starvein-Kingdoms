shader_type canvas_item;
render_mode unshaded;

uniform float emphasis : hint_range(0.0, 1.0) = 0.0;
uniform float pressure : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 ink = COLOR;
	float breath = 0.5 + 0.5 * cos(TIME * 0.92);
	float sheen = (0.10 + 0.18 * breath + 0.26 * emphasis) * (1.0 - 0.78 * pressure);
	ink.rgb = mix(ink.rgb, vec3(1.0, 0.94, 0.82), sheen);
	ink.a *= 0.80 + 0.11 * breath + 0.09 * emphasis;
	COLOR = ink;
}
