shader_type spatial;
render_mode specular_schlick_ggx, depth_draw_opaque;
#include "common.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float z = texture(depth_tex, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0); v.xyz /= v.w;
	float thick = clamp((VERTEX.z - v.z) * 0.4, 0.0, 1.0);
	vec2 q = floor(wp.xz * 14.0) / 14.0;
	vec2 w = q + vec2(vn(q * 0.7 + TIME * 0.15), vn(q * 0.7 - TIME * 0.12)) * 1.4;
	float a = vn(w * vec2(0.55, 1.9) + vec2(TIME * 0.16, TIME * 0.05)), b = vn(w * vec2(0.8, 2.6) - vec2(TIME * 0.12, 7.0));
	vec3 c = mix(vec3(0.07, 0.42, 0.52), vec3(0.015, 0.2, 0.42), smoothstep(0.0, 0.8, thick));
	c = mix(c, vec3(0.03, 0.31, 0.55), smoothstep(0.45, 0.6, a) * 0.55);
	float glint = step(0.56, a * b + 0.06 * vn(q * 9.0));
	c = mix(c, vec3(0.75, 0.93, 1.0), glint * 0.85);
	float foam = step(thick, 0.07 + 0.05 * vn(q * 3.0 + TIME * 0.4));
	c = mix(c, vec3(0.6, 0.85, 0.85), foam * 0.6);
	ALBEDO = c; ALPHA = mix(0.72, 0.97, smoothstep(0.0, 0.4, thick));
	ROUGHNESS = 0.35; SPECULAR = 0.3; EMISSION = c * 0.06;
}
