class_name World
extends Node3D
## 지형, 돌 광장, 풀과 꽃, 나무, 연못을 만들고 높이와 충돌을 알려 준다.

const HALF := 80.0
const POND := Vector3(21, -0.42, -11)
const POND_R := 9.5
const STONES := [Vector2(-38, -9), Vector2(-27, 27)]
const ELDER := Vector2(8.3, 2.9)
## 나루터: 시작점, 방향, 길이, 너비
const DOCK_A := Vector2(11.2, -8.0)
const DOCK_DIR := Vector2(0.94, -0.342)
const DOCK_LEN := 6.6
const DOCK_W := 1.9

var surface: Image
var purple: Image
var heights: PackedFloat32Array
var fires: Array[Vector3] = []
var lamps: Array[OmniLight3D] = []
var lamp_mat: StandardMaterial3D
var glyphs: Array[StandardMaterial3D] = []
var _cells := {}
var village := Village.new()
var deep := Deep.new()
var grove := Grove.new()
var _meadow: Array[Dictionary] = []; var soils: Array[ShaderMaterial] = [] # 마법 자국이 보이는 땅과 풀
var _rng := RandomNumberGenerator.new()
var _solid: ShaderMaterial
var _leafy: ShaderMaterial

static func region(x: float, z: float) -> String:
	if Grove.at(x): return "천년고목의 뜰" if Vector2(x, z).distance_to(Grove.ARENA) < 14.5 else "천년 뿌리숲"
	if Deep.under(x): return "깊은 저수조" if Vector2(x, z).distance_to(Deep.ARENA) < 15.0 else "고대 수로"
	if Vector2(x, z).distance_to(Deep.GATE) < 15.0: return "옛 물길 골짜기"
	if Vector2(x, z).distance_to(Grove.GATE) < 12.0: return "뿌리골 빈터"
	if Vector2(x, z).distance_to(Village.CENTER) < 16.0: return "솔마루 마을"
	if Vector2(x, z).length() < 12.0: return "바람맞이 광장"
	if Vector2(x - POND.x, z - POND.z).length() < 14.0: return "물거울 못"
	if z > 18.0: return "버섯 들판"
	if x < -16.0: return "솔숲 옛길"
	if z < -46.0 and absf(x) < 18.0: return "바람뿔 마당"
	if z < -26.0: return "멧돼지 등성이"
	return "솔바람 언덕"

## 바깥 지도에서 떨어진 지역. 바깥이면 null
func place(x: float) -> Place: return grove if Grove.at(x) else deep if Deep.under(x) else null

func height(x: float, z: float) -> float:
	if Grove.at(x): return grove.ground(x, z)
	if Deep.under(x): return 0.0
	var fx := clampf((x + HALF) * 2.0, 0.0, 319.99); var fz := clampf((z + HALF) * 2.0, 0.0, 319.99)
	var i := int(fx); var j := int(fz); var u := fx - i; var w := fz - j; var k := j * 321 + i
	return lerpf(lerpf(heights[k], heights[k + 1], u), lerpf(heights[k + 321], heights[k + 322], u), w)

func _on_dock(x: float, z: float) -> bool:
	var d := Vector2(x, z) - DOCK_A; var t := d.dot(DOCK_DIR)
	return t > -0.6 and t < DOCK_LEN and absf(d.cross(DOCK_DIR)) < DOCK_W * 0.5 - 0.1

## 발이 닿는 높이(광장 돌과 나루터 포함)
func floor_y(x: float, z: float) -> float:
	if _on_dock(x, z): return 0.27
	return 0.08 if Vector2(x, z).length() < 5.7 else height(x, z)

func dirt(x: float, z: float) -> float:
	return surface.get_pixel(clampi(int((x + HALF) * 6.4), 0, 1023), clampi(int((z + HALF) * 6.4), 0, 1023)).r

func block(x: float, z: float, r: float) -> void:
	var k := Vector2i(floori(x / 8.0), floori(z / 8.0))
	if not _cells.has(k): _cells[k] = []
	_cells[k].append(Vector3(x, z, r))

const YARD := Rect2(37, 20.5, 27, 31)
func unblock(x: float, z: float, r: float) -> void:
	var l: Array = _cells.get(Vector2i(floori(x / 8.0), floori(z / 8.0)), [])
	for q: Vector3 in l:
		if Vector2(q.x - x, q.y - z).length() < 0.01 and absf(q.z - r) < 0.01: l.erase(q); return

func _free(x: float, z: float, gap: float) -> bool:
	if Vector2(x, z).distance_to(Deep.GATE) < 12.5 or absf(z + 45.5) < 3.0 and x > 18.0 and x < 61.0: return false # 골짜기와 수도교
	if Vector2(x, z).distance_to(Grove.GATE) < 9.5 or Vector2(x, z).distance_to(Grove.TREE) < 9.0 or absf(x - Grove.GATE.x) < 9.0 and z > 36.0 and z < 68.0: return false # 거목 빈터
	if dirt(x, z) > 0.2 or Vector2(x, z).length() < 11.5 or Vector2(x - POND.x, z - POND.z).length() < POND_R + 2.6 or Vector2(x, z).distance_to(ELDER) < 4.0: return false
	if absf(x) < 15.0 and z > 5.0 and z < 23.0: return false # 첫 장면의 시야를 비워 둔다
	if x > 11.0 and x < 23.5 and z > -2.0 and z < 13.0 or x > 42.0 and x < 58.0 and z > 16.0 and z < 38.0: return false # 낚시터와 텃밭을 가리지 않게
	if Vector2(x, z).distance_to(Village.CENTER) < 18.5 or Vector2(x, z).distance_to(Boss.HOME) < 13.0: return false
	return _clear(x, z, gap)

