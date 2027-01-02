class_name Vfx
extends Node3D
## 기술 효과: 칼자국, 충격 고리, 마법진, 번쩍임, 폭발, 빛기둥, 꼬리, 잔상, 덩굴, 솟는 돌. 그림은 vfx.gdshader가 그린다.

enum {SLASH, RING, SIGIL, FLASH, BLAST, PILLAR, BALL, LANCE, SHIELD, TRAIL, WALL, WIND}
var g: Game
var live: Array[Dictionary] = []; var _mats := {}; var _mesh := {}; var _trails: Array[Dictionary] = []; var _ribbon: MeshInstance3D; var _vine: ShaderMaterial; var _lights: Array[OmniLight3D] = []

func setup(game: Game) -> void:
	g = game; _ribbon = MeshInstance3D.new(); _ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _ribbon.material_override = mat(TRAIL); _ribbon.custom_aabb = AABB(Vector3(-100, -20, -100), Vector3(700, 60, 200)); _ribbon.mesh = ArrayMesh.new(); add_child(_ribbon)
	_vine = ShaderMaterial.new(); _vine.shader = load("res://shaders/vine.gdshader")
	for i in 4: var l := OmniLight3D.new(); l.visible = false; l.omni_attenuation = 1.4; add_child(l); _lights.append(l)

func clear() -> void:
	for q in live: if is_instance_valid(q.n): q.n.queue_free()
	live.clear(); _trails.clear()

static func hue(c: String, k := 1.0) -> Color: var q := Color(c).srgb_to_linear() * k; q.a = 1.0; return q
func mat(mode: int) -> ShaderMaterial:
	if not _mats.has(mode): var m := ShaderMaterial.new(); m.shader = load("res://shaders/vfx.gdshader"); m.set_shader_parameter("mode", mode); m.set_shader_parameter("gain", [1.25, 1.2, 1.35, 1.5, 1.25, 1.3, 1.4, 1.35, 1.2, 1.7, 1.2, 1.1][mode]); m.render_priority = 1 if mode not in [RING, SIGIL] else 0; _mats[mode] = m
	return _mats[mode]

