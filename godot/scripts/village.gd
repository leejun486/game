class_name Village
extends RefCounted
## 솔마루 마을: 집, 모닥불 마당, 우물, 가게, 대장간, 텃밭, 양 우리

const CENTER := Vector2(44, 8)
const PEN := Rect2(33.5, 17.5, 8.5, 6.5)
const HOUSES := [
	# 위치, 방향, 너비, 깊이, 벽 높이, 벽 색, 지붕 색
	[Vector2(36.4, -1.6), 0.12, 5.4, 4.2, 2.7, "#e3d3b0", "#8c3f34"],
	[Vector2(44.8, -4.4), 0.0, 7.2, 4.8, 3.1, "#ecdfc2", "#3f5a74"],
	[Vector2(53.0, -1.2), -0.2, 5.2, 4.2, 2.6, "#d9c6a0", "#6d4a34"],
	[Vector2(55.2, 9.4), -1.35, 5.0, 4.0, 2.5, "#e6d6b6", "#4d6a50"],
]
var w: World
var k := MeshKit.new()
var glow := MeshKit.new()
var chimneys: Array[Vector3] = []
var base_y := 0.55

func build(world: World) -> void:
	w = world
	for h: Array in HOUSES: _house(h)
	_fire(); _well(Vector2(38.6, 9.6)); _stall(Vector2(49.6, 5.2)); _forge(Vector2(37.4, 4.4)); _garden(Rect2(47.0, 15.2, 6.0, 4.0)); _pen(); _clutter()
	w._add(k.commit(), w._solid); w._add(glow.commit(), w.lamp_mat, false)

func _r(a: float, b: float) -> float: return w._rng.randf_range(a, b)

