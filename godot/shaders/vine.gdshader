shader_type spatial;
render_mode cull_disabled;
#include "common.gdshaderinc"
// 땅에서 감아 오르는 가시덩굴. UV.y는 뿌리에서 끝까지
instance uniform float grow = 1.0; instance uniform float wilt = 0.0;
void vertex() { float y = UV.y; VERTEX.y *= mix(1.0, 0.25, wilt); VERTEX.x += sin(TIME * 2.5 + y * 6.0) * 0.05 * y; }
void fragment() { if (UV.y > grow) discard; vec3 c = COLOR.rgb; c *= 0.75 + 0.5 * vn(vec2(UV.x * 9.0, UV.y * 30.0)); ALBEDO = mix(c, vec3(0.16, 0.10, 0.05), wilt); ROUGHNESS = 0.75; SPECULAR = 0.3; EMISSION = vec3(0.35, 0.9, 0.15) * smoothstep(grow - 0.1, grow, UV.y) * (1.0 - step(1.0, grow)) * 0.8; if (!FRONT_FACING) NORMAL = -NORMAL; }
