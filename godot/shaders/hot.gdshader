shader_type spatial;
render_mode unshaded, cull_disabled;
#include "common.gdshaderinc"
// 달아오른 불꽃 칼: 날 끝은 붉고 가운데는 노랗다
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() { float e = abs(lp.x) / 0.15; float n = vn(vec2(lp.z * 5.0 - TIME * 5.0, lp.x * 9.0 + TIME)); float h = clamp(1.0 - e * 0.95 + (n - 0.5) * 0.8 - step(lp.z, -0.35) * 0.35, 0.0, 1.0); vec3 c = mix(vec3(0.55, 0.05, 0.01), vec3(1.35, 0.30, 0.03), smoothstep(0.05, 0.4, h)); ALBEDO = mix(c, vec3(1.6, 0.95, 0.22), smoothstep(0.55, 0.95, h)); }