func _house(h: Array) -> void:
	var at: Vector2 = h[0]; var wd: float = h[2]; var dp: float = h[3]; var ht: float = h[4]; var wall := MeshKit.col(h[5], 0.72); var tile: String = h[6]; var wood := MeshKit.col("#5c3c28"); var dark := MeshKit.col("#432b1f")
	var xf := Transform3D(Basis(Vector3.UP, h[1]), Vector3(at.x, base_y, at.y))
	var put := func(p: Vector3, s: Vector3, c: Color, rot := Vector3.ZERO) -> void: k.box(xf * Transform3D(Basis.from_euler(rot), p), s, c)
	put.call(Vector3(0, ht / 2, 0), Vector3(wd, ht, dp), wall)
	# 돌 기단
	var n := int(wd / 0.62)
	for i in n:
		for z: float in [-dp / 2, dp / 2]:
			for row in 2: put.call(Vector3((i + 0.5 + row * 0.3) / n * wd - wd / 2, 0.12 + row * 0.28, z), Vector3(wd / n - 0.04, 0.27, 0.16), MeshKit.col(World.STONE[w._rng.randi() % 5], 0.5))
	for s: float in [-1.0, 1.0]: put.call(Vector3(s * wd / 2, 0.26, 0), Vector3(0.16, 0.55, dp), MeshKit.col("#858e90", 0.5))
	# 나무 뼈대
	for z: float in [-dp / 2, dp / 2]:
		var o := signf(z) * 0.05
		for i in 5: put.call(Vector3(lerpf(-wd / 2, wd / 2, i / 4.0), ht / 2, z + o), Vector3(0.2, ht, 0.14), wood)
		for y: float in [0.62, ht * 0.58, ht - 0.08]: put.call(Vector3(0, y, z + o), Vector3(wd + 0.2, 0.17, 0.15), wood)
		for s: float in [-1.0, 1.0]: put.call(Vector3(s * wd * 0.375, ht * 0.8, z + o), Vector3(0.13, ht * 0.5, 0.11), wood, Vector3(0, 0, s * 0.8))
	for s: float in [-1.0, 1.0]:
		for z: float in [-dp / 2, 0.0, dp / 2]: put.call(Vector3(s * (wd / 2 + 0.05), ht / 2, z), Vector3(0.14, ht, 0.2), wood)
		for y: float in [0.62, ht - 0.08]: put.call(Vector3(s * (wd / 2 + 0.05), y, 0), Vector3(0.15, 0.17, dp), wood)
	# 문과 창
	var front := dp / 2
	put.call(Vector3(0, 0.95, front + 0.06), Vector3(1.05, 1.9, 0.12), MeshKit.col("#7a4c2e")); put.call(Vector3(0, 1.96, front + 0.1), Vector3(1.35, 0.17, 0.2), dark)
	for s: float in [-1.0, 1.0]: put.call(Vector3(s * 0.6, 0.95, front + 0.1), Vector3(0.15, 1.95, 0.2), dark)
	for i in 3: put.call(Vector3(-0.3 + i * 0.3, 0.95, front + 0.13), Vector3(0.03, 1.8, 0.02), dark)
	put.call(Vector3(0.34, 0.95, front + 0.15), Vector3(0.09, 0.09, 0.07), MeshKit.col("#e0b04c")); put.call(Vector3(0, 0.06, front + 0.5), Vector3(1.5, 0.14, 0.8), MeshKit.col("#8b9493", 0.55))
	for s: float in [-1.0, 1.0]:
		var c := Vector3(s * wd * 0.31, ht * 0.5 + 0.05, front + 0.08); glow.box(xf * Transform3D(Basis(), c), Vector3(0.82, 0.82, 0.05), Color.WHITE)
		for q: Array in [[0, 0.45, 1.05, 0.11], [0, -0.45, 1.15, 0.13], [-0.45, 0, 0.11, 0.9], [0.45, 0, 0.11, 0.9], [0, 0, 0.055, 0.85], [0, 0, 0.85, 0.055]]: put.call(c + Vector3(q[0], q[1], 0.04), Vector3(q[2], q[3], 0.09), dark)
		put.call(c + Vector3(0, -0.62, 0.17), Vector3(1.0, 0.2, 0.25), wood)
		for i in 9: put.call(c + Vector3(-0.42 + i * 0.105, -0.45 + _r(0, 0.08), 0.18 + _r(-0.06, 0.06)), Vector3(0.1, 0.15, 0.1), MeshKit.col(["#d8434a", "#f0c048", "#4f8a3c", "#c070c8"][w._rng.randi() % 4]))
	# 박공지붕: 기와를 한 장씩 얹는다
	var run := dp / 2 + 0.5; var rise := dp * 0.42; var sl := sqrt(run * run + rise * rise); var ang := atan2(rise, run); var cols := int((wd + 1.0) / 0.44); var rows := int(sl / 0.4)
	for s: float in [-1.0, 1.0]:
		put.call(Vector3(0, ht + rise / 2 - 0.1, s * run / 2), Vector3(wd + 0.9, 0.1, sl), dark, Vector3(s * ang, 0, 0))
		for i in rows:
			for j in cols:
				var t := (i + 0.5) / rows; put.call(Vector3(lerpf(-wd / 2 - 0.45, wd / 2 + 0.45, (j + 0.5 + (i % 2) * 0.3) / (cols + 0.3)), ht + rise * (1.0 - t) + 0.04 + _r(0, 0.03), s * run * t), Vector3(0.42, 0.08, 0.47), MeshKit.col(tile, _r(0.68, 1.12)), Vector3(s * (ang - 0.12), 0, _r(-0.03, 0.03)))
	put.call(Vector3(0, ht + rise + 0.1, 0), Vector3(wd + 1.1, 0.2, 0.3), MeshKit.col(tile, 0.6))
	for s: float in [-1.0, 1.0]: # 박공 벽
		var steps := 9
		for i in steps: var t := (i + 0.5) / steps; put.call(Vector3(s * (wd / 2 - 0.08), ht + rise * t - 0.06, 0), Vector3(0.16, rise / steps + 0.01, dp * (1.0 - t) + 0.1), wall)
		put.call(Vector3(s * (wd / 2 + 0.03), ht + rise * 0.45, 0), Vector3(0.12, rise * 0.9, 0.18), wood)
	# 굴뚝
	var ch := Vector3(wd * 0.3, 0, -dp * 0.18)
	for i in 5: put.call(ch + Vector3(0, ht + 0.6 + i * 0.4, 0), Vector3(0.72 + (0.14 if i == 4 else 0.0), 0.39, 0.72 + (0.14 if i == 4 else 0.0)), MeshKit.col(World.STONE[i % 5], 0.48))
	chimneys.append(xf * (ch + Vector3(0, ht + 2.6, 0)))
	# 충돌: 둘레와 안쪽을 원으로 메운다
	var nx := int(ceil(wd / 1.0)); var nz := int(ceil(dp / 1.0))
	for i in nx + 1:
		for j in nz + 1: var q := xf * Vector3(lerpf(-wd / 2 + 0.55, wd / 2 - 0.55, float(i) / nx), 0, lerpf(-dp / 2 + 0.55, dp / 2 - 0.55, float(j) / nz)); w.block(q.x, q.z, 0.78)
	w._lamp(xf * Vector3(0, 1.7, front + 1.0), 7.0)

