shader_type spatial;
render_mode specular_schlick_ggx;
#include "common.gdshaderinc"
#include "field.gdshaderinc"
uniform sampler2D surface : filter_linear, repeat_disable;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float h = clamp((vn(wp.xz * 17.0) * 0.6 + vn(wp.xz * 43.0) * 0.4 - 0.5) * 1.6 + 0.5, 0.0, 1.0);
	vec2 pc = floor(wp.xz * 5.0), po = fract(wp.xz * 5.0) - 0.5; float ph = h31(vec3(pc, 5.0)); po += (vec2(h31(vec3(pc, 7.0)), h31(vec3(pc, 9.0))) - 0.5) * 0.5; float pb = length(po * vec2(1.0, 1.3)) / (0.10 + 0.12 * h31(vec3(pc, 11.0))); // 둥근 조약돌
	vec4 s = texture(surface, (wp.xz + 80.0) / 160.0);
	vec3 g = mix(vec3(0.045, 0.11, 0.025), vec3(0.13, 0.2, 0.035), s.g) * (0.7 + 0.6 * h); g = mix(g, vec3(0.17, 0.115, 0.03) * (0.7 + 0.6 * h), golden(wp.xz) * 0.85);
	vec3 d = mix(vec3(0.15, 0.098, 0.06), vec3(0.25, 0.175, 0.115), vn(wp.xz * 1.1) * 0.7 + h * 0.3) * (0.82 + 0.3 * h);
	d = mix(d, vec3(0.34, 0.27, 0.19), smoothstep(0.72, 0.95, h) * 0.7);
	if (ph > 0.72) { d *= mix(0.62, 1.0, smoothstep(0.9, 1.5, pb)); d = mix(d, vec3(0.30, 0.265, 0.22) * (0.75 + 0.25 * ph + 0.45 * clamp(-po.x - po.y, -0.1, 0.3) * 4.0), smoothstep(1.06, 0.94, pb)); }
	if (wp.y < -0.25) d = mix(d, vec3(0.5, 0.4, 0.24), smoothstep(-0.25, -0.5, wp.y));
	float soil = smoothstep(0.38, 0.52, s.r + (h - 0.5) * 0.35);
	g = mix(g, dot(g, vec3(0.3, 0.6, 0.1)) * vec3(1.7, 0.95, 0.35), season.z * 0.8); g = mix(g, dot(g, vec3(0.3, 0.6, 0.1)) * vec3(1.15, 1.0, 0.72), season.w * 0.8); ALBEDO = mix(g, d, soil);
	float puddle = smoothstep(0.60, 0.66, vn(wp.xz * 0.55 + 20.0)) * soil * sky.x; // 젖은 땅과 물웅덩이
	ALBEDO *= mix(1.0, shade(wp.xz, TIME), 0.8);
	ALBEDO *= 1.0 - sky.x * 0.34; ALBEDO = mix(ALBEDO, vec3(0.16, 0.25, 0.33), puddle * 0.75);
	float drift = vn(wp.xz * 0.35 + 5.0) * 0.5 + vn(wp.xz * 1.7) * 0.2 + h * 0.18 - soil * 0.16;
	if (wp.y > -0.3) ALBEDO = mix(ALBEDO, SNOW * (0.78 + 0.1 * h + 0.3 * vn(wp.xz * 0.5)), step(1.32 - sky.y * 1.34, drift + 0.42));
	vec3 fg; float fs; ALBEDO = field_floor(ALBEDO, wp.xz, TIME, fg, fs); EMISSION = fg; puddle = max(puddle, fs * 0.8);
	ROUGHNESS = mix(1.0, 0.12, puddle); SPECULAR = mix(0.0, 0.6, puddle);
}
