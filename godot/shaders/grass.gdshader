shader_type spatial;
render_mode cull_disabled, world_vertex_coords, specular_disabled;
#include "common.gdshaderinc"
uniform sampler2D atlas : source_color, filter_nearest, repeat_disable;
varying flat float cell;
void vertex() {
	cell = INSTANCE_CUSTOM.x;
	vec3 root = MODEL_MATRIX[3].xyz;
	float up = 1.0 - UV.y;
	float gust = sin(TIME * 0.7 + root.x * 0.12 + root.z * 0.08) * 0.5 + 0.5;
	VERTEX.x += up * (sin(TIME * 2.1 + root.x * 0.7 + root.z * 0.5) * 0.05 + gust * 0.09);
	vec2 away = root.xz - player_pos.xz; float ad = length(away);
	float push = smoothstep(0.9, 0.2, ad) * up;
	VERTEX.xz += away / max(ad, 0.01) * push * 0.4; VERTEX.y -= push * 0.3;
}
void fragment() {
	vec4 c = texture(atlas, vec2((cell + clamp(UV.x, 0.002, 0.998)) / 10.0, UV.y));
	if (c.a < 0.5) discard;
	bool blade = c.b < c.g * 0.85 && c.r > c.g * 0.7 && c.r < c.g;
	ALBEDO = blade ? c.rgb * COLOR.rgb * 1.5 : c.rgb * (0.85 + COLOR.a * 0.25);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 1.0;
	BACKLIGHT = ALBEDO * 0.25;
}
