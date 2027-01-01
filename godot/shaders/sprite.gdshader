shader_type spatial;
render_mode cull_disabled, specular_disabled, alpha_to_coverage;
#include "res://shaders/gear.gdshaderinc"
uniform float w_glow = 0.0;
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 cells = vec2(1.0);
instance uniform vec2 frame = vec2(0.0);
instance uniform float flash = 0.0;
instance uniform vec4 tint = vec4(0.0); // 얼음, 물, 불에 물든 색
void fragment() {
	vec2 uv = (frame + clamp(UV, 0.001, 0.999)) / cells;
	vec4 c = texture(atlas, uv, -0.5); vec3 d = texture(dye, uv).rgb;
	c.rgb = gear_dye(c.rgb, d);
	c.rgb = mix(c.rgb, (dot(c.rgb, vec3(0.3, 0.6, 0.1)) * 0.9 + 0.25) * tint.rgb, tint.a);
	ALPHA = c.a; ALPHA_SCISSOR_THRESHOLD = 0.5; ALPHA_ANTIALIASING_EDGE = 0.3; ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(atlas, 0)) / cells;
	ALBEDO = c.rgb * 0.78;
	EMISSION = flash * mix(vec3(1.0), tint.rgb * 0.6, tint.a) + c.rgb * (0.07 + w_glow * smoothstep(0.3, 0.9, d.g));
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz + vec3(0.0, 0.0, 0.5));
	ROUGHNESS = 1.0;
}