func _clear(x: float, z: float, gap: float) -> bool:
	var g := Vector2i(floori(x / 8.0), floori(z / 8.0))
	for i in range(-1, 2):
		for j in range(-1, 2):
			for q: Vector3 in _cells.get(g + Vector2i(i, j), []):
				if Vector2(q.x - x, q.y - z).length() < gap: return false
	return true

## 장애물 밖으로 밀어내고 물과 지도 끝을 막는다
func collide(p: Vector3, rad: float, fly := false) -> Vector3:
	var dock := _on_dock(p.x, p.z)
	var g := Vector2i(floori(p.x / 8.0), floori(p.z / 8.0))
	for i in range(-1, 2):
		for j in range(-1, 2):
			for q: Vector3 in _cells.get(g + Vector2i(i, j), []):
				var d := Vector2(p.x - q.x, p.z - q.y); var m := q.z + rad
				if d.length() < m:
					d = d.normalized() * m if d.length() > 0.001 else Vector2(m, 0); p.x = q.x + d.x; p.z = q.y + d.y
	if Grove.at(p.x): return grove.collide(p, rad)
	if Deep.under(p.x): return deep.collide(p, rad, fly)
	if not dock:
		var w := Vector2(p.x - POND.x, p.z - POND.z); var m2 := POND_R - 0.9
		if w.length() < m2: w = (w.normalized() if w.length() > 0.001 else Vector2.LEFT) * m2; p.x = POND.x + w.x; p.z = POND.z + w.y
	p.x = clampf(p.x, -62, 62); p.z = clampf(p.z, -62, 62)
	return p

func build() -> void:
	_rng.seed = 20260
	surface = (load("res://art/surface.png") as Texture2D).get_image()
	purple = (load("res://art/purple.png") as Texture2D).get_image()
	heights = FileAccess.get_file_as_bytes("res://art/height.bin").to_float32_array()
	_solid = _shader("solid"); _leafy = _shader("leaves"); _leafy.set_shader_parameter("atlas", load("res://art/leaves.png"))
	_ground(); _plaza(); _ruins(); _marks(); _pond(); _lanterns(); village.build(self); _trees(); _rocks(); _grass()

func _shader(file: String) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/%s.gdshader" % file)
	if file in ["ground", "grass", "grove", "cave"]: soils.append(m)
	return m

func _add(mesh: Mesh, mat: Material, shadow := true) -> MeshInstance3D:
	var i := MeshInstance3D.new(); i.mesh = mesh; i.material_override = mat
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(i); return i

func _scatter(mesh: Mesh, mat: Material, list: Array[Transform3D]) -> void:
	if list.is_empty(): return
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = list.size()
	for i in list.size(): mm.set_instance_transform(i, list[i])
	var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.material_override = mat; add_child(n)

func _ground() -> void:
	var v := PackedVector3Array(); var nn := PackedVector3Array(); var idx := PackedInt32Array()
	v.resize(321 * 321); nn.resize(321 * 321)
	for j in 321:
		for i in 321:
			var k := j * 321 + i; v[k] = Vector3(i * 0.5 - HALF, heights[k], j * 0.5 - HALF)
			nn[k] = Vector3(heights[j * 321 + maxi(i - 1, 0)] - heights[j * 321 + mini(i + 1, 320)], 2.0, heights[maxi(j - 1, 0) * 321 + i] - heights[mini(j + 1, 320) * 321 + i]).normalized()
	for j in 320:
		for i in 320:
			var k := j * 321 + i; idx.append_array([k, k + 1, k + 321, k + 1, k + 322, k + 321])
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = nn; a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var mat := _shader("ground"); mat.set_shader_parameter("surface", load("res://art/surface.png")); _add(m, mat, false)

const STONE := ["#8f9a9a", "#7f8b8e", "#9da6a2", "#87928f", "#a3a99f"]

