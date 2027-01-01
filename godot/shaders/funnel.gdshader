shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "common.gdshaderinc"
uniform vec3 dark = vec3(0.1, 0.3, 0.6); uniform vec3 light = vec3(0.8, 0.95, 1.0);
uniform float show = 1.0; uniform float freeze = 0.0; uniform float shock = 0.0; uniform float body = 0.6; uniform float clock = 0.0;
varying float up;
void vertex() {
	up = UV.y; float t = clock * (1.0 - freeze);
	VERTEX.x += sin(t * 2.3 + up * 3.4) * up * 0.75; VERTEX.z += cos(t * 1.9 + up * 2.9) * up * 0.5;
	VERTEX.xz *= 1.0 + (vn(vec2(UV.x * 12.0 + t, up * 6.0)) - 0.5) * 0.25;
}
void fragment() {
	vec2 u = vec2(floor(UV.x * 64.0) / 64.0, floor(UV.y * 60.0) / 60.0);
	float a = u.x * 6.2831; vec2 ring = vec2(cos(a + u.y * 7.0 - clock * 7.0), sin(a + u.y * 7.0 - clock * 7.0));
	float n = vn(ring * 1.6 + vec2(u.y * 9.0 + 3.0, 2.0)) * 0.6 + vn(ring * 3.7 + vec2(u.y * 20.0, 8.0)) * 0.4;
	vec3 c = mix(dark, light, smoothstep(0.35, 0.75, n)); float al = smoothstep(0.34, 0.6, n + body * 0.25) * body + step(0.66, n) * 0.35;
	c = mix(c, mix(vec3(0.08, 0.26, 0.52), vec3(0.42, 0.68, 0.88), step(0.52, n)), freeze); al = mix(al, 0.86, freeze);
	float arc = smoothstep(0.05, 0.0, abs(vn(vec2(u.x * 9.0, u.y * 7.0) + floor(TIME * 20.0) * 2.3) - 0.5)); c += vec3(0.7, 0.9, 2.5) * arc * shock * 2.0; al = max(al, arc * shock);
	ALBEDO = c; ALPHA = clamp(al, 0.0, 1.0) * show * smoothstep(0.0, 0.05, UV.y) * smoothstep(1.0, 0.86, UV.y);
}
