class_name MeshKit
extends RefCounted
## 상자, 돌, 기둥을 꼭짓점 색과 함께 하나의 메시로 쌓는다.

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var uv := PackedVector2Array()

static func col(hex: String, k := 1.0) -> Color:
	var q := Color(hex).srgb_to_linear()
	return Color(q.r * k, q.g * k, q.b * k)

## 바깥쪽(hint)을 보도록 감는 방향을 맞춰 삼각형을 넣는다
func tri(a: Vector3, b: Vector3, d: Vector3, hint: Vector3, color: Color) -> void:
	var nn := (b - a).cross(d - a).normalized()
	if nn.dot(hint) < 0.0:
		var t := b; b = d; d = t; nn = -nn
	for p: Vector3 in [a, d, b]:
		v.append(p); n.append(nn); c.append(color); uv.append(Vector2.ZERO)

func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, hint: Vector3, color: Color) -> void:
	tri(a, b, d, hint, color); tri(a, d, e, hint, color)

func box(xf: Transform3D, size: Vector3, color: Color) -> void:
	var h := size * 0.5
	for axis in 3:
		for s: float in [-1.0, 1.0]:
			var o := Vector3.ZERO; o[axis] = s * h[axis]
			var a := Vector3.ZERO; a[(axis + 1) % 3] = h[(axis + 1) % 3]
			var b := Vector3.ZERO; b[(axis + 2) % 3] = h[(axis + 2) % 3]
			quad(xf * (o - a - b), xf * (o + a - b), xf * (o + a + b), xf * (o - a + b), xf.basis * o, color)

func at(pos: Vector3, size: Vector3, hex: String, rot := Vector3.ZERO, k := 1.0) -> void:
	box(Transform3D(Basis.from_euler(rot), pos), size, col(hex, k))

func tube(a: Vector3, b: Vector3, r0: float, r1: float, color: Color, sides := 7, caps := false) -> void:
	var d := (b - a).normalized()
	var s := d.cross(Vector3(0.31, 0.11, 0.94)).normalized()
	var t := d.cross(s)
	for i in sides:
		var u := (s * cos(TAU * i / sides) + t * sin(TAU * i / sides))
		var w := (s * cos(TAU * (i + 1) / sides) + t * sin(TAU * (i + 1) / sides))
		quad(a + u * r0, a + w * r0, b + w * r1, b + u * r1, u + w, color)
		if caps:
			tri(a, a + u * r0, a + w * r0, -d, color); tri(b, b + u * r1, b + w * r1, d, color)

## 울퉁불퉁한 각진 바위. 위를 보는 면은 이끼 색
func rock(xf: Transform3D, hex: String, moss: String, rng: RandomNumberGenerator) -> void:
	var noise := FastNoiseLite.new(); noise.seed = rng.randi(); noise.frequency = 0.75
	var rings := 6; var segs := 10; var pts: Array[PackedVector3Array] = []
	for i in rings + 1:
		var row := PackedVector3Array(); var phi := PI * i / rings
		for j in segs:
			var th := TAU * (j + 0.5 * (i % 2)) / segs
			var p := Vector3(sin(phi) * cos(th), cos(phi), sin(phi) * sin(th))
			p *= 1.0 + noise.get_noise_3dv(p * 1.6) * 0.5; p.y = minf(p.y, 0.72); row.append(p)
		pts.append(row)
	var base := col(hex); var green := col(moss)
	for i in rings:
		for j in segs:
			var a := pts[i][j]; var b := pts[i][(j + 1) % segs]; var d := pts[i + 1][j]; var e := pts[i + 1][(j + 1) % segs]
			for f: Array in ([[a, b, d], [b, e, d]] if i % 2 == 0 else [[a, b, e], [a, e, d]]):
				var cen: Vector3 = (f[0] + f[1] + f[2]) / 3.0
				if (f[0] - f[1]).cross(f[0] - f[2]).length() < 0.0005: continue
				var nn: Vector3 = (f[1] - f[0]).cross(f[2] - f[0]).normalized()
				var k := rng.randf_range(0.85, 1.12)
				var q := base.lerp(green, 0.8) if absf(nn.y) > 0.75 and cen.y > 0.0 else base
				tri(xf * f[0], xf * f[1], xf * f[2], xf.basis * cen, Color(q.r * k, q.g * k, q.b * k))

## 도트 잎 카드 한 장
func leaf(p: Vector3, x: Vector3, y: Vector3, normal: Vector3, cell: int, color: Color) -> void:
	var u0 := cell / 4.0 + 0.002; var u1 := (cell + 1) / 4.0 - 0.002
	var q := [p - x + y, p + x + y, p + x - y, p - x - y]
	var t := [Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, 1), Vector2(u0, 1)]
	for i: int in [0, 1, 2, 0, 2, 3]:
		v.append(q[i]); n.append(normal); c.append(color); uv.append(t[i])

func commit() -> ArrayMesh:
	var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_TEX_UV] = uv
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
