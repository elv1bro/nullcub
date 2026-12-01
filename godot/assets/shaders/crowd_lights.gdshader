// Огоньки на трибунах (ArenaNight, пункт «ВИД» cap_arena): фонарики телефонов, браслеты и вспышки камер — точки над головами
// зрителей. MultiMesh квадов, всегда лицом к камере; под глубиной резкости дальний план превращает их в боке, как на капсуле.
// INSTANCE_CUSTOM: r — фаза, g — скорость мерцания, b — вид (< 0.8 — ровный огонёк, иначе — вспышка камеры), a — яркость.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float energy = 2.6;
uniform float flash_energy = 9.0;
uniform float excite = 0.0;   // азарт толпы 0..1 — больше вспышек

varying vec4 cust;
varying vec3 tint;

void vertex() {
	cust = INSTANCE_CUSTOM;
	tint = COLOR.rgb;
	// поворот к камере (billboard) с сохранением масштаба экземпляра
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float disc = smoothstep(1.0, 0.15, r);
	float t = TIME * cust.g + cust.r * 6.2831;
	float k;
	if (cust.b < 0.8) {
		k = energy * (0.65 + 0.35 * sin(t)) * cust.a;
	} else {
		// вспышка: короткий пик раз в несколько секунд; азарт делает их чаще
		float period = mix(5.0, 1.6, excite);
		float ph = fract(TIME / period + cust.r);
		k = flash_energy * smoothstep(0.06, 0.0, ph) * cust.a;
	}
	ALBEDO = tint * k * disc;
}
