shader_type spatial;
render_mode cull_back;
#include "common.gdshaderinc"
instance uniform float fade = 1.0;
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.0); float y = clamp(lp.y, 0.0, 1.0);
	float crack = 1.0 - smoothstep(0.0, 0.035, abs(vn(vec2(lp.x * 9.0 + lp.z * 7.0, lp.y * 6.0)) - 0.5));
	vec3 c = mix(vec3(0.03, 0.16, 0.40), vec3(0.22, 0.50, 0.76), y * y); ALBEDO = c + crack * 0.16; EMISSION = c * 0.16 + vec3(0.5, 0.8, 1.0) * (rim * 0.28 + crack * 0.06);
	ROUGHNESS = 0.12; SPECULAR = 0.7; ALPHA = 0.88 * fade;
}
