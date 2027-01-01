shader_type spatial;
render_mode specular_schlick_ggx;
#include "common.gdshaderinc"
#include "field.gdshaderinc"
uniform sampler2D surface : filter_linear, repeat_disable;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 q = floor(wp.xz * 22.0);
	float h = h31(vec3(q, 3.0)), big = h31(vec3(floor(wp.xz * 9.0), 5.0));
	vec4 s = texture(surface, (q / 22.0 + 80.0) / 160.0);
	vec3 g = mix(vec3(0.045, 0.11, 0.025), vec3(0.13, 0.2, 0.035), s.g) * (0.7 + 0.6 * h);
	vec3 d = mix(vec3(0.15, 0.098, 0.06), vec3(0.25, 0.175, 0.115), vn(wp.xz * 1.1) * 0.7 + h * 0.3) * (0.82 + 0.3 * h);
	if (h > 0.9) d = vec3(0.34, 0.27, 0.19);
	if (big > 0.95) d = vec3(0.27, 0.24, 0.2) * (0.75 + 0.5 * h);
	if (wp.y < -0.25) d = mix(d, vec3(0.5, 0.4, 0.24), smoothstep(-0.25, -0.5, wp.y));
	ALBEDO = mix(g, d, step(0.45, s.r + (h - 0.5) * 0.35));
	float soil = step(0.45, s.r + (h - 0.5) * 0.35);
	g = mix(g, dot(g, vec3(0.3, 0.6, 0.1)) * vec3(1.7, 0.95, 0.35), season.z * 0.8); g = mix(g, dot(g, vec3(0.3, 0.6, 0.1)) * vec3(1.15, 1.0, 0.72), season.w * 0.8); ALBEDO = mix(g, d, soil);
	float puddle = smoothstep(0.60, 0.66, vn(wp.xz * 0.55 + 20.0)) * soil * sky.x; // 젖은 땅과 물웅덩이
	ALBEDO *= 1.0 - sky.x * 0.34; ALBEDO = mix(ALBEDO, vec3(0.16, 0.25, 0.33), puddle * 0.75);
	float drift = vn(wp.xz * 0.35 + 5.0) * 0.5 + vn(wp.xz * 1.7) * 0.2 + h * 0.18 - soil * 0.16;
	if (wp.y > -0.3) ALBEDO = mix(ALBEDO, SNOW * (0.78 + 0.1 * h + 0.3 * vn(wp.xz * 0.5)), step(1.0 - sky.y * 1.02, drift + 0.42));
	vec3 fg; float fs; ALBEDO = field_floor(ALBEDO, wp.xz, TIME, fg, fs); EMISSION = fg; puddle = max(puddle, fs * 0.8);
	ROUGHNESS = mix(1.0, 0.12, puddle); SPECULAR = mix(0.0, 0.6, puddle);
}
