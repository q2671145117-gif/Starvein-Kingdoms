shader_type canvas_item;
render_mode unshaded;

// Each crown, feather front, constellation, bough, dragon and sword fan has
// four independent paintings. Blend premultiplied colors across thin edges.
uniform float exposure : hint_range(0.0, 3.0) = 0.0;
uniform float playhead = 0.0;
uniform float current : hint_range(0.0, 0.03) = 0.008;
varying vec4 tint;

void vertex() {
    tint = COLOR;
}

void fragment() {
    vec2 cell = UV * vec2(4.0, 1.0);
    float envelope = sin(3.14159 * cell.x) * sin(3.14159 * cell.y);
    vec2 ripple = vec2(sin(9.0 * cell.y - playhead * 2.2),
                       cos(7.0 * cell.x + playhead * 1.7));
    cell = clamp(cell + current * envelope * ripple, vec2(0.008), vec2(0.992));
    float frame = floor(exposure);
    vec4 a = texture(TEXTURE, vec2((frame + cell.x) * 0.25, cell.y));
    vec4 b = texture(TEXTURE, vec2((min(frame + 1.0, 3.0) + cell.x) * 0.25, cell.y));
    float blend = smoothstep(0.0, 1.0, fract(exposure));
    float alpha = mix(a.a, b.a, blend);
    vec3 pigment = mix(a.rgb * a.a, b.rgb * b.a, blend) / max(alpha, 0.0001);
    COLOR = vec4(pigment * tint.rgb, alpha * tint.a);
}
