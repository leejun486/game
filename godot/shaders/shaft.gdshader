shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "common.gdshaderinc"
// 무너진 천장 틈으로 드는 빛기둥
uniform vec3 tint : source_color = vec3(0.6, 0.85, 0.9);
void fragment() {
	vec2 q = floor(UV * vec2(60.0, 90.0)) / vec2(60.0, 90.0); float x = abs(q.x - 0.5) * 2.0; float w = mix(0.45, 1.0, q.y);
	float a = smoothstep(w, w * 0.3, x) * (1.0 - smoothstep(0.55, 1.0, q.y)) * smoothstep(0.0, 0.1, q.y);
	a *= 0.6 + 0.6 * vn(vec2(q.x * 9.0 / w + TIME * 0.05, 3.0)); ALBEDO = tint * a * 0.2; ALPHA = 1.0;
}
