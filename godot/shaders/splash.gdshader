shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "common.gdshaderinc"
// 세차게 흐르는 물덩이: 짙은 몸, 밝은 물결, 흰 물머리
varying flat vec4 cu; varying flat vec4 co;
void vertex() {
	cu = INSTANCE_CUSTOM; co = COLOR; vec3 o = MODEL_MATRIX[3].xyz; float s = length(MODEL_MATRIX[0].xyz);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(o + (INV_VIEW_MATRIX[0].xyz * VERTEX.x * 1.25 + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * s, 1.0);
}
void fragment() {
	vec2 u = UV * 2.0 - 1.0; float n = vn(u * 2.1 + cu.x * 60.0 + TIME * 1.5) * 0.6 + vn(u * 5.5 - cu.x * 40.0 - TIME * 2.2) * 0.4; float d = 1.0 - length(u) + (n - 0.5) * 0.85; if (d < 0.14) discard;
	float top = d + (-u.y) * 0.45 + (n - 0.5) * 0.5; vec3 c = mix(vec3(0.02, 0.16, 0.42), vec3(0.06, 0.40, 0.78), smoothstep(0.1, 0.5, top)); c = mix(c, vec3(0.34, 0.76, 1.02), smoothstep(0.62, 0.70, top)); c = mix(c, vec3(1.0, 1.1, 1.15), smoothstep(mix(1.05, 0.72, co.r), mix(1.12, 0.80, co.r), top));
	ALBEDO = c * mix(1.0, 0.5, sky.w); ALPHA = smoothstep(0.14, 0.26, d) * co.a;
}
