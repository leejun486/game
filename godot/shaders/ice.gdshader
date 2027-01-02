shader_type spatial;
render_mode cull_back;
#include "common.gdshaderinc"
instance uniform float fade = 1.0;
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.0); float y = clamp(lp.y, 0.0, 1.0);
	float crack = 1.0 - smoothstep(0.0, 0.035, abs(vn(vec2(lp.x * 9.0 + lp.z * 7.0, lp.y * 6.0)) - 0.5));
	// 면마다 밝기를 달리하고 모서리와 세로 결을 희게 그어 맑은 수정처럼 보이게 한다
	float face = 0.5 + 0.5 * dot(normalize(NORMAL), normalize(vec3(-0.6, 0.5, 0.6))); vec3 dn = fwidth(NORMAL); float ridge = smoothstep(0.05, 0.4, dn.x + dn.y + dn.z);
	float vein = smoothstep(0.60, 0.72, vn(vec2(lp.x * 13.0 + lp.z * 11.0, lp.y * 1.6 + 4.0))); float mist = vn(vec2(lp.x * 4.0 - lp.z * 5.0, lp.y * 2.4));
	vec3 c = mix(mix(vec3(0.06, 0.24, 0.50), vec3(0.26, 0.56, 0.84), mist), vec3(0.56, 0.82, 1.0), smoothstep(0.25, 1.0, y) * 0.40 + face * face * 0.22); float white = clamp(ridge * 0.9 + vein * 0.35 + crack * 0.25, 0.0, 1.0);
	ALBEDO = mix(c, vec3(0.95, 0.99, 1.0), white); EMISSION = c * 0.20 + vec3(0.6, 0.85, 1.0) * (rim * 0.30 + white * 0.25);
	ROUGHNESS = 0.12; SPECULAR = 0.7; ALPHA = mix(0.74, 0.97, clamp(white + rim, 0.0, 1.0)) * fade;
}
