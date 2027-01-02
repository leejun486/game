shader_type spatial;
render_mode specular_schlick_ggx, depth_draw_opaque;
#include "common.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float z = texture(depth_tex, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0); v.xyz /= v.w;
	float thick = clamp((VERTEX.z - v.z) * 0.4, 0.0, 1.0);
	vec2 q = wp.xz;
	vec2 w = q + vec2(vn(q * 0.7 + TIME * 0.15), vn(q * 0.7 - TIME * 0.12)) * 1.4;
	float a = vn(w * vec2(0.55, 1.9) + vec2(TIME * 0.16, TIME * 0.05)), b = vn(w * vec2(0.8, 2.6) - vec2(TIME * 0.12, 7.0));
	vec3 c = mix(vec3(0.10, 0.34, 0.36), vec3(0.02, 0.15, 0.27), smoothstep(0.0, 0.8, thick));
	c = mix(c, vec3(0.06, 0.28, 0.42), smoothstep(0.45, 0.6, a) * 0.55);
	float gv = a * b + 0.05 * vn(q * 5.0), ln = vn(w * vec2(1.3, 7.0) + TIME * 0.2); float glint = smoothstep(0.50, 0.58, gv) * smoothstep(0.50, 0.66, ln); // 붓으로 그은 물비늘
	c = mix(c, vec3(0.75, 0.93, 1.0), glint * 0.85);
	float ft = 0.07 + 0.05 * vn(q * 3.0 + TIME * 0.4); float foam = smoothstep(ft + 0.012, ft - 0.012, thick);
	c = mix(c, vec3(0.6, 0.85, 0.85), foam * 0.6);
	float n = sky.w; c *= mix(1.0, 0.42, n); // 밤에는 어둡고 달과 별이 비친다
	vec2 sp = floor(wp.xz * 9.0); c += vec3(0.75, 0.85, 1.0) * step(0.9965, h31(vec3(sp, 2.0))) * smoothstep(0.45, 0.1, length(fract(wp.xz * 9.0) - 0.5)) * n * (0.5 + 0.5 * sin(TIME * 2.0 + sp.x));
	float md = length((q - vec2(23.0, -13.5)) * vec2(1.0, 1.5)) + (vn(q * vec2(0.9, 4.0) + TIME * 0.5) - 0.5) * 0.9; c += vec3(0.8, 0.86, 0.95) * smoothstep(1.0, 0.9, md) * n * 0.9;
	vec2 rc = floor(wp.xz * 1.6); float rh = h31(vec3(rc, floor(TIME * 1.6 + h31(vec3(rc, 1.0))))); float rr = length(fract(wp.xz * 1.6) - 0.5) - fract(TIME * 1.6 + h31(vec3(rc, 1.0))) * 0.45; c += vec3(0.35) * step(abs(rr), 0.035) * step(rh, sky.x * 0.75) * step(0.02, sky.x) * (1.0 - n * 0.6); // 빗방울 동심원
	float edge = length(wp.xz - vec2(21.0, -11.0)) + (vn(wp.xz * 0.8) - 0.5) * 2.6; float ice = step(8.6 - season.w * 3.0, edge) * step(0.3, season.w); c = mix(c, vec3(0.62, 0.78, 0.88) * (0.85 + 0.2 * vn(q * 3.0)) * mix(1.0, 0.35, n), ice * 0.9); // 겨울 못가의 얼음
	ALBEDO = c; ALPHA = mix(0.72, 0.97, smoothstep(0.0, 0.4, thick));
	ROUGHNESS = 0.35; SPECULAR = 0.3; EMISSION = c * 0.06;
}