func _plaza() -> void:
	var k := MeshKit.new()
	var rings := [[0.05, 0.85, 4], [0.89, 1.8, 7], [1.84, 2.9, 11], [2.94, 4.0, 15], [4.05, 5.1, 20], [5.2, 5.7, 30]]
	for ri in rings.size():
		var r0: float = rings[ri][0]; var r1: float = rings[ri][1]; var step: float = TAU / rings[ri][2]
		var a := _rng.randf(); var end := a + TAU
		while a < end - 0.01:
			var b := a + step * _rng.randf_range(0.7, 1.3)
			if end - b < step * 0.5: b = end
			var rim := ri == 5; var gap := 0.03 / r1
			if rim or _rng.randf() > 0.1:
				var h := (0.14 if rim else 0.05) + _rng.randf() * 0.045; var q := MeshKit.col(STONE[_rng.randi() % 5], 0.5 if rim else 0.64)
				# 조각마다 모서리를 조금씩 흔들어 손으로 놓은 돌처럼
				var a0 := a + gap * _rng.randf_range(0.6, 1.8); var a1 := b - gap * _rng.randf_range(0.6, 1.8); var s := maxi(1, int((a1 - a0) * r1 / 0.7)); var tilt := _rng.randf_range(-0.02, 0.02)
				for i in s:
					var t0 := lerpf(a0, a1, float(i) / s); var t1 := lerpf(a0, a1, float(i + 1) / s)
					var p := [Vector3(cos(t0) * r0, h - tilt, sin(t0) * r0), Vector3(cos(t1) * r0, h - tilt, sin(t1) * r0), Vector3(cos(t1) * r1, h + tilt, sin(t1) * r1), Vector3(cos(t0) * r1, h + tilt, sin(t0) * r1)]
					var dn := Vector3(0, -0.3, 0); var mid := Vector3(cos((t0 + t1) / 2), 0, sin((t0 + t1) / 2))
					k.quad(p[0], p[1], p[2], p[3], Vector3.UP, q); k.quad(p[3], p[2], p[2] + dn, p[3] + dn, mid, q); k.quad(p[0], p[1], p[1] + dn, p[0] + dn, -mid, q)
					var side := Vector3(-mid.z, 0, mid.x)
					if i == 0: k.quad(p[0], p[3], p[3] + dn, p[0] + dn, -side, q)
					if i == s - 1: k.quad(p[1], p[2], p[2] + dn, p[1] + dn, side, q)
			a = b
	var floor_mat := _shader("solid"); floor_mat.set_shader_parameter("paving", true); _add(k.commit(), floor_mat)

func _ruins() -> void:
	var k := MeshKit.new()
	# 광장 뒤쪽을 감싸는 낮은 돌담
	var a := -2.72
	while a < -0.5:
		if absf(a + 1.78) > 0.13 and absf(a + 0.62) > 0.1:
			var r := 10.1 + _rng.randf() * 0.25; var x := cos(a) * r; var z := sin(a) * r; var y := height(x, z)
			for i in (1 if _rng.randf() < 0.3 else 2):
				k.at(Vector3(x, y + 0.17 + i * 0.4, z), Vector3(_rng.randf_range(1.05, 1.3), 0.43, _rng.randf_range(0.5, 0.66)), STONE[_rng.randi() % 4], Vector3(0, -a + PI / 2 + _rng.randf_range(-0.07, 0.07), _rng.randf_range(-0.04, 0.04)), 0.55)
			block(x, z, 0.62)
		a += 0.118
	# 선돌과 기운 석판
	k.rock(Transform3D(Basis.from_euler(Vector3(0, 0.4, 0.04)).scaled_local(Vector3(0.6, 1.55, 0.42)), Vector3(1.3, 1.1, -3.1)), "#c9ccbe", "#b8c49c", _rng); block(1.3, -3.1, 0.6)
	k.at(Vector3(-5.1, 0.75, -1.1), Vector3(0.5, 2.1, 0.16), "#7f90a2", Vector3(-0.1, 0.35, 0.5)); block(-5.1, -1.1, 0.4)
	# 오른쪽의 주저앉은 기와지붕
	var roof := Transform3D(Basis.from_euler(Vector3(0, -0.25, 0)), Vector3(11.9, 1.5, 1.2)) * Transform3D(Basis.from_euler(Vector3(0.12, 0, 0.5)), Vector3.ZERO)
	for i in 17:
		var z := -2.8 + i * 0.35; var ln := _rng.randf_range(4.6, 6.8)
		k.box(roof * Transform3D(Basis.from_euler(Vector3(0, _rng.randf_range(-0.05, 0.05), _rng.randf_range(-0.02, 0.02))), Vector3(-0.2 - (ln - 5.0) * 0.5, (i % 2) * 0.06, z)), Vector3(ln, 0.1, 0.2), MeshKit.col(["#4b6178", "#5c7288", "#3c5066", "#748aa0"][_rng.randi() % 4]))
		for t in 9:
			if t > 6 and _rng.randf() < 0.45: continue
			k.box(roof * Transform3D(Basis.from_euler(Vector3(0, _rng.randf_range(-0.06, 0.06), 0.13)), Vector3(2.2 - t * 0.47, 0.17 + (t % 2) * 0.03, z + _rng.randf_range(-0.02, 0.02))), Vector3(0.52, 0.07, 0.32), MeshKit.col(["#2c3b4e", "#37495d", "#243344", "#46596e"][_rng.randi() % 4]))
	for z: float in [-2.1, 2.1]: k.box(roof * Transform3D(Basis(), Vector3(-0.4, -0.2, z)), Vector3(7, 0.22, 0.22), MeshKit.col("#5b4232"))
	k.box(roof * Transform3D(Basis(), Vector3(2.5, 0.3, 0)), Vector3(0.38, 0.34, 6.4), MeshKit.col("#2c3a4c"))
	for q: Array in [[13.4, -1.2, 2.9, 0.08], [13.6, 3.9, 2.5, -0.1], [10.7, -2.3, 1.2, 0.3], [10.1, -3.3, 2.5, -0.22]]:
		k.at(Vector3(q[0], q[2] / 2, q[1]), Vector3(0.28, q[2], 0.28), "#6e4733", Vector3(0, 0.35, q[3])); block(q[0], q[1], 0.35)
	for q: Vector3 in [Vector3(11.5, 0.2, 1.1), Vector3(11.7, 2.2, 1.2), Vector3(13.3, 1.4, 1.6)]: block(q.x, q.y, q.z)
	# 화로
	for q: Vector2 in [Vector2(-2.9, -7.6), Vector2(1.1, -7.9), Vector2(-9.2, -2.4)]:
		var y := height(q.x, q.y); var iron := MeshKit.col("#3a3c46")
		k.tube(Vector3(q.x, y + 0.78, q.y), Vector3(q.x, y + 1.05, q.y), 0.24, 0.5, iron, 9, true); k.at(Vector3(q.x, y + 0.4, q.y), Vector3(0.1, 0.8, 0.1), "#2c2e36")
		for s in 3: k.at(Vector3(q.x + cos(s * 2.09) * 0.16, y + 0.1, q.y + sin(s * 2.09) * 0.16), Vector3(0.34, 0.07, 0.07), "#2c2e36", Vector3(0, -s * 2.09, 0))
		fires.append(Vector3(q.x, y + 1.1, q.y)); block(q.x, q.y, 0.4)
	# 북쪽 길의 무너진 아치와 돌기둥
	for q: Array in [[-5.4, -21.0, 4.4], [-0.6, -21.6, 4.4], [-8.4, -20.4, 2.2], [2.2, -22.0, 1.5]]:
		var y := height(q[0], q[1]); var h: float = q[2]; var t := 0.0
		while t < h: k.at(Vector3(q[0], y + t + 0.25, q[1]), Vector3(1.15 + _rng.randf() * 0.12, 0.52, 1.0 + _rng.randf() * 0.1), STONE[_rng.randi() % 5], Vector3(0, 0.1 + _rng.randf_range(-0.04, 0.04), 0), 0.55); t += 0.52
		block(q[0], q[1], 0.8)
	for i in 8:
		var t := (i + 0.5) / 8.0; var x := lerpf(-5.6, -0.4, t); k.at(Vector3(x, height(-3, -21.3) + 4.5 + sin(t * PI) * 0.75, lerpf(-21.0, -21.6, t)), Vector3(0.78, 0.66, 1.05), STONE[i % 5], Vector3(0, 0.12, cos(t * PI) * 0.42), 0.58)
	_add(k.commit(), _solid)

