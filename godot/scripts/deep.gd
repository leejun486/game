class_name Deep
extends Place
## 옛 물길 골짜기의 돌문과 그 아래의 고대 수로. 수문 바퀴 셋을 차례로 돌리면 물에 잠긴 돌다리가 떠오른다.
## 던전은 바깥 지도에서 멀리 떨어진 x 260~340에 짓는다. 한 칸은 1m

const GATE := Vector2(40, -37); const DOOR := Vector2(40, -40.2) # 골짜기 마당, 돌문
const POOL := Vector2(48.5, -37.5)
const OX := 260; const OZ := -50; const W := 80; const D := 92; const H := 4.6
const START := Vector2(300, 29.5); const EXIT := Vector2(300, 33.4); const ARENA := Vector2(300, -30)
const VALVES := [Vector2(270, 6.6), Vector2(330, -6.0), Vector2(270, -17.4)]
const CHESTS := [Vector2(332.4, 7.6), Vector2(274.5, -18.8), Vector2(269, 17.4)]
const SPAWNS := {
	"slime": [Vector2(296, 11), Vector2(305, 13), Vector2(276, 14), Vector2(272, 10), Vector2(279, 8), Vector2(306, 1), Vector2(300, -36)],
	"bat": [Vector2(311, 11), Vector2(290, 1), Vector2(324, 4), Vector2(277, -3), Vector2(273, -9)],
	"frog": [Vector2(323, -5), Vector2(331, 1), Vector2(325, 8), Vector2(280, -12), Vector2(310, 13)],
	"golem": [Vector2(328, -2.5), Vector2(274, -14), Vector2(279, -6)],
}
# x, z, 너비, 깊이
const FLOOR := [[294, 22, 12, 12], [298, 16, 4, 6], [284, -2, 32, 18], [280, 10, 4, 4], [266, 4, 14, 16], [316, 0, 4, 3], [320, -8, 14, 18], [266, -20, 14, 21], [280, -2, 4, 3], [296, -10, 8, 8], [297, -18, 6, 8]]
const WATER := [[284, 4, 32, 4], [280, -2, 4, 3], [296, -10, 8, 6], [325, 0, 5, 5], [284, -2, 2, 6], [314, 5, 2, 3], [266, 11, 3, 5], [271, -4, 4, 4]]
const BRIDGE := [[298, 4, 4, 4], [280, -1, 6, 2], [298, -10, 4, 6]]

var w: World
var cells := PackedByteArray() # 0 막힘, 1 바닥, 2 물, 3~5 떠오르는 다리
var _up := [0.0, 0.0, 0.0]; var _decks: Array[Node3D] = []; var _wheels: Array[Node3D] = []; var _runes: Array[StandardMaterial3D] = []; var _lids: Array[Node3D] = []; var _shafts: Array[Node3D] = []
var _water: MeshInstance3D; var _lights: Array[Dictionary] = []; var _falls: Array[Vector3] = []; var _t := 0.0
var _cave: ShaderMaterial; var _k := MeshKit.new(); var _glow := MeshKit.new()

static func under(x: float) -> bool: return x > 200.0
func opened() -> int: return 3 if g.step > 10 else g.count if g.step == 10 else 0

func at(x: int, z: int) -> int:
	x -= OX; z -= OZ
	return cells[z * W + x] if x >= 0 and z >= 0 and x < W and z < D else 0
func solid(x: float, z: float, fly := false) -> bool:
	var c := at(floori(x), floori(z))
	return c == 0 or not fly and (c == 2 or c > 2 and _up[c - 3] < 0.8)
## 두 자리 사이를 벽이 가리는지
func sight(a: Vector3, b: Vector3) -> bool:
	var n := int(a.distance_to(b) / 0.5) + 1
	for i in n: var p := a.lerp(b, float(i) / n); if at(floori(p.x), floori(p.z)) == 0: return false
	return true

func collide(p: Vector3, rad: float, fly := false) -> Vector3:
	for pass_i in 2:
		for i in range(floori(p.x - rad), floori(p.x + rad) + 1):
			for j in range(floori(p.z - rad), floori(p.z + rad) + 1):
				if not solid(i + 0.5, j + 0.5, fly): continue
				var q := Vector2(clampf(p.x, i, i + 1), clampf(p.z, j, j + 1)); var o := Vector2(p.x, p.z) - q
				if o.length() > 0.0001:
					if o.length() < rad: o = o.normalized() * rad; p.x = q.x + o.x; p.z = q.y + o.y
				elif solid(i - 0.5, j + 0.5, fly) and solid(i + 1.5, j + 0.5, fly) and solid(i + 0.5, j - 0.5, fly) and solid(i + 0.5, j + 1.5, fly): return _nearest(p, fly)
				else: # 벽 속: 가장 가까운 면으로 나온다
					var side := [[p.x - i, Vector2(-1, 0)], [i + 1 - p.x, Vector2(1, 0)], [p.z - j, Vector2(0, -1)], [j + 1 - p.z, Vector2(0, 1)]]; side.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
					for s: Array in side:
						if not solid(i + 0.5 + s[1].x, j + 0.5 + s[1].y, fly): p.x += s[1].x * (s[0] + rad); p.z += s[1].y * (s[0] + rad); break
	return p

