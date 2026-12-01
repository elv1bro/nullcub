// Рельеф 3D-долины NULL (ArenaVista, пункт «ВИД» cap_vista): хребты, дно долины, парящие острова, руины, сосны, обломки.
// Цвет — из вершин (материал собирает скрипт), мелкая вариация шумом по миру, свет — от солнца арены.
// Воздушная перспектива своя (FOG): дымка цвета горизонта растёт с расстоянием, у дна долины гуще — дальние хребты
// уходят в небо, как на рисованном фоне, но с настоящим параллаксом.
// bob > 0 — экземпляры MultiMesh покачиваются (обломки в невесомости NULL).
// Свет свой (unshaded): солнце арены по Ламберту + полусфера неба/земли. Штатный PBR не годится: дальние склоны и дно долины
// видны под скользящим углом, и отражение яркого неба по Френелю заливало их белым «молоком» даже при SPECULAR = 0.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

uniform vec3 haze_col : source_color = vec3(0.7, 0.76, 0.86);
uniform float haze_k = 0.0045;
uniform float haze_max = 0.9;
uniform float tint = 1.0;
uniform float bob = 0.0;
uniform vec3 sun_dir = vec3(-0.53, 0.73, 0.44);
uniform vec3 sun_col : source_color = vec3(1.0, 0.93, 0.82);
uniform float sun_e = 1.15;
uniform vec3 amb_sky : source_color = vec3(0.5, 0.6, 0.78);
uniform vec3 amb_ground : source_color = vec3(0.28, 0.27, 0.22);
uniform float amb_e = 0.6;

varying vec3 wpos;
varying vec3 wnrm;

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

void vertex() {
	if (bob > 0.0) {
		float ph = float(INSTANCE_ID) * 1.713;
		VERTEX.y += sin(TIME * 0.5 + ph) * bob;
		float a = sin(TIME * 0.21 + ph) * 0.35;
		mat2 rot = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
		VERTEX.xz = rot * VERTEX.xz;
		NORMAL.xz = rot * NORMAL.xz;
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float n = vnoise(wpos.xz * 0.3 + wpos.y * 0.2) * 0.55 + vnoise(wpos.xz * 1.9 + wpos.y * 0.7) * 0.45;
	vec3 alb = COLOR.rgb * tint * mix(0.8, 1.14, n);
	vec3 nw = normalize(wnrm);
	float ndl = max(dot(nw, normalize(sun_dir)), 0.0);
	float wrap = max(dot(nw, normalize(sun_dir)) * 0.5 + 0.5, 0.0);
	vec3 amb = mix(amb_ground, amb_sky, nw.y * 0.5 + 0.5) * amb_e;
	vec3 col = alb * (sun_col * sun_e * (ndl * 0.8 + wrap * wrap * 0.2) + amb);
	float d = length(VERTEX);
	float h = 1.0 - exp(-d * haze_k);
	h *= mix(1.0, 0.72, smoothstep(0.0, 90.0, wpos.y));
	ALBEDO = mix(col, haze_col, clamp(h, 0.0, haze_max));
}
