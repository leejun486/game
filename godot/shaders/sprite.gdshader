shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D atlas : source_color, filter_nearest, repeat_disable;
uniform vec2 cells = vec2(1.0);
instance uniform vec2 frame = vec2(0.0);
instance uniform float flash = 0.0;
void fragment() {
	vec4 c = texture(atlas, (frame + clamp(UV, 0.001, 0.999)) / cells);
	if (c.a < 0.5) discard;
	ALBEDO = c.rgb * 0.84;
	EMISSION = vec3(flash) + c.rgb * 0.07;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz + vec3(0.0, 0.0, 0.5));
	ROUGHNESS = 1.0;
}