func _marks() -> void:
	for i in STONES.size():
		var s: Vector2 = STONES[i]; var y := height(s.x, s.y); var k := MeshKit.new()
		k.rock(Transform3D(Basis.from_euler(Vector3(0, 0.2, 0)).scaled_local(Vector3(0.85, 1.7, 0.45)), Vector3(s.x, y + 1.1, s.y)), "#8c939c", "#7c9a5a", _rng); _add(k.commit(), _solid); block(s.x, s.y, 0.8)
		var g := MeshKit.new()
		var bars: Array = [[0, 0.3, 0.55, 0.07], [0.1, 0.1, 0.4, 0.07], [-0.05, -0.1, 0.55, 0.07], [0.24, 0.2, 0.07, 0.28]] if i == 0 else [[0, 0, 0.07, 0.9], [-0.2, -0.25, 0.07, 0.4], [0.2, -0.25, 0.07, 0.4], [0, 0.1, 0.5, 0.07]]
		for b: Array in bars: g.at(Vector3(s.x + b[0] + 0.05, y + 1.4 + b[1], s.y + 0.5), Vector3(b[2], b[3], 0.05), "#ffffff", Vector3(0, 0.1, 0))
		var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; glyphs.append(m); _add(g.commit(), m, false)

func _pond() -> void:
	var p := PlaneMesh.new(); p.size = Vector2(28, 28); _add(p, _shader("water"), false).position = POND
	var k := MeshKit.new(); var side := Vector2(-DOCK_DIR.y, DOCK_DIR.x); var yaw := -atan2(DOCK_DIR.y, DOCK_DIR.x)
	var at3 := func(t: float, s: float, y: float) -> Vector3: var q := DOCK_A + DOCK_DIR * t + side * s; return Vector3(q.x, y, q.y)
	for i in 24: k.at(at3.call(i * 0.285 - 0.1, 0.0, 0.2), Vector3(0.25, 0.09, DOCK_W + _rng.randf_range(-0.08, 0.08)), ["#8a5c3c", "#9a6a44", "#7a4e34"][_rng.randi() % 3], Vector3(0, yaw + _rng.randf_range(-0.02, 0.02), 0))
	for s: float in [-0.8, 0.8]:
		k.at(at3.call(DOCK_LEN / 2, s, 0.08), Vector3(DOCK_LEN, 0.14, 0.14), "#5a3826", Vector3(0, yaw, 0))
		for t: float in [0.6, 2.6, 4.6, 6.4]:
			var q: Vector3 = at3.call(t, s * 1.12, -0.5); var tall := t > 6.0; k.tube(Vector3(q.x, -1.9, q.z), Vector3(q.x, 0.95 if tall else 0.3, q.z), 0.11, 0.1, MeshKit.col("#533222"), 7, true)
			if tall: block(q.x, q.z, 0.12)
	# 나룻배
	var boat := Transform3D(Basis.from_euler(Vector3(0, 1.1, 0.03)), Vector3(15.2, -0.32, -12.4))
	for s: float in [-1.0, 1.0]:
		for i in 3: k.box(boat * Transform3D(Basis.from_euler(Vector3(-s * 0.35, 0, 0)), Vector3(0, 0.05 + i * 0.14, s * (0.36 + i * 0.06))), Vector3(2.3 + i * 0.16, 0.16, 0.07), MeshKit.col(["#5b3826", "#6f4630", "#85563a"][i]))
		k.box(boat * Transform3D(Basis.from_euler(Vector3(0, 0, -s * 0.4)), Vector3(s * 1.2, 0.2, 0)), Vector3(0.08, 0.5, 0.85), MeshKit.col("#6f4630"))
	k.box(boat * Transform3D(Basis(), Vector3(0, -0.02, 0)), Vector3(2.2, 0.08, 0.7), MeshKit.col("#4a2e20")); k.box(boat * Transform3D(Basis(), Vector3(0.2, 0.24, 0)), Vector3(0.26, 0.06, 0.86), MeshKit.col("#94643f"))
	# 연잎과 연꽃
	for i in 44:
		var a := _rng.randf() * TAU; var r := sqrt(_rng.randf()) * (POND_R - 2.2); var c := Vector2(POND.x + cos(a) * r, POND.z + sin(a) * r)
		if _on_dock(c.x, c.y) or c.distance_to(Vector2(15.2, -12.4)) < 1.7 or (c - DOCK_A).cross(DOCK_DIR) < 1.3 and (c - DOCK_A).cross(DOCK_DIR) > -1.3 and c.x < 19.0: continue
		var s := _rng.randf_range(0.26, 0.48); var rot := _rng.randf() * TAU; var col := MeshKit.col(["#7fb04a", "#94c458", "#6a9c46"][_rng.randi() % 3]); var o := Vector3(c.x, POND.y + 0.03 + _rng.randf() * 0.01, c.y)
		for j in 9:
			var t0 := rot + j * 0.6; var t1 := t0 + 0.6; k.tri(o, o + Vector3(cos(t0), 0, sin(t0)) * s, o + Vector3(cos(t1), 0, sin(t1)) * s, Vector3.UP, col)
		if _rng.randf() < 0.2:
			for j in 6: k.box(Transform3D(Basis.from_euler(Vector3(0.7, j * TAU / 6, 0)), o + Vector3(sin(j * TAU / 6) * 0.07, 0.09, cos(j * TAU / 6) * 0.07)), Vector3(0.07, 0.17, 0.03), MeshKit.col("#f4b4cc"))
	_add(k.commit(), _solid)