# ── 바탕 모양 ─────────────────────────────────
func _grid(nx: int, ny: int, at: Callable) -> ArrayMesh:
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var nn := PackedVector3Array(); var ix := PackedInt32Array()
	for j in ny + 1: for i in nx + 1: var u := Vector2(i / float(nx), j / float(ny)); var p: Vector3 = at.call(u); v.append(p); uv.append(u); nn.append(p.normalized() if p.length() > 0.01 else Vector3.UP)
	for j in ny: for i in nx: var o := j * (nx + 1) + i; ix.append_array([o, o + 1, o + nx + 2, o, o + nx + 2, o + nx + 1])
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_NORMAL] = nn; a[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m

func shape(id: String) -> Mesh:
	if not _mesh.has(id):
		match id:
			"arc": var m := _grid(48, 6, func(u: Vector2) -> Vector3: return Vector3(u.x * 2 - 1, 0, u.y)); m.custom_aabb = AABB(Vector3(-6, -3, -6), Vector3(12, 6, 12)); _mesh[id] = m
			"quad": var q := QuadMesh.new(); q.size = Vector2.ONE; q.custom_aabb = AABB(Vector3(-8, -8, -8), Vector3(16, 16, 16)); _mesh[id] = q
			"tube": _mesh[id] = _grid(48, 4, func(u: Vector2) -> Vector3: var a := u.x * TAU; return Vector3(cos(a), 1.0 - u.y, sin(a)))
			"dome": _mesh[id] = _grid(32, 12, func(u: Vector2) -> Vector3: var a := u.x * TAU; var b := (1.0 - u.y) * PI * 0.5; return Vector3(cos(a) * cos(b), sin(b), sin(a) * cos(b)))
			"shuriken":
				var k := MeshKit.new()
				for i in 4:
					var x := Vector3.BACK.rotated(Vector3.UP, i * PI / 2); var s := Vector3.RIGHT.rotated(Vector3.UP, i * PI / 2)
					for u: float in [-1.0, 1.0]: k.tri(x * 0.34, s * 0.085 + x * 0.06, Vector3(0, u * 0.045, 0), Vector3(0, u, 0) + s * 0.4, Color("#c8d0e4")); k.tri(x * 0.34, -s * 0.085 + x * 0.06, Vector3(0, u * 0.045, 0), Vector3(0, u, 0) - s * 0.4, Color("#5a6078"))
				_mesh[id] = k.commit()
			"vine0", "vine1", "vine2": _mesh[id] = _make_vine(int(id.right(1)))
	return _mesh[id]

## 감아 오르며 끝이 휘는 가시덩굴 한 줄기 (높이 1)
func _make_vine(k: int) -> ArrayMesh:
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var nn := PackedVector3Array(); var col := PackedColorArray(); var rng := RandomNumberGenerator.new(); rng.seed = 11 + k
	var at := func(t: float) -> Vector3: var a := t * (5.0 + k) + k * 2.0; var r := 0.26 * (1.0 - t * 0.35) * minf(1.0, t * 6.0); return Vector3(cos(a) * r + maxf(0.0, t - 0.7) * 0.9, t * 1.25 - maxf(0.0, t - 0.72) * 1.3, sin(a) * r)
	var add := func(a: Vector3, b: Vector3, c: Vector3, n: Vector3, t: Vector3, q: Color) -> void:
		for i in 3: v.append([a, b, c][i]); nn.append(n); uv.append(Vector2(0.5, t[i])); col.append(q)
	var steps := 34; var sides := 6
	for i in steps:
		var t0 := i / float(steps); var t1 := (i + 1) / float(steps); var p0: Vector3 = at.call(t0); var p1: Vector3 = at.call(t1); var d := (p1 - p0).normalized(); var x := d.cross(Vector3(0.3, 0.2, 0.9)).normalized(); var y := d.cross(x); var r0 := 0.075 * (1.05 - t0); var r1 := 0.075 * (1.05 - t1)
		for s in sides:
			var a := TAU * s / sides; var b := TAU * (s + 1) / sides; var na := x * cos(a) + y * sin(a); var nb := x * cos(b) + y * sin(b); var c := Color("#4f9a34") if s % 2 else Color("#3d7f2e")
			add.call(p0 + na * r0, p0 + nb * r0, p1 + nb * r1, (na + nb).normalized(), Vector3(t0, t0, t1), c); add.call(p0 + na * r0, p1 + nb * r1, p1 + na * r1, (na + nb).normalized(), Vector3(t0, t1, t1), c)
		if i % 2 == 0 and i > 2: # 가시
			var a := rng.randf() * TAU; var n := x * cos(a) + y * sin(a); var q := p0 + n * r0 * 0.7; var w := d * 0.035; add.call(q - w, q + w, q + n * 0.13 + Vector3.UP * 0.03, x, Vector3(t0, t0, t0), Color("#e8d8a0"))
		if i % 5 == 3: # 잎
			var a := rng.randf() * TAU; var n := (x * cos(a) + y * sin(a) + Vector3.UP * 0.3).normalized(); var w := n.cross(d).normalized() * 0.09; var e := p0 + n * 0.3; var m := p0 + n * 0.15 + Vector3.UP * 0.04; var c := Color("#8fd04e"); add.call(p0, m + w, e, Vector3.UP, Vector3(t0, t0, t0), c); add.call(p0, e, m - w, Vector3.UP, Vector3(t0, t0, t0), c.darkened(0.15))
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_NORMAL] = nn
	for i in col.size(): col[i] = col[i].srgb_to_linear()
	a[Mesh.ARRAY_COLOR] = col; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m

## 땅의 높낮이를 따라 깔리는 둥근 판
func _carpet(at: Vector3, r: float, up: float) -> ArrayMesh:
	var n := 14; var y0 := at.y
	return _grid(n, n, func(u: Vector2) -> Vector3: var x := (u.x * 2 - 1) * r; var z := (u.y * 2 - 1) * r; return Vector3(x, g.world.height(at.x + x, at.z + z) - y0 + up, z))

