shader_type spatial;
render_mode cull_disabled, world_vertex_coords, specular_disabled;
#include "common.gdshaderinc"
#include "field.gdshaderinc"
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
varying flat float cell;
varying vec3 wp;
varying flat vec3 rt;
varying flat vec4 fld;
void vertex() {
	cell = INSTANCE_CUSTOM.x;
	vec3 root = MODEL_MATRIX[3].xyz;
	float up = 1.0 - UV.y; rt = root;
	if (cell > 2.5 && abs(cell - 8.0) > 0.5) { // 꽃: 겨울에는 지고 가을에는 드물다
		float keep = season.x + season.y * 0.8 + season.z * 0.35; VERTEX = mix(root, VERTEX, step(h31(floor(root * 7.0)), keep));
	}
	fld = field_at(root.xz); vec4 fb = field_by(root.xz); float still = 1.0 - smoothstep(0.15, 0.4, fld.b); // 얼면 멈춘다
	VERTEX = mix(VERTEX, root, max(smoothstep(0.2, 0.75, fld.a + (h31(floor(root * 11.0)) - 0.5) * 0.3) * 0.86, smoothstep(0.3, 0.6, fb.b)));
	vec2 flow = (fb.rg - 0.5) * 2.0; float drag = min(1.0, length(flow) * 1.3) * max(smoothstep(0.05, 0.3, fld.g), 0.8 * smoothstep(0.12, 0.45, length(flow))); // 물살과 센 바람에 눕는다
	VERTEX.xz += flow * up * drag * 0.75; VERTEX.y -= up * (VERTEX.y - root.y) * drag * 0.62;
	VERTEX.y -= (VERTEX.y - root.y) * smoothstep(0.35, 0.8, fld.g) * 0.6 * (1.0 - smoothstep(0.1, 0.4, fld.b)); // 물에 잠긴다
	VERTEX.xz += up * still * fld.r * 0.12 * vec2(sin(TIME * 9.0 + root.x * 5.0), cos(TIME * 8.0 + root.z * 5.0));
	float bend = up * up * still * (cell < 3.5 ? 1.0 : 0.35) * (1.0 - min(1.0, drag)); float way = 0.35 + (vn(root.xz * 0.06) - 0.5) * 1.6; VERTEX.xz += vec2(cos(way), sin(way)) * bend * (0.34 + 0.30 * vn(root.xz * 0.4)); VERTEX.y -= bend * 0.14; // 한 방향으로 길게 눕는 풀결
	VERTEX.y -= up * sky.y * 0.16;
	float gust = sin(TIME * 0.7 + root.x * 0.12 + root.z * 0.08) * 0.5 + 0.5;
	VERTEX.x += still * (up * (sin(TIME * 2.1 + root.x * 0.7 + root.z * 0.5) * 0.05 + gust * 0.09) * (0.7 + sky.z * 1.5) - up * sky.z * 0.10 * gust * 2.0);
	vec2 away = root.xz - player_pos.xz; float ad = length(away);
	float push = smoothstep(0.9, 0.2, ad) * up;
	VERTEX.xz += away / max(ad, 0.01) * push * 0.4; VERTEX.y -= push * 0.3; wp = VERTEX;
}
void fragment() {
	vec4 c = texture(atlas, vec2((cell + clamp(UV.x, 0.01, 0.99)) / 10.0, clamp(UV.y, 0.01, 0.99)), -0.8);
	float lod = clamp(textureQueryLod(atlas, vec2(UV.x / 10.0, UV.y)).y - 0.8, 0.0, 2.6); // 납작하게 눌린 풀이 통째로 칠해지지 않게 위를 막는다
	 if (c.a * (1.0 + lod * 0.45) < 0.45) discard; // 멀리서도 잎이 사라지지 않게 한다
	bool blade = c.b < c.g * 0.85 && c.r > c.g * 0.7 && c.r < c.g;
	ALBEDO = blade ? c.rgb * COLOR.rgb * 1.25 : c.rgb * (0.85 + COLOR.a * 0.25);
	if (blade) { // 계절 색
		ALBEDO *= mix(0.30, 1.10, smoothstep(0.0, 0.8, 1.0 - UV.y)); ALBEDO = mix(ALBEDO, ALBEDO * vec3(0.44, 0.62, 0.52), smoothstep(0.42, 0.62, vn(rt.xz * 0.13 + 31.0) * 0.7 + vn(rt.xz * 0.5) * 0.3) * (1.0 - golden(rt.xz))); float l = dot(ALBEDO, vec3(0.3, 0.6, 0.1)); ALBEDO = mix(ALBEDO, l * mix(vec3(2.7, 1.50, 0.26), vec3(4.1, 2.85, 0.80), 1.0 - UV.y), golden(rt.xz) * (0.75 + 0.25 * h31(floor(rt * 5.0)))); l = dot(ALBEDO, vec3(0.3, 0.6, 0.1)); float n = vn(rt.xz * 0.35) * 0.6 + h31(floor(rt * 9.0)) * 0.4;
		vec3 autumn = mix(vec3(1.25, 0.82, 0.22), vec3(1.15, 0.50, 0.16), n) * l * 1.25, winter = mix(vec3(1.0, 0.86, 0.6), vec3(0.72, 0.74, 0.62), n) * l;
		ALBEDO = mix(ALBEDO, ALBEDO * vec3(0.72, 1.02, 0.62), season.y); ALBEDO = mix(ALBEDO, autumn, season.z * 0.88); ALBEDO = mix(ALBEDO, winter, season.w * 0.9);
	}
	else if (cell > 2.5 && cell < 3.5) ALBEDO *= vec3(0.78, 0.60, 0.34); // 금빛 이삭
	ALBEDO *= shade(rt.xz, TIME);
	ALBEDO *= 1.0 - sky.x * 0.18;
	ALBEDO = mix(ALBEDO, SNOW * (0.82 + 0.18 * (1.0 - UV.y)), step(1.0 - sky.y * 0.93, 0.25 + 0.55 * h31(floor(vec3(UV * 24.0, rt.x * 3.0))) + 0.25 * (1.0 - UV.y)));
	ALBEDO = mix(ALBEDO, vec3(0.02, 0.015, 0.012), smoothstep(0.12, 0.5, fld.a) * 0.92); ALBEDO *= 1.0 - smoothstep(0.1, 0.4, fld.g) * 0.35; ALBEDO = mix(ALBEDO, vec3(0.03, 0.17, 0.30), smoothstep(0.3, 0.8, fld.g) * (1.0 - smoothstep(0.1, 0.3, fld.b)) * 0.55 * UV.y);
	ALBEDO = mix(ALBEDO, mix(vec3(0.07, 0.20, 0.36), vec3(0.34, 0.56, 0.72), 1.0 - UV.y), smoothstep(0.15, 0.4, fld.b) * 0.88);
	EMISSION = vec3(0.9, 0.2, 0.02) * smoothstep(0.2, 0.9, fld.r) * (1.0 - UV.y) * 0.8;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 1.0;
	BACKLIGHT = ALBEDO * 0.25;
}
