// Батарея прожекторов стадиона (ArenaNight, пункт «ВИД» cap_arena): сетка круглых ламп на тёмной раме. Лампы ярче 1 —
// свечение (glow) окружения даёт ореол, глубина резкости — боке. Квад смотрит на поле.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform vec3 lamp : source_color = vec3(1.0, 0.86, 0.62);
uniform float energy = 7.0;
uniform vec2 grid = vec2(4.0, 2.0);
uniform vec3 frame : source_color = vec3(0.02, 0.022, 0.028);

void fragment() {
	vec2 g = UV * grid;
	vec2 c = fract(g) - 0.5;
	float r = length(c) * 2.0;
	float bulb = smoothstep(0.8, 0.55, r);
	float halo = smoothstep(1.0, 0.6, r) * 0.25;
	ALBEDO = mix(frame, lamp * energy, bulb) + lamp * energy * 0.08 * halo;
}