func _lanterns() -> void:
	var k := MeshKit.new(); var g := MeshKit.new()
	for q: Vector2 in [Vector2(-9.6, 1.2), Vector2(12.2, -5.2), Vector2(-22, -8.5), Vector2(-28.5, 12), Vector2(22, 5.3), Vector2(-4.6, -15.5)]:
		var y := height(q.x, q.y)
		k.at(Vector3(q.x, y + 1.3, q.y), Vector3(0.13, 2.6, 0.13), "#4f3628"); k.at(Vector3(q.x + 0.3, y + 2.55, q.y), Vector3(0.75, 0.09, 0.09), "#4f3628"); k.at(Vector3(q.x + 0.55, y + 2.4, q.y), Vector3(0.44, 0.08, 0.44), "#2e2a30"); k.at(Vector3(q.x + 0.55, y + 1.97, q.y), Vector3(0.34, 0.05, 0.34), "#2e2a30")
		for s in 4: k.at(Vector3(q.x + 0.55 + (0.15 if s % 2 else -0.15), y + 2.18, q.y + (0.15 if s > 1 else -0.15)), Vector3(0.035, 0.4, 0.035), "#2e2a30")
		g.at(Vector3(q.x + 0.55, y + 2.18, q.y), Vector3(0.24, 0.36, 0.24), "#ffffff"); block(q.x, q.y, 0.2); _lamp(Vector3(q.x + 0.55, y + 2.1, q.y), 9.0)
	for f in fires: _lamp(f + Vector3.UP * 0.5, 11.0)
	_add(k.commit(), _solid); lamp_mat = StandardMaterial3D.new(); lamp_mat.albedo_color = Color("#ffd890"); lamp_mat.emission_enabled = true; lamp_mat.emission = Color("#ffb04a"); _add(g.commit(), lamp_mat, false)

func _lamp(p: Vector3, r: float) -> void:
	var l := OmniLight3D.new(); l.position = p; l.omni_range = r; l.light_color = Color("#ffae58"); l.omni_attenuation = 1.3; add_child(l); lamps.append(l)

# ── 나무 ─────────────────────────────────────
func _clump(k: MeshKit, c: Vector3, r: Vector3, count: int, dark: Color, light: Color, size: float) -> void:
	for i in count:
		var inner := i % 5 == 0; var y := 1.0 - 2.0 * (i + 0.5) / count; var a := i * 2.39996 + _rng.randf() * 0.6; var h := sqrt(1.0 - y * y)
		var d := Vector3(cos(a) * h, y, sin(a) * h); var p := c + d * r * (0.45 if inner else _rng.randf_range(0.78, 0.98))
		var f := (d + Vector3(_rng.randf_range(-0.5, 0.5), _rng.randf_range(-0.2, 0.5), _rng.randf_range(-0.5, 0.5))).normalized()
		var x := f.cross(Vector3.UP if absf(f.y) < 0.95 else Vector3.RIGHT).normalized(); var s := size * _rng.randf_range(0.8, 1.2)
		var q := dark if inner else dark.lerp(light, clampf(y * 0.5 + 0.5 + _rng.randf_range(-0.25, 0.25), 0.0, 1.0))
		k.leaf(p, x * s, x.cross(f) * -s, (d + Vector3.UP * 0.35).normalized(), _rng.randi() % 4, q)

