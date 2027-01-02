global uniform vec3 player_pos;
global uniform vec4 season; // 봄, 여름, 가을, 겨울의 비중
global uniform vec4 sky; // 젖음, 쌓인 눈, 바람, 밤
const vec3 SNOW = vec3(0.50, 0.60, 0.78);
float h31(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yzx + 33.33); return fract((p.x + p.y) * p.z); }
float vn(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h31(vec3(i, 1.0)), h31(vec3(i + vec2(1.0, 0.0), 1.0)), f.x), mix(h31(vec3(i + vec2(0.0, 1.0), 1.0)), h31(vec3(i + vec2(1.0, 1.0), 1.0)), f.x), f.y);
}
// 주인공을 가리는 물체에 점무늬 구멍을 낸다(그림자를 그릴 때는 건너뜀)
bool hides_player(vec3 v, mat4 view, mat4 proj, vec2 frag) {
	if (proj[3][3] > 0.5) return false;
	vec3 p = (view * vec4(player_pos + vec3(0.0, 0.85, 0.0), 1.0)).xyz;
	vec2 q = mod(floor(frag), 4.0);
	float th = mod(q.x * 5.0 + q.y * 7.0 + q.x * q.y * 3.0, 16.0) / 16.0;
	if (-v.z < 5.5 && th < smoothstep(5.5, 3.0, -v.z)) return true;
	if (-v.z > -p.z - 0.9) return false;
	float d = length(v.xy / v.z * p.z - p.xy);
	return th < 0.97 * smoothstep(1.9, 1.0, d);
}
// 마른 금빛 풀이 넓게 번진 자리 (풀과 땅이 함께 쓴다)
float golden(vec2 p) { return smoothstep(0.47, 0.60, vn(p * 0.085 + 3.0) * 0.66 + vn(p * 0.31 + 9.0) * 0.26 + vn(p * 1.3) * 0.08); }
// 천천히 흘러가는 구름 그늘 (풀과 땅이 함께 쓴다)
float shade(vec2 p, float t) { p = p * 0.075 - vec2(t * 0.035, t * 0.012); return mix(0.38, 1.08, smoothstep(0.36, 0.56, vn(p) * 0.72 + vn(p * 3.1 + 7.0) * 0.28)); }
