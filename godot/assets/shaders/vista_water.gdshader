// Озеро в 3D-долине NULL (ArenaVista, пункт «ВИД» cap_vista): небо в воде по Френелю, мелкая рябь, блик солнца;
// берег неровный — шум по краю эллипса (discard). Дымка — как у рельефа.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform vec3 deep : source_color = vec3(0.08, 0.16, 0.22);
uniform vec3 sky_col : source_color = vec3(0.6, 0.7, 0.85);
uniform vec3 sun_col : source_color = vec3(1.0, 0.92, 0.78);
uniform vec3 sun_dir = vec3(0.3, 0.5, -0.8);
uniform vec3 haze_col : source_color = vec3(0.7, 0.76, 0.86);
uniform float haze_k = 0.0045;
uniform float haze_max = 0.9;

varying vec3 wpos;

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
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 e = (UV - 0.5) * 2.0;
	float edge = length(e) + (vnoise(UV * 7.0) - 0.5) * 0.35;
	if (edge > 0.95) {
		discard;
	}
	vec3 v = normalize(mat3(INV_VIEW_MATRIX) * VERTEX);
	float ripple = vnoise(wpos.xz * vec2(0.25, 1.4) + vec2(TIME * 0.3, 0.0)) - 0.5;
	vec3 n = normalize(vec3(ripple * 0.12, 1.0, ripple * 0.3));
	vec3 r = reflect(v, n);
	float fres = pow(1.0 - abs(v.y), 3.0);
	vec3 col = mix(deep, sky_col, 0.3 + 0.65 * fres);
	col += sun_col * pow(max(dot(r, normalize(sun_dir)), 0.0), 220.0) * 3.0;
	col = mix(col, deep * 0.7, smoothstep(0.75, 0.95, edge) * 0.6);
	float d = length(VERTEX);
	float h = clamp(1.0 - exp(-d * haze_k), 0.0, haze_max);
	ALBEDO = mix(col, haze_col, h);
}
