shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "common.gdshaderinc"
// 작은 입자의 모양: 0 빛, 1 빛줄기, 2 먼지, 3 돌조각, 4 잎, 5 별, 6 물방울, 7 꽃, 8 얼음 조각
varying flat vec4 cu; varying flat vec4 co;
void vertex() {
	cu = INSTANCE_CUSTOM; co = COLOR; vec3 o = MODEL_MATRIX[3].xyz; vec3 p; float s = length(MODEL_MATRIX[1].xyz); int k = int(cu.x + 0.5);
	if (k == 1 || k == 6) { vec3 ax = MODEL_MATRIX[0].xyz; vec3 side = normalize(cross(ax, CAMERA_POSITION_WORLD - o) + vec3(0.0001)); p = o + ax * VERTEX.x + side * VERTEX.y * s; }
	else {
		float a = k == 0 || k == 2 ? cu.y * 6.28 : cu.y * 6.28 + cu.z * (cu.y - 0.5) * 9.0; vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * (VERTEX.xy * vec2(1.0, k == 4 ? 0.35 + 0.65 * abs(cos(cu.z * 5.0 + cu.y * 20.0)) : 1.0));
		p = o + (INV_VIEW_MATRIX[0].xyz * q.x + INV_VIEW_MATRIX[1].xyz * q.y) * s;
	}
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}
void fragment() {
	vec2 u = UV * 2.0 - 1.0; u.y = -u.y; float r = length(u); int k = int(cu.x + 0.5); vec3 c = co.rgb; float a = 1.0; float dim = mix(1.0, 0.45, sky.w);
	if (k == 0) { a = smoothstep(1.0, 0.25, r); a *= a; c = mix(c, c + vec3(0.9) * max(c.r, max(c.g, c.b)) * 0.5, smoothstep(0.5, 0.0, r)); }
	else if (k == 1) { float l = u.x * 0.5 + 0.5, w = 1.0 - abs(u.y); a = smoothstep(0.0, 0.7, w) * smoothstep(0.0, 0.85, l) * smoothstep(1.0, 0.9, l); c = mix(c, c * 1.3 + 0.35, smoothstep(0.6, 1.0, w) * l); }
	else if (k == 2) { float n = vn(u * 1.9 + cu.y * 60.0 + vec2(0.0, cu.z * 0.4)) * 0.6 + vn(u * 4.3 - cu.y * 30.0) * 0.4; float d = 1.0 - r + (n - 0.5) * 0.9; a = smoothstep(0.08, 0.55, d); c *= (0.72 + 0.5 * smoothstep(0.2, 0.9, d + (u.y - u.x) * 0.3)) * dim; }
	else if (k == 3) { float t = atan(u.y, u.x); float s = 0.62 + 0.26 * sin(t * 2.0 + cu.y * 30.0) * sin(t * 3.0 + cu.y * 50.0); a = smoothstep(s + 0.06, s - 0.02, r); c *= (0.55 + 0.75 * step(0.0, u.y * 0.8 - u.x * 0.5 + 0.1) + 0.25 * step(0.25, u.y)) * dim; c *= mix(0.45, 1.0, smoothstep(s, s - 0.2, r)); }
	else if (k == 4) { float w = 0.52 * (1.0 - u.x * u.x) * (1.0 - 0.3 * u.x); a = smoothstep(0.0, 0.1, w - abs(u.y)); c *= (0.8 + 0.5 * step(0.0, u.y)) * mix(0.6, 1.0, smoothstep(0.01, 0.07, abs(u.y))) * max(dim, 0.6); }
	else if (k == 5) { vec2 q = abs(u); float d = sqrt(q.x) + sqrt(q.y); a = smoothstep(1.0, 0.72, d); a = max(a, smoothstep(0.8, 0.0, r) * 0.4); c = mix(c, c + vec3(1.2), smoothstep(0.75, 0.3, d)); }
	else if (k == 6) { float l = u.x * 0.5 + 0.5; float w = sqrt(max(0.0, 1.0 - pow(max(0.0, (l - 0.72) / 0.28), 2.0))) * smoothstep(0.0, 0.75, l); float e = w - abs(u.y); a = smoothstep(0.0, 0.18, e) * 0.9; c = mix(c * vec3(0.25, 0.55, 0.85), c, smoothstep(0.05, 0.45, e)); c += vec3(0.6) * smoothstep(0.25, 0.1, length(vec2((l - 0.72) * 2.0, u.y - 0.25))); c *= max(dim, 0.7); }
	else if (k == 7) { float t = atan(u.y, u.x); float s = 0.45 + 0.45 * abs(cos(t * 2.5)); a = smoothstep(s + 0.05, s - 0.05, r); c = mix(c * (0.75 + 0.5 * r), vec3(1.5, 1.0, 0.2), smoothstep(0.28, 0.2, r)); c *= mix(0.6, 1.0, smoothstep(s, s - 0.16, r)); }
	else { vec2 q = abs(u); float e = 1.0 - q.x - q.y * 2.1; a = smoothstep(0.0, 0.08, e); c *= 0.6 + 0.9 * step(0.0, u.y + u.x * 0.25); c += vec3(0.35, 0.45, 0.55) * smoothstep(0.12, 0.02, e); }
	a *= co.a; if (a < 0.02) discard; ALBEDO = c; ALPHA = a;
}
