shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "common.gdshaderinc"
varying flat vec4 cu; varying flat vec4 co;
void vertex() {
	cu = INSTANCE_CUSTOM; co = COLOR; vec3 o = MODEL_MATRIX[3].xyz; float s = length(MODEL_MATRIX[0].xyz);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(o + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * s, 1.0);
}
void fragment() {
	vec2 u = UV - 0.5; float n = vn(u * 5.0 + cu.x * 50.0 + vec2(0.0, TIME * 0.6)) * 0.6 + vn(u * 11.0 - cu.x * 30.0) * 0.4;
	float d = 1.0 - length(u) * 2.1 + (n - 0.5) * 0.9; if (d < 0.12) discard;
	ALBEDO = co.rgb * (0.75 + 0.4 * smoothstep(0.3, 0.75, d + (u.x - u.y) * -0.5)) * mix(1.0, 0.45, sky.w); ALPHA = co.a * smoothstep(0.12, 0.6, d);
}
