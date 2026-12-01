// Ночное небо над стадионом NULL (ArenaNight, пункт «ВИД» cap_arena; docs/plan-demo/ARENA_BACKDROPS.md).
// Тёмно-синий градиент, звёзды, туманность и купол-мембрана NULL: шестиугольная сетка по сфере, ярче у кромки (вид изнутри
// купола под косым углом), и тёплое зарево прожекторов у горизонта. Без TIME — небо и его отражения считаются один раз.
shader_type sky;

uniform vec3 zenith : source_color = vec3(0.006, 0.012, 0.045);
uniform vec3 mid : source_color = vec3(0.02, 0.05, 0.13);
uniform vec3 horizon : source_color = vec3(0.07, 0.13, 0.26);
uniform vec3 glow_warm : source_color = vec3(1.0, 0.55, 0.22);
uniform float glow_warm_amt = 0.22;
uniform vec3 lattice_col : source_color = vec3(0.3, 0.68, 1.0);
uniform float lattice_amt = 0.55;
uniform float lattice_cells = 26.0;
uniform float stars_amt = 1.0;
uniform float nebula_amt = 0.35;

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
	for (int k = 0; k < 4; k++) {
		s += a * vnoise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return s;
}

// расстояние до ребра шестиугольной ячейки (0 — на ребре)
float hex_edge(vec2 p) {
	const vec2 r = vec2(1.0, 1.7320508);
	const vec2 h = r * 0.5;
	vec2 a = mod(p, r) - h;
	vec2 b = mod(p - h, r) - h;
	vec2 g = dot(a, a) < dot(b, b) ? a : b;
	g = abs(g);
	return 0.5 - max(dot(g, normalize(vec2(1.0, 1.7320508))), g.x);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float el = clamp(d.y, -1.0, 1.0);
	float up = max(el, 0.0);
	// градиент: у горизонта светлее и синее, к зениту — почти чёрный синий
	vec3 col = mix(horizon, mid, smoothstep(0.0, 0.25, up));
	col = mix(col, zenith, smoothstep(0.2, 0.85, up));
	// зарево прожекторов стадиона у горизонта (тёплое)
	col += glow_warm * glow_warm_amt * exp(-up * 9.0) * (0.6 + 0.4 * fbm(vec2(atan(d.x, -d.z) * 3.0, 0.0)));
	// сферические координаты для узоров
	float az = atan(d.x, -d.z);
	float pol = acos(clamp(up, 0.0, 1.0));
	vec2 sp = vec2(az * 1.6, pol * 2.4);
	// туманность: лиловая и синяя дымка выше горизонта
	float neb = fbm(sp * 1.4 + vec2(3.0, 1.0));
	float neb2 = fbm(sp * 3.1 - vec2(5.0, 2.0));
	float band = smoothstep(0.2, 0.7, up) * (1.0 - smoothstep(0.75, 1.0, up));
	col += (vec3(0.16, 0.08, 0.32) * smoothstep(0.45, 0.85, neb) + vec3(0.05, 0.12, 0.3) * smoothstep(0.5, 0.9, neb2)) * nebula_amt * band;
	// звёзды: ячейки сетки направлений, в каждой — одна точка случайной яркости
	vec2 sg = vec2(az * 120.0, pol * 120.0);
	vec2 cell = floor(sg);
	vec2 off = vec2(hash12(cell), hash12(cell + 17.3));
	float dist = length(fract(sg) - off);
	float bright = pow(hash12(cell + 3.1), 18.0);
	col += vec3(0.85, 0.9, 1.0) * bright * 6.0 * smoothstep(0.16, 0.0, dist) * stars_amt * smoothstep(0.05, 0.3, up);
	// купол-мембрана: шестиугольники по сфере, кромка купола у горизонта ярче (как плёнка под косым углом)
	vec2 hp = vec2(az * lattice_cells / 3.14159, pol * lattice_cells / 3.14159 * 1.15);
	float e = hex_edge(hp);
	float line = smoothstep(0.06, 0.0, e);
	float fres = mix(0.18, 1.0, pow(1.0 - up, 3.0));
	float shimmer = 0.55 + 0.45 * fbm(hp * 0.35);
	col += lattice_col * lattice_amt * line * fres * shimmer * step(0.0, el) * (1.0 - smoothstep(0.92, 1.0, up));
	// плёнка купола — общее голубое свечение к кромке
	col += lattice_col * 0.06 * fres * step(0.0, el);
	// ниже горизонта — тёмная чаша
	col = mix(col, horizon * 0.25, smoothstep(0.0, -0.08, el));
	COLOR = col;
}
