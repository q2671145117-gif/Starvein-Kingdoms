shader_type canvas_item;
render_mode unshaded;

uniform sampler2D spectrum : source_color, filter_linear, repeat_disable;
uniform float playhead = 0.0;
uniform float glow : hint_range(0.0, 1.0) = 0.25;
uniform float current : hint_range(0.0, 0.04) = 0.009;
uniform float filament_gain : hint_range(0.0, 1.5) = 0.0;
varying vec4 ink;

void vertex() {
    ink = COLOR;
}

void fragment() {
    vec2 uv = UV;
    float envelope = sin(3.141593 * uv.x) * sin(3.141593 * uv.y);
    uv += current * envelope * vec2(sin(uv.y * 8.0 + playhead * 0.64),
                                      cos(uv.x * 6.5 - playhead * 0.51));
    vec4 paint = texture(TEXTURE, uv);
    float light = dot(paint.rgb, vec3(0.2126, 0.7152, 0.0722));
    vec3 glint = texture(spectrum, vec2(clamp(light, 0.0, 1.0), 0.5)).rgb;
    float wave = 0.5 + 0.5 * sin(uv.y * 9.4 - uv.x * 5.1 - playhead * 1.14);
    paint.rgb += glint * light * glow * (0.30 + wave * 0.70);
    float coverage = min(1.0, paint.a * (1.0 + filament_gain * (1.0 - paint.a)));
    COLOR = vec4(paint.rgb * ink.rgb, coverage * ink.a);
}
