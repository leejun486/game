shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float night = 0.0;
uniform float hurt = 0.0;
void fragment() {
	vec3 c = texture(screen, SCREEN_UV).rgb;
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	c *= mix(vec3(0.9, 1.0, 1.1), vec3(1.04, 1.01, 0.93), smoothstep(0.05, 0.6, l));
	vec2 q = UV - 0.5; float v = dot(q, q);
	c *= 1.0 - v * 0.42;
	COLOR = vec4(mix(c, vec3(0.7, 0.05, 0.04), hurt * smoothstep(0.1, 0.5, v) * 0.7), 1.0);
}
