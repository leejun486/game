shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "common.gdshaderinc"
// 도트로 쏟아지는 물줄기. UV.x 가로(미터), UV.y 위에서부터 떨어진 거리
uniform float bright = 1.0;
uniform float width = 2.0;
uniform bool cave = false;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	if (cave && PROJECTION_MATRIX[3][3] < 0.5) { vec2 to = normalize(CAMERA_POSITION_WORLD.xz - player_pos.xz); if (wp.y > mix(9.0, 0.45, smoothstep(0.2, 2.6, dot(wp.xz - player_pos.xz, to)))) discard; }
	vec2 q = floor(UV * 18.0) / 18.0; float lane = floor(UV.x * 7.0); float s = TIME * (4.5 + 2.0 * h31(vec3(lane, 1.0, 1.0)));
	float a = vn(vec2(q.x * 7.0, q.y * 1.3 - s)), b = vn(vec2(q.x * 15.0 + 9.0, q.y * 2.4 - s * 1.35));
	float edge = min(UV.x, width - UV.x); if (edge < 0.12 * vn(vec2(q.y * 3.0 - s, 4.0))) discard;
	if (a * 0.6 + b * 0.4 < 0.24) discard;
	vec3 c = mix(vec3(0.05, 0.3, 0.46), vec3(0.2, 0.62, 0.78), step(0.45, a)); c = mix(c, vec3(0.8, 0.95, 1.0), step(0.62, b * 0.7 + a * 0.35));
	ALBEDO = c; EMISSION = c * 0.16 * bright; ALPHA = 0.86;
}