# ── 꺼내 쓰는 효과 ───────────────────────────────
func put(mode: int, mesh: Mesh, at: Vector3, life: float, c: String, deep := "", arc := Vector4.ZERO, size := 1.0) -> Dictionary:
	var n := MeshInstance3D.new(); n.mesh = mesh; n.material_override = mat(mode); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(n); n.position = at; n.scale = Vector3.ONE * size
	var d := hue(deep) if deep != "" else Color(hue(c) * 0.28, 1.0)
	n.set_instance_shader_parameter("tint", hue(c)); n.set_instance_shader_parameter("deep", d); n.set_instance_shader_parameter("arc", arc); n.set_instance_shader_parameter("prog", 0.0); n.set_instance_shader_parameter("seed", randf())
	var q := {"n": n, "t": 0.0, "life": life, "wait": 0.0}; live.append(q); return q

func ground(at: Vector3) -> Vector3: return Vector3(at.x, g.world.height(at.x, at.z), at.z)

## 칼자국. flip이면 반대로 긋고, tilt로 기울인다
func slash(at: Vector3, dir: Vector3, r: float, half: float, c: String, o := {}) -> Dictionary:
	var q := put(SLASH, shape("arc"), at, o.get("life", 0.3), c, o.get("deep", ""), Vector4(half, r * o.get("inner", 0.42), r, o.get("bend", 0.0)))
	q.n.basis = Basis(Vector3.UP, atan2(dir.x, dir.z)) * Basis(Vector3.BACK, o.get("tilt", 0.0)) * Basis(Vector3.RIGHT, o.get("pitch", 0.0)) * Basis.from_scale(Vector3(-1 if o.get("flip", false) else 1, 1, 1)); q.follow = o.get("follow", false); q.off = at - g.hero.position; return q

func ring(at: Vector3, r: float, c: String, life := 0.45, o := {}) -> Dictionary: var p := ground(at); return put(RING, _carpet(p, r, 0.34), p, life, c, o.get("deep", ""))
func sigil(at: Vector3, r: float, c: String, life: float, sides := 3.0, spin := 0.5, fill := 0.12) -> Dictionary: var p := ground(at); return put(SIGIL, _carpet(p, r, 0.36), p, life, c, "", Vector4(sides, spin, fill, 0))
func flash(at: Vector3, size: float, c: String, life := 0.16) -> Dictionary: return put(FLASH, shape("quad"), at, life, c, "", Vector4(0, 0, 0, randf() * 1.5), size)
func pillar(at: Vector3, wide: float, tall: float, c: String, life: float) -> Dictionary: return put(PILLAR, shape("quad"), ground(at), life, c, "", Vector4(wide, tall, 0, 0))
func lance(at: Vector3, dir: Vector3, far: float, wide: float, c: String, life := 0.24) -> Dictionary: var q := put(LANCE, shape("quad"), at, life, c, "", Vector4(wide, far, 0, 0)); q.n.basis = Basis(Vector3.UP, atan2(dir.x, dir.z)); return q
func wall(at: Vector3, r: float, tall: float, c: String, deep: String, life: float) -> Dictionary: var q := put(WALL, shape("tube"), ground(at) - Vector3.UP * 0.1, life, c, deep, Vector4(18, 0, 0, 0)); q.n.scale = Vector3(r, tall, r); return q
func wind(at: Vector3, r: float, tall: float, c: String, life: float, spin := 9.0) -> Dictionary: var q := put(WIND, shape("tube"), at, life, c, "", Vector4(8, spin, 0, 0)); q.n.scale = Vector3(r, tall, r); return q
func dome(at: Vector3, r: float, c: String, life: float) -> Dictionary: return put(SHIELD, shape("dome"), at, life, c, "", Vector4.ZERO, r)
func blast(at: Vector3, r: float, c := "#ff8a2a", deep := "#3a1a14", life := 0.6) -> void:
	for i in 3: var q := put(BLAST, shape("quad"), at + Vector3(randf_range(-0.3, 0.3), 0.1 + i * 0.16, randf_range(-0.2, 0.2)) * r, life * (1.0 + i * 0.22), c, deep, Vector4.ZERO, r * [2.0, 1.5, 1.2][i]); q.wait = i * 0.05; q.rise = 0.7; q.n.visible = i == 0