func _tree(kind: int) -> Array:
	var w := MeshKit.new(); var l := MeshKit.new(); var s := 1.0 if _rng.randf() < 0.5 else -1.0
	var path := func(pts: Array, r0: float, r1: float, hex: String) -> void:
		for i in pts.size() - 1:
			var t0 := float(i) / (pts.size() - 1); var t1 := float(i + 1) / (pts.size() - 1); w.tube(pts[i], pts[i + 1], lerpf(r0, r1, t0), lerpf(r0, r1, t1), MeshKit.col(hex), 7, true)
	match kind:
		0: # 소나무
			path.call([Vector3(0, -0.3, 0), Vector3(0.18 * s, 0.9, 0), Vector3(-0.25 * s, 2.1, 0.1), Vector3(0.1 * s, 3.4, 0)], 0.32, 0.12, "#8a4c34"); path.call([Vector3(-0.2 * s, 1.9, 0), Vector3(-1.4 * s, 2.7, 0.2)], 0.13, 0.07, "#7c4230"); path.call([Vector3(0, 2.5, 0), Vector3(1.3 * s, 3.0, -0.2)], 0.12, 0.07, "#7c4230")
			for q: Array in [[Vector3(0, 3.8, 0), 1.35, 62], [Vector3(-1.55 * s, 2.95, 0.2), 1.0, 40], [Vector3(1.5 * s, 3.2, -0.2), 1.0, 40], [Vector3(0.3 * s, 3.25, 0.95), 0.85, 32], [Vector3(-0.3 * s, 3.3, -0.95), 0.85, 32]]: _clump(l, q[0], Vector3(q[1], q[1] * 0.42, q[1]), q[2], MeshKit.col("#0c3230"), MeshKit.col("#2f8f5c"), 0.44)
		1: # 전나무
			path.call([Vector3(0, -0.3, 0), Vector3(0, 1.4, 0)], 0.2, 0.15, "#5d3b2a")
			for i in 6: var t := i / 5.0; _clump(l, Vector3(0, 0.85 + i * 0.62, 0), Vector3(lerpf(1.35, 0.22, t), 0.5, lerpf(1.35, 0.22, t)), int(lerpf(56, 12, t)), MeshKit.col("#0b3238"), MeshKit.col("#2a7a6c"), lerpf(0.46, 0.34, t))
		2, 3, 5, 6, 7: # 둥근 나무, 단풍, 벚나무, 뿌리숲의 보라 나무와 청록 나무
			var tone: Array = {2: ["#173f22", "#6fae3e", "#6a4431"], 3: ["#5c0f1c", "#e8432f", "#4c3430"], 5: ["#8a3060", "#f6a8c8", "#4c3434"], 6: ["#2c1450", "#a060d8", "#443048"], 7: ["#0c3444", "#3cb0a0", "#4a3840"]}[kind]
			path.call([Vector3(0, -0.3, 0), Vector3(0.1, 1.2, 0), Vector3(0, 2.6, 0.1)], 0.3, 0.15, tone[2]); path.call([Vector3(0.05, 1.7, 0), Vector3(-1, 2.8, 0.3)], 0.13, 0.07, tone[2]); path.call([Vector3(0.05, 1.8, 0), Vector3(1.0, 2.8, 0.1)], 0.13, 0.07, tone[2])
			for q: Array in [[Vector3(0, 3.6, 0), 1.45, 76], [Vector3(-1.05, 2.9, 0.3), 1.05, 46], [Vector3(1.05, 3.0, 0.1), 1.1, 46], [Vector3(0.1, 2.9, 1.0), 0.95, 38], [Vector3(0, 3.1, -1), 1.0, 38]]: _clump(l, q[0], Vector3(q[1], q[1] * 0.85, q[1]), q[2], MeshKit.col(tone[0]), MeshKit.col(tone[1], 0.8), 0.5)
		8: # 수양버들: 굵은 줄기에서 잎가지가 땅 가까이 늘어진다
			path.call([Vector3(0, -0.3, 0), Vector3(0.15 * s, 1.1, 0), Vector3(-0.1 * s, 2.5, 0), Vector3(0.1 * s, 3.7, 0)], 0.42, 0.2, "#4e3826")
			for i in 6: var a := i * TAU / 6.0 + 0.3; path.call([Vector3(0, 2.7 + (i % 3) * 0.3, 0), Vector3(cos(a) * 1.0, 3.9, sin(a) * 1.0), Vector3(cos(a) * 1.8, 3.8, sin(a) * 1.8)], 0.13, 0.05, "#4e3826")
			_clump(l, Vector3(0, 4.1, 0), Vector3(1.7, 0.75, 1.7), 90, MeshKit.col("#24401a"), MeshKit.col("#8f9a34"), 0.5)
			for i in 120:
				var a := i * 2.39996; var r := 2.25 * sqrt(0.25 + 0.75 * _rng.randf()); var top := 4.5 - r * r * 0.16; var low := _rng.randf_range(0.7, 2.0); var out := Vector3(cos(a), 0, sin(a)); var side := Vector3(-sin(a), 0, cos(a)).rotated(Vector3.UP, _rng.randf_range(-0.7, 0.7)); var tone := _rng.randf()
				var n := int((top - low) / 0.34)
				for j in n:
					var t := float(j) / n; var p := out * (r + 0.35 * sin(t * 2.2)) + Vector3.UP * (top - 0.34 * j)
					l.leaf(p, side * 0.17, Vector3.UP * -0.40, (out + Vector3.UP * 0.5).normalized(), _rng.randi() % 4, MeshKit.col("#2c4a1a").lerp(MeshKit.col("#a8a83c"), clampf((1.0 - t) * 0.55 + tone * 0.5 - 0.1, 0.0, 1.0)))
		4: # 자작나무
			path.call([Vector3(0, -0.3, 0), Vector3(0.05, 1.5, 0), Vector3(-0.05, 3.2, 0)], 0.17, 0.1, "#e6e2da")
			for i in 11: var a := i * 2.4; w.at(Vector3(cos(a) * 0.13, 0.3 + i * 0.22, sin(a) * 0.13), Vector3(0.13, 0.07, 0.13), "#2c2a30")
			for q: Array in [[Vector3(0, 3.6, 0), 1.0, 46], [Vector3(-0.5, 2.9, 0.2), 0.75, 30], [Vector3(0.5, 3.0, -0.2), 0.75, 30]]: _clump(l, q[0], Vector3(q[1], q[1] * 0.95, q[1]), q[2], MeshKit.col("#2a5428"), MeshKit.col("#9ccc4c"), 0.44)
	return [w.commit(), l.commit()]