## 깊은 물이나 벽 한가운데에 떨어졌을 때 가장 가까운 빈 칸
func _nearest(p: Vector3, fly: bool) -> Vector3:
	var best := 1e9; var out := Vector3(START.x, 0, START.y)
	for i in range(floori(p.x) - 12, floori(p.x) + 13):
		for j in range(floori(p.z) - 12, floori(p.z) + 13):
			var c := Vector3(i + 0.5, 0, j + 0.5); var d := Vector2(c.x - p.x, c.z - p.z).length()
			if d < best and not solid(c.x, c.z, fly): best = d; out = c
	return out

# ── 짓기 ─────────────────────────────────────
func plan() -> void:
	start = START; out = EXIT; door = DOOR + Vector2(0, 1.5); label = "땅속"; song = "deep"
	cells.resize(W * D); cells.fill(0)
	for r: Array in FLOOR: _fill(r, 1)
	for z in D:
		for x in W:
			var d := Vector2(x + OX + 0.5, z + OZ + 0.5).distance_to(ARENA)
			if d < 15.0: cells[z * W + x] = 1 if d < 11.6 or (absf(x + OX + 0.5 - ARENA.x) < 3.0 and z + OZ > ARENA.y) else 2
	for r: Array in WATER: _fill(r, 2)
	for i in 3: _fill(BRIDGE[i], 3 + i)
func _fill(r: Array, v: int) -> void:
	for z in range(r[1], r[1] + r[3]):
		for x in range(r[0], r[0] + r[2]): cells[(z - OZ) * W + x - OX] = v

func build(game: Game) -> void:
	g = game; w = g.world; _cave = w._shader("cave"); _gate(); _shell(); _deco(); _works()
	w._add(_k.commit(), _cave); var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.vertex_color_use_as_albedo = true; m.albedo_color = Color(1.5, 1.5, 1.5); w._add(_glow.commit(), m, false)
	for i in opened(): _up[i] = 1.0
	plan_rect = Rect2(OX, OZ, W, D); plan_tex = chart(); _place()

func _r(a: float, b: float) -> float: return w._rng.randf_range(a, b)
func _stone() -> String: return World.STONE[w._rng.randi() % 5]

## 방금 쌓은 덩어리에 중심을 적어 셰이더가 한꺼번에 자르게 한다. 낮은 물건은 z 999로 적어 자르지 않는다
func _tag(from: int, x := 300.0, z := 999.0) -> void:
	for i in range(from, _k.uv.size()): _k.uv[i] = Vector2(x - 300.0 + 0.001, z)

func _light(p: Vector3, c: String, e: float, r: float, flick := false) -> void:
	var l := OmniLight3D.new(); l.position = p; l.light_color = Color(c); l.light_energy = e; l.omni_range = r; l.omni_attenuation = 1.1; l.light_specular = 0.02; add_child(l); _lights.append({"l": l, "e": e, "f": flick})

func _fall(p: Vector3, wide: float, drop: float, yaw := 0.0, cave := true) -> void:
	var k := MeshKit.new(); var hw := wide / 2; var v := [Vector3(-hw, 0, 0), Vector3(hw, 0, 0), Vector3(hw, -drop, 0.35), Vector3(-hw, -drop, 0.35)]; var t := [Vector2(0, 0), Vector2(wide, 0), Vector2(wide, drop), Vector2(0, drop)]
	for i: int in [0, 1, 2, 0, 2, 3]: k.v.append(v[i]); k.n.append(Vector3.BACK); k.c.append(Color.WHITE); k.uv.append(t[i])
	var m := w._shader("waterfall"); m.set_shader_parameter("width", wide); m.set_shader_parameter("cave", cave); m.set_shader_parameter("bright", 1.6 if cave else 0.8); var n := w._add(k.commit(), m, false); n.position = p; n.rotation.y = yaw; _falls.append(p + Vector3(sin(yaw) * 0.4, -drop, cos(yaw) * 0.4))

