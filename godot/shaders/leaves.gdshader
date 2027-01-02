shader_type spatial;
render_mode cull_disabled, world_vertex_coords, specular_disabled;
#include "common.gdshaderinc"
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
varying vec3 wn;
varying vec3 wp;
varying flat float tree;
uniform bool open_up = false; // 뿌리숲: 주인공보다 카메라에 가까운 잎은 걷어 낸다
uniform int kind = 0; // 0 늘푸른나무, 1 활엽수, 2 단풍나무, 3 벚나무, 4 수양버들
vec3 dye(vec3 a, vec3 b, float l) { return mix(a, b, clamp(l * 2.4, 0.0, 1.0)) * (0.35 + l * 1.5); }
void vertex() {
	wn = NORMAL; wp = VERTEX; tree = h31(floor(MODEL_MATRIX[3].xyz * 3.0));
	VERTEX.x += sin(TIME * 1.3 + VERTEX.x * 0.8 + VERTEX.y * 1.7) * 0.025 * (1.0 + sky.z * 3.0);
	if (kind == 4) VERTEX.x += sin(TIME * 0.9 + VERTEX.x * 0.5 + VERTEX.y * 0.6) * 0.10 * smoothstep(4.0, 1.0, VERTEX.y - MODEL_MATRIX[3].y); // 늘어진 가지가 흔들린다
	VERTEX.y += sin(TIME * 1.7 + VERTEX.z * 1.1) * 0.015;
}
void fragment() {
	vec4 c = texture(atlas, UV, -0.8); c.a *= 1.0 + 0.35 * max(0.0, textureQueryLod(atlas, UV).y - 0.8);
	if (c.a < 0.5 || hides_player(VERTEX, VIEW_MATRIX, PROJECTION_MATRIX, FRAGCOORD.xy)) discard;
	if (open_up && PROJECTION_MATRIX[3][3] < 0.5) { float near = -(VIEW_MATRIX * vec4(player_pos, 1.0)).z + VERTEX.z; vec2 o = mod(floor(FRAGCOORD.xy), 4.0); if (mod(o.x * 5.0 + o.y * 7.0 + o.x * o.y * 3.0, 16.0) / 16.0 < smoothstep(0.5, 2.5, near)) discard; }
	float cl = h31(floor(wp * 3.1)); if (kind > 0 && cl < season.w * 0.86) discard; // 겨울에는 잎이 거의 다 진다
	float k = sqrt(c.g); vec3 b = COLOR.rgb; float l = dot(b, vec3(0.3, 0.6, 0.1));
	if (kind == 4) b = mix(b, dye(vec3(0.42, 0.3, 0.05), vec3(0.95, 0.74, 0.16), l), season.z);
	if (kind == 1) { vec3 warm = tree < 0.35 ? dye(vec3(0.5, 0.10, 0.03), vec3(0.95, 0.32, 0.06), l) : tree < 0.7 ? dye(vec3(0.5, 0.22, 0.03), vec3(1.0, 0.58, 0.08), l) : dye(vec3(0.42, 0.3, 0.05), vec3(0.95, 0.78, 0.16), l); b = mix(b, warm, season.z); if (tree > 0.62) b = mix(b, dye(vec3(0.42, 0.10, 0.22), vec3(0.98, 0.52, 0.68), l), season.x); // 봄에는 벚꽃이 핀다
		 b = mix(b, b * vec3(0.8, 1.0, 0.72), season.y); }
	if (kind == 3) { b = mix(b, dye(vec3(0.05, 0.16, 0.05), vec3(0.2, 0.42, 0.1), l), season.y); b = mix(b, dye(vec3(0.5, 0.16, 0.05), vec3(0.95, 0.42, 0.14), l), season.z); }
	if (kind > 0) b = mix(b, vec3(0.26, 0.17, 0.1) * (0.6 + l), season.w);
	ALBEDO = b * (0.35 + 1.1 * k * k) * (1.0 - sky.x * 0.15);
	ALBEDO = mix(ALBEDO, SNOW * (0.75 + 0.25 * k), step(1.05 - sky.y * 0.85, wn.y * 0.75 + 0.45 * h31(floor(wp * 14.0))));
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(wn), 0.0)).xyz);
	ROUGHNESS = 1.0;
	BACKLIGHT = ALBEDO * 0.3;
}
