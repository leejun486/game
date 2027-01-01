shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "common.gdshaderinc"
// 기술 효과. mode: 0 칼자국, 1 충격 고리, 2 마법진, 3 번쩍임, 4 폭발, 5 빛기둥, 6 날아가는 빛, 7 찌르기, 8 방패막, 9 꼬리, 10 불의 벽, 11 바람 고리
uniform int mode = 0; uniform float gain = 1.0;
instance uniform vec4 tint = vec4(1.0); instance uniform vec4 deep = vec4(0.2, 0.2, 0.4, 1.0); instance uniform vec4 arc = vec4(1.0, 0.5, 1.0, 0.0); instance uniform float prog = 0.0; instance uniform float seed = 0.0;
varying vec3 ln;
void vertex() {
	ln = NORMAL; bool set = false;
	if (mode == 0) { // 부채꼴: arc = (반각, 안쪽, 바깥쪽, 들썩임)
		float a = (UV.x * 2.0 - 1.0) * arc.x; float r = mix(arc.y, arc.z, UV.y) * (0.9 + 0.1 * smoothstep(0.0, 0.35, prog)); VERTEX = vec3(sin(a) * r, sin(a * 1.0) * arc.w, cos(a) * r);
	} else if (mode == 3 || mode == 4 || mode == 6) {
		vec3 o = MODEL_MATRIX[3].xyz; float s = length(MODEL_MATRIX[0].xyz); float a = mode == 4 ? 0.0 : arc.w; vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy;
		POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(o + (INV_VIEW_MATRIX[0].xyz * q.x + INV_VIEW_MATRIX[1].xyz * q.y) * s, 1.0); set = true;
	} else if (mode == 5) {
		vec3 o = MODEL_MATRIX[3].xyz - INV_VIEW_MATRIX[2].xyz * vec3(1.0, 0.0, 1.0) * 0.45; vec3 rt = normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)); POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(o + rt * VERTEX.x * arc.x + vec3(0.0, (1.0 - UV.y) * arc.y, 0.0), 1.0); set = true;
	} else if (mode == 7) { // 길게 뻗는 창날: 카메라를 보게 비튼다
		vec3 o = MODEL_MATRIX[3].xyz; vec3 ax = normalize(MODEL_MATRIX[2].xyz); vec3 side = normalize(cross(ax, CAMERA_POSITION_WORLD - o)); POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(o + ax * UV.x * arc.y * smoothstep(-0.15, 0.3, prog) + side * (UV.y - 0.5) * arc.x, 1.0); set = true;
	}
	if (!set) POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
}
// 둥글게 이어지는 무늬: 끝과 처음을 섞어 이음매를 없앤다
float loop(float x, float span, float move, float y) { return mix(vn(vec2(x * span - move, y)), vn(vec2(x * span - span - move, y)), smoothstep(0.7, 1.0, x)); }
float line(float d, float at, float w) { return smoothstep(w, w * 0.35, abs(d - at)); }
void fragment() {
	vec2 u = UV * 2.0 - 1.0; float r = length(u); float an = atan(u.y, u.x); vec3 c = tint.rgb; float a = 0.0; vec3 hot = mix(tint.rgb, vec3(1.0), 0.75) * 1.6;
	if (mode == 0) {
		float head = prog * 1.9; float age = head - UV.x; float life = prog < 0.0 ? smoothstep(0.0, 0.25, UV.x) * smoothstep(1.0, 0.75, UV.x) : smoothstep(0.0, 0.05, age) * smoothstep(0.95, 0.15, age); float pr = prog < 0.0 ? TIME * 2.0 : prog; // 머리부터 그어지고 꼬리부터 사라진다
		float n = vn(vec2(UV.x * 4.0 - pr * 3.0 + seed * 20.0, UV.y * 13.0)) * 0.65 + vn(vec2(UV.x * 9.0 - pr * 5.0, UV.y * 31.0 + seed * 9.0)) * 0.35;
		float thin = mix(0.15, 1.0, sqrt(clamp(sin(clamp(UV.x, 0.0, 1.0) * 3.14159), 0.0, 1.0))); float y = 1.0 - (1.0 - UV.y) / max(thin, 0.01); if (y < 0.0) discard;
		float body = smoothstep(0.0, 0.62, y + (n - 0.5) * 0.9 - (1.0 - life) * 0.5); float edge = smoothstep(0.86, 0.95, y + (n - 0.5) * 0.08);
		c = mix(deep.rgb, tint.rgb, smoothstep(0.25, 0.75, y + (n - 0.5) * 0.5)); c = mix(c, hot, edge * 0.85 + 0.25 * smoothstep(0.72, 0.9, n) * y); a = max(body * 0.82, edge) * life * smoothstep(1.0, 0.97, y);
	} else if (mode == 1) { // 퍼지는 고리: 앞은 또렷하고 뒤로 흩어진다
		float e = 1.0 - pow(1.0 - prog, 2.6); float R = mix(0.12, 0.97, e); float w = mix(0.34, 0.12, prog); float n = vn(vec2(an * 5.0 + seed * 9.0, r * 7.0 - prog * 6.0)) * 0.6 + vn(vec2(an * 13.0, r * 16.0 - prog * 9.0)) * 0.4;
		float b = smoothstep(R - w, R, r) * smoothstep(R + 0.025, R, r); a = b * smoothstep(0.15, 0.6, b + (n - 0.5) * 1.1) * smoothstep(1.0, 0.45, prog); float ed = smoothstep(R - 0.06, R - 0.01, r) * smoothstep(R + 0.02, R, r); c = mix(mix(deep.rgb, tint.rgb, b), hot, ed * (1.0 - prog * 0.6)); a = max(a, ed * smoothstep(1.0, 0.5, prog));
	} else if (mode == 2) { // 마법진: arc.x 모난 수, arc.y 도는 빠르기, arc.z 채움
		float show = smoothstep(0.0, 0.12, prog) * smoothstep(1.0, 0.82, prog); float g = mix(0.55, 1.0, smoothstep(0.0, 0.16, prog)); r /= g; float t = TIME * arc.y; if (r > 1.0) discard;
		a = line(r, 0.95, 0.028) + line(r, 0.80, 0.014) + line(r, 0.36, 0.014) * 0.8;
		float k = arc.x; for (int i = 0; i < 2; i++) { float q = an + t * (i == 0 ? 1.0 : 1.0) + float(i) * 3.14159 / k; float s = 6.28318 / k; float f = cos(floor(0.5 + q / s) * s - q) * r; a += line(f, 0.80 * cos(3.14159 / k), 0.013) * step(r, 0.81) * 0.85; }
		float q = (an - t * 0.7) / 6.28318 * k * 4.0; vec2 cell = vec2(fract(q) - 0.5, (r - 0.875) * 9.0); float id = floor(q); float rune = step(abs(cell.x), 0.30) * step(abs(cell.y), 0.36) * step(0.42, h31(vec3(floor(cell * vec2(7.0, 6.0)), id + seed * 50.0))); a += rune * 0.95;
		a += smoothstep(1.0, 0.1, r) * 0.0 + smoothstep(0.35, 0.95, r) * smoothstep(0.96, 0.93, r) * arc.z; a = clamp(a, 0.0, 1.0); c = mix(tint.rgb, hot, smoothstep(0.55, 1.0, a) * 0.5); a *= show * 0.95;
	} else if (mode == 3) { // 맞는 순간의 번쩍임
		float s = mix(0.5, 1.0, smoothstep(0.0, 0.25, prog)); vec2 q = abs(u) / s; float k = pow(q.x, 0.42) + pow(q.y, 0.42); vec2 w = abs(mat2(vec2(0.707, 0.707), vec2(-0.707, 0.707)) * u) / (s * 0.62); float k2 = pow(w.x, 0.42) + pow(w.y, 0.42);
		float f = max(smoothstep(1.02, 0.80, k), smoothstep(1.02, 0.80, k2)); float core = smoothstep(0.42, 0.05, r / s); a = max(f, max(core, smoothstep(0.8, 0.0, r) * 0.45)) * smoothstep(1.0, 0.35, prog); c = mix(tint.rgb, hot * 1.2, max(core, smoothstep(0.85, 0.6, min(k, k2))));
	} else if (mode == 4) { // 피어올랐다가 구멍이 나며 흩어지는 불덩이
		float e = 1.0 - pow(1.0 - prog, 3.0); float R = mix(0.35, 0.92, e); vec2 q = u / R; float l = length(q); vec2 mv = vec2(0.0, prog * 1.5); float n = vn(q * 2.4 + seed * 40.0 + mv) * 0.5 + vn(q * 5.2 - seed * 20.0 + mv * 1.6) * 0.32 + vn(q * 11.0 + mv * 2.0) * 0.18;
		float d = 1.0 - l + (n - 0.5) * 0.85; float heat = d * 1.15 - prog * 0.9 + (n - 0.5) * 0.9; a = smoothstep(0.1, 0.24, d) * smoothstep(0.0, 0.16, d + 0.55 - prog * 1.15 + (n - 0.5) * 0.9);
		c = mix(deep.rgb, tint.rgb * 0.75, smoothstep(-0.25, 0.05, heat)); vec3 w = mix(tint.rgb * 1.5, vec3(1.5, 1.05, 0.42), 0.75); c = mix(c, tint.rgb * 1.3, smoothstep(0.1, 0.22, heat)); c = mix(c, w, smoothstep(0.36, 0.5, heat)); c = mix(c, vec3(1.7, 1.5, 1.05), smoothstep(0.72, 0.9, heat)); c *= 0.85 + 0.25 * smoothstep(-0.4, 0.6, q.y * -1.0);
	} else if (mode == 5) {
		float y = 1.0 - UV.y; float x = abs(u.x); float w = mix(1.0, 0.72, y) * smoothstep(1.15, 0.6, prog) * smoothstep(0.0, 0.12, prog); float n = vn(vec2(u.x * 5.0 + seed * 9.0, y * 2.5 - TIME * 2.6)); float b = smoothstep(w, w * 0.25, x); a = b * (0.35 + 0.65 * smoothstep(0.35, 0.7, n)) * smoothstep(1.0, 0.25, y) * smoothstep(0.0, 0.04, y); c = mix(tint.rgb, hot, smoothstep(0.4, 0.0, x / max(w, 0.01)) * 0.8); a *= smoothstep(1.0, 0.7, prog) * 0.85;
	} else if (mode == 6) { // arc.x: 0 마력 구슬, 1 별, 2 꽃, 3 여우불
		float halo = pow(smoothstep(1.0, 0.0, r), 2.2) * 0.55; int k = int(arc.x + 0.5); float f = 0.0; float in_ = 0.0;
		if (k == 0) { float n = vn(u * 3.0 + TIME * 3.0) * 0.5 + 0.5; f = smoothstep(0.50, 0.42, r); in_ = smoothstep(0.42, 0.1, r + (n - 0.75) * 0.25); }
		else if (k == 1) { float s = 1.25664; float q = an + 1.5708; float m = abs(mod(q, s) - s * 0.5); float R = 0.30 / cos(s * 0.5 - m) ; float st = mix(0.30, 0.66, pow(1.0 - m / (s * 0.5), 1.25)); st = mix(0.66, 0.30, pow(m / (s * 0.5), 0.72)); f = smoothstep(st + 0.02, st - 0.03, r); in_ = smoothstep(st * 0.85, st * 0.25, r); }
		else if (k == 2) { float s = 0.34 + 0.26 * abs(cos(an * 2.5)); f = smoothstep(s + 0.02, s - 0.03, r); in_ = smoothstep(0.17, 0.12, r); }
		else { float y = -u.y; float n = vn(vec2(u.x * 3.5 + seed * 9.0, u.y * 2.6 + TIME * 4.5)); float w = mix(0.46, 0.02, smoothstep(-0.25, 0.88, y)) * smoothstep(-0.55, -0.12, y); float e = w - abs(u.x + (n - 0.5) * 0.45 * smoothstep(-0.2, 0.8, y)); f = smoothstep(0.0, 0.07, e); in_ = smoothstep(0.09, 0.26, e + 0.08 * (n - 0.5)) * smoothstep(0.6, 0.0, y); }
		c = mix(tint.rgb, k == 3 ? vec3(1.7, 1.25, 0.5) : hot, in_); c = mix(c, deep.rgb, f * (1.0 - in_) * (k == 2 ? 0.0 : 0.25)); a = max(f, halo) * tint.a; if (k == 2) c = mix(tint.rgb * (0.75 + r), vec3(1.7, 1.15, 0.25), in_);
	} else if (mode == 7) {
		float x = UV.x; float w = sin(min(x * 1.25, 1.0) * 1.5708) * smoothstep(1.0, 0.72, x); float n = vn(vec2(x * 5.0 - prog * 9.0 + seed * 7.0, u.y * 4.0)); float e = w - abs(u.y) * (1.0 + (1.0 - x) * 0.4); a = smoothstep(0.0, 0.3, e - (1.0 - x) * n * 0.45) * smoothstep(1.0, 0.45, prog + (1.0 - x) * 0.25); c = mix(mix(deep.rgb, tint.rgb, smoothstep(0.1, 0.5, e)), hot, smoothstep(0.45, 0.85, e));
	} else if (mode == 8) {
		float f = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 1.7); vec2 h = UV * vec2(14.0, 7.0); h.x += mod(floor(h.y), 2.0) * 0.5; vec2 q = abs(fract(h) - 0.5); float ed = smoothstep(0.40, 0.48, max(q.x, q.y)); a = (f * 0.75 + ed * 0.28 + 0.05) * smoothstep(0.0, 0.15, prog) * smoothstep(1.0, 0.6, prog) * smoothstep(0.0, 0.25, 1.0 - UV.y + 0.1); c = mix(tint.rgb, hot, f * 0.7);
	} else if (mode == 9) { c = COLOR.rgb * gain; float w = 1.0 - abs(u.y); float n = vn(vec2(UV.x * 7.0 - TIME * 2.0, UV.y * 5.0)); a = smoothstep(0.0, 0.55, w - UV.x * n * 0.8) * (1.0 - UV.x) * COLOR.a; c = mix(c, c + 0.7, smoothstep(0.55, 1.0, w) * (1.0 - UV.x)); }
	else if (mode == 10) { // 둘레를 도는 불의 벽
		float y = 1.0 - UV.y; float n = loop(UV.x, arc.x, TIME * 2.2, y * 2.2 - TIME * 3.4) * 0.62 + loop(UV.x, arc.x * 2.0, TIME * 6.0, y * 4.6 - TIME * 5.0) * 0.38; float d = (1.0 - y * 1.25) * 0.85 + (n - 0.5) * 1.25; d -= smoothstep(0.75, 1.0, prog) + smoothstep(0.12, 0.0, prog); if (d < 0.1) discard;
		c = mix(deep.rgb, tint.rgb, smoothstep(0.16, 0.36, d)); c = mix(c, vec3(1.5, 0.72, 0.12), smoothstep(0.42, 0.62, d)); c = mix(c, vec3(1.7, 1.35, 0.6), smoothstep(0.80, 0.98, d)); a = smoothstep(0.1, 0.3, d) * 0.88;
	} else { // 감아 도는 바람
		float y = 1.0 - UV.y; float n = loop(UV.x, arc.x, TIME * arc.y - y * 2.0, y * 6.0 + seed * 9.0) * 0.6 + loop(UV.x, arc.x * 2.0, TIME * arc.y * 1.7, y * 15.0) * 0.4; a = smoothstep(0.5, 0.72, n) * smoothstep(0.0, 0.2, y) * smoothstep(1.0, 0.6, y) * smoothstep(0.0, 0.1, prog) * smoothstep(1.0, 0.85, prog); c = mix(tint.rgb, hot, smoothstep(0.62, 0.85, n)); a *= 0.9;
	}
	a = clamp(a, 0.0, 1.0) * (mode == 6 || mode == 9 ? 1.0 : tint.a); if (a < 0.015) discard; ALBEDO = c * (mode == 9 ? 1.0 : gain); ALPHA = a;
}
