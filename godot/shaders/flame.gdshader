shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "common.gdshaderinc"
varying flat vec4 cu;
void vertex() {
	cu = INSTANCE_CUSTOM; vec3 o = MODEL_MATRIX[3].xyz; vec3 r = INV_VIEW_MATRIX[0].xyz; float s = length(MODEL_MATRIX[0].xyz), t = length(MODEL_MATRIX[1].xyz);
	float up = 1.0 - UV.y; vec3 p = o + r * VERTEX.x * s + vec3(0.0, up * t, 0.0); p.x += up * up * sky.z * 0.5;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}
void fragment() {
	vec2 u = floor(UV * vec2(18.0, 26.0)) / vec2(18.0, 26.0); float up = 1.0 - u.y; float tm = floor(TIME * 14.0) / 14.0 + cu.x * 9.0;
	float n = vn(vec2(u.x * 4.5 + cu.x * 40.0, u.y * 4.0 + tm * 3.2)) * 0.65 + vn(vec2(u.x * 9.0 - cu.x * 20.0, u.y * 8.0 + tm * 5.0)) * 0.35;
	float shape = (1.0 - abs(u.x - 0.5) * 2.0 - up * 0.55) * 0.9 + (n - 0.5) * 1.25 - up * 0.35;
	shape *= smoothstep(0.0, 0.25, cu.y); if (shape < 0.1) discard;
	vec3 c = shape > 0.72 ? vec3(1.25, 0.72, 0.22) : shape > 0.4 ? vec3(1.1, 0.30, 0.03) : vec3(0.50, 0.06, 0.012);
	ALBEDO = c * (0.95 + 0.25 * cu.y); ALPHA = shape > 0.4 ? 0.92 : 0.6;
}
