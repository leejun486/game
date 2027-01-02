shader_type spatial;
render_mode specular_schlick_ggx, cull_disabled;
#include "common.gdshaderinc"
#include "field.gdshaderinc"
// 고대 수로의 벽과 바닥. 주인공 앞(카메라 쪽)에 선 벽은 낮게 잘라 안이 보이게 한다
varying vec3 wp;
varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(mat3(MODEL_MATRIX) * NORMAL); }
void fragment() {
	vec3 q = wp * 22.0;
	if (PROJECTION_MATRIX[3][3] < 0.5) {
		vec2 to = normalize(CAMERA_POSITION_WORLD.xz - player_pos.xz); vec2 c0 = UV == vec2(0.0) ? q.xz / 22.0 : UV + vec2(300.0, 0.0); float ahead = dot(c0 - player_pos.xz, to); // UV가 적힌 기둥은 통째로 같은 높이에서 자른다
		if (UV.y < 500.0 && wp.y > mix(9.0, 0.45, smoothstep(0.2, 2.6, ahead))) discard;
	}
	vec3 c = COLOR.rgb; float wet = 0.0; vec2 su = abs(wn.y) > 0.5 ? wp.xz : vec2(dot(wp.xz, vec2(-wn.z, wn.x)), wp.y) + wn.xz * 9.0; float h = clamp((vn(su * 7.0) * 0.55 + vn(su * vec2(19.0, 33.0)) * 0.45 - 0.5) * 1.7 + 0.5, 0.0, 1.0);
	if (wn.y > 0.7) { // 바닥: 어긋나게 깐 판석
		vec2 p = q.xz / 22.0; float row = floor(p.y / 1.2); p.x += h31(vec3(row, 3.0, 1.0)) * 1.7; float w = 1.5; vec2 id = vec2(floor(p.x / w), row); vec2 f = vec2(fract(p.x / w) * w, fract(p.y / 1.2) * 1.2);
		float e = min(min(f.x, w - f.x), min(f.y, 1.2 - f.y));
		c *= (0.72 + 0.45 * h31(vec3(id, 9.0))) * (0.86 + 0.2 * h + 0.12 * vn(su * 3.0));
		if (e < 0.05) c *= 0.38; else if (e < 0.1) c *= f.y < 0.1 || f.x < 0.1 ? 1.22 : 0.8;
		if (abs(vn(q.xz * 0.09 + 31.0) - 0.5) < 0.012) c *= 0.5;
		float ms = vn(q.xz * 0.05 + 11.0) * 0.75 + h * 0.25; c = mix(c, mix(vec3(0.03, 0.10, 0.06), vec3(0.08, 0.2, 0.08), vn(su * 29.0)), smoothstep(0.68, 0.76, ms));
		wet = smoothstep(0.62, 0.68, vn(wp.xz * 0.45 + 50.0)) * step(wp.y, 0.4); c = mix(c, c * 0.45 + vec3(0.0, 0.02, 0.035), wet);
		if (wp.y > 4.0) c *= 0.3;
	} else if (abs(wn.y) < 0.4) { // 벽: 쌓은 벽돌, 아래는 이끼와 물때
		float u = dot(q.xz / 22.0, vec2(-wn.z, wn.x)); float v = q.y / 22.0; float row = floor(v / 0.55); u += mod(row, 2.0) * 0.62 + h31(vec3(row, 5.0, 2.0)) * 0.3; vec2 f = vec2(fract(u / 1.25) * 1.25, fract(v / 0.55) * 0.55); float id = h31(vec3(floor(u / 1.25), row, 4.0));
		c *= (0.7 + 0.5 * id) * (0.84 + 0.22 * h + 0.12 * vn(su * 3.0));
		if (f.x < 0.05 || f.y < 0.05) c *= 0.36; else if (f.y > 0.47) c *= 1.25;
		c *= 1.0 - 0.35 * smoothstep(0.55, 0.68, vn(vec2(u * 2.2, v * 0.25 + 3.0))) ; // 흘러내린 물때
		float ms = vn(vec2(u, v) * 1.3 + 8.0) * 0.6 + h * 0.25 + (1.0 - smoothstep(0.0, 1.5, v)) * 0.3 + smoothstep(3.4, 4.6, v) * 0.16; c = mix(c, mix(vec3(0.025, 0.09, 0.05), vec3(0.09, 0.21, 0.08), vn(su * 29.0)), smoothstep(0.68, 0.78, ms));
		if (wp.y < 0.0) c *= 0.5;
	} else c *= 0.8 + 0.3 * h;
	if (!FRONT_FACING) { c = vec3(0.03, 0.045, 0.055); NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz); wet = 0.0; } // 잘린 단면
	if (wn.y > 0.7 && wp.y < 1.0) { vec3 fg; float fs; c = field_floor(c, wp.xz, TIME, fg, fs); EMISSION = fg; wet = max(wet, fs * 0.8); }
	ALBEDO = c; ROUGHNESS = mix(0.85, 0.14, wet); SPECULAR = mix(0.25, 0.6, wet);
}
