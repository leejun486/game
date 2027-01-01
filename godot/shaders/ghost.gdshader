shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 빠르게 움직인 자리에 남는 잔상
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable; uniform vec2 cells = vec2(1.0); uniform vec2 frame; uniform vec4 tint : source_color = vec4(1.0);
void fragment() { float a = texture(atlas, (frame + clamp(UV, 0.001, 0.999)) / cells).a; vec3 k = texture(atlas, (frame + clamp(UV, 0.001, 0.999)) / cells).rgb; ALBEDO = tint.rgb * (0.5 + 1.3 * dot(k, vec3(0.33))); ALPHA = smoothstep(0.3, 0.8, a) * tint.a; }