func light(at: Vector3, c: String, e: float, life: float, far := 7.0) -> void:
	for l in _lights:
		if not l.visible: l.visible = true; l.position = at; l.light_color = Color(c); l.omni_range = far; l.light_energy = e; l.set_meta("q", [0.0, life, e]); return

## 날아가는 빛 덩이. kind: 0 구슬, 1 별, 2 꽃, 3 여우불
func ball(kind: int, c: String, size: float, deep := "") -> MeshInstance3D:
	var n := MeshInstance3D.new(); n.mesh = shape("quad"); n.material_override = mat(BALL); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.scale = Vector3.ONE * size; n.set_instance_shader_parameter("tint", hue(c)); n.set_instance_shader_parameter("deep", hue(deep) if deep != "" else Color(hue(c) * 0.3, 1.0)); n.set_instance_shader_parameter("arc", Vector4(kind, 0, 0, 0)); n.set_instance_shader_parameter("seed", randf()); return n

## 움직이는 것의 뒤에 꼬리를 단다
func trail(n: Node3D, c: String, wide: float, life := 0.25, a := 0.9) -> void: _trails.append({"n": n, "c": Color(Color(c).srgb_to_linear(), a), "w": wide, "life": life, "p": [], "t": 0.0})

## 주인공의 잔상
func ghost(c: String, life := 0.35, at := Vector3.INF, a := 0.75) -> void:
	var h := g.hero; var n := MeshInstance3D.new(); n.mesh = h.mesh.duplicate(); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; var m := ShaderMaterial.new(); m.shader = load("res://shaders/ghost.gdshader"); var src: ShaderMaterial = h.material_override
	var fr: Vector2 = h.get_instance_shader_parameter("frame"); var on := fr.x >= Actor.ACT; m.set_shader_parameter("atlas", src.get_shader_parameter("act" if on else "atlas")); m.set_shader_parameter("cells", Vector2(30, 8) if on else src.get_shader_parameter("cells"))
	m.set_shader_parameter("frame", fr - Vector2(Actor.ACT, 0) if on else fr); m.set_shader_parameter("tint", Color(Color(c), a)); n.material_override = m; add_child(n); n.position = (h.position if at == Vector3.INF else at) - g.cam.global_basis.z * 0.35; n.rotation = h.rotation; live.append({"n": n, "t": 0.0, "life": life, "wait": 0.0, "ghost": m, "c": Color(Color(c), a)})

## 땅에서 덩굴이 솟는다. 마지막에는 시들어 사라진다
func vine(at: Vector3, h: float, life: float) -> void:
	var n := MeshInstance3D.new(); n.mesh = shape("vine%d" % (randi() % 3)); n.material_override = _vine; add_child(n); n.position = ground(at) - Vector3.UP * 0.05; n.rotation.y = randf() * TAU; n.scale = Vector3(1.0, 1.0, 1.0) * h; n.set_instance_shader_parameter("grow", 0.01); live.append({"n": n, "t": 0.0, "life": life, "wait": 0.0, "vine": true})

## 막지 않는 바위가 솟았다가 가라앉는다
func stone(at: Vector3, h: float, lean: Vector3, life := 1.6) -> void:
	var m := g.magic
	if not m._meshes.has("rock0"): m.make_rocks()
	var n := MeshInstance3D.new(); n.mesh = m._meshes["rock%d" % (randi() % 3)]; n.material_override = m._stone; add_child(n); n.basis = Basis(Vector3(lean.z, 0, -lean.x).normalized() if lean.length() > 0.01 else Vector3.RIGHT, lean.length() * 0.6) * Basis(Vector3.UP, randf() * TAU); n.scale = Vector3(0.8, 1.25, 0.8) * h; live.append({"n": n, "t": 0.0, "life": life, "wait": 0.0, "stone": ground(at), "h": h})

