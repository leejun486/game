shader_type spatial;
render_mode specular_disabled, cull_disabled;
#include "common.gdshaderinc"
#include "field.gdshaderinc"
// 천년 뿌리숲의 땅과 나무껍질. 주인공 앞(카메라 쪽)에 선 큰 줄기는 낮게 잘라 안이 보이게 한다
uniform bool ground = false;
varying vec3 wp;
varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(mat3(MODEL_MATRIX) * NORMAL); }
void fragment() {
	vec3 q = wp * 22.0; vec3 c = COLOR.rgb; float h = clamp((vn(wp.xz * 15.0 + wp.y * 9.0) * 0.6 + vn(wp.xz * 41.0) * 0.4 - 0.5) * 1.6 + 0.5, 0.0, 1.0);
	if (ground) { // COLOR.r 흙길
		vec2 p = q.xz / 22.0; float soil = smoothstep(0.38, 0.52, COLOR.r + (h - 0.5) * 0.35);
		vec3 g = mix(vec3(0.020, 0.060, 0.058), vec3(0.050, 0.115, 0.070), vn(p * 0.35) * 0.8 + 0.2 * h) * (0.7 + 0.6 * h);
		vec3 d = mix(vec3(0.085, 0.050, 0.068), vec3(0.165, 0.100, 0.105), vn(p * 1.1) * 0.7 + h * 0.3) * (0.82 + 0.3 * h);
		vec2 pc = floor(p * 5.0), po = fract(p * 5.0) - 0.5; float ph = h31(vec3(pc, 5.0)); po += (vec2(h31(vec3(pc, 7.0)), h31(vec3(pc, 9.0))) - 0.5) * 0.5; if (ph > 0.84) d = mix(d, vec3(0.19, 0.16, 0.2) * (0.75 + 0.5 * h), smoothstep(1.06, 0.94, length(po * vec2(1.0, 1.3)) / (0.10 + 0.12 * ph))); // 조약돌
		c = mix(g, d, soil); for (int k = 0; k < 2; k++) { // 떨어진 잎
			vec2 lp = p * 4.2 + float(k) * 7.37, lc = floor(lp); float r1 = h31(vec3(lc, 8.0)), an = h31(vec3(lc, 2.0)) * 6.28; if (r1 < 0.62 - 0.3 * vn(p * 0.4 + 9.0)) continue;
			vec2 o = fract(lp) - 0.5 + (vec2(h31(vec3(lc, 3.0)), h31(vec3(lc, 4.0))) - 0.5) * 0.5; o = mat2(vec2(cos(an), sin(an)), vec2(-sin(an), cos(an))) * o; float lf = length(vec2(o.x * 4.2, o.y * (10.0 + 14.0 * abs(o.x))));
			c = mix(c, mix(vec3(0.34, 0.05, 0.07), vec3(0.62, 0.2, 0.05), h31(vec3(lc, 6.0))) * (0.6 + 0.4 * h) * mix(0.6, 1.0, smoothstep(0.0, 0.1, abs(o.y * 10.0))), smoothstep(1.0, 0.85, lf)); }
		if (wn.y < 0.8) c = mix(c, vec3(0.05, 0.035, 0.05) * (0.7 + 0.6 * h), smoothstep(0.4, 0.6, vn(wp.xz * 5.0)));
	} else {
		if (PROJECTION_MATRIX[3][3] < 0.5) {
			vec2 to = normalize(CAMERA_POSITION_WORLD.xz - player_pos.xz); vec2 c0 = UV == vec2(0.0) ? q.xz / 22.0 : UV; float ahead = dot(c0 - player_pos.xz, to);
			if (UV.y < 500.0 && wp.y > mix(30.0, 1.1, smoothstep(-0.4, 2.4, ahead)) + player_pos.y) discard;
		}
		float a = atan(wn.z, wn.x); float streak = vn(vec2(a * 5.0 + q.x / 22.0 * 2.0 + q.z / 22.0 * 2.0, q.y / 22.0 * 0.7));
		c *= (0.72 + 0.5 * smoothstep(0.38, 0.52, streak)) * (0.85 + 0.25 * h + 0.15 * vn(wp.xz * 8.0 + wp.y * 5.0));
		if (abs(streak - 0.5) < 0.035) c *= 0.5;
		float ms = wn.y * 0.55 + vn(q.xz * 0.05 + 11.0) * 0.45 + h * 0.2; c = mix(c, mix(vec3(0.025, 0.10, 0.07), vec3(0.09, 0.24, 0.10), h), smoothstep(0.68, 0.76, ms)); // 이끼
		if (!FRONT_FACING) { c = vec3(0.05, 0.03, 0.05); NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz); }
	}
	if (ground) { vec3 fg; float fs; c = field_floor(c, wp.xz, TIME, fg, fs); EMISSION = fg; }
	ALBEDO = c; ROUGHNESS = 1.0;
}
