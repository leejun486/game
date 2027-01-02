shader_type spatial;
render_mode cull_disabled, specular_disabled, alpha_to_coverage;
#include "res://shaders/gear.gdshaderinc"
uniform float w_glow = 0.0;
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 cells = vec2(1.0);
uniform sampler2D act : source_color, filter_linear_mipmap, repeat_disable; // 공격 동작 (가로 30칸)
uniform sampler2D act_dye : filter_linear_mipmap, repeat_disable, hint_default_black;
uniform sampler2D emo : source_color, filter_linear_mipmap, repeat_disable; // 몸짓 (가로 10칸)
uniform sampler2D emo_dye : filter_linear_mipmap, repeat_disable, hint_default_black;
uniform sampler2D fish : source_color, filter_linear_mipmap, repeat_disable; // 낚시와 딴청 (가로 16칸)
uniform sampler2D fish_dye : filter_linear_mipmap, repeat_disable, hint_default_black;
uniform vec2 joint = vec2(0.72, 0.55); // 그림에서 허리와 목의 높이
instance uniform vec4 life = vec4(0.0); // 숨(0~1), 흔들림, 고갯짓, 세기
instance uniform vec2 frame = vec2(0.0);
instance uniform float flash = 0.0;
instance uniform vec4 tint = vec4(0.0); // 얼음, 물, 불에 물든 색
// 숨을 들이쉬면 가슴이 부풀고 어깨와 머리가 올라간다. 발은 땅에 붙어 있다
vec2 breathe(vec2 uv) {
	float span = joint.x - joint.y; float up = smoothstep(joint.x, joint.y, uv.y); float chest = exp(-pow((uv.y - joint.y - span * 0.42) / (span * 0.42), 2.0)); float head = smoothstep(joint.y + span * 0.12, joint.y - span * 0.35, uv.y);
	uv.y += life.w * (life.x * 0.10 * span * up - life.z * 0.085 * span * head);
	uv.x = 0.5 + (uv.x - 0.5) * (1.0 - life.w * life.x * 0.075 * chest) - life.w * life.y * span * (0.05 * up + 0.05 * head);
	return uv;
}
void fragment() {
	vec2 at = clamp(breathe(UV), 0.001, 0.999);
	bool on = frame.x > 99.5; bool mo = frame.x > 199.5; bool fi = frame.x > 299.5; vec2 grid = fi ? vec2(16.0, 8.0) : mo ? vec2(10.0, 8.0) : on ? vec2(30.0, 8.0) : cells; vec2 uv = (frame - vec2(fi ? 300.0 : mo ? 200.0 : on ? 100.0 : 0.0, 0.0) + at) / grid; vec2 gx = dFdx(UV) / grid * 0.7; vec2 gy = dFdy(UV) / grid * 0.7;
	vec4 c; vec3 d; if (fi) { c = textureGrad(fish, uv, gx, gy); d = textureGrad(fish_dye, uv, gx, gy).rgb; } else if (mo) { c = textureGrad(emo, uv, gx, gy); d = textureGrad(emo_dye, uv, gx, gy).rgb; } else if (on) { c = textureGrad(act, uv, gx, gy); d = textureGrad(act_dye, uv, gx, gy).rgb; } else { c = textureGrad(atlas, uv, gx, gy); d = textureGrad(dye, uv, gx, gy).rgb; }
	c.rgb = gear_dye(c.rgb, d);
	c.rgb = mix(c.rgb, (dot(c.rgb, vec3(0.3, 0.6, 0.1)) * 0.9 + 0.25) * tint.rgb, tint.a);
	ALPHA = c.a; ALPHA_SCISSOR_THRESHOLD = 0.5; ALPHA_ANTIALIASING_EDGE = 0.3; ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(atlas, 0)) / cells;
	ALBEDO = c.rgb * 0.78;
	EMISSION = flash * mix(vec3(1.0), tint.rgb * 0.6, tint.a) + c.rgb * (0.07 + w_glow * smoothstep(0.3, 0.9, d.g));
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz + vec3(0.0, 0.0, 0.5));
	ROUGHNESS = 1.0;
}
