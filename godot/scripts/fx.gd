class_name Fx
extends MultiMeshInstance3D
## 불티, 흙먼지, 꽃잎, 물방울 같은 작은 입자. 모양은 spark.gdshader가 그린다.

enum {GLOW, STREAK, DUST, CHIP, LEAF, STAR, DROP, FLOWER, SHARD}
const MAX := 1200
var _p: Array[Dictionary] = []

func _init() -> void:
	var b := QuadMesh.new(); b.size = Vector2.ONE; var m := ShaderMaterial.new(); m.shader = load("res://shaders/spark.gdshader"); b.material = m
	multimesh = MultiMesh.new(); multimesh.transform_format = MultiMesh.TRANSFORM_3D; multimesh.use_colors = true; multimesh.use_custom_data = true; multimesh.mesh = b; multimesh.instance_count = MAX; multimesh.visible_instance_count = 0
	custom_aabb = AABB(Vector3(-100, -20, -100), Vector3(700, 60, 200)); cast_shadow = SHADOW_CASTING_SETTING_OFF

## 모양을 따로 고르지 않으면 색과 움직임을 보고 어울리는 모양을 고른다
static func _guess(c: Color, o: Dictionary) -> int:
	if o.get("glow", 1.0) > 1.15: return GLOW
	if c.h > 0.2 and c.h < 0.45 and c.s > 0.25: return LEAF
	if c.h > 0.47 and c.h < 0.68 and c.v > 0.7 and c.s > 0.08: return DROP
	if o.get("g", 7.0) <= 0.0: return DUST
	if c.s < 0.06 and c.v > 0.9: return DROP
	return DUST if randf() < 0.55 else CHIP

## spd 옆으로, up 위로, g 무게, size 크기, life 시간, glow 밝기, k 모양, dir 한쪽으로 미는 힘, r 나오는 자리의 넓이
func burst(at: Vector3, count: int, color: String, o := {}) -> void:
	var spd: float = o.get("spd", 3.0); var up: float = o.get("up", 2.0); var glow: float = o.get("glow", 1.0); var base := Color(color); var push: Vector3 = o.get("dir", Vector3.ZERO); var wide: float = o.get("r", 0.0)
	for i in count:
		if _p.size() >= MAX: return
		var a := randf() * TAU; var s := randf() * spd; var c := base.srgb_to_linear() * (glow * randf_range(0.8, 1.2)); c.a = o.get("a", 1.0); var k: int = o.k if o.has("k") else _guess(base, o)
		var size: float = o.get("size", 0.08) * randf_range(0.6, 1.3); var g: float = o.get("g", 7.0); var v := Vector3(cos(a) * s, randf() * up + up * 0.2, sin(a) * s) + push * randf_range(0.6, 1.3)
		if not o.has("k"): # 네모일 때 정한 크기라 모양에 맞춰 고친다
			size *= [1.9, 1.0, 3.6, 1.3, 2.0, 2.0, 1.1, 2.0, 1.5][k]
			if k == DUST: c.a = 0.5; g = minf(g, 1.2); v *= 0.6
			if k == LEAF: g = minf(g, 2.6)
		var q := at if wide <= 0.0 else at + Vector3(cos(a), 0, sin(a)) * sqrt(randf()) * wide
		_p.append({"x": q, "v": v, "g": g, "s": size, "l": o.get("life", 0.6) * randf_range(0.6, 1.2), "t": 0.0, "c": c, "k": k, "r": randf(), "drag": o.get("drag", 2.2 if k in [DUST, LEAF, FLOWER] else 0.0)})

## 밤하늘의 불꽃: 공처럼 퍼졌다가 천천히 떨어진다
func bloom(at: Vector3, count: int, color: String) -> void:
	for i in count:
		if _p.size() >= MAX: return
		var y := 1.0 - 2.0 * (i + 0.5) / count; var a := i * 2.39996; var h := sqrt(1.0 - y * y); var c := (Color(color) if i % 4 else Color.WHITE).srgb_to_linear() * randf_range(2.0, 3.2); c.a = 1.0
		_p.append({"x": at, "v": Vector3(cos(a) * h, y, sin(a) * h) * randf_range(2.6, 3.2), "g": 1.5, "s": randf_range(0.16, 0.3), "l": randf_range(1.0, 1.7), "t": 0.0, "c": c, "k": GLOW, "r": randf()})

func step(dt: float) -> void:
	var keep: Array[Dictionary] = []
	for q in _p:
		q.t += dt
		if q.t < q.l: q.v.y -= q.g * dt; q.v *= 1.0 - minf(0.9, q.get("drag", 0.0) * dt); q.x += q.v * dt; keep.append(q)
	_p = keep
	var n := mini(_p.size(), MAX)
	for i in n:
		var q := _p[i]; var f: float = q.t / q.l; var k: int = q.get("k", GLOW); var s: float = q.s; var b: Basis; var c: Color = q.c
		match k:
			STREAK, DROP:
				var v: Vector3 = q.v; var len := v.length(); var d := v / len if len > 0.05 else Vector3.DOWN; s *= minf(1.0, (1.0 - f) * 2.5)
				b = Basis(d * (s * 2.0 + len * (0.055 if k == STREAK else 0.022)), d.cross(Vector3(0.31, 0.87, 0.39)).normalized() * s * (0.55 if k == STREAK else 1.0), Vector3.ZERO) # 셰이더가 카메라 쪽으로 돌려 세운다
			DUST: s *= 0.55 + f * 0.9; c.a *= (1.0 - f) * minf(1.0, f * 9.0 + 0.3); b = Basis.from_scale(Vector3(s, s, s))
			_: s *= minf(1.0, (1.0 - f) * 2.2); b = Basis.from_scale(Vector3(s, s, s))
		multimesh.set_instance_transform(i, Transform3D(b, q.x)); multimesh.set_instance_color(i, c); multimesh.set_instance_custom_data(i, Color(k, q.get("r", 0.5), q.t, f))
	multimesh.visible_instance_count = n
