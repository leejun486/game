class_name Grove
extends Place
## 서쪽 옛길 끝의 속 빈 거목과 그 안의 천년 뿌리숲. 빛 씨앗이 꺼지기 전에 꽃등까지 나르면 가시덤불이 걷힌다.
## 숲은 x 410~510, z -66~50에 있고, 모양은 tools/bake_grove.py가 굽는다

const GATE := Vector2(-46, 37); const TREE := Vector2(-46, 30); const DOOR := Vector2(-46, 33.8)
const OX := 410.0; const OZ := -66.0; const W := 201; const D := 233
const START := Vector2(452, 28.5); const EXIT := Vector2(451, 24.6); const HOLE := Vector2(450.5, 20.4); const ARENA := Vector2(460, -33); const POD := Vector2(460, 9)
const LAMPS := [Vector2(434, 18.5), Vector2(490.5, -4.5), Vector2(434.5, -16.5)]
const DEW := [Vector2(479.5, 9.6), Vector2(456, -6.4)] # 빛 씨앗을 되살리는 이슬버섯
const CHESTS := [Vector2(431, 3.6), Vector2(493.4, 15.0), Vector2(475.2, -14.6)]
const THORNS := [[Vector2(472.6, 5.4), Vector2(472.8, 12.2)], [Vector2(456.4, -2.4), Vector2(463.2, -2.4)], [Vector2(456.2, -16.4), Vector2(463.2, -16.4)]]
const SEED := 9.0
const SPAWNS := {
	"burr": [Vector2(453, 13), Vector2(467, 5), Vector2(441, 14), Vector2(483, 6.5), Vector2(446, -6), Vector2(440, -12), Vector2(472, -12.5)],
	"spore": [Vector2(437, 20), Vector2(430, 6), Vector2(491, 13), Vector2(485, -5), Vector2(461, -11), Vector2(434, -12)],
	"wisp": [Vector2(465, 14), Vector2(492, 0), Vector2(455, -7), Vector2(439, -18), Vector2(488, 15)],
	"stump": [Vector2(487, -7), Vector2(432, 15), Vector2(432.5, -19)],
}
var w: World
var seed := 0.0
var _map := PackedFloat32Array(); var _up := [0.0, 0.0, 0.0]; var _k := MeshKit.new(); var _glow := MeshKit.new(); var _leaf := MeshKit.new(); var _bark: ShaderMaterial; var _leafy: ShaderMaterial; var _t := 0.0
var _gates: Array[Node3D] = []; var _blooms: Array[StandardMaterial3D] = []; var _bloom_l: Array[OmniLight3D] = []; var _lids: Array[Node3D] = []; var _lights: Array[Dictionary] = []; var _mote: MeshInstance3D; var _mote_l: OmniLight3D

static func at(x: float) -> bool: return x > 380.0
func opened() -> int: return 3 if g.step > 15 else g.count if g.step == 15 else 0

# ── 모양 ─────────────────────────────────────
func plan() -> void:
	start = START; out = EXIT; door = DOOR + Vector2(0, 1.6); label = "해질녘"; song = "grove"; tilt = 0.46
	_map = FileAccess.get_file_as_bytes("res://art/grove.bin").to_float32_array()
func _read(layer: int, x: float, z: float) -> float:
	var fx := clampf((x - OX) * 2.0, 0.0, W - 1.01); var fz := clampf((z - OZ) * 2.0, 0.0, D - 1.01); var i := int(fx); var j := int(fz); var u := fx - i; var v := fz - j; var k := layer * W * D + j * W + i
	return lerpf(lerpf(_map[k], _map[k + 1], u), lerpf(_map[k + W], _map[k + W + 1], u), v)
## 길 가장자리에서 벗어난 거리. 음수면 걸을 수 있는 곳
func edge(x: float, z: float) -> float: return _read(0, x, z)
func ground(x: float, z: float) -> float: return _read(1, x, z)