func _shell() -> void:
	var base := MeshKit.col("#6f8188", 0.8); var pale := MeshKit.col("#8a9a98", 0.8); var wall := PackedByteArray(); wall.resize(W * D); var surf := MeshKit.new(); var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for z in D:
		for x in W:
			if cells[z * W + x]: continue
			for j in range(maxi(0, z - 2), mini(D, z + 3)):
				for i in range(maxi(0, x - 2), mini(W, x + 3)):
					if cells[j * W + i]: wall[z * W + x] = 1
	for z in D:
		for x in W:
			var c := cells[z * W + x]; var o := Vector3(x + OX, 0, z + OZ)
			if c == 0 and wall[z * W + x] == 0: continue
			var top := H if c == 0 else 0.0 if c == 1 else -1.6
			_k.quad(o + Vector3(0, top, 0), o + Vector3(1, top, 0), o + Vector3(1, top, 1), o + Vector3(0, top, 1), Vector3.UP, pale if c == 1 else base)
			if c > 1: surf.quad(o, o + Vector3(1, 0, 0), o + Vector3(1, 0, 1), o + Vector3(0, 0, 1), Vector3.UP, Color.WHITE)
			for d: Vector2i in dirs:
				var i := x + d.x; var j := z + d.y; var n := cells[j * W + i] if i >= 0 and j >= 0 and i < W and j < D else 0; var nw := n == 0 and i >= 0 and j >= 0 and i < W and j < D and wall[j * W + i] == 1
				var low := 0.0 if n == 1 or n == 0 else -1.6
				if nw or top <= low: continue
				var out := Vector3(d.x, 0, d.y); var mid := o + Vector3(0.5, 0, 0.5) + out * 0.5; var s := Vector3(d.y, 0, d.x).abs() * 0.5
				_k.quad(mid - s + Vector3.UP * low, mid + s + Vector3.UP * low, mid + s + Vector3.UP * top, mid - s + Vector3.UP * top, out, base)
				if c == 1 and n > 1: _k.at(mid - out * 0.16 + Vector3.UP * 0.06, Vector3(0.32 if d.x else 0.98, _r(0.16, 0.22), 0.32 if d.y else 0.98), "#a3aca4", Vector3(0, _r(-0.03, 0.03), 0), 0.75) # 물가 턱돌
				if c == 0 and n:
					var along := x + OX if d.x == 0 else z + OZ
					_k.at(mid + Vector3.UP * 0.18, Vector3(0.36 if d.x else 1.0, 0.36, 0.36 if d.y else 1.0), "#808d8e", Vector3.ZERO, 0.7); _k.at(mid + Vector3.UP * 4.15, Vector3(0.44 if d.x else 1.0, 0.3, 0.44 if d.y else 1.0), "#97a29c", Vector3.ZERO, 0.75)
					if posmod(along, 4) == 0: # 벽기둥과 머릿돌
						_k.at(mid + Vector3.UP * 2.1, Vector3(0.5 if d.x else 0.72, 4.2, 0.5 if d.y else 0.72), "#8f9c9a", Vector3.ZERO, 0.75); _k.at(mid + Vector3.UP * 3.75, Vector3(0.8 if d.x else 0.95, 0.35, 0.8 if d.y else 0.95), "#a6b0a8", Vector3.ZERO, 0.8)
	_water = w._add(surf.commit(), w._shader("water"), false); _water.position.y = -0.28

## 돌기둥: 밑동, 몸, 머리. 부러진 것은 키가 낮다
func _pillar(x: float, z: float, h := 4.2, r := 0.5) -> void:
	var n := _k.uv.size(); var c := MeshKit.col("#9aa59e", 0.72); _k.at(Vector3(x, 0.2, z), Vector3(r * 2.7, 0.4, r * 2.7), "#828f8f", Vector3.ZERO, 0.7); _k.tube(Vector3(x, 0.35, z), Vector3(x, h, z), r, r * 0.88, c, 10, true)
	if h > 4.0: _k.at(Vector3(x, h + 0.15, z), Vector3(r * 2.5, 0.36, r * 2.5), "#a6b0a8", Vector3.ZERO, 0.75)
	else:
		for i in 4: var a := _r(0, TAU); var d := _r(0.9, 1.5); _k.at(Vector3(x + cos(a) * d, 0.14, z + sin(a) * d), Vector3(_r(0.25, 0.5), _r(0.2, 0.35), _r(0.25, 0.5)), _stone(), Vector3(_r(-0.4, 0.4), a, 0), 0.6)
	_tag(n, x, z); w.block(x, z, r + 0.12)

func _crystal(x: float, z: float, s := 1.0, tone := "#58e0ff") -> void:
	for i in 6:
		var a := i * 1.3 + _r(0, 0.6); var d := 0.0 if i == 0 else _r(0.15, 0.4) * s; var h := (1.25 if i == 0 else _r(0.4, 0.85)) * s; var p := Vector3(x + cos(a) * d, -0.05, z + sin(a) * d); var q := p + Vector3(cos(a) * d * 0.9, h, sin(a) * d * 0.9); var mid := p.lerp(q, 0.72); var r := 0.13 * s if i == 0 else 0.085 * s
		for f in 2: _glow.tube(p if f == 0 else mid, mid if f == 0 else q, r * (0.8 if f == 0 else 1.1), r * 1.1 if f == 0 else 0.01, MeshKit.col(tone, _r(0.5, 0.95)), 5)
	_light(Vector3(x, 1.2 * s, z), tone, 2.4 * s, 7.5)

