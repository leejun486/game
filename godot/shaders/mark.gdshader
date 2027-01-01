shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;
// 마법이 땅에 남기는 자국과 퍼지는 고리. cells가 1보다 크면 이어지는 그림
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float cells = 1.0; uniform float glow = 0.0;
instance uniform float age = 0.0; instance uniform float fade = 1.0;
void fragment() {
	float n = floor(clamp(age, 0.0, 0.999) * cells * cells); vec2 u = (vec2(mod(n, cells), floor(n / cells)) + clamp(UV, 0.002, 0.998)) / cells;
	vec4 c = texture(tex, u); if (c.a < 0.04) discard;
	float hot = smoothstep(0.25, 0.6, c.r - c.b); ALBEDO = c.rgb * (cells > 1.5 ? 0.2 : 0.75); EMISSION = c.rgb * (cells > 1.5 ? glow : glow * hot * fade); ALPHA = c.a * fade; ROUGHNESS = 1.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