func _trees() -> void:
	var lists: Array[Array] = []; var kinds := [0, 0, 1, 2, 3, 4, 5, 8]
	for i in kinds.size(): var e: Array[Transform3D] = []; lists.append(e)
	var put := func(k: int, x: float, z: float, s: float) -> void:
		lists[k].append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(x, height(x, z), z))); block(x, z, 0.36 * s)
	# 첫 장면의 구도를 잡는 나무들
	for q: Array in [[7, 30.5, -18.5, 1.35], [7, 12.0, -19.0, 1.25], [7, 59.5, 21.0, 1.4], [7, 66.0, 24.5, 1.2], [0, -8.2, -9.8, 0.95], [1, 3.9, -10.4, 0.88], [2, -11.3, -8.6, 0.72], [2, 6.8, -13.2, 0.72], [4, 5.4, -20, 1.05], [3, 9.6, -24, 1.5], [3, -12.5, -17, 1.25], [0, -6.3, 8.2, 0.74], [1, -8.0, 7.3, 0.7], [2, -3.4, 9.1, 0.5], [0, -14, 3, 1], [5, 9.9, -15.2, 0.8], [4, 25.8, 3.0, 1.0], [3, 30.5, -3, 1.3], [5, 40.6, -6.5, 1.15], [3, 49.5, -7.5, 1.3], [3, 29.2, 3.2, 0.9], [5, 57.5, 3.6, 1.0], [0, 56.5, 16.5, 1.0], [2, 30.8, 12.6, 0.8], [6, -15, -13, 1.0], [5, 28.5, -20.5, 0.9]]: put.call(q[0], q[1], q[2], q[3])
	var noise := FastNoiseLite.new(); noise.seed = 8; noise.frequency = 0.035; var made := 0
	for i in 1500:
		if made > 230: break
		var x := _rng.randf_range(-73, 73); var z := _rng.randf_range(-73, 73); var forest := noise.get_noise_2d(x, z) * 1.6 + smoothstep(50, 68, maxf(absf(x), absf(z))) * 0.9 + (0.15 if x < -14 else 0.0)
		if forest < 0.2 and _rng.randf() > 0.06 or not _free(x, z, 3.1): continue
		var t := _rng.randf(); var k := 3
		if x < -14: k = 0 if t < 0.35 else 1 if t < 0.6 else 2 if t < 0.93 else 3
		else: k = 0 if t < 0.2 else 1 if t < 0.28 else 2 if t < 0.5 else 3 if t < 0.84 else 4 if t < 0.9 else 5 if t < 0.97 else 6
		put.call(k, x, z, _rng.randf_range(0.8, 1.4)); made += 1
	for i in range(0, lists[3].size(), 3): lists[7].append(lists[3][i]) # 둥근 나무 셋에 하나는 수양버들
	for t: Transform3D in lists[7]: lists[3].erase(t)
	for l: Array in lists: # 마법 연습터는 탁 트이게 비운다
		for t: Transform3D in l.duplicate():
			if YARD.has_point(Vector2(t.origin.x, t.origin.z)): l.erase(t); unblock(t.origin.x, t.origin.z, 0.36 * t.basis.get_scale().x)
	for i in kinds.size(): var m := _tree(kinds[i]); _scatter(m[0], _solid, lists[i]); var lm: ShaderMaterial = _leafy.duplicate(); lm.set_shader_parameter("kind", {2: 1, 3: 2, 4: 1, 5: 3, 8: 4}.get(kinds[i], 0)); _scatter(m[1], lm, lists[i])

