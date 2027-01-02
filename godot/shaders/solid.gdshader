shader_type spatial;
render_mode specular_schlick_ggx;
#include "common.gdshaderinc"
uniform bool paving = false;
varying vec3 wp;
varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(mat3(MODEL_MATRIX) * NORMAL); }
void fragment() {
	if (!paving && hides_player(VERTEX, VIEW_MATRIX, PROJECTION_MATRIX, FRAGCOORD.xy)) discard;
	// 붓으로 칠한 듯한 결: 면의 방향에 맞춰 긴 얼룩을 겹친다
	vec3 an = abs(wn); vec2 uv = an.y > max(an.x, an.z) ? wp.xz : an.x > an.z ? wp.zy : wp.xy; vec2 sd = vec2(wn.x + wn.y * 3.0, wn.z) * 5.0;
	float a = vn(uv * vec2(1.6, 2.4) + sd), b = vn(uv * vec2(5.0, 13.0) + sd + 3.0), e = vn(uv * vec2(31.0, 11.0) + sd);
	vec3 c = COLOR.rgb * (0.70 + 0.30 * smoothstep(0.25, 0.75, a) + 0.20 * smoothstep(0.35, 0.65, b) + 0.10 * e); c *= mix(vec3(0.90, 0.96, 1.10), vec3(1.05, 1.01, 0.94), a);
	if (paving) {
		c *= 0.82 + 0.3 * vn(wp.xz * 2.0);
		float cr = abs(vn(wp.xz * 1.7 + 9.0) * 0.8 + vn(wp.xz * 7.0) * 0.2 - 0.5); c *= mix(0.62, 1.0, smoothstep(0.004, 0.016, cr)); // 금
		float ms = vn(wp.xz * 1.3 + 40.0) * 0.62 + vn(wp.xz * 9.0) * 0.26 + vn(wp.xz * 33.0) * 0.12;
		c = mix(c, mix(vec3(0.05, 0.13, 0.03), vec3(0.15, 0.24, 0.05), vn(wp.xz * 27.0)), smoothstep(0.62, 0.70, ms) * 0.9); // 이끼
		c *= mix(1.0, shade(wp.xz, TIME), 0.7);
	}
	c *= 1.0 - sky.x * 0.25; float sn = wn.y * 0.8 + 0.3 * b - (paving ? 0.22 : 0.0);
	if (wp.y > -0.35) c = mix(c, SNOW * (0.88 + 0.12 * e), smoothstep(-0.05, 0.05, sn + 0.2 - (1.3 - sky.y * 0.62)));
	ALBEDO = c; ROUGHNESS = mix(0.92, 0.45, sky.x); SPECULAR = 0.25 + sky.x * 0.25;
}