func _brazier(x: float, z: float) -> void:
	var n := _k.uv.size(); _k.at(Vector3(x, 0.45, z), Vector3(0.5, 0.9, 0.5), "#7f8b8e", Vector3.ZERO, 0.6); _k.tube(Vector3(x, 0.9, z), Vector3(x, 1.15, z), 0.24, 0.46, MeshKit.col("#3a3c46"), 9, true); _tag(n); w.fires.append(Vector3(x, 1.2, z)); w.block(x, z, 0.42); _light(Vector3(x, 1.9, z), "#ff9c4c", 3.4, 10.0, true)

## 벽에서 물이 쏟아지는 아치 구멍
func _spout(x: float, z: float, wide: float, yaw := 0.0) -> void:
	var n := _k.uv.size(); var b := Transform3D(Basis(Vector3.UP, yaw), Vector3(x, 0, z)); _k.box(b * Transform3D(Basis(), Vector3(0, 2.7, 0.03)), Vector3(wide, 1.3, 0.1), Color(0.004, 0.008, 0.012))
	for i in 7: var a := PI * i / 6.0; _k.box(b * Transform3D(Basis.from_euler(Vector3(0, 0, a)), Vector3(cos(a) * (wide / 2 + 0.16), 3.2 + sin(a) * 0.62, 0.14)), Vector3(0.42, 0.4, 0.5), MeshKit.col(_stone(), 0.72))
	for s: float in [-1.0, 1.0]: _k.box(b * Transform3D(Basis(), Vector3(s * (wide / 2 + 0.16), 2.5, 0.14)), Vector3(0.38, 1.3, 0.5), MeshKit.col("#97a29c", 0.72))
	_k.box(b * Transform3D(Basis(), Vector3(0, 1.98, 0.24)), Vector3(wide + 0.7, 0.24, 0.7), MeshKit.col("#a6b0a8", 0.72)); _tag(n, x, z); _fall(b * Vector3(0, 2.3, 0.62), wide - 0.1, 2.6, yaw)

func _shaft(x: float, z: float, wide: float, e: float) -> void:
	var q := QuadMesh.new(); q.size = Vector2(wide, 11); var n := w._add(q, w._shader("shaft"), false); n.position = Vector3(x, 5.2, z); _shafts.append(n)
	var l := SpotLight3D.new(); l.position = Vector3(x, 11, z); l.rotation.x = -PI / 2; l.spot_angle = rad_to_deg(atan(wide * 0.45 / 11.0)); l.spot_range = 14; l.light_color = Color("#cfeee6"); l.light_energy = e; l.spot_attenuation = 0.5; add_child(l); _lights.append({"l": l, "e": e, "f": false})

func _deco() -> void:
	for x: float in [288.0, 294.0, 306.0, 312.0]: _pillar(x, 10.0, 4.2 if x != 306.0 else 1.6); _pillar(x, 1.6, 4.2 if x != 294.0 else 1.1)
	for q: Array in [[296, 31, 4.2], [304, 31, 4.2], [296, 25, 4.2], [304, 25, 2.2], [323, 7.5, 4.2], [331, -2.4, 1.4], [269, 1.0 - 4.0, 4.2], [277, -16.5, 4.2], [270, -11, 1.8], [277, 17.5, 4.2]]: _pillar(q[0], q[1], q[2])
	for q: Array in [[295.2, 23, 1.0], [285.2, 14.8, 1.1], [315, 9.2, 0.9], [267, 19, 1.2], [279, 5, 0.8], [321, -7, 1.2], [333, 9, 1.0], [267, -5.6, 1.1], [279, -19, 1.0], [303, -0.9, 0.7], [298, -15, 0.7]]: _crystal(q[0], q[1], q[2]); w.block(q[0], q[1], 0.45 * q[2])
	for a: float in [0.5, 1.15, 1.99, 2.64, 3.6, 4.25, 5.17, 5.82]: _crystal(ARENA.x + cos(a) * 13.4, ARENA.y + sin(a) * 13.4, 1.3, "#58e0ff" if int(a * 2) % 2 else "#a890ff")
	for q: Vector2 in [Vector2(298.6, 21.0), Vector2(301.4, 21.0), Vector2(297, 15), Vector2(303, 15), Vector2(280.6, 9.4 + 0.9), Vector2(315, 0.0), Vector2(287, -1.2), Vector2(297.4, -2.9), Vector2(302.6, -2.9), Vector2(297.6, -16.8), Vector2(302.4, -16.8), Vector2(327, -7.3), Vector2(267, -19.2)]: _brazier(q.x, q.y)
	_spout(284, 6, 2.6, PI / 2); _spout(316, 6.5, 2.2, -PI / 2); _spout(296, -7, 2.4, PI / 2); _spout(304, -7, 2.4, -PI / 2); _spout(266, 13.5, 3.0, PI / 2); _spout(282, -2, 2.2)
	for a: float in [-2.6, -2.1, -1.57, -1.04, -0.54]: var n := Vector2.from_angle(a); _spout(ARENA.x + n.x * 14.7, ARENA.y + n.y * 14.7, 2.4, -PI / 2 - a)
	_shaft(300, 12, 9, 5.0); _shaft(300, 27, 7, 4.0); _shaft(ARENA.x, ARENA.y, 14, 6.0); _shaft(273, -7, 6, 4.0)
	# 무너진 돌덩이와 뿌리
	for i in 70:
		var x := _r(262, 338); var z := _r(-44, 33); var s := _r(0.12, 0.34)
		if at(floori(x), floori(z)) == 1 and Vector2(x, z).distance_to(ARENA) > 15.0: _k.box(Transform3D(Basis.from_euler(Vector3(_r(-0.4, 0.4), _r(0, 3), _r(-0.4, 0.4))), Vector3(x, s * 0.35, z)), Vector3(s * 1.3, s, s), MeshKit.col(_stone(), 0.6))
	for q: Vector2 in [Vector2(291, -2), Vector2(309, -2), Vector2(325.5, -8), Vector2(272, -20), Vector2(275, 4), Vector2(295, 22)]:
		for i in 7:
			var x := q.x + _r(-1.4, 1.4); var y := 4.5; var z := q.y + 0.2
			while y > _r(0.4, 2.6): var n := Vector3(x + _r(-0.12, 0.12), y - 0.5, z + _r(-0.03, 0.05)); _k.tube(Vector3(x, y, z), n, 0.06, 0.05, MeshKit.col("#3f5a34" if i % 3 else "#5a4430"), 5); x = n.x; y = n.y; _k.at(n + Vector3(_r(-0.15, 0.15), 0, 0.08), Vector3(0.2, 0.16, 0.06), ["#4f8a44", "#6aa850", "#3a6c3c"][i % 3], Vector3(0, 0, _r(0, 3)))

