shader_type spatial;
render_mode cull_disabled, specular_disabled;
#define CREASE 0.27
#include "res://shaders/gear.gdshaderinc"
uniform float w_glow = 0.0;
uniform sampler2D atlas : source_color, filter_nearest, repeat_disable;
uniform vec2 cells = vec2(1.0);
instance uniform vec2 frame = vec2(0.0);
instance uniform float flash = 0.0;
instance uniform vec4 tint = vec4(0.0); // 얼음, 물, 불에 물든 색
void fragment() {
	vec4 c = texture(atlas, (frame + clamp(UV, 0.001, 0.999)) / cells);
	if (c.a < 0.5) discard;
	int code = gear_code(c.a); c.rgb = gear_dye(c.rgb, code);
	c.rgb = mix(c.rgb, (dot(c.rgb, vec3(0.3, 0.6, 0.1)) * 0.9 + 0.25) * tint.rgb, tint.a);
	ALBEDO = c.rgb * 0.84;
	EMISSION = vec3(flash) + c.rgb * (0.07 + (code >= 8 ? w_glow : 0.0));
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz + vec3(0.0, 0.0, 0.5));
	ROUGHNESS = 1.0;
}