func _rocks() -> void:
	for v in 3:
		var k := MeshKit.new(); k.rock(Transform3D.IDENTITY, "#62696f", "#56703a", _rng); var l: Array[Transform3D] = []
		for i in 36:
			var x := _rng.randf_range(-70, 70); var z := _rng.randf_range(-70, 70); var s := 0.3 + _rng.randf() * _rng.randf() * 1.5
			if not _free(x, z, s + 1.0): continue
			l.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s * 1.2, s * 0.8, s)), Vector3(x, height(x, z) + s * 0.1, z)))
			if s > 0.45: block(x, z, s * 1.02)
		if v == 0:
			for q: Vector3 in [Vector3(0.3, 9.4, 1.0), Vector3(-0.9, 10.2, 0.5), Vector3(5.2, 9.2, 0.5), Vector3(9.2, 7.6, 0.9), Vector3(10.4, 6.8, 1.1), Vector3(7.6, -6.3, 0.3), Vector3(-9.5, -25, 2.6), Vector3(-12.5, -27, 3.2), Vector3(3.5, -29, 2.6), Vector3(14, -29, 3.2), Vector3(-20, -19, 2.4), Vector3(29, -14, 0.8), Vector3(24, -1.2, 0.6)]:
				l.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(q.z * 1.25, q.z * (1.5 if q.z > 2.0 else 0.75), q.z)), Vector3(q.x, height(q.x, q.y) + q.z * 0.1, q.y))); block(q.x, q.y, q.z)
		_scatter(k.commit(), _solid, l)

# ── 풀과 꽃 ───────────────────────────────────
func _tuft() -> ArrayMesh:
	var k := MeshKit.new()
	for i in 2:
		var d := Vector3(cos(i * PI / 2), 0, sin(i * PI / 2)) * 0.5; var h := Vector3(0, 0.92, 0); var q := [-d + h, d + h, d, -d]; var t := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
		for j: int in [0, 1, 2, 0, 2, 3]: k.v.append(q[j]); k.n.append(Vector3.UP); k.c.append(Color.WHITE); k.uv.append(t[j])
	return k.commit()

func _grass() -> void:
	var sb := surface.get_data(); var pb := purple.get_data(); var bpp := sb.size() / (1024 * 1024); var ppp := pb.size() / (1024 * 1024)
	var cells := {}; var step := 0.33; var n := int(132.0 / step); var g0 := MeshKit.col("#3f6a26"); var g1 := MeshKit.col("#7f9c36"); var g2 := MeshKit.col("#2c5c2c")
	for j in n:
		for i in n:
			var x := -66.0 + (i + _rng.randf()) * step; var z := -66.0 + (j + _rng.randf()) * step
			if x * x + z * z < 34.8: continue
			var o := (int((z + HALF) * 6.4) * 1024 + int((x + HALF) * 6.4)); var s := o * bpp; var dirt_v := sb[s] / 255.0
			if x > 46.8 and x < 53.2 and z > 15.0 and z < 19.4: continue # 텃밭 안은 흙
			var wd := Vector2(x - POND.x, z - POND.z).length()
			var t := _rng.randf(); var cell := _rng.randi() % 3; var size := _rng.randf_range(0.75, 1.15)
			if dirt_v > 0.42:
				if wd < POND_R + 1.2 and wd > POND_R - 0.9 and sin(atan2(z - POND.z, x - POND.x) * 3.0 + 1.2) > 0.1 and t < 0.24 and Vector2(x, z).distance_to(DOCK_A) > 2.4: cell = 8; size = 1.35
				elif t < 0.018: size *= 0.6
				else: continue
			elif t < sb[s + 2] / 255.0 * 0.16: cell = 3
			elif t > 1.0 - pb[o * ppp] / 255.0: cell = 4 if _rng.randf() < 0.75 else 5
			elif t > 0.975: cell = [5, 6, 6, 7][_rng.randi() % 4]
			var tone := clampf(sb[s + 1] / 255.0 + _rng.randf_range(-0.18, 0.18), 0.0, 1.0); var col := g0.lerp(g1, tone) if tone > 0.15 else g2
			var key := Vector2i(floori(x / 16.0), floori(z / 16.0))
			if not cells.has(key): cells[key] = []
			var a := _rng.randf() * TAU; var cs := cos(a) * size; var sn := sin(a) * size
			(cells[key] as Array).append(PackedFloat32Array([cs, 0.0, sn, x, 0.0, size, 0.0, height(x, z) - 0.03, -sn, 0.0, cs, z, col.r, col.g, col.b, _rng.randf(), cell, 0.0, 0.0, 0.0]))
	sow(cells)

## 16m 칸마다 모아 둔 풀을 심는다
func sow(cells: Dictionary) -> void:
	var mesh := _tuft(); var mat := _shader("grass"); mat.set_shader_parameter("atlas", load("res://art/foliage.png"))
	for key: Vector2i in cells:
		var b: Array = cells[key]; var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = mesh
		# 섞어 두면 먼 곳에서 앞부분만 그려도 고르게 성기다
		var count := b.size(); var out := PackedFloat32Array(); b.shuffle()
		for one: PackedFloat32Array in b: out.append_array(one)
		mm.instance_count = count; mm.buffer = out
		var node := MultiMeshInstance3D.new(); node.multimesh = mm; node.material_override = mat; node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(node)
		_meadow.append({"mm": mm, "n": count, "at": (Vector2(key) + Vector2(0.5, 0.5)) * 16.0})

var lush := 1.0 # 풀의 양
func thin(p: Vector3) -> void:
	for m in _meadow:
		var d: float = (m.at as Vector2).distance_to(Vector2(p.x, p.z)); (m.mm as MultiMesh).visible_instance_count = int(m.n * lush * (1.0 if d < 30.0 else 0.6 if d < 46.0 else 0.35))
