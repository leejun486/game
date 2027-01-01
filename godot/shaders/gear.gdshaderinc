// 물들일 곳 그림(이름_m.webp)으로 장비 색을 입힌다. R 옷, G 무기, B 명암(0.25 아래는 먹선)
uniform sampler2D dye : filter_linear_mipmap, repeat_disable, hint_default_black;
uniform bool a_on = false;
uniform bool w_on = false;
uniform vec4 a_ramp[4] : source_color;
uniform vec4 w_ramp[4] : source_color;
vec3 ramp4(vec4 r[4], float b) {
	float t = clamp((b - 0.25) / 0.75, 0.0, 1.0) * 3.0; vec3 c = mix(mix(r[0].rgb, r[1].rgb, clamp(t, 0.0, 1.0)), mix(r[2].rgb, r[3].rgb, clamp(t - 2.0, 0.0, 1.0)), smoothstep(1.0, 2.0, t));
	return c * mix(0.12, 1.0, smoothstep(0.02, 0.27, b));
}
vec3 gear_dye(vec3 c, vec3 d) {
	if (a_on) c = mix(c, ramp4(a_ramp, d.b / max(d.r, 0.5)), smoothstep(0.1, 0.9, d.r));
	if (w_on) c = mix(c, ramp4(w_ramp, d.b / max(d.g, 0.5)), smoothstep(0.1, 0.9, d.g));
	return c;
}