func _fire() -> void:
	var c := CENTER
	for i in 9: var a := TAU * i / 9; k.at(Vector3(c.x + cos(a) * 0.72, base_y + 0.13, c.y + sin(a) * 0.72), Vector3(0.46, 0.34, 0.34), World.STONE[i % 5], Vector3(0, -a + PI / 2, 0), 0.42)
	for i in 4: k.box(Transform3D(Basis.from_euler(Vector3(0.5, i * PI / 2 + 0.3, 0)), Vector3(c.x, base_y + 0.28, c.y)), Vector3(0.15, 0.15, 1.0), MeshKit.col("#4a2c1e"))
	w.fires.append(Vector3(c.x, base_y + 0.35, c.y)); w.fires.append(Vector3(c.x + 0.05, base_y + 0.45, c.y)); w._lamp(Vector3(c.x, base_y + 1.3, c.y), 13.0); w.block(c.x, c.y, 0.85)
	for i in 3: var a := TAU * i / 3 + 0.5; k.tube(Vector3(c.x + cos(a) * 0.85, base_y, c.y + sin(a) * 0.85), Vector3(c.x - cos(a) * 0.08, base_y + 1.75, c.y - sin(a) * 0.08), 0.05, 0.04, MeshKit.col("#4a2f20"), 6) # 냄비걸이
	k.at(Vector3(c.x, base_y + 1.35, c.y), Vector3(0.03, 0.5, 0.03), "#3a3e48"); k.tube(Vector3(c.x, base_y + 0.72, c.y), Vector3(c.x, base_y + 0.86, c.y), 0.22, 0.34, MeshKit.col("#3c424e"), 10, true); k.tube(Vector3(c.x, base_y + 0.86, c.y), Vector3(c.x, base_y + 1.12, c.y), 0.34, 0.32, MeshKit.col("#4a515e"), 10); k.tube(Vector3(c.x, base_y + 1.05, c.y), Vector3(c.x, base_y + 1.07, c.y), 0.3, 0.3, MeshKit.col("#c87a3a"), 10, true)
	for a: float in [0.25, 2.1, 4.2]:
		var p := Vector3(c.x + cos(a) * 2.5, base_y, c.y + sin(a) * 2.5); var b := Transform3D(Basis(Vector3.UP, -a + PI / 2), p)
		k.box(b * Transform3D(Basis(), Vector3(0, 0.42, 0)), Vector3(1.9, 0.1, 0.5), MeshKit.col("#8a5a3a"))
		for s: float in [-0.75, 0.75]: k.box(b * Transform3D(Basis(), Vector3(s, 0.2, 0)), Vector3(0.14, 0.4, 0.44), MeshKit.col("#5f3d2a"))
		w.block(p.x, p.z, 0.55)

func _well(p: Vector2) -> void:
	for row in 3:
		for i in 10: var a := TAU * (i + row * 0.5) / 10; k.at(Vector3(p.x + cos(a) * 0.8, base_y + 0.14 + row * 0.27, p.y + sin(a) * 0.8), Vector3(0.5, 0.26, 0.28), World.STONE[(i + row) % 5], Vector3(0, -a + PI / 2, 0), 0.55)
	k.tube(Vector3(p.x, base_y + 0.45, p.y), Vector3(p.x, base_y + 0.5, p.y), 0.7, 0.7, MeshKit.col("#1e4a66"), 10, true)
	for s: float in [-0.85, 0.85]: k.at(Vector3(p.x + s, base_y + 1.1, p.y), Vector3(0.14, 2.2, 0.14), "#5f3d2a")
	for s: float in [-1.0, 1.0]:
		for i in 6: k.at(Vector3(p.x - 1.05 + i * 0.42, base_y + 2.35, p.y + s * 0.38), Vector3(0.4, 0.08, 0.95), ["#8c3f34", "#7a3530", "#9a4a3a"][i % 3], Vector3(s * 0.55, 0, 0))
	k.at(Vector3(p.x, base_y + 1.75, p.y), Vector3(1.6, 0.1, 0.1), "#4a2f20"); k.at(Vector3(p.x + 0.1, base_y + 1.3, p.y), Vector3(0.03, 0.8, 0.03), "#c8b890"); k.at(Vector3(p.x + 0.1, base_y + 0.9, p.y), Vector3(0.28, 0.26, 0.28), "#8a5a3a"); w.block(p.x, p.y, 1.05)

