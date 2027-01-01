shader_type canvas_item;
#define CREASE 0.55
#include "res://shaders/gear.gdshaderinc"
// 장비 화면의 캐릭터 미리 보기
uniform sampler2D atlas : source_color, filter_nearest, repeat_disable;
uniform vec2 frame = vec2(0.0);
void fragment() {
	vec4 c = texture(atlas, (frame + clamp(UV, 0.001, 0.999)) / vec2(round(8.0 * float(textureSize(atlas, 0).x) / float(textureSize(atlas, 0).y)), 8.0));
	COLOR = vec4(gear_dye(c.rgb, gear_code(c.a)), step(0.5, c.a));
}
