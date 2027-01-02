shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, world_vertex_coords, fog_disabled;
// 비, 눈, 꽃잎, 낙엽: 주인공 둘레 상자 안을 끝없이 돌며 떨어진다
uniform vec3 center; uniform vec3 box = vec3(34.0, 15.0, 30.0); uniform vec3 off; uniform vec2 size = vec2(0.02, 0.7); uniform vec3 streak;
uniform float amount = 0.0; uniform float sway = 0.0; uniform float spin = 0.0; uniform float alpha = 1.0; uniform vec3 tone_a : source_color = vec3(1.0); uniform vec3 tone_b : source_color = vec3(1.0); uniform float bright = 1.0;
varying flat vec3 tone;
void vertex() {
	vec4 r = INSTANCE_CUSTOM; float k = 0.75 + 0.5 * r.w;
	vec3 p = r.xyz * box + off * k; p.x += sin(TIME * (1.0 + r.w) + r.x * 40.0) * sway; p.z += cos(TIME * (0.8 + r.y) + r.z * 40.0) * sway;
	p = mod(p - center + box * 0.5, box) - box * 0.5 + center;
	vec3 cr = INV_VIEW_MATRIX[0].xyz, cu = INV_VIEW_MATRIX[1].xyz; vec2 q = UV - 0.5;
	vec3 up = length(streak) > 0.01 ? normalize(streak) : cu; vec3 rt = cr;
	if (spin > 0.0) { float a = TIME * spin * (0.5 + r.y) + r.x * 30.0; rt = cr * cos(a) + cu * sin(a); up = (cu * cos(a) - cr * sin(a)) * (0.35 + 0.65 * abs(sin(a * 0.7 + r.z * 9.0))); }
	float on = step(fract(r.w * 7.13 + r.x), amount); VERTEX = p + (rt * q.x * size.x + up * q.y * size.y) * on * (0.7 + 0.6 * r.y); tone = mix(tone_a, tone_b, r.z);
}
void fragment() {
	float a = alpha; vec3 c = tone;
	if (spin > 0.0) { vec2 u = UV * 2.0 - 1.0; float w = 0.62 * (1.0 - u.x * u.x) * (1.0 - 0.35 * u.x); a *= smoothstep(0.0, 0.12, w - abs(u.y)); c *= mix(0.82, 1.0, smoothstep(0.0, 0.1, abs(u.y))) * (0.92 + 0.12 * step(0.0, u.y)); if (a < 0.03) discard; } // 꽃잎과 낙엽. 눈앞을 가리지 않는다
	else if (length(streak) < 0.01) a *= smoothstep(0.5, 0.25, length(UV - 0.5));
	a *= smoothstep(5.0, 9.0, -VERTEX.z); ALBEDO = c * bright; ALPHA = a; // 카메라 바로 앞은 비운다
}
