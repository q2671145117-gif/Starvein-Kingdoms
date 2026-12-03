shader_type canvas_item;
render_mode unshaded, blend_disabled;

// Offline, in straight-alpha space. Each key is a separate ink painting.
// Transport the previous and next brushwork toward each other before blending it.
uniform sampler2D keys : source_color, filter_linear, repeat_disable;

vec2 turn(vec2 p, float a) {
	return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * p;
}

vec4 read_key(float row, float key, vec2 uv) {
	vec2 address = (vec2(key, row) + clamp(uv, vec2(0.002), vec2(0.998))) / vec2(5., 3.);
	vec4 ink = texture(keys, address);
	ink.a *= float(all(greaterThan(uv, vec2(0.002))) && all(lessThan(uv, vec2(0.998))));
	return vec4(ink.rgb * ink.a, ink.a);
}

vec2 transport(float row, vec2 uv, float key, float amount) {
	if (row < 0.5) {
		vec2 p = uv - vec2(0.5);
		return vec2(0.5) + turn(p, amount * (0.16 + length(p) * 0.64)) * (1.0 + amount * 0.04);
	}
	if (row < 1.5) {
		// The bright tip is registered. Let the travelling swell pass through
		// the threads of the tail instead of distorting the whole projectile.
		float trail = clamp((0.89 - uv.x) / 0.75, 0.0, 1.0);
		return uv + amount * trail * vec2(-0.045, 0.065 * cos(uv.x * 8.0 - key * 1.8));
	}
	vec2 p = uv - vec2(0.19375, 0.53125);
	float reach = length(p);
	return vec2(0.19375, 0.53125) + turn(p, amount * (0.19*p.y + 0.06*reach)) * (1.0 - 0.11*amount);
}

void fragment() {
	vec2 grid = UV * vec2(17.0, 4.0);
	float t = floor(grid.x) / 16.0;
	float row = floor(grid.y);
	vec2 uv = fract(grid);
	vec4 ink = vec4(0.0);
	if (row < 2.5) {
		float f = t * 4.0;
		float k = min(3.0, floor(f));
		float w = smoothstep(0.0, 1.0, f - k);
		vec4 a = read_key(row, k, transport(row, uv, k, w));
		vec4 b = read_key(row, k+1.0, transport(row, uv, k, w-1.0));
		ink = mix(a, b, w);
		// A moving specular crest travels through existing translucent ink only.
		float crest = 1.0 - smoothstep(0.03, 0.16, abs(uv.x + uv.y*0.17 - fract(t*1.24)*1.35));
		ink.rgb += ink.a * crest * vec3(0.13,0.092,0.06);
	} else {
		// A split lunar wake travelling over the ground. Project the actual
		// brush colour onto the moving crest, exposing gaps as the wave breaks.
		vec2 p = uv - vec2(0.5);
		float r = length(p);
		float extent = mix(0.065, 0.46, 1.0-pow(1.0-t,1.7));
		float width = mix(0.108, 0.038, t);
		float side = (r-extent)/width;
		float a = atan(p.y, p.x);
		vec2 source = vec2(0.5) + turn(vec2(0.26 + side*0.12,0.0), a-0.8*t+0.07*sin(a*3.0-4.0*t));
		ink = read_key(0.0, 2.0, source);
		float crest = 1.0-smoothstep(0.34,1.0,abs(side));
		float opening = smoothstep(-0.87,-0.30,cos(2.0*a-2.6*t)+0.20*sin(5.0*a));
		ink *= crest * opening * (1.0-smoothstep(0.46,1.0,t));
	}
	COLOR = vec4(clamp(ink.rgb / max(ink.a, 0.0001), vec3(0.0), vec3(1.0)), ink.a);
}