## 바퀴, 다리, 상자, 나가는 계단
func _works() -> void:
	var rim := StandardMaterial3D.new(); rim.vertex_color_use_as_albedo = true; rim.metallic = 0.5; rim.roughness = 0.5
	for i in 3:
		var b := MeshKit.new(); var r: Array = BRIDGE[i]
		for z in range(r[1], r[1] + r[3]):
			for x in range(r[0], r[0] + r[2]): b.at(Vector3(x + 0.5, -0.06 + _r(-0.03, 0.02), z + 0.5), Vector3(0.96, 0.34, 0.96), "#b4beb2", Vector3.ZERO, 0.75)
		for s: float in [0.0, 1.0]: b.at(Vector3(r[0] + (s * r[2] if i != 1 else r[2] / 2.0), -0.3, r[1] + (r[3] / 2.0 if i != 1 else s * r[3])), Vector3(0.3 if i != 1 else float(r[2]), 0.95, float(r[3]) if i != 1 else 0.3), "#8b9894", Vector3.ZERO, 0.7)
		_decks.append(w._add(b.commit(), _cave))
		var v: Vector2 = VALVES[i]; var n0 := _k.uv.size(); _k.at(Vector3(v.x, 0.3, v.y), Vector3(2.0, 0.6, 1.1), "#8b9894", Vector3.ZERO, 0.75); _k.at(Vector3(v.x, 1.2, v.y - 0.25), Vector3(1.0, 2.2, 0.5), "#9ca8a2", Vector3.ZERO, 0.75); _tag(n0); w.block(v.x - 0.5, v.y, 0.62); w.block(v.x + 0.5, v.y, 0.62)
		var k := MeshKit.new()
		for s in 14: var a := s * TAU / 14; k.at(Vector3(cos(a) * 0.72, sin(a) * 0.72, 0), Vector3(0.18, 0.36, 0.18), "#d09a48", Vector3(0, 0, a))
		for s in 3: k.at(Vector3.ZERO, Vector3(1.4, 0.13, 0.12), "#a8742f", Vector3(0, 0, s * PI / 3))
		k.at(Vector3(0, 0, 0.08), Vector3(0.34, 0.34, 0.2), "#f0c874"); var n := w._add(k.commit(), rim); n.position = Vector3(v.x, 1.55, v.y + 0.16); _wheels.append(n)
		var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; _runes.append(m); var t := MeshKit.new()
		for s in i + 1: t.at(Vector3(v.x + (s - i * 0.5) * 0.3, 0.3, v.y + 0.56), Vector3(0.14, 0.3, 0.04), "#ffffff", Vector3(0, 0, 0.785))
		w._add(t.commit(), m, false); _light(Vector3(v.x, 2.2, v.y + 1.2), "#ffd27a", 2.0, 6.0)
	for c: Vector2 in CHESTS:
		var n0 := _k.uv.size()
		_k.at(Vector3(c.x, 0.27, c.y), Vector3(0.95, 0.54, 0.62), "#7a4c2e"); var lid := MeshKit.new(); lid.at(Vector3(0, 0.12, 0.31), Vector3(0.99, 0.26, 0.66), "#8f5c36"); lid.at(Vector3(0, 0.05, 0.66), Vector3(0.2, 0.24, 0.06), "#f0c050")
		for x: float in [-0.36, 0.36]: _k.at(Vector3(c.x + x, 0.28, c.y), Vector3(0.1, 0.56, 0.66), "#d0a040"); lid.at(Vector3(x, 0.12, 0.31), Vector3(0.1, 0.29, 0.7), "#d0a040")
		var n := w._add(lid.commit(), w._solid); n.position = Vector3(c.x, 0.54, c.y - 0.31); _lids.append(n); w.block(c.x, c.y, 0.5); _tag(n0)
	# 밖으로 이어지는 계단
	for i in 6: _k.at(Vector3(300, 0.12 + i * 0.24, 33.2 + i * 0.35), Vector3(4, 0.26, 0.4), "#9ca8a2", Vector3.ZERO, 0.75)

