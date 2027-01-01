shader_type spatial;
render_mode specular_schlick_ggx;
#include "common.gdshaderinc"
uniform bool paving = false;
varying vec3 wp;
varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(mat3(MODEL_MATRIX) * NORMAL); }
void fragment() {
	if (!paving && hides_player(VERTEX, VIEW_MATRIX, PROJECTION_MATRIX, FRAGCOORD.xy)) discard;
	vec3 q = floor(wp * 22.0 + 0.01);
	vec3 c = COLOR.rgb * (0.8 + 0.28 * h31(q) + 0.18 * h31(floor(wp * 9.0 + 0.01)));
	if (paving) {
		c *= 0.82 + 0.3 * vn(q.xz * 0.09);
		if (abs(vn(q.xz * 0.08 + 9.0) - 0.5) < 0.011) c *= 0.6;
		float ms = vn(q.xz * 0.06 + 40.0) * 0.72 + h31(q + 7.0) * 0.28;
		if (ms > 0.8) c = mix(vec3(0.07, 0.19, 0.06), vec3(0.14, 0.3, 0.08), h31(q + 3.0));
	}
	c *= 1.0 - sky.x * 0.25; float sn = wn.y * 0.8 + 0.3 * h31(q + 1.0) - (paving ? 0.22 : 0.0);
	if (wp.y > -0.35) c = mix(c, SNOW * (0.88 + 0.12 * h31(q)), step(1.3 - sky.y * 0.62, sn + 0.2));
	ALBEDO = c; ROUGHNESS = mix(0.92, 0.45, sky.x); SPECULAR = 0.25 + sky.x * 0.25;
}
