// Небо 3D-долины NULL (ArenaVista, пункт «ВИД» cap_vista; docs/plan-demo/ARENA_BACKDROPS.md): сфера вокруг камеры вместо
// рисованного слоя Layer4Sky. Градиент из цветов неба арены, облака (fbm на плоскости), солнце или луна по DirectionalLight
// арены, ночью — звёзды, и всегда — тонкая шестиугольная сетка купола-мембраны NULL, ярче у кромки.
shader_type spatial;
render_mode unshaded, cull_front, fog_disabled, shadows_disabled;

uniform vec3 top_col : source_color = vec3(0.4, 0.53, 0.76);
uniform vec3 hor_col : source_color = vec3(0.72, 0.74, 0.78);
uniform vec3 sun_col : source_color = vec3(1.0, 0.92, 0.78);
uniform vec3 sun_dir = vec3(0.3, 0.5, -0.8);
uniform float night = 0.0;
uniform vec3 lattice_col : source_color = vec3(0.45, 0.75, 1.0);

varying vec3 dir;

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

float fbm(vec2 p) {
	float a = 0.5;
	float s = 0.0;
	for (int k = 0; k < 5; k++) {
		s += a * vnoise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return s;
}

float hex_edge(vec2 p) {
	const vec2 r = vec2(1.0, 1.7320508);
	const vec2 h = r * 0.5;
	vec2 a = mod(p, r) - h;
	vec2 b = mod(p - h, r) - h;
	vec2 g = dot(a, a) < dot(b, b) ? a : b;
	g = abs(g);
	return 0.5 - max(dot(g, normalize(vec2(1.0, 1.7320508))), g.x);
}

void vertex() {
	dir = VERTEX;
}

void fragment() {
	vec3 d = normalize(dir);
	float up = d.y;
	float u = max(up, 0.0);
	vec3 col = mix(hor_col, top_col, pow(smoothstep(0.0, 0.55, u), 0.8));
	col = mix(col, hor_col * 0.85, smoothstep(0.0, -0.12, up));
	vec3 sd = normalize(sun_dir);
	float s = max(dot(d, sd), 0.0);
	// облака: проекция на плоскость неба, медленный дрейф
	vec2 p = d.xz / (u + 0.12) * 1.1;
	float c = fbm(p + vec2(TIME * 0.006, 0.0));
	float c2 = fbm(p * 2.3 + vec2(4.0 + TIME * 0.011, 1.3));
	float dens = c * 0.72 + c2 * 0.38;
	float cov = smoothstep(0.58, 0.86, dens) * smoothstep(0.01, 0.14, u) * (1.0 - 0.55 * smoothstep(0.5, 0.95, u));
	float lit = clamp(0.55 + (fbm(p + sd.xz * 0.2 + vec2(TIME * 0.006, 0.0)) - c) * 3.2, 0.0, 1.0);
	vec3 cday = mix(mix(hor_col, top_col, 0.35) * 0.82, vec3(1.0, 0.97, 0.93), lit);
	cday += sun_col * pow(s, 6.0) * 0.35 * lit;
	vec3 cnight = mix(top_col * 1.5, hor_col * 1.7, lit) + sun_col * pow(s, 8.0) * 0.2 * lit;
	col = mix(col, mix(cday, cnight, night), cov * mix(0.92, 0.7, night));
	// солнце (днём) / луна (ночью)
	float disc = smoothstep(mix(0.99935, 0.99955, night), mix(0.9997, 0.9998, night), s);
	col += sun_col * (disc * mix(7.0, 2.2, night) + pow(s, 28.0) * mix(0.32, 0.12, night) + pow(s, 4.0) * mix(0.08, 0.02, night)) * (1.0 - cov * 0.75);
	// звёзды — только ночью
	float az = atan(d.x, -d.z);
	float pol = acos(clamp(u, 0.0, 1.0));
	vec2 sg = vec2(az * 140.0, pol * 140.0);
	vec2 cell = floor(sg);
	vec2 off = vec2(hash12(cell), hash12(cell + 17.3));
	float bright = pow(hash12(cell + 3.1), 16.0);
	col += vec3(0.85, 0.9, 1.0) * bright * 5.0 * smoothstep(0.16, 0.0, length(fract(sg) - off)) * night * smoothstep(0.04, 0.3, u) * (1.0 - cov);
	// купол-мембрана NULL: шестиугольная сетка, ярче к кромке
	vec2 hp = vec2(az * 22.0 / 3.14159, pol * 22.0 / 3.14159 * 1.15);
	float line = smoothstep(0.03, 0.0, hex_edge(hp));
	float fres = mix(0.08, 1.0, pow(1.0 - u, 4.0));
	float shimmer = 0.6 + 0.4 * vnoise(hp * 0.4 + TIME * 0.05);
	col += lattice_col * line * fres * shimmer * mix(0.05, 0.09, night) * step(0.0, up) * (1.0 - smoothstep(0.9, 1.0, u));
	col += lattice_col * fres * mix(0.015, 0.05, night) * step(0.0, up);
	ALBEDO = col;
}
