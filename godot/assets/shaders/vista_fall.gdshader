// Водопад с парящего острова (ArenaVista, пункт «ВИД» cap_vista): вертикальная лента, струи бегут вниз, внизу вода
// рассыпается в дымку — в невесомости NULL она не долетает до земли. UV.y = 0 у кромки острова.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec3 water : source_color = vec3(0.82, 0.9, 1.0);
uniform vec3 haze_col : source_color = vec3(0.7, 0.76, 0.86);
uniform float haze_k = 0.0045;
uniform float speed = 0.35;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x), mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0)), u.x), u.y);
}

void fragment() {
	float x = UV.x;
	float y = UV.y;
	float streak = vnoise(vec2(x * 14.0, y * 3.0 - TIME * speed * 3.0)) * 0.6 + vnoise(vec2(x * 31.0, y * 7.0 - TIME * speed * 5.0)) * 0.4;
	float width = smoothstep(0.0, 0.25, x) * smoothstep(1.0, 0.75, x);
	float spread = mix(1.0, 0.45, y);
	float a = smoothstep(0.35, 0.75, streak) * width * (1.0 - smoothstep(0.35, 1.0, y)) * spread;
	a += width * smoothstep(0.25, 0.7, y) * (1.0 - smoothstep(0.7, 1.0, y)) * 0.25 * vnoise(vec2(x * 5.0, y * 2.0 - TIME * 0.2));
	float h = 1.0 - exp(-length(VERTEX) * haze_k);
	ALBEDO = mix(water, haze_col, h * 0.8);
	ALPHA = clamp(a, 0.0, 1.0) * 0.85;
}
