// 알파에 적힌 표시(232~239 옷, 240~247 무기)를 읽어 장비 색으로 바꾼다. 아래 세 자리는 밝기 단계와 틈새 표시
uniform bool a_on = false;
uniform bool w_on = false;
uniform vec4 a_ramp[4] : source_color;
uniform vec4 w_ramp[4] : source_color;
int gear_code(float a) { int v = int(round(a * 255.0)); return v >= 232 && v < 248 ? v - 232 : -1; }
vec3 gear_dye(vec3 c, int code) {
	if (code < 0 || (code < 8 ? !a_on : !w_on)) return c;
	return (code < 8 ? a_ramp[code & 3].rgb : w_ramp[code & 3].rgb) * ((code & 4) != 0 ? CREASE : 1.0);
}