func _stall(p: Vector2) -> void:
	for s: float in [-1.3, 1.3]:
		for z: float in [-0.7, 0.7]: k.at(Vector3(p.x + s, base_y + 1.15, p.y + z), Vector3(0.11, 2.3, 0.11), "#6d4630")
	for i in 9: k.at(Vector3(p.x - 1.48 + i * 0.37, base_y + 2.3, p.y + 0.1), Vector3(0.37, 0.07, 2.1), "#c9403a" if i % 2 else "#f0e6d0", Vector3(0.22, 0, 0), 0.8); k.at(Vector3(p.x - 1.48 + i * 0.37, base_y + 1.97, p.y + 1.13), Vector3(0.35, 0.26, 0.05), "#c9403a" if i % 2 else "#f0e6d0", Vector3.ZERO, 0.8)
	k.at(Vector3(p.x, base_y + 0.45, p.y + 0.45), Vector3(2.7, 0.9, 0.7), "#8a5a3a"); k.at(Vector3(p.x, base_y + 0.93, p.y + 0.48), Vector3(2.9, 0.08, 0.9), "#a87448")
	for i in 30: k.at(Vector3(p.x + _r(-1.3, 1.3), base_y + 1.03, p.y + _r(0.2, 0.8)), Vector3.ONE * _r(0.11, 0.17), ["#d8433a", "#e8a43a", "#7fae3e", "#8a56a8", "#f0dca0"][i / 6], Vector3(0, _r(0, 3), 0))
	for s: float in [-1.0, 0.0, 1.0]: w.block(p.x + s, p.y + 0.4, 0.62)

func _forge(p: Vector2) -> void:
	for row in 3: k.at(Vector3(p.x - 1.5, base_y + 0.2 + row * 0.38, p.y - 1.1), Vector3(1.5 - row * 0.1, 0.37, 1.2 - row * 0.08), World.STONE[row], Vector3.ZERO, 0.45)
	glow.at(Vector3(p.x - 1.5, base_y + 0.75, p.y - 0.47), Vector3(0.7, 0.36, 0.06), "#ffffff"); k.at(Vector3(p.x - 1.5, base_y + 1.9, p.y - 1.3), Vector3(0.6, 1.5, 0.6), "#7f8b8e", Vector3.ZERO, 0.45); chimneys.append(Vector3(p.x - 1.5, base_y + 2.8, p.y - 1.3)); w.block(p.x - 1.5, p.y - 1.1, 0.9); w._lamp(Vector3(p.x - 1.5, base_y + 0.9, p.y + 0.1), 5.0)
	k.at(Vector3(p.x + 0.9, base_y + 0.25, p.y - 0.2), Vector3(0.5, 0.5, 0.5), "#6d4630"); k.at(Vector3(p.x + 0.9, base_y + 0.6, p.y - 0.2), Vector3(0.3, 0.22, 0.3), "#4a505c"); k.at(Vector3(p.x + 0.95, base_y + 0.78, p.y - 0.2), Vector3(0.85, 0.2, 0.36), "#6a7280"); w.block(p.x + 0.9, p.y - 0.2, 0.42)

func _garden(r: Rect2) -> void:
	k.at(Vector3(r.get_center().x, base_y - 0.02, r.get_center().y), Vector3(r.size.x, 0.1, r.size.y), "#7a5a3e")
	for i in 5:
		var x := r.position.x + 0.7 + i * 1.15; k.at(Vector3(x, base_y + 0.05, r.get_center().y), Vector3(0.75, 0.2, r.size.y - 0.7), "#5a3a28")
		for j in 0 if i % 2 else 7: # 당근과 무 줄은 뽑을 수 있게 craft.gd가 심는다
			var z := r.position.y + 0.65 + j * 0.45; var hx: String = ["#5f9a3c", "#7fb048", "#4c8a40"][i % 3]
			for q in 4: k.at(Vector3(x + cos(q * 1.57 + j) * 0.12, base_y + 0.26, z + sin(q * 1.57 + j) * 0.12), Vector3(0.18, 0.05, 0.14), hx, Vector3(_r(-0.5, 0.5), q * 1.57, 0.5))
	_fence([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position], 1)