## 골짜기 마당의 돌문과 부서진 수도교
func _gate() -> void:
	var k := MeshKit.new(); var y := w.height(GATE.x, GATE.y)
	for side: float in [-1.0, 1.0]:
		for row in 9:
			for c in 4:
				var wide := 4.6 - maxf(0.0, row - 5) * 1.1; var x := 1.95 + (c + 0.5) * wide / 4
				if wide > 0.4 and (row < 6 or c < 3): k.at(Vector3(DOOR.x + side * x, y + 0.28 + row * 0.55, DOOR.y - 0.6 + _r(-0.05, 0.05)), Vector3(wide / 4 - 0.03, 0.53, 1.6 + _r(-0.1, 0.1)), _stone(), Vector3(0, _r(-0.03, 0.03), 0), 0.55)
		for h in 7: k.at(Vector3(DOOR.x + side * 1.75, y + 0.3 + h * 0.58, DOOR.y + 0.3), Vector3(0.8, 0.56, 0.9), "#b0b8ac", Vector3(0, _r(-0.05, 0.05), 0), 0.6)
		for i in 4: w.block(DOOR.x + side * (2.2 + i * 1.2), DOOR.y - 0.4, 0.9)
		k.tube(Vector3(DOOR.x + side * 4.2, y - 0.2, DOOR.y + 3.0), Vector3(DOOR.x + side * 4.2, y + (3.4 if side < 0 else 1.3), DOOR.y + 3.0), 0.46, 0.4, MeshKit.col("#a3aca4", 0.6), 10, true); w.block(DOOR.x + side * 4.2, DOOR.y + 3.0, 0.6)
	for i in 9: var a := PI * i / 8.0; k.at(Vector3(DOOR.x + cos(a) * 1.9, y + 3.9 + sin(a) * 1.25, DOOR.y + 0.3), Vector3(0.72, 0.66, 1.0), "#b0b8ac" if i != 4 else "#c8c4a0", Vector3(0, 0, a), 0.6)
	k.at(Vector3(DOOR.x, y + 2.4, DOOR.y - 1.1), Vector3(3.6, 5.0, 0.1), "#020506"); k.at(Vector3(DOOR.x, y + 5.75, DOOR.y - 0.5), Vector3(7.6, 0.5, 1.9), "#a3aca4", Vector3(0, 0, 0.015), 0.55); w.block(DOOR.x, DOOR.y - 0.9, 0.9)
	for i in 4: k.at(Vector3(DOOR.x, y - 0.1 - i * 0.05, DOOR.y + 0.9 - i * 0.45), Vector3(2.9, 0.3, 0.5), _stone(), Vector3.ZERO, 0.6)
	# 수도교: 기둥 사이에 아치를 얹고 가운데가 무너졌다
	var z := -45.5; var top := y + 7.4; var xs := [20.0, 25.5, 31.0, 36.5, 42.0, 47.5, 53.0, 58.5]
	for i in xs.size():
		var x: float = xs[i]; var gy := w.height(x, z) - 0.5; var broken := i == 2; var hh := top - 2.6 if not broken else gy + 2.4; var yy := gy
		while yy < hh: k.at(Vector3(x, yy + 0.3, z), Vector3(1.5 + _r(0, 0.12), 0.62, 2.0 + _r(0, 0.12)), _stone(), Vector3(0, _r(-0.03, 0.03), 0), 0.55); yy += 0.62
		w.block(x, z, 1.15)
		if i + 1 == xs.size() or broken or i == 1: continue
		var nx: float = xs[i + 1]; var cx := (x + nx) / 2; var rr := (nx - x) / 2 - 0.5
		for s in 11: var a := PI * s / 10.0; k.at(Vector3(cx + cos(a) * rr, top - 2.7 + sin(a) * 1.9, z), Vector3(0.7, 0.66, 2.0), _stone(), Vector3(0, 0, a), 0.6)
		for s in 7: k.at(Vector3(lerpf(x, nx, (s + 0.5) / 7), top - 0.3, z), Vector3(0.8, 0.7, 2.2), _stone(), Vector3(0, 0, _r(-0.02, 0.02)), 0.55)
		for f: float in [-1.0, 1.0]:
			for s in 6: k.at(Vector3(lerpf(x, nx, (s + 0.5) / 6), top + 0.28 + _r(-0.06, 0.04), z + f * 0.95), Vector3(0.94, 0.55, 0.34), _stone(), Vector3(0, _r(-0.03, 0.03), 0), 0.6)
			for s: float in [0.16, 0.84]: k.at(Vector3(lerpf(x, nx, s), top - 1.3, z), Vector3(1.1, 1.5, 1.7), _stone(), Vector3.ZERO, 0.5)
	for q: Array in [[29.0, -43.5, 1.1], [31.5, -42.6, 0.8], [33.2, -44.0, 1.3], [27.6, -45.8, 0.9]]: k.at(Vector3(q[0], w.height(q[0], q[1]) + q[2] * 0.3, q[1]), Vector3(q[2] * 1.3, q[2] * 0.8, q[2]), _stone(), Vector3(_r(-0.3, 0.3), _r(0, 2), _r(-0.3, 0.3)), 0.55); w.block(q[0], q[1], q[2] * 0.75)
	w._add(k.commit(), w._solid)
	# 수도교에서 못으로 떨어지는 물
	_k2_pool(y); _fall(Vector3(POOL.x, top + 0.25, z + 1.3), 2.0, top - y + 0.5, 0.0, false); w.block(POOL.x, POOL.y, 3.1); w.block(POOL.x, POOL.y - 3.2, 2.2)
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = Color(0.3, 1.1, 1.3); var t := MeshKit.new()
	for s in 3: t.at(Vector3(DOOR.x + (s - 1) * 0.55, y + 5.78, DOOR.y + 0.48), Vector3(0.22, 0.3, 0.05), "#ffffff", Vector3(0, 0, 0.785))
	w._add(t.commit(), m, false); _light(Vector3(DOOR.x, y + 2.0, DOOR.y + 0.4), "#58d0ff", 2.2, 6.0)
	for s: float in [-1.0, 1.0]: w.fires.append(Vector3(DOOR.x + s * 2.9, y + 1.3, DOOR.y + 1.3)); w.block(DOOR.x + s * 2.9, DOOR.y + 1.3, 0.4); _light(Vector3(DOOR.x + s * 2.9, y + 2.0, DOOR.y + 1.6), "#ff9c4c", 2.0, 7.0, true)