func _thorn(i: int, p: Vector2) -> Vector2:
	var a: Vector2 = THORNS[i][0]; var b: Vector2 = THORNS[i][1]; return a + (b - a) * clampf((p - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
func solid(x: float, z: float, _fly := false) -> bool:
	if edge(x, z) > 0.15: return true
	for i in 3:
		if _up[i] < 0.8 and _thorn(i, Vector2(x, z)).distance_to(Vector2(x, z)) < 0.6: return true
	return false
func sight(a: Vector3, b: Vector3) -> bool:
	var n := int(a.distance_to(b) / 0.5) + 1
	for i in n: var p := a.lerp(b, float(i) / n); if solid(p.x, p.z): return false
	return true

func collide(p: Vector3, rad: float) -> Vector3:
	for i in 3:
		if _up[i] >= 0.8: continue
		var q := _thorn(i, Vector2(p.x, p.z)); var o := Vector2(p.x, p.z) - q
		if o.length() < rad + 0.6: o = (o.normalized() if o.length() > 0.001 else Vector2(0, 1)) * (rad + 0.6); p.x = q.x + o.x; p.z = q.y + o.y
	for pass_i in 12:
		var over := edge(p.x, p.z) + rad
		if over <= 0.0: break
		var n := Vector2(edge(p.x + 0.3, p.z) - edge(p.x - 0.3, p.z), edge(p.x, p.z + 0.3) - edge(p.x, p.z - 0.3))
		if n.length() < 0.01: n = Vector2(p.x, p.z) - Vector2(460, 9)
		n = n.normalized() * minf(over + 0.01, 2.0); p.x -= n.x; p.z -= n.y
	return p

# ── 짓기 ─────────────────────────────────────
func _r(a: float, b: float) -> float: return w._rng.randf_range(a, b)
func _tag(from: int, x := 0.1, z := 999.0) -> void: for i in range(from, _k.uv.size()): _k.uv[i] = Vector2(x, z)
func _light(p: Vector3, c: String, e: float, r: float) -> OmniLight3D:
	var l := OmniLight3D.new(); l.position = p; l.light_color = Color(c); l.light_energy = e; l.omni_range = r; l.omni_attenuation = 1.1; l.light_specular = 0.0; add_child(l); _lights.append({"l": l, "e": e}); return l

func build(game: Game) -> void:
	g = game; w = g.world; _bark = w._shader("grove"); _leafy = w._leafy.duplicate(); _leafy.set_shader_parameter("open_up", true); _earth(); _hollow(Vector3(TREE.x, w.height(TREE.x, TREE.y), TREE.y)); _yard(); _hollow(Vector3(HOLE.x, 0, HOLE.y)); _roots(); _giants(); _woods(); _lamps(); _caps(); _grass()
	w._add(_k.commit(), _bark); var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.vertex_color_use_as_albedo = true; m.albedo_color = Color(1.5, 1.5, 1.5); w._add(_glow.commit(), m, false); w._add(_leaf.commit(), _leafy)
	var ball := SphereMesh.new(); ball.radius = 0.17; ball.height = 0.34; ball.radial_segments = 8; ball.rings = 4; var mm := StandardMaterial3D.new(); mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mm.albedo_color = Color(3.2, 2.4, 0.8); _mote = w._add(ball, mm, false); _mote.visible = false
	_mote_l = OmniLight3D.new(); _mote_l.light_color = Color("#ffd878"); _mote_l.omni_range = 9.0; _mote_l.light_specular = 0.0; add_child(_mote_l); _mote_l.visible = false
	for i in opened(): _up[i] = 1.0
	_chart(); _place()

func _earth() -> void:
	var v := PackedVector3Array(); var nn := PackedVector3Array(); var c := PackedColorArray(); var idx := PackedInt32Array(); v.resize(W * D); nn.resize(W * D); c.resize(W * D); var hh := W * D
	for j in D:
		for i in W:
			var k := j * W + i; v[k] = Vector3(OX + i * 0.5, _map[hh + k], OZ + j * 0.5); c[k] = Color(_map[hh * 2 + k], 0, 0)
			nn[k] = Vector3(_map[hh + j * W + maxi(i - 1, 0)] - _map[hh + j * W + mini(i + 1, W - 1)], 1.0, _map[hh + maxi(j - 1, 0) * W + i] - _map[hh + mini(j + 1, D - 1) * W + i]).normalized()
	for j in D - 1:
		for i in W - 1: var k := j * W + i; idx.append_array([k, k + 1, k + W, k + 1, k + W + 1, k + W])
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = nn; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); var mat := w._shader("grove"); mat.set_shader_parameter("ground", true); w._add(m, mat, false)

## 골이 진 굵은 줄기. 밑동은 퍼지고 뿌리가 땅으로 뻗는다
func _trunk(p: Vector3, r: float, h: float, hex := "#6b4a52", legs := 9) -> void:
	var from := _k.uv.size(); var rings := 9; var n := 20; var seed_a := _r(0, 6); var pts := []; var col := MeshKit.col(hex)
	for i in rings + 1:
		var t := float(i) / rings; var y := h * t * t; var base := r * (0.72 + 0.5 * exp(-y / (r * 0.55))) * (1.0 - t * 0.18); var row := PackedVector3Array()
		for j in n: var a := TAU * j / n; var q := base * (1.0 + 0.10 * sin(a * 5.0 + seed_a + y * 0.15) + 0.06 * sin(a * 9.0 + seed_a * 2.0)); row.append(p + Vector3(cos(a) * q + sin(y * 0.3 + seed_a) * 0.25 * t, y - 0.3, sin(a) * q))
		pts.append(row)
	for i in rings:
		for j in n: var b: int = (j + 1) % n; var mid := TAU * (j + 0.5) / n; _k.quad(pts[i][j], pts[i][b], pts[i + 1][b], pts[i + 1][j], Vector3(cos(mid), 0.1, sin(mid)), Color(col, 1.0) * (0.8 if j % 4 == 0 else 1.0))
	_tag(from, p.x, p.z); from = _k.uv.size()
	for i in legs:
		var a := TAU * (i + _r(-0.25, 0.25)) / legs
		if absf(angle_difference(a, PI / 2)) < 0.5: continue
		var o := p + Vector3(cos(a) * r * 0.9, r * 0.5, sin(a) * r * 0.9); var rr := r * _r(0.2, 0.28)
		for s in 4: var nx := p + Vector3(cos(a + s * 0.07) * r * (1.25 + s * 0.3), [0.28, 0.1, 0.0, -0.25][s] * r, sin(a + s * 0.07) * r * (1.25 + s * 0.3)); _k.tube(o, nx, rr * (1.0 - s * 0.2), rr * (0.8 - s * 0.2), col, 7, true); o = nx
	_tag(from, p.x, p.z)

## 속이 빈 거목: 남쪽에 드나드는 구멍이 있다
func _hollow(p: Vector3) -> void:
	_trunk(p, 3.1, 15.0, "#7a5650", 11); var from := _k.uv.size(); var z := p.z + 3.35; var wood := MeshKit.col("#8a6458")
	_k.at(Vector3(p.x, p.y + 1.5, z - 0.1), Vector3(2.1, 3.0, 0.9), "#08040a"); _k.at(Vector3(p.x, p.y + 3.05, z - 0.1), Vector3(1.4, 0.7, 0.88), "#08040a")
	for s: float in [-1.0, 1.0]:
		var o := Vector3(p.x + s * 1.75, p.y - 0.2, z + 0.5)
		for q: Array in [[1.35, 1.1, 0.35], [1.3, 2.2, 0.3], [0.95, 3.2, 0.2], [0.0, 3.85, 0.1]]: var nx := Vector3(p.x + s * q[0], p.y + q[1], z + q[2]); _k.tube(o, nx, 0.36, 0.32, wood, 8, true); o = nx
		o = Vector3(p.x + s * 2.6, p.y - 0.2, z + 0.2)
		for q: Array in [[2.0, 1.6, -0.1], [1.5, 3.4, -0.2], [0.5, 4.7, -0.5]]: var nx := Vector3(p.x + s * q[0], p.y + q[1], z + q[2]); _k.tube(o, nx, 0.3, 0.24, MeshKit.col("#6b4a52"), 7, true); o = nx
	_tag(from, p.x, p.z)
	for i in 9: var x := p.x + _r(-1.0, 1.0); var y := 3.6; var ln := _r(0.5, 1.5); _k.tube(Vector3(x, p.y + y, z + 0.5), Vector3(x + _r(-0.1, 0.1), p.y + y - ln, z + 0.5), 0.035, 0.02, MeshKit.col("#4f8a5a"), 5); _glow.at(Vector3(x, p.y + y - ln, z + 0.5), Vector3.ONE * 0.1, "#ffd878")
	for q: Array in [[0, 13.5, 0, 5.2], [-4.6, 11.8, 1, 3.4], [4.6, 12.0, 0.5, 3.6], [0.5, 12.0, -4.2, 3.6], [0, 11.4, 3.8, 3.0]]: w._clump(_leaf, p + Vector3(q[0], q[1], q[2]), Vector3(q[3], q[3] * 0.6, q[3]), int(q[3] * 34), MeshKit.col("#5c1034"), MeshKit.col("#f0604a"), 0.95)
	for s: float in [-1.0, 1.0]: _k.tube(p + Vector3(s * 1.6, 8.0, 0), p + Vector3(s * 4.6, 11.4, 0.8), 0.8, 0.35, MeshKit.col("#6b4a52"), 8)
	w.block(p.x, p.z, 3.3); w.block(p.x - 2.3, z - 0.1, 0.9); w.block(p.x + 2.3, z - 0.1, 0.9); w.block(p.x, z - 0.5, 0.7); _light(Vector3(p.x, p.y + 2.2, z + 1.0), "#ffc46a", 2.6, 7.0)

## 바깥 빈터: 버섯 고리와 선돌
func _yard() -> void:
	for q: Array in [[-50.5, 34.5, 0.8], [-41.5, 35, 0.7], [-51.5, 39.5, 0.55], [-40.8, 41, 0.6]]: _cap(Vector3(q[0], w.height(q[0], q[1]), q[1]), q[2], "#ff8a70" if q[2] > 0.65 else "#58e0d0", q[2] > 0.65); w.block(q[0], q[1], 0.35)
	for s: float in [-1.0, 1.0]:
		var x := GATE.x + s * 3.3; var y := w.height(x, 39.5); var k := MeshKit.new(); k.rock(Transform3D(Basis.from_euler(Vector3(0, s * 0.3, s * 0.06)).scaled_local(Vector3(0.6, 1.3, 0.45)), Vector3(x, y + 0.9, 39.5)), "#8c939c", "#7c9a5a", w._rng); w._add(k.commit(), w._solid); w.block(x, 39.5, 0.6)
		for b: Array in [[0, 0, 0.06, 0.7], [-0.15, -0.2, 0.06, 0.3], [0.15, -0.2, 0.06, 0.3]]: _glow.at(Vector3(x + b[0], y + 1.1 + b[1], 40.02), Vector3(b[2], b[3], 0.06), "#ffb060")

## 길가를 따라 꿈틀거리며 기어가는 굵은 뿌리
func _roots() -> void:
	for n in 120:
		var x := _r(418, 502); var z := _r(-54, 42); var lv := _r(0.7, 2.0)
		if absf(edge(x, z) - lv) > 1.2: continue
		var turn := 1.0 if randf() < 0.5 else -1.0; var r := _r(0.18, 0.42); var steps := int(_r(7, 13)); var o := Vector3.INF; var tone := MeshKit.col(["#6b4a52", "#7a5650", "#58404e"][n % 3])
		for s in steps:
			var e := edge(x, z); var d := Vector2(edge(x + 0.4, z) - edge(x - 0.4, z), edge(x, z + 0.4) - edge(x, z - 0.4)).normalized(); var t := Vector2(-d.y, d.x) * turn; var q := Vector2(x, z) + t * 0.85 - d * clampf(e - lv, -0.6, 0.6); x = q.x; z = q.y
			var f := float(s) / steps; var p := Vector3(x, ground(x, z) + sin(f * PI) * (0.25 + 0.55 * absf(sin(s * 1.1 + n))) - 0.1, z); var rr := r * (0.35 + 0.65 * sin(f * PI))
			if o != Vector3.INF and (p - o).length() > 0.2: _k.tube(o, p, rr, r * (0.35 + 0.65 * sin((f + 1.0 / steps) * PI)), tone, 7, true)
			o = p

func _giants() -> void:
	for q: Array in [[444, 23, 1.7], [472, 21, 1.9], [449, 2, 1.8], [470, -3, 2.0], [425, 12, 1.8], [442, 4, 1.6], [481, 1, 1.7], [498, 5, 1.9], [483, 15, 1.5], [448, -14, 1.7], [427, -12, 1.9], [466, -16, 1.5], [442, -24, 2.0], [478, -24, 2.0], [450, -50, 2.1], [470, -50, 2.2], [484, -12, 1.8], [465, 31, 1.8], [441, 32, 1.7]]:
		var p := Vector3(q[0], 0, q[1])
		for i in 40:
			if edge(p.x, p.z) > q[2] * 1.15: break
			var n := Vector2(edge(p.x + 0.4, p.z) - edge(p.x - 0.4, p.z), edge(p.x, p.z + 0.4) - edge(p.x, p.z - 0.4)).normalized(); p.x += n.x * 0.4; p.z += n.y * 0.4
		p.y = ground(p.x, p.z) - 0.4; _trunk(p, q[2], 16.0, ["#58404e", "#634852", "#4c3a4c"][int(q[0]) % 3], 7); w.block(p.x, p.z, 0.1)

func _woods() -> void:
	var kinds := [3, 6, 7, 1]; var lists: Array[Array] = []; var spots: Array[Vector2] = []
	for i in 4: var e: Array[Transform3D] = []; lists.append(e)
	for i in 2600:
		var x := _r(413, 507); var z := _r(-63, 47); var e := edge(x, z)
		if e < 2.3 or e > 15.0: continue
		if spots.any(func(s: Vector2) -> bool: return s.distance_squared_to(Vector2(x, z)) < 9.5): continue
		spots.append(Vector2(x, z)); var t := w._rng.randf(); lists[0 if t < 0.36 else 1 if t < 0.68 else 2 if t < 0.88 else 3].append(Transform3D(Basis(Vector3.UP, _r(0, TAU)).scaled(Vector3.ONE * _r(1.1, 1.9)), Vector3(x, ground(x, z) - 0.1, z)))
	for i in 4: var m := w._tree(kinds[i]); w._scatter(m[0], _bark, lists[i]); w._scatter(m[1], _leafy, lists[i])

## 빛나는 버섯. lit이면 등불도 단다
func _cap(p: Vector3, s: float, tone: String, lit := false) -> void:
	var tip := p + Vector3(_r(-0.12, 0.12), 1.15, _r(-0.12, 0.12)) * s; _k.tube(p - Vector3(0, 0.2, 0), tip, 0.13 * s, 0.09 * s, MeshKit.col("#c8b8d8"), 7); var c := MeshKit.col(tone)
	for i in 4: var a: Array = [[0.55, -0.1], [0.5, 0.06], [0.34, 0.24], [0.12, 0.34], [0.0, 0.36]][i]; var b: Array = [[0.5, 0.06], [0.34, 0.24], [0.12, 0.34], [0.0, 0.36]][i]; _glow.tube(tip + Vector3(0, a[1], 0) * s, tip + Vector3(0, b[1], 0) * s, a[0] * s, b[0] * s, c * [0.45, 0.6, 0.75, 0.9][i], 9, i == 0)
	if lit: _light(tip + Vector3(0, 0.3, 0.3), tone, 1.9, 6.5)
func _caps() -> void:
	var lit := 0
	for n in 420:
		var x := _r(420, 500); var z := _r(-52, 42); var e := edge(x, z)
		if e < 0.25 or e > 1.7: continue
		var tone: String = ["#48d8d0", "#58b8ff", "#ff7ab8"][n % 3]; var big := n % 4 == 0 and lit < 20; lit += int(big)
		for i in (3 if big else 2): var a := _r(0, TAU); var d := 0.0 if i == 0 else _r(0.35, 0.7); var q := Vector2(x + cos(a) * d, z + sin(a) * d); _cap(Vector3(q.x, ground(q.x, q.y), q.y), (_r(0.6, 1.0) if big else _r(0.22, 0.42)) * (1.0 if i == 0 else 0.55), tone, big and i == 0)
	for i in 14: var a := TAU * (i + 0.5) / 14; var q := ARENA + Vector2(cos(a), sin(a)) * 13.6; _cap(Vector3(q.x, ground(q.x, q.y), q.y), 0.9 if i % 2 else 0.6, "#ffb060" if i % 2 else "#ff7ab8", i % 3 == 0)
	for q: Vector2 in DEW: _cap(Vector3(q.x - 1.9, 0, q.y - 1.6), 1.5, "#fff0a0", true); _cap(Vector3(q.x - 1.2, 0, q.y - 1.9), 0.7, "#fff0a0"); w.block(q.x - 1.9, q.y - 1.6, 0.35)

## 빛 씨앗 꽃, 꽃등 셋, 가시덤불, 상자
func _lamps() -> void:
	for i in 10: var a := TAU * i / 10; var d := Vector3(cos(a), 0, sin(a)); var o := Vector3(POD.x, 0.25, POD.y); _glow.tube(o + d * 0.2, o + d * 0.75 + Vector3(0, 0.35, 0), 0.16, 0.24, MeshKit.col("#ff9ac0", 0.5), 6); _glow.tube(o + d * 0.75 + Vector3(0, 0.35, 0), o + d * 1.15 + Vector3(0, 0.2 + (i % 2) * 0.25, 0), 0.24, 0.02, MeshKit.col("#ffc4d8", 0.6), 6)
	for i in 7: var a := i * 2.4; _glow.at(Vector3(POD.x + cos(a) * 0.05 * i, 0.6 + (i % 3) * 0.14, POD.y + sin(a) * 0.05 * i), Vector3.ONE * 0.2, "#fff0a0", Vector3(a, a, 0))
	for i in 8: var a := TAU * i / 8 + 0.3; _k.tube(Vector3(POD.x + cos(a) * 0.3, 0.2, POD.y + sin(a) * 0.3), Vector3(POD.x + cos(a) * 1.7, 0.03, POD.y + sin(a) * 1.7), 0.14, 0.05, MeshKit.col("#3f7a58"), 6, true)
	w.block(POD.x, POD.y, 0.75); _light(Vector3(POD.x, 2.0, POD.y), "#ffd878", 3.0, 10.0)
	for i in 3:
		var l: Vector2 = LAMPS[i]; var from := _k.uv.size(); var o := Vector3(l.x, -0.1, l.y); var stem := MeshKit.col("#4a8a60"); var side := 1.0 if i != 1 else -1.0
		for q: Array in [[0.0, 0.9], [0.1, 1.9], [0.45, 2.8], [1.0, 3.2], [1.5, 2.95]]: var nx := Vector3(l.x + side * q[0], q[1], l.y); _k.tube(o, nx, 0.13, 0.11, stem, 7, true); o = nx
		for s in 6: var a := TAU * s / 6; _k.tube(Vector3(l.x, 0.1, l.y), Vector3(l.x + cos(a) * 1.0, 0.3, l.y + sin(a) * 1.0), 0.18, 0.02, stem, 5)
		_tag(from, l.x, l.y); var k := MeshKit.new(); var c := Vector3(l.x + side * 1.5, 2.9, l.y)
		for q: Array in [[0.06, 0.3, 0.0, 0.2], [0.3, 0.42, 0.2, 0.6], [0.42, 0.62, 0.6, 0.95]]: k.tube(c - Vector3(0, q[2], 0), c - Vector3(0, q[3], 0), q[0], q[1], MeshKit.col("#ffffff", 1.0 - q[2] * 0.35), 8)
		k.at(c - Vector3(0, 0.95, 0), Vector3.ONE * 0.26, "#ffffff", Vector3(0.6, 0.6, 0)); var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.vertex_color_use_as_albedo = true; m.cull_mode = BaseMaterial3D.CULL_DISABLED; w._add(k.commit(), m, false); _blooms.append(m); _bloom_l.append(_light(c - Vector3(0, 1.1, -0.4), "#ffc860", 1.0, 11.0)); w.block(l.x, l.y, 0.4)
		var b := MeshKit.new(); var p: Vector2 = THORNS[i][0]; var e: Vector2 = THORNS[i][1]; var dir := (e - p).normalized(); var nor := Vector2(-dir.y, dir.x)
		for s in 16:
			var u := Vector3.INF; var ph := _r(0, 6); var tone := MeshKit.col(["#5a3050", "#442640", "#6c3a50"][s % 3]); var rr := _r(0.1, 0.2)
			for t in 9:
				var f := t / 8.0; var q := p.lerp(e, clampf(f + (s % 5 - 2) * 0.06, 0, 1)) + nor * sin(f * 7.0 + ph) * 0.45; var v := Vector3(q.x, -0.2 + absf(sin(f * (3.0 + s % 3) + ph)) * (1.1 + 1.3 * (s % 4) / 3.0), q.y)
				if u != Vector3.INF: b.tube(u, v, rr, rr * 0.9, tone, 6, true); var h := (u + v) / 2; var a := _r(0, TAU); b.tube(h, h + Vector3(cos(a) * 0.35, _r(0.05, 0.35), sin(a) * 0.35), 0.06, 0.0, MeshKit.col("#d88a98"), 4)
				u = v
		_gates.append(w._add(b.commit(), w._solid))
	for c: Vector2 in CHESTS:
		_k.at(Vector3(c.x, 0.27, c.y), Vector3(0.95, 0.54, 0.62), "#7a4c2e"); var lid := MeshKit.new(); lid.at(Vector3(0, 0.12, 0.31), Vector3(0.99, 0.26, 0.66), "#8f5c36"); lid.at(Vector3(0, 0.05, 0.66), Vector3(0.2, 0.24, 0.06), "#f0c050")
		for x: float in [-0.36, 0.36]: lid.at(Vector3(x, 0.12, 0.31), Vector3(0.1, 0.29, 0.7), "#d0a040")
		var n := w._add(lid.commit(), w._solid); n.position = Vector3(c.x, 0.54, c.y - 0.31); _lids.append(n); w.block(c.x, c.y, 0.5)

func _grass() -> void:
	var b := {}; var g0 := MeshKit.col("#1c5450"); var g1 := MeshKit.col("#4a9468"); var g2 := MeshKit.col("#54488c"); var x := 414.0
	while x < 506.0:
		var z := -58.0
		while z < 46.0:
			z += 0.36; var px := x + _r(0, 0.36); var pz := z + _r(0, 0.36); var e := edge(px, pz)
			if e > 5.0 or _read(2, px, pz) > 0.42: continue
			if e < 0.0 and w._rng.randf() < 0.3: continue
			var t := w._rng.randf(); var cell := w._rng.randi() % 3
			if t > 0.955: cell = [4, 4, 5, 6][w._rng.randi() % 4]
			var n := sin(px * 0.31) * cos(pz * 0.27) * 0.5 + 0.5; var c := g0.lerp(g1, clampf(n + _r(-0.25, 0.25), 0, 1)).lerp(g2, smoothstep(0.55, 0.9, sin(px * 0.17 + 2.0) * sin(pz * 0.21)) * 0.8)
			var a := _r(0, TAU); var s := _r(0.6, 1.05); var key := Vector2i(floori(px / 16.0), floori(pz / 16.0))
			if not b.has(key): b[key] = []
			(b[key] as Array).append(PackedFloat32Array([cos(a) * s, 0.0, sin(a) * s, px, 0.0, s, 0.0, ground(px, pz) - 0.03, -sin(a) * s, 0.0, cos(a) * s, pz, c.r, c.g, c.b, w._rng.randf(), cell, 0.0, 0.0, 0.0]))
		x += 0.36
	w.sow(b)

func _place() -> void:
	for i in 3:
		_gates[i].position.y = -3.2 * smoothstep(0.0, 1.0, _up[i]); _gates[i].visible = _up[i] < 1.0; _lids[i].rotation.x = move_toward(_lids[i].rotation.x, -1.9 if i + 3 in chests else 0.0, 0.12)
		var on: float = _up[i]; _blooms[i].albedo_color = Color(0.32, 0.2, 0.42).lerp(Color(2.4, 1.7, 0.7), on)

# ── 쓰기 ─────────────────────────────────────
func near() -> Dictionary:
	var p := Vector2(g.pos.x, g.pos.z)
	if not inside(): return {"label": "천년 뿌리숲으로 들어가기" if g.step >= 14 else "속이 빈 거목", "place": self, "do": "in"} if p.distance_to(DOOR + Vector2(0, 0.9)) < 2.0 else {}
	if p.distance_to(EXIT) < 1.7: return {"label": "밖으로 나가기", "place": self, "do": "out"}
	if p.distance_to(POD) < 2.5 and opened() < 3 and g.step == 15: return {"label": "빛 씨앗 받기", "place": self, "do": "pod"}
	for i in 3:
		if p.distance_to(LAMPS[i]) < 2.5 and i >= opened() and g.step == 15: return {"label": "꽃등에 빛 씨앗 심기" if seed > 0.0 else "꺼진 꽃등", "place": self, "do": "lamp", "i": i}
	for i in 3:
		if p.distance_to(CHESTS[i]) < 1.7 and not i + 3 in chests: return {"label": "상자 열기", "place": self, "do": "chest", "i": i}
	return {}

func use(t: Dictionary) -> void:
	match t.do:
		"in":
			if g.step < 14: g.say("속이 빈 거목", ["어른 열 명이 팔을 벌려도 못 안을 만큼 굵은 나무다. 속이 비어 있다.", "안쪽에서 따뜻한 바람이 새어 나오지만, 잔뿌리가 길을 막고 있다."]); return
			g.warp(START, 0.0); g.sfx.play("step_grass"); g.sfx.play("boom", 0.3)
			if g.step == 14: g.advance()
		"out": g.warp(door, 0.0)
		"pod": seed = SEED; g.sfx.play("read"); g.sfx.play("pick"); g.fx.burst(Vector3(POD.x, 1.0, POD.y), 36, "#ffe08a", {"glow": 2.2, "up": 4.0}); g.hud.toast("빛 씨앗이 꺼지기 전에 꽃등으로!")
		"lamp":
			if seed <= 0.0: g.hud.toast("빛 씨앗이 필요하다. 숲 가운데의 꽃에서 받자"); return
			if t.i != opened(): return
			seed = 0.0; g.count += 1; var l: Vector2 = LAMPS[t.i]; g.sfx.play("level"); g.sfx.play("boom", 0.5); g._shake = 0.3; g.fx.burst(Vector3(l.x, 2.2, l.y + 0.4), 60, "#ffe08a", {"glow": 2.4, "up": 3.0, "spd": 5.0}); g.hud.toast(["동쪽 길의 가시덤불이 걷힌다", "북쪽 길의 가시덤불이 걷힌다", "가장 깊은 곳으로 가는 길이 열렸다"][t.i]); g._check(); g.save()
		"chest":
			chests.append(t.i + 3); g.sfx.play("read"); g.sfx.play("coin"); var c: Vector2 = CHESTS[t.i]; g.fx.burst(Vector3(c.x, 0.8, c.y), 36, "#ffe08a", {"glow": 2.0, "up": 4.0}); g.cheer.burst("chest", Vector3(c.x, g.world.floor_y(c.x, c.y) + 0.3, c.y))
			if t.i == 1: g.gear.gain("c6")
			else: var n: int = [120, 0, 150][t.i]; g.gold += n; g.potions += 2; g.hud.toast("금화 %d닢과 물약 2병을 얻었습니다" % n)
			g.save()

## 맞으면 빛이 흔들린다
func jolt() -> void:
	if seed > 0.0: seed = maxf(0.01, seed - 1.0); g.fx.burst(g.hero.position + Vector3.UP * 2.1, 10, "#ffe08a", {"glow": 2.0})

func tick(dt: float) -> void:
	_t += dt; var n := opened()
	for i in 3: _up[i] = move_toward(_up[i], 1.0 if i < n else 0.0, dt * 0.7)
	_place()
	for q in _lights: q.l.visible = q.l.position.distance_to(g.hero.position) < 30.0; q.l.light_energy = q.e * (0.92 + sin(_t * 2.0 + q.l.position.x) * 0.08)
	for i in 3: _bloom_l[i].light_energy = 0.3 + 4.2 * _up[i]
	if not inside() or g.dead > 0.0: seed = 0.0
	if seed > 0.0 and g.talk_lines.is_empty():
		seed -= dt
		for q: Vector2 in DEW:
			if Vector2(g.pos.x, g.pos.z).distance_to(q) < 3.2 and seed < SEED - 0.6: seed = SEED; g.sfx.play("read"); g.fx.burst(g.hero.position + Vector3.UP * 1.6, 26, "#fff0a0", {"glow": 2.2, "up": 3.0})
		if seed <= 0.0: seed = 0.0; g.hud.toast("빛 씨앗이 꺼졌다. 꽃에서 다시 받자"); g.fx.burst(g.hero.position + Vector3.UP * 2.1, 14, "#a090b0", {"up": 1.0})
	_mote.visible = seed > 0.0; _mote_l.visible = seed > 0.0
	if seed > 0.0:
		var f := seed / SEED; _mote.position = g.hero.position + Vector3(sin(_t * 2.6) * 0.35, 2.25 + sin(_t * 4.0) * 0.1, cos(_t * 2.6) * 0.2); _mote.scale = Vector3.ONE * (0.5 + f * 0.8) * (1.0 if f > 0.3 or fmod(_t, 0.24) < 0.14 else 0.6); _mote_l.position = _mote.position; _mote_l.light_energy = 0.8 + f * 3.0
		if randf() < dt * 24.0: g.fx.burst(_mote.position, 1, "#ffe08a", {"spd": 0.4, "up": 0.2, "g": 1.0, "size": 0.07, "glow": 2.0, "life": 0.7})
	if inside():
		if randf() < dt * 12.0: g.fx.burst(Vector3(g.pos.x + randf_range(-13, 13), randf_range(0.4, 3.0), g.pos.z + randf_range(-15, 6)), 1, ["#ffd878", "#8ff0e0", "#ff9ac8"][randi() % 3], {"spd": 0.3, "up": 0.3, "g": -0.05, "size": 0.05, "life": 4.0, "glow": 2.4})
		if n < 3 and g.step == 15 and randf() < dt * 10.0: g.fx.burst(Vector3(POD.x + randf_range(-0.6, 0.6), 0.9, POD.y + randf_range(-0.6, 0.6)), 1, "#ffe08a", {"spd": 0.2, "up": 1.6, "g": -0.3, "size": 0.08, "life": 1.6, "glow": 2.4})

func _chart() -> void:
	plan_rect = Rect2(410, -66, 100, 116); var im := Image.create(W, D, false, Image.FORMAT_RGB8)
	for j in D:
		for i in W: var k := j * W + i; im.set_pixel(i, j, Color(0.09, 0.07, 0.15) if _map[k] > 0.0 else Color(0.62, 0.46, 0.46) if _map[W * D * 2 + k] > 0.45 else Color(0.2, 0.42, 0.38))
	plan_tex = ImageTexture.create_from_image(im)

func sounds(_fire: float) -> Dictionary: return {"wind": 0.22, "crickets": 0.5}
## 늘 해질녘인 숲
func sky(env: Environment, sun: DirectionalLight3D) -> void:
	var fog := Color("#4a2c5c"); env.fog_light_color = fog; env.background_color = fog; env.fog_depth_begin = 24.0; env.fog_depth_end = 66.0; env.fog_density = 0.9; env.ambient_light_color = Color("#8c84d8"); env.ambient_light_energy = 0.86; env.adjustment_saturation = 1.08
	sun.light_color = Color("#ff9c70"); sun.light_energy = 1.7; sun.shadow_opacity = 0.9; sun.look_at_from_position(Vector3(460, 0, 0) + Vector3(-30, 27, 9), Vector3(460, 0, 0))