func _pen() -> void:
	var r := PEN; _fence([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position], 0)
	k.at(Vector3(r.end.x - 1.2, w.height(r.end.x - 1.2, r.end.y - 1.0) + 0.3, r.end.y - 1.0), Vector3(1.5, 0.5, 0.8), "#d8b860"); w.block(r.end.x - 1.2, r.end.y - 1.0, 0.7)

func _fence(pts: Array, gate: int) -> void:
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]; var b: Vector2 = pts[i + 1]; var n := maxi(1, roundi(a.distance_to(b) / 1.15))
		for j in n:
			var p := a.lerp(b, float(j) / n); var q := a.lerp(b, float(j + 1) / n); var m := (p + q) / 2; var y := w.height(m.x, m.y)
			if i == gate and j == n / 2 + 1: continue # 드나드는 문
			k.at(Vector3(p.x, w.height(p.x, p.y) + 0.45, p.y), Vector3(0.15, 1.05, 0.15), "#75502f", Vector3(0, 0.3, _r(-0.05, 0.05)))
			if i == gate and j in [n / 2, n / 2 + 1]: continue
			for h: float in [0.4, 0.75]: k.at(Vector3(m.x, y + h, m.y), Vector3(p.distance_to(q), 0.11, 0.07), "#8c6340", Vector3(0, -(q - p).angle(), _r(-0.03, 0.03)))
			w.block(p.x, p.y, 0.3); w.block(m.x, m.y, 0.3)

func _clutter() -> void:
	for q: Vector2 in [Vector2(41.0, -0.4), Vector2(41.8, -0.9), Vector2(48.9, -0.6), Vector2(40.0, 3.2), Vector2(51.9, 6.4), Vector2(33.0, 1.6)]: # 통과 상자
		var y := w.height(q.x, q.y)
		if w._rng.randf() < 0.5:
			k.tube(Vector3(q.x, y, q.y), Vector3(q.x, y + 0.42, q.y), 0.3, 0.37, MeshKit.col("#80522f"), 9); k.tube(Vector3(q.x, y + 0.42, q.y), Vector3(q.x, y + 0.86, q.y), 0.37, 0.3, MeshKit.col("#80522f"), 9, true)
			for h: float in [0.18, 0.66]: k.tube(Vector3(q.x, y + h, q.y), Vector3(q.x, y + h + 0.07, q.y), 0.37, 0.37, MeshKit.col("#4a505a"), 9)
		else: k.at(Vector3(q.x, y + 0.35, q.y), Vector3(0.7, 0.7, 0.7), "#98683c", Vector3(0, 0.3, 0)); k.at(Vector3(q.x, y + 0.35, q.y), Vector3(0.74, 0.1, 0.74), "#6a4428", Vector3(0, 0.3, 0))
		w.block(q.x, q.y, 0.45)
	for q: Vector2 in [Vector2(47.6, 11.0), Vector2(40.2, 12.4), Vector2(32.6, 8.2)]: # 등불
		var y := w.height(q.x, q.y); k.at(Vector3(q.x, y + 1.3, q.y), Vector3(0.13, 2.6, 0.13), "#4f3628"); k.at(Vector3(q.x + 0.3, y + 2.55, q.y), Vector3(0.75, 0.09, 0.09), "#4f3628"); k.at(Vector3(q.x + 0.55, y + 2.4, q.y), Vector3(0.42, 0.08, 0.42), "#2e2a30"); glow.at(Vector3(q.x + 0.55, y + 2.18, q.y), Vector3(0.24, 0.36, 0.24), "#ffffff"); w.block(q.x, q.y, 0.2); w._lamp(Vector3(q.x + 0.55, y + 2.1, q.y), 9.0)
	var s := Vector3(31.0, w.height(31, 8.6), 8.6); k.at(s + Vector3(0, 0.8, 0), Vector3(0.14, 1.6, 0.14), "#5f3d2a"); k.at(s + Vector3(0.1, 1.35, 0.08), Vector3(1.3, 0.42, 0.08), "#a87448"); w.block(31, 8.6, 0.25)