func _k2_pool(y: float) -> void:
	var k := MeshKit.new(); var p := PlaneMesh.new(); p.size = Vector2(6.6, 6.6); w._add(p, w._shader("water"), false).position = Vector3(POOL.x, y - 0.3, POOL.y)
	for i in 20: var a := TAU * i / 20; k.at(Vector3(POOL.x + cos(a) * 3.2, y + 0.02, POOL.y + sin(a) * 3.2), Vector3(0.95, 0.5, 0.6), _stone(), Vector3(0, -a + PI / 2, _r(-0.05, 0.05)), 0.58)
	for s: float in [-1.0, 1.0]: k.at(Vector3(DOOR.x + s * 2.9, y + 0.5, DOOR.y + 1.3), Vector3(0.5, 1.0, 0.5), "#8b9894", Vector3.ZERO, 0.6); k.tube(Vector3(DOOR.x + s * 2.9, y + 1.0, DOOR.y + 1.3), Vector3(DOOR.x + s * 2.9, y + 1.25, DOOR.y + 1.3), 0.24, 0.46, MeshKit.col("#3a3c46"), 9, true)
	w._add(k.commit(), w._solid)

# ── 쓰기 ─────────────────────────────────────
func near() -> Dictionary:
	var p := Vector2(g.pos.x, g.pos.z)
	if not inside(): return {"label": "고대 수로로 내려가기" if g.step >= 9 else "굳게 닫힌 돌문", "place": self, "do": "in"} if p.distance_to(DOOR + Vector2(0, 1.2)) < 2.0 else {}
	if p.distance_to(EXIT) < 2.4: return {"label": "밖으로 나가기", "place": self, "do": "out"}
	for i in 3:
		if p.distance_to(VALVES[i]) < 2.3 and i >= opened(): return {"label": "수문 바퀴 돌리기", "place": self, "do": "valve", "i": i}
	for i in 3:
		if p.distance_to(CHESTS[i]) < 1.7 and not i in chests: return {"label": "상자 열기", "place": self, "do": "chest", "i": i}
	return {}

