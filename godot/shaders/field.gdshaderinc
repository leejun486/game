// 마법이 바꾼 땅의 상태. a: 불, 물, 얼음, 그을음  b: 물살(xz), 갈라짐, 전기
uniform sampler2D field_a : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D field_b : filter_linear, repeat_disable, hint_default_black;
uniform vec4 field_o = vec4(0.0);
vec2 field_uv(vec2 p) { return clamp((p - field_o.xy) / 160.0, vec2(0.001), vec2(0.999)); }
vec4 field_at(vec2 p) { return textureLod(field_a, field_uv(p), 0.0) * field_o.z; }
vec4 field_by(vec2 p) { return textureLod(field_b, field_uv(p), 0.0) * field_o.z + vec4(0.5, 0.5, 0.0, 0.0) * (1.0 - field_o.z); }
vec3 field_floor(vec3 base, vec2 p, float t, out vec3 glow, out float shine) {
	glow = vec3(0.0); shine = 0.0; vec4 f = field_at(p), b = field_by(p);
	if (f.r + f.g + f.b + f.a + b.b < 0.02) return base;
	vec2 q = floor(p * 22.0) / 22.0; float h = h31(vec3(q * 22.0, 7.0)); float n = vn(q * 2.6);
	vec3 c = mix(base, vec3(0.018, 0.014, 0.012) * (0.7 + 0.9 * h), smoothstep(0.25, 0.65, f.a + (n - 0.5) * 0.45) * 0.94);
	float ember = step(0.86, h31(vec3(q * 22.0, floor(t * 2.0 + h * 5.0)))) * step(0.25, f.a) * f.r;
	glow += vec3(3.0, 0.7, 0.08) * (ember + smoothstep(0.35, 0.9, f.r) * 0.28);
	float crack = smoothstep(0.35, 0.6, b.b + (n - 0.5) * 0.5); c = mix(c, mix(vec3(0.035, 0.022, 0.016), vec3(0.10, 0.062, 0.04), step(0.6, h)), crack);
	float w = f.g + (n - 0.5) * 0.18; c *= 1.0 - smoothstep(0.03, 0.2, w) * 0.45;
	float deep = smoothstep(0.3, 0.42, w) * (1.0 - smoothstep(0.3, 0.6, f.b));
	vec2 v = (b.rg - 0.5) * 2.0; float sp = length(v); vec2 dir = v / max(sp, 0.02), side = vec2(-dir.y, dir.x);
	vec2 uvw = mix(q * 2.2 + t * 0.15, vec2(dot(q, dir) * 0.9 - t * 2.6, dot(q, side) * 4.5), step(0.08, sp));
	float foam = vn(uvw) * 0.65 + vn(uvw * 2.1 + 4.0) * 0.35;
	vec3 water = mix(vec3(0.015, 0.10, 0.22), vec3(0.05, 0.27, 0.45), foam); water = mix(water, vec3(0.55, 0.78, 0.88), step(0.72 - sp * 0.14, foam));
	c = mix(c, water, deep * 0.9); shine = deep * (1.0 - f.b);
	float ic = smoothstep(0.22, 0.42, f.b + (n - 0.5) * 0.3); float vein = 1.0 - smoothstep(0.0, 0.05, abs(vn(q * 1.7 + 9.0) - 0.5));
	c = mix(c, mix(vec3(0.10, 0.27, 0.46), vec3(0.28, 0.50, 0.68), n * 0.6 + h * 0.3) + vein * 0.16, ic * 0.92); shine = max(shine, ic * 0.7);
	glow += vec3(0.5, 0.85, 2.6) * b.a * smoothstep(0.045, 0.0, abs(vn(q * 2.4 + floor(t * 18.0) * 3.7) - 0.5)) * 2.5;
	return c;
}
