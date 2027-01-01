shader_type spatial;
render_mode cull_disabled, world_vertex_coords, specular_disabled;
#include "common.gdshaderinc"
uniform sampler2D atlas : source_color, filter_nearest, repeat_disable;
varying vec3 wn;
void vertex() {
	wn = NORMAL;
	VERTEX.x += sin(TIME * 1.3 + VERTEX.x * 0.8 + VERTEX.y * 1.7) * 0.025;
	VERTEX.y += sin(TIME * 1.7 + VERTEX.z * 1.1) * 0.015;
}
void fragment() {
	vec4 c = texture(atlas, UV);
	if (c.a < 0.5 || hides_player(VERTEX, VIEW_MATRIX, PROJECTION_MATRIX, FRAGCOORD.xy)) discard;
	float k = sqrt(c.g);
	ALBEDO = COLOR.rgb * (0.35 + 1.1 * k * k);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(wn), 0.0)).xyz);
	ROUGHNESS = 1.0;
	BACKLIGHT = ALBEDO * 0.3;
}