func use(t: Dictionary) -> void:
	match t.do:
		"in":
			if g.step < 9: g.say("굳게 닫힌 돌문", ["물방울 문양이 새겨진 돌문이다. 안쪽에서 물 흐르는 소리가 들린다.", "지금은 꿈쩍도 하지 않는다. 언덕지기 마루라면 뭔가 알지도 모른다."]); return
			g.warp(START, PI); g.sfx.play("boom", 0.5)
			if g.step == 9: g.advance()
		"out": g.warp(DOOR + Vector2(0, 2.4), 0.0)
		"valve":
			if t.i > opened(): g.hud.toast("아직 꿈쩍도 하지 않는다"); return
			if g.step != 10: return
			g.count += 1; g.sfx.play("boom"); g.sfx.play("splash"); g._shake = 0.4; var v: Vector2 = VALVES[t.i]; g.fx.burst(Vector3(v.x, 1.6, v.y + 0.5), 40, "#9fe8ff", {"glow": 2.0, "up": 4.0}); g.hud.toast(["물이 빠지고 돌다리가 떠오른다", "서쪽 물길에서 돌다리가 떠오른다", "북쪽, 저수조로 가는 길이 열렸다"][t.i]); g._check(); g.save()
		"chest":
			chests.append(t.i); g.sfx.play("read"); g.sfx.play("coin"); var c: Vector2 = CHESTS[t.i]; g.fx.burst(Vector3(c.x, 0.8, c.y), 36, "#ffe08a", {"glow": 2.0, "up": 4.0}); g.cheer.burst("chest", Vector3(c.x, g.world.floor_y(c.x, c.y) + 0.3, c.y))
			if t.i == 1: g.gear.gain("c5")
			else: var n: int = [90, 0, 60][t.i]; g.gold += n; g.potions += 2; g.hud.toast("금화 %d닢과 물약 2병을 얻었습니다" % n)
			g.save()

func _place() -> void:
	for i in 3: _decks[i].position.y = lerpf(-1.3, 0.0, smoothstep(0.0, 1.0, _up[i])); _wheels[i].rotation.z = _up[i] * TAU; _lids[i].rotation.x = move_toward(_lids[i].rotation.x, -1.9 if i in chests else 0.0, 0.12)

func tick(dt: float) -> void:
	_t += dt; var n := opened()
	for i in 3: _up[i] = move_toward(_up[i], 1.0 if i < n else 0.0, dt * 0.7); var on := 2.2 if i < n else 1.0 + sin(_t * 3.0) * 0.4; _runes[i].albedo_color = Color(0.3, 1.0, 1.2) * on if i < n else Color(1.1, 0.75, 0.25) * on
	_place(); _water.position.y = -0.28 - (_up[0] + _up[1] + _up[2]) * 0.07
	for q in _lights: q.l.visible = q.l.position.distance_to(g.hero.position) < 34.0; q.l.light_energy = q.e * (0.9 + sin(_t * 11.0 + q.l.position.x) * 0.07 + sin(_t * 17.3) * 0.05 if q.f else 1.0)
	for s in _shafts: s.rotation.y = g.cam_yaw
	for f in _falls:
		if f.distance_to(g.hero.position) < 24.0 and randf() < dt * 16.0: g.fx.burst(f + Vector3(randf_range(-1, 1), 0.05, randf_range(-0.2, 0.3)), 2, "#dff6ff", {"spd": 0.8, "up": 1.3, "size": 0.09, "life": 0.5, "glow": 1.1})
	if inside() and randf() < dt * 9.0: g.fx.burst(Vector3(g.pos.x + randf_range(-12, 12), randf_range(0.3, 3.0), g.pos.z + randf_range(-13, 6)), 1, "#8fe8ff", {"spd": 0.2, "up": 0.3, "g": -0.05, "size": 0.05, "life": 4.0, "glow": 2.2})

## 지도에 그릴 평면도
func chart() -> ImageTexture:
	var im := Image.create(W, D, false, Image.FORMAT_RGB8)
	for z in D:
		for x in W: im.set_pixel(x, z, [Color(0.05, 0.08, 0.1), Color(0.5, 0.56, 0.54), Color(0.12, 0.42, 0.56), Color(0.72, 0.68, 0.5), Color(0.72, 0.68, 0.5), Color(0.72, 0.68, 0.5)][cells[z * W + x]])
	return ImageTexture.create_from_image(im)

func sounds(fire: float) -> Dictionary: return {"water": 0.6, "wind": 0.06, "fire": fire}
## 땅속의 빛과 안개
func sky(env: Environment, sun: DirectionalLight3D) -> void:
	var fog := Color("#07141c"); env.fog_light_color = fog; env.background_color = Color("#04090e"); env.fog_depth_begin = 24.0; env.fog_depth_end = 62.0; env.fog_density = 0.9; env.ambient_light_color = Color("#5c93b4"); env.ambient_light_energy = 0.62; env.adjustment_saturation = 1.05
	sun.light_color = Color("#9cc8dc"); sun.light_energy = 0.5; sun.shadow_opacity = 0.8; sun.look_at_from_position(Vector3(300, 0, 0) + Vector3(-9, 30, 16), Vector3(300, 0, 0))
