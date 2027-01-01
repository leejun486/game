class_name Fx
extends MultiMeshInstance3D
## 불꽃, 흙먼지, 꽃가루 같은 작은 네모 입자

const MAX := 900
var _p: Array[Dictionary] = []

func _init() -> void:
	var b := BoxMesh.new(); b.size = Vector3.ONE; var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.vertex_color_use_as_albedo = true; b.material = m
	multimesh = MultiMesh.new(); multimesh.transform_format = MultiMesh.TRANSFORM_3D; multimesh.use_colors = true; multimesh.mesh = b; multimesh.instance_count = MAX; multimesh.visible_instance_count = 0
	custom_aabb = AABB(Vector3(-100, -20, -100), Vector3(500, 60, 200)); cast_shadow = SHADOW_CASTING_SETTING_OFF

func burst(at: Vector3, count: int, color: String, o := {}) -> void:
	var spd: float = o.get("spd", 3.0); var up: float = o.get("up", 2.0); var glow: float = o.get("glow", 1.0)
	for i in count:
		if _p.size() >= MAX: return
		var a := randf() * TAU; var s := randf() * spd; var c := Color(color).srgb_to_linear() * (glow * randf_range(0.8, 1.2)); c.a = 1.0
		_p.append({"x": at, "v": Vector3(cos(a) * s, randf() * up + up * 0.2, sin(a) * s), "g": o.get("g", 7.0), "s": o.get("size", 0.08) * randf_range(0.6, 1.3), "l": o.get("life", 0.6) * randf_range(0.6, 1.2), "t": 0.0, "c": c})

func step(dt: float) -> void:
	var keep: Array[Dictionary] = []
	for q in _p:
		q.t += dt
		if q.t < q.l: q.v.y -= q.g * dt; q.x += q.v * dt; keep.append(q)
	_p = keep
	for i in _p.size():
		var q := _p[i]; multimesh.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(q.t * 3.0, q.t * 4.0, 0)).scaled(Vector3.ONE * q.s * minf(1.0, (1.0 - q.t / q.l) * 2.0)), q.x)); multimesh.set_instance_color(i, q.c)
	multimesh.visible_instance_count = _p.size()
