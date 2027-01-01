shader_type canvas_item;
uniform sampler2D surface : filter_nearest, repeat_disable;
uniform vec2 centre = vec2(0.0);
uniform float span = 62.0;
uniform vec4 area = vec4(260.0, -50.0, 80.0, 92.0);
uniform sampler2D plan : filter_nearest, repeat_disable;
void fragment() {
	vec2 d = UV - 0.5; if (length(d) > 0.5) discard;
	vec2 w = centre + d * span; vec4 s = texture(surface, (w + 80.0) / 160.0);
	vec3 c = mix(vec3(0.22, 0.34, 0.16), vec3(0.42, 0.52, 0.24), s.g);
	c = mix(c, vec3(0.72, 0.6, 0.42), step(0.45, s.r));
	if (length(w) < 5.8) c = vec3(0.62, 0.65, 0.63) * (mod(floor(length(w) * 1.1), 2.0) < 1.0 ? 1.0 : 0.88);
	if (length(w - vec2(21.0, -11.0)) < 9.6) c = vec3(0.2, 0.52, 0.68);
	if (centre.x > 200.0) { vec2 p = (w - area.xy) / area.zw; c = p.x < 0.0 || p.y < 0.0 || p.x > 1.0 || p.y > 1.0 ? texture(plan, vec2(0.0)).rgb : texture(plan, p).rgb; }
	COLOR = vec4(c * (1.0 - 0.45 * smoothstep(0.36, 0.5, length(d))), 1.0);
}
