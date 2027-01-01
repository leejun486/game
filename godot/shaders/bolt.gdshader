shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 번개 줄기
void fragment() { float w = 1.0 - abs(UV.y * 2.0 - 1.0); float core = smoothstep(0.68, 0.9, w); ALBEDO = mix(vec3(0.16, 0.30, 1.9), vec3(1.5, 1.7, 2.1), core); ALPHA = max(core, smoothstep(0.0, 0.7, w) * 0.55); }