## 맞은 자리: 번쩍임과 튀는 빛줄기
func hit(at: Vector3, dir: Vector3, c: String, big := false) -> void:
	flash(at, 2.1 if big else 1.25, c, 0.2 if big else 0.13); g.fx.burst(at, 12 if big else 6, c, {"k": Fx.STREAK, "spd": 6.5 if big else 4.5, "up": 3.0, "dir": dir * 4.0, "size": 0.15 if big else 0.1, "glow": 2.2, "life": 0.28, "g": 5.0})

# ── 매 프레임 ────────────────────────────────
func tick(dt: float) -> void:
	for q in live.duplicate():
		if q.wait > 0.0: q.wait -= dt; q.n.visible = q.wait <= 0.0; continue
		q.t += dt; var f: float = q.t / q.life; var n: MeshInstance3D = q.n
		if f >= 1.0: n.queue_free(); live.erase(q); continue
		if q.has("ghost"): q.ghost.set_shader_parameter("tint", Color(q.c, q.c.a * (1.0 - f)))
		elif q.has("vine"): n.set_instance_shader_parameter("grow", minf(1.05, q.t * 3.2)); n.set_instance_shader_parameter("wilt", smoothstep(0.78, 1.0, f)); n.scale *= 1.0 - dt * 3.0 * float(f > 0.9)
		elif q.has("stone"): var up := minf(1.0, q.t * 9.0) * (1.0 + 0.15 * maxf(0.0, 1.0 - q.t * 5.0)) - smoothstep(0.72, 1.0, f); n.position = q.stone + Vector3.UP * (-q.h + up * q.h * 1.2)
		else:
			n.set_instance_shader_parameter("prog", f)
			if q.get("follow", false): n.position = g.hero.position + q.off
			if q.has("rise"): n.position.y += q.rise * dt
			if q.has("spin"): n.rotation.y += q.spin * dt
			if q.has("turn"): q.turn.call(n, f)
	for l in _lights:
		if l.visible: var q: Array = l.get_meta("q"); q[0] += dt; l.light_energy = q[2] * maxf(0.0, 1.0 - q[0] / q[1]); l.visible = q[0] < q[1]
	_ribbons(dt)

func _ribbons(dt: float) -> void:
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var col := PackedColorArray(); var eye := g.cam.global_position if g.cam.is_inside_tree() else Vector3(0, 20, 20)
	for q in _trails.duplicate():
		var on: bool = is_instance_valid(q.n) and not q.n.is_queued_for_deletion(); var p: Array = q.p
		for s in p: s[1] += dt
		while p and p[-1][1] > q.life: p.pop_back()
		if on and (p.is_empty() or (p[0][0] as Vector3).distance_to(q.n.global_position) > 0.04): p.push_front([q.n.global_position, 0.0])
		if not on and p.size() < 2: _trails.erase(q); continue
		if p.size() < 2: continue
		var was := [Vector3.ZERO, Vector3.ZERO, 0.0]
		for i in p.size():
			var a: Vector3 = p[maxi(0, i - 1)][0]; var b: Vector3 = p[mini(p.size() - 1, i + 1)][0]; var x: Vector3 = p[i][0]; var t: float = minf(1.0, p[i][1] / q.life); var s: Vector3 = (b - a).cross(eye - x).normalized() * q.w * 0.5 * (1.0 - t * 0.75)
			if i > 0:
				for k: Array in [[was[0], was[2], 0.0], [was[1], was[2], 1.0], [x + s, t, 1.0], [was[0], was[2], 0.0], [x + s, t, 1.0], [x - s, t, 0.0]]: v.append(k[0]); uv.append(Vector2(k[1], k[2])); col.append(q.c)
			was = [x - s, x + s, t]
	var m: ArrayMesh = _ribbon.mesh; m.clear_surfaces()
	if v.is_empty(): return
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_COLOR] = col; m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
