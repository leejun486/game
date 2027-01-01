class_name Magic
extends Node3D
## 여섯 원소 마법. 마법은 땅(Field)을 바꾸고, 바뀐 땅과 다른 마법이 만나 새로운 일이 일어난다.
## 짧게 누르면 작은 마법, 누르고 있다가 놓으면 큰 마법. 쓰는 동안에도 움직이며 겨냥을 바꿀 수 있다.

const KINDS := ["water", "ice", "fire", "wind", "earth", "bolt"]
const INFO := {
	"water": {"name": "물", "tap": "물줄기", "hold": "물 회오리", "mp": 8, "big": 18, "cd": 1.4, "c": "#58b8ff"},
	"ice": {"name": "얼음", "tap": "얼음 가시길", "hold": "얼음 칼", "mp": 9, "big": 18, "cd": 1.4, "c": "#c0ecff"},
	"fire": {"name": "불", "tap": "불길", "hold": "불꽃 칼 고리", "mp": 9, "big": 20, "cd": 1.4, "c": "#ff8a3c"},
	"wind": {"name": "바람", "tap": "돌풍", "hold": "회오리바람", "mp": 7, "big": 16, "cd": 1.2, "c": "#b8f0d0"},
	"earth": {"name": "땅", "tap": "땅 가르기", "hold": "세 갈래 땅 가르기", "mp": 10, "big": 20, "cd": 1.8, "c": "#d8a868"},
	"bolt": {"name": "번개", "tap": "번개 사슬", "hold": "벼락 비", "mp": 10, "big": 20, "cd": 1.6, "c": "#a8b8ff"},
}
const HOLD := 0.45
const YARD := Vector2(50, 29) # 마법 연습터
const WALL := [Vector2(44.4, 26.6), Vector2(47.8, 26.6)]
const FENCES := [[Vector2(49.6, 27.4), Vector2(51.6, 27.4)], [Vector2(51.8, 27.4), Vector2(53.8, 27.4)], [Vector2(54.0, 27.4), Vector2(56.0, 27.4)]]

var g: Game; var f: Field
var cds := {}; var held := ""; var charge := 0.0; var last := "water"; var label := ""; var label_t := 0.0; var seen := 0.0
var jets: Array[Dictionary] = []; var drops: Array[Dictionary] = []; var lines: Array[Dictionary] = []; var whirls: Array[Dictionary] = []; var blades: Array[Dictionary] = []
var spikes: Array[Dictionary] = []; var rocks: Array[Dictionary] = []; var props: Array[Dictionary] = []; var _bolts: Array[Dictionary] = []; var _later: Array = []
var _foam: MultiMesh; var _meshes := {}; var _ice: ShaderMaterial; var _stone: ShaderMaterial; var _ring: MeshInstance3D; var _t := 0.0; var marks: Array[Dictionary] = []; var _paint := {}; var _hurts := {}; var _told := false; var _full := false

func setup(game: Game) -> void:
	g = game; f = g.field; _foam = f._sheet("splash", 420); for k: String in KINDS: cds[k] = 0.0
	_ice = ShaderMaterial.new(); _ice.shader = load("res://shaders/ice.gdshader"); _stone = g.world._solid
	_ring = MeshInstance3D.new(); var t := PlaneMesh.new(); t.size = Vector2(2, 2); _ring.mesh = t; _ring.material_override = g.vfx.mat(Vfx.SIGIL); _ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _ring.visible = false; add_child(_ring)
	_build()

func clear() -> void: held = ""; charge = 0.0

# ── 연습터의 돌벽과 나무 울타리 ─────────────────
func _build() -> void:
	var w := g.world; var k := MeshKit.new(); var rng := RandomNumberGenerator.new(); rng.seed = 7
	var a: Vector2 = WALL[0]; var b: Vector2 = WALL[1]
	for row in 4:
		var x := a.x + (0.25 if row % 2 else 0.0)
		while x < b.x + 0.1:
			var s := rng.randf_range(0.5, 0.72); k.at(Vector3(x, w.height(x, a.y) + 0.17 + row * 0.33, a.y + rng.randf_range(-0.05, 0.05)), Vector3(s, 0.34, 0.62 - row * 0.03), ["#8d8f93", "#7b7e84", "#9a9a98", "#6f737a"][rng.randi() % 4], Vector3(0, rng.randf_range(-0.05, 0.05), 0)); x += s
	w._add(k.commit(), _stone)
	var n := int((b.x - a.x) / 0.35)
	for i in n + 1: var p := a.lerp(b, i / float(n)); w.block(p.x, p.y, 0.32)
	props.append({"kind": "wall", "a": a, "b": b, "broken": false})
	for q: Array in FENCES: props.append({"kind": "fence", "a": q[0], "b": q[1], "broken": false, "ice": 0.0, "burn": 0.0, "push": 0.0, "t": 0.0, "node": null}); _raise(props[-1])

func _raise(p: Dictionary) -> void:
	var k := MeshKit.new(); var w := g.world; var a: Vector2 = p.a; var b: Vector2 = p.b
	for i in 3: var q := a.lerp(b, i / 2.0); k.at(Vector3(q.x, w.height(q.x, q.y) + 0.5, q.y), Vector3(0.14, 1.1, 0.14), "#7a5230")
	for y: float in [0.4, 0.8]: var m := (a + b) / 2; k.at(Vector3(m.x, w.height(m.x, m.y) + y, m.y + 0.07), Vector3(a.distance_to(b) + 0.1, 0.13, 0.06), "#a87844", Vector3(0, 0, 0.02))
	p.node = w._add(k.commit(), _stone); p.broken = false; p.ice = 0.0; p.burn = 0.0; p.push = 0.0
	for i in 7: var q := a.lerp(b, i / 6.0); w.block(q.x, q.y, 0.18)

func smash(p: Dictionary, dir: Vector2) -> void:
	if p.broken or p.kind != "fence": return
	p.broken = true; p.t = 0.0; p.node.queue_free(); var a: Vector2 = p.a; var b: Vector2 = p.b
	for i in 7: var q := a.lerp(b, i / 6.0); g.world.unblock(q.x, q.y, 0.18)
	for i in 14: var q := a.lerp(b, randf()); _chunk(Vector3(q.x, g.world.height(q.x, q.y) + randf_range(0.3, 0.9), q.y), Vector3(dir.x * randf_range(2, 6) + randf_range(-1.5, 1.5), randf_range(2, 5), dir.y * randf_range(2, 6) + randf_range(-1.5, 1.5)), "plank" if p.ice <= 0.0 else "shard")
	g.sfx.play("splinter"); g._shake = maxf(g._shake, 0.15)

## p 가까이의 벽이나 울타리
func prop_at(p: Vector2, r: float) -> Dictionary:
	for q in props:
		if not q.broken and Geometry2D.get_closest_point_to_segment(p, q.a, q.b).distance_to(p) < r: return q
	return {}

## p를 막는 둥근 장애물 (x, z, 반지름). 없으면 반지름이 0
func obstacle(p: Vector2, r: float) -> Vector3:
	var c := Vector2i(floori(p.x / 8.0), floori(p.y / 8.0)); var best := Vector3.ZERO; var deep := 0.0
	for i in range(-1, 2):
		for j in range(-1, 2):
			for q: Vector3 in g.world._cells.get(c + Vector2i(i, j), []):
				var d := q.z + r - Vector2(q.x - p.x, q.y - p.y).length()
				if d > deep: deep = d; best = q
	return best

# ── 누르기 ───────────────────────────────────
func press(k: String) -> void:
	if g.busy() or held != "" or cds[k] > 0.0: return
	if g.mp < INFO[k].mp: g.hud.toast("기력이 부족합니다"); return
	held = k; charge = 0.0; last = k

func release() -> void:
	if held == "": return
	var k := held; var big: bool = charge >= HOLD and g.mp >= INFO[k].big; held = ""
	if not g.busy(): cast(k, big)
	charge = 0.0

func cast(k: String, big: bool) -> void:
	g.mp = maxf(0.0, g.mp - INFO[k].big if big else g.mp - INFO[k].mp); cds[k] = INFO[k].cd * (1.8 if big else 1.0) * (1.0 - g.gear.stat("cd"))
	var a := g.aim(); var dir: Vector3 = a.dir; var at := _reach(a.at, 9.0); g._pose(dir, true); say(k, INFO[k].hold if big else INFO[k].tap)
	match k:
		"water":
			if big: whirl("water", _reach(at, 6.0), dir)
			else: jets.append({"t": 0.0, "n": 0.0, "side": 0.0}); g.sfx.play("surge")
		"ice":
			if big: _blades("ice", 5)
			else: lines.append({"kind": "ice", "p": _flat(g.pos) + _flat(dir) * 0.6, "gone": 0.0, "max": 9.0, "v": 13.0, "dir": _flat(dir), "aim": true, "step": 0.0}); g.sfx.play("cast")
		"fire":
			if big: _blades("fire", 7)
			else: lines.append({"kind": "fire", "p": _flat(g.pos) + _flat(dir) * 0.8, "gone": 0.0, "max": 9.0, "v": 12.0, "dir": _flat(dir), "aim": true, "step": 0.0, "hot": 1.0}); g.sfx.play("flare")
		"wind":
			if big: whirl("", _reach(at, 6.0), dir)
			else: _gust(dir)
		"earth":
			for o: float in ([-0.42, 0.0, 0.42] if big else [0.0]): var d := _flat(dir.rotated(Vector3.UP, o)); lines.append({"kind": "earth", "p": _flat(g.pos) + d * 0.8, "gone": 0.0, "max": 10.0 if big else 9.0, "v": 15.0, "dir": d, "aim": false, "step": 0.0})
			g.sfx.play("quake"); g._shake = 0.25
		"bolt":
			if big:
				for i in 7: var o := Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)); _later.append([i * 0.16, func() -> void: thunder(at + o, 2)])
			else: thunder(at, 5)

func say(k: String, what: String) -> void: label = "%s  /  %s" % [INFO[k].name, what]; label_t = 2.4; seen = 7.0
func _flat(v: Vector3) -> Vector2: return Vector2(v.x, v.z)
func _up(p: Vector2, y := 0.0) -> Vector3: return Vector3(p.x, g.world.height(p.x, p.y) + y, p.y)
func _reach(at: Vector3, far: float) -> Vector3: var v := Vector3(at.x - g.pos.x, 0, at.z - g.pos.z); return g.pos + v.limit_length(far)

func _hit(e: Dictionary, mul: float, key: String, gap: float) -> bool: # 같은 마법에 너무 자주 맞지 않게
	var id := "%s%d" % [key, e.a.get_instance_id()]
	if _t < float(_hurts.get(id, -1.0)): return false
	_hurts[id] = _t + gap; g.damage(e, mul, false); return true

func _near(p: Vector2, r: float) -> Array: return g.mobs.filter(func(e: Dictionary) -> bool: return e.dead <= 0.0 and not e.hide and Vector2(e.p.x, e.p.z).distance_to(p) < r + e.d.r)
func freeze(e: Dictionary, t: float) -> void:
	if e.boss: e.slow = maxf(e.slow, 1.0); return
	e.froze = maxf(e.get("froze", 0.0), t); e.burn = 0.0; e.k = Vector3.ZERO

# ── 바람 ─────────────────────────────────────
func _gust(dir: Vector3) -> void:
	var d := _flat(dir); var me := _flat(g.pos); var hot := Vector2.ZERO; var hots := 0; var damp := Vector2.ZERO; var damps := 0
	for k in f.around(g.pos + dir * 4.0, 4.4):
		var p := f.spot(k); var v := p - me; var along := v.dot(d)
		if along < 0.2 or absf(v.cross(d)) > 0.7 + along * 0.32: continue
		f.vx[k] = d.x; f.vz[k] = d.y; f.act[k] = true
		if f.fire[k] > 0.25: hot += p; hots += 1
		elif f.wet[k] > 0.35 and f.ice[k] < 0.3: damp += p; damps += 1
	g.sfx.play("gust")
	for i in 6: # 앞으로 밀려 나가는 바람결
		var w := g.vfx.slash(g.arts.chest(0.45 + 0.18 * (i % 2)), dir, 1.7, 0.95 + i * 0.05, "#d8fff0", {"deep": "#3fa98c", "life": 0.6, "flip": i % 2 == 1, "inner": 0.35, "tilt": randf_range(-0.12, 0.12)}); w.wait = i * 0.07; w.n.visible = i == 0; w.turn = func(n: MeshInstance3D, q: float) -> void: n.position = w.from + dir * q * 6.0; n.basis = w.turned * Basis.from_scale(Vector3.ONE * (1.0 + q * 1.7))
		w.from = w.n.position; w.turned = w.n.basis
	g.fx.burst(g.arts.chest(0.4) + dir, 16, "#a8d060", {"k": Fx.LEAF, "r": 0.8, "spd": 1.5, "up": 2.0, "dir": dir * 9.0, "size": 0.18, "life": 1.0, "g": 1.5, "drag": 1.0})
	for i in 26: var s := randf_range(0.5, 6.5); var p := me + d * s + Vector2(-d.y, d.x) * randf_range(-1, 1) * (0.5 + s * 0.3); g.fx._p.append({"x": _up(p, randf_range(0.2, 1.3)), "v": Vector3(d.x, randf_range(0.02, 0.2), d.y) * randf_range(7, 12), "g": 1.0, "s": randf_range(0.05, 0.09), "l": randf_range(0.3, 0.6), "t": 0.0, "c": Color(0.95, 1.15, 1.05, 0.7), "k": Fx.STREAK})
	for e in _near(me + d * 3.6, 3.8): e.k = dir * 9.0; _hit(e, 0.8, "gust", 0.3)
	if hots >= 6: whirl("fire", _up(hot / hots), dir); say("wind", "불 회오리")
	elif damps >= 10: whirl("water", _up(damp / damps), dir); say("wind", "물 회오리")

# ── 회오리 ───────────────────────────────────
func _cone() -> ArrayMesh:
	if _meshes.has("cone"): return _meshes.cone
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var ix := PackedInt32Array(); var n := 32; var m := 20
	for j in m + 1:
		var y := j / float(m); var r := 0.32 + pow(y, 1.5) * 1.7
		for i in n + 1: var a := TAU * i / n; v.append(Vector3(cos(a) * r, y * 4.8, sin(a) * r)); uv.append(Vector2(i / float(n), y))
	for j in m: for i in n: var o := j * (n + 1) + i; ix.append_array([o, o + 1, o + n + 2, o, o + n + 2, o + n + 1])
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_INDEX] = ix; var mesh := ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); _meshes.cone = mesh; return mesh

func whirl(kind: String, at: Vector3, dir: Vector3) -> Dictionary:
	if kind == "":
		var hot := 0; var damp := 0
		for k in f.around(at, 2.5): hot += int(f.fire[k] > 0.25); damp += int(f.wet[k] > 0.3 and f.ice[k] < 0.3)
		kind = "fire" if hot > 6 else "water" if damp > 14 else "wind"
		if kind != "wind": say("wind", "불 회오리" if kind == "fire" else "물 회오리")
	var node := Node3D.new(); add_child(node); var mats := []
	for i in 2:
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/funnel.gdshader"); var c: Array = {"water": [Vector3(0.015, 0.11, 0.36), Vector3(0.30, 0.62, 0.95)], "fire": [Vector3(0.42, 0.04, 0.006), Vector3(1.25, 0.42, 0.05)], "wind": [Vector3(0.45, 0.6, 0.45), Vector3(0.85, 0.95, 0.85)]}[kind]
		m.set_shader_parameter("dark", c[0]); m.set_shader_parameter("light", c[1]); m.set_shader_parameter("body", [0.5, 0.9][i] if kind != "wind" else [0.26, 0.4][i]); mats.append(m)
		var n := MeshInstance3D.new(); n.mesh = _cone(); n.material_override = m; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.scale = Vector3.ONE * [1.0, 0.72][i]; n.scale.y = 1.0; node.add_child(n)
	var w := {"kind": kind, "p": _flat(at), "dir": _flat(dir), "t": 0.0, "life": 5.5, "node": node, "mats": mats, "froze": 0.0, "shock": 0.0, "clock": 0.0, "size": 1.0}
	whirls.append(w); g.sfx.play("twister")
	if kind != "wind": g.sfx.play("flare" if kind == "fire" else "surge", 0.7)
	return w

func _whirl(w: Dictionary, dt: float) -> bool:
	w.t += dt; w.shock = maxf(0.0, w.shock - dt); var p: Vector2 = w.p
	if w.froze > 0.0:
		w.froze -= dt
		if w.froze <= 0.0: shatter(w); return false
	else:
		w.clock += dt; var to: Vector2 = p + w.dir * dt * 0.8; var ob := obstacle(to, 0.5)
		if ob.z > 0.0: w.dir = (w.dir as Vector2).slide((p - Vector2(ob.x, ob.y)).normalized()).normalized()
		else: w.p = to
		var at := _up(p); var hot := 0; var cells := f.around(at, 1.9)
		for k in cells:
			var v := f.spot(k) - p; var r := v.length(); var spin := Vector2(-v.y, v.x) / maxf(r, 0.3) * (0.9 if r < 1.9 else 0.5) - v * 0.12
			if w.kind == "water": f.soak(k, 0.75, spin)
			else:
				f.vx[k] = spin.x; f.vz[k] = spin.y; f.act[k] = true
				if w.kind == "fire" and r < 1.1 and randf() < dt * 5.0: f.ignite(k, 2.0, true)
				if w.kind == "wind": hot += int(f.fire[k] > 0.3)
		if hot > 5: _turn(w, "fire")
		if w.kind == "fire" and randf() < dt * 30.0: var a := randf() * TAU; g.fx.burst(at + Vector3(cos(a), randf_range(0.5, 5.0), sin(a)) * Vector3(1.2, 1, 1.2), 1, "#ffb050", {"spd": 2.0, "up": 2.0, "g": -1.0, "size": 0.09, "glow": 2.6, "life": 0.8})
		w.ripple = w.get("ripple", 0.0) + dt
		if w.kind == "water" and w.ripple > 0.4: w.ripple = 0.0; mark("ring_water", p, 6.5, 0.9, 1.1)
		if w.kind == "water" and randf() < dt * 30.0: var a := randf() * TAU; g.fx.burst(at + Vector3(cos(a) * 1.4, 0.2, sin(a) * 1.4), 2, "#c8ecff", {"spd": 2.0, "up": 3.5, "size": 0.09, "life": 0.6})
		for e in _near(p, 2.6):
			if not e.boss:
				var v := Vector2(e.p.x, e.p.z) - p; var r := maxf(v.length(), 0.2); var s := Vector2(-v.y, v.x) / r * 5.5 - v / r * (2.6 if r > 0.9 else -1.0); e.k = Vector3(s.x, 0, s.y); e.air = minf(1.5, e.get("air", 0.0) + dt * 4.0); e.daze = 0.4
			if w.kind == "fire": e.burn = maxf(e.burn, 1.6)
			_hit(e, 0.5 if w.kind != "wind" else 0.35, "whirl", 0.4)
	if w.shock > 0.0:
		for e in _near(p, 3.2): if _hit(e, 0.7, "zap", 0.3): _bolt([_up(p, randf_range(1.5, 4.0)), e.a.position + Vector3.UP * 0.6], 0.14)
	if w.kind == "wind" and w.froze <= 0.0 and randf() < dt * 26.0: var a := randf() * TAU; var y := randf(); var r := 0.5 + pow(y, 1.5) * 1.7; g.fx.burst(_up(w.p, 0.2 + y * 3.5) + Vector3(cos(a), 0, sin(a)) * r, 1, ["#a8d060", "#e8f4d8", "#7ab848"][randi() % 3], {"k": Fx.LEAF, "spd": 0.5, "up": 2.0, "g": 0.0, "size": 0.2, "life": 0.7, "dir": Vector3(-sin(a), 0, cos(a)) * 6.0})
	w.node.position = _up(w.p, -0.05); var show := minf(1.0, w.t * 3.0) * clampf((w.life - w.t) * 2.0, 0.0, 1.0)
	for m: ShaderMaterial in w.mats: m.set_shader_parameter("show", show if w.froze <= 0.0 else 1.0); m.set_shader_parameter("clock", w.clock); m.set_shader_parameter("freeze", 1.0 if w.froze > 0.0 else 0.0); m.set_shader_parameter("shock", minf(1.0, w.shock * 2.0))
	w.node.scale = Vector3.ONE * minf(1.0, 0.4 + w.t * 1.5)
	if w.froze <= 0.0 and w.t > w.life: w.node.queue_free(); return false
	return true

func _turn(w: Dictionary, kind: String) -> void:
	w.node.queue_free(); var n := whirl(kind, _up(w.p), Vector3(w.dir.x, 0, w.dir.y)); whirls.erase(n); var old: float = w.t; w.merge(n, true); w.t = maxf(0.4, old - 2.0); say("wind", "불 회오리")

func _freeze_whirls(p: Vector2) -> void:
	for w in whirls:
		if w.kind == "water" and w.froze <= 0.0 and p.distance_to(w.p) < 2.0:
			w.froze = 2.2; w.node.position = _up(w.p); g.sfx.play("cast"); say("ice", "얼어붙은 회오리")
			for k in f.around(_up(w.p), 2.6): f.chill(k, 0.9)
			for e in _near(w.p, 2.4): freeze(e, 3.0)

func shatter(w: Dictionary) -> void:
	if w.node == null: return
	mark("mark_ice", w.p, 3.6, 7.0); w.node.queue_free(); w.node = null; g.sfx.play("shatter"); g.sfx.play("boom", 0.7); g._shake = maxf(g._shake, 0.3)
	for i in 46: var y := randf(); var a := randf() * TAU; var r := 0.3 + pow(y, 1.5) * 1.8; _chunk(_up(w.p, y * 4.5) + Vector3(cos(a) * r, 0, sin(a) * r), Vector3(cos(a) * randf_range(1, 5), randf_range(0, 3), sin(a) * randf_range(1, 5)), "shard")
	for e in _near(w.p, 4.0): var v := Vector2(e.p.x, e.p.z) - (w.p as Vector2); e.k = Vector3(v.x, 0, v.y).normalized() * 7.0; e.froze = 0.0; g.damage(e, 2.6, false)
	w.froze = 0.0; w.t = 99.0

func _break(p: Vector2, r: float) -> void: # 언 회오리를 때려 깨뜨린다
	for w in whirls.duplicate(): if w.froze > 0.0 and w.froze < 1.9 and p.distance_to(w.p) < r + 0.8: shatter(w); whirls.erase(w)

# ── 물줄기 ───────────────────────────────────
func _jet(j: Dictionary, dt: float) -> bool:
	var rain: float = g.weather.rain if not g.here() else 0.0; var a := g.aim(); var d := _flat(a.dir); j.t += dt; j.n += dt * 62.0; g._shoot = maxf(g._shoot, 0.6); g.face = atan2(d.x, d.y)
	while j.n >= 1.0:
		j.n -= 1.0; var s := randf_range(-0.55, 0.55) * (1.0 + rain * 0.5); drops.append({"p": _flat(g.pos) + d * 0.7 + Vector2(-d.y, d.x) * s, "v": d * randf_range(8.0, 10.0), "dir": d, "t": 0.0, "life": 1.35 + rain * 0.35, "side": 0.0, "h": 0.0, "r": randf(), "press": 3.0 if rain > 0.3 else 1.0})
		if rain > 0.3: # 내리는 비가 모여든다
			for i in 2: var q := _flat(g.pos) + d * randf_range(0, 3) + Vector2(randf_range(-2, 2), randf_range(-2, 2)); g.fx._p.append({"x": _up(q, 2.5), "v": Vector3(d.x * 4, -6, d.y * 4), "g": 0.0, "s": 0.1, "l": 0.4, "t": 0.0, "c": Color(0.5, 0.8, 1.2), "k": Fx.DROP})
	return j.t < 0.9 + rain * 0.3

func _drop(q: Dictionary, dt: float) -> bool:
	q.t += dt; var v: Vector2 = q.v; var p: Vector2 = q.p; var ob := obstacle(p + v * dt, 0.28)
	if ob.z > 0.0: # 벽에 닿으면 벽을 타고 옆으로 돌아 흐른다
		var c := Vector2(ob.x, ob.y); var n := (p - c).normalized(); var side := Vector2(-n.y, n.x)
		if q.side == 0.0: q.side = signf(side.dot(_around(p, q.dir) - p)); q.side = q.side if q.side != 0.0 else 1.0
		var pr := prop_at(p, 0.75)
		if pr:
			var along: Vector2 = (pr.b - pr.a).normalized(); var ends: Vector2 = pr.a if q.side < 0.0 else pr.b
			if q.side == 1.0 and not q.has("goal") or not q.has("goal"): q.goal = pr.a if p.distance_to(pr.a) < p.distance_to(pr.b) else pr.b
			v = along * signf(along.dot((q.goal as Vector2) - p)) * v.length(); q.h = 0.75
			if absf(along.dot((q.goal as Vector2) - p)) < 0.1: v = q.dir * v.length()
			if pr.kind == "fence" and not q.has("hit"): q.hit = true; pr.push += q.press; if pr.push > 70.0: smash(pr, q.dir)
		else: v = side * q.side * v.length()
		p = c + n * maxf(p.distance_to(c), ob.z + 0.28) ; q.hold = 0.12
	else:
		q.hold = maxf(0.0, q.get("hold", 0.0) - dt)
		if q.hold <= 0.0: v = v.lerp((q.dir as Vector2) * v.length(), minf(1.0, dt * 5.0))
	v *= 1.0 - dt * 0.55; q.v = v; q.p = p + v * dt; q.h = maxf(0.0, q.h - dt * 1.5)
	if g.walled(_up(q.p)): return false
	var flow: Vector2 = v.limit_length(9.0) / 9.0
	for k in f.around(Vector3(q.p.x, 0, q.p.y), 0.55): f.soak(k, 0.95, flow)
	return q.t < q.life and v.length() > 1.0
func _around(p: Vector2, d: Vector2) -> Vector2: return p + d + Vector2(-d.y, d.x) * (randf() - 0.5)

# ── 땅을 따라 나아가는 마법 ─────────────────────
func _line(l: Dictionary, dt: float) -> bool:
	if l.aim: l.dir = (l.dir as Vector2).lerp(((_flat(g.aim().at) - (l.p as Vector2)).normalized() if _flat(g.aim().at).distance_to(l.p) > 1.5 else l.dir), minf(1.0, dt * 3.0)).normalized()
	var go: float = l.v * dt; l.p += l.dir * go; l.gone += go; l.step += go; var p: Vector2 = l.p; var d: Vector2 = l.dir; var side := Vector2(-d.y, d.x); var at := _up(p); var k := f.at(p.x, p.y)
	if k < 0 or g.walled(at): return false
	var pr := prop_at(p, 0.55); var ob := obstacle(p, 0.05)
	match l.kind:
		"ice":
			if pr and pr.kind == "fence":
				if l.gone < 4.2: smash(pr, d); _shards(at, 10); return false # 가까이서 쏘면 부서지고
				pr.ice = 8.0; _shards(at, 6); for i in 7: var q: Vector2 = (pr.a as Vector2).lerp(pr.b, i / 6.0); spike(q + Vector2(randf_range(-0.1, 0.1), 0.12), randf_range(0.5, 1.0), 7.0, Vector2.ZERO); for c in f.around(_up(q), 0.8): f.chill(c, 0.8)
				return false # 멀리서 닿으면 얼어붙기만 한다
			if pr or ob.z > 0.3: _shards(at, 26); g.sfx.play("shatter"); return false # 돌벽에는 얼음이 산산이 깨진다
			if l.step > 0.5:
				l.step -= 0.5; var grow: float = l.gone / l.max
				for i in 4: var s := randf_range(-0.5, 0.5); spike(p + side * s * (0.9 + grow * 0.9), (0.7 + grow * 2.0) * randf_range(0.7, 1.25) * (1.0 - absf(s) * 0.5), 3.4, d * 0.35 + side * s * 0.6)
				for c in f.around(at, 0.9): f.chill(c, 0.95)
				for c in f.around(at, 2.2): if f.wet[c] > 0.15: f.chill(c, 0.9) # 젖은 곳은 더 넓게 언다
				g.fx.burst(at + Vector3.UP * 0.3, 4, "#dff4ff", {"k": Fx.SHARD, "spd": 2.5, "up": 4.0, "size": 0.17, "glow": 1.1, "life": 0.6}); g.fx.burst(at + Vector3.UP * 0.2, 2, "#d8f0ff", {"k": Fx.DUST, "r": 0.8, "spd": 0.6, "up": 0.5, "size": 1.0, "life": 1.1, "g": -0.2, "a": 0.4}); _freeze_whirls(p); _break(p, 0.8)
			for e in _near(p, 0.8): if _hit(e, 1.5, "ice", 0.7): freeze(e, 2.6)
		"fire":
			if pr and pr.kind == "fence": pr.burn = 1.0
			if pr or ob.z > 0.3: g._boom(at, 0.8); return false
			if f.wet[k] > 0.2: l.hot -= dt * 2.6; f.ignite(k, 0.0, true) # 물속으로 쏘면 김을 내며 식는다
			else:
				for c in f.around(at, 0.62): f.ignite(c, 9.0, true)
			g.fx.burst(at + Vector3.UP * 0.5, 4, "#ff9a35", {"spd": 1.4, "up": 1.8, "g": -1.0, "size": 0.17, "glow": 2.5, "life": 0.45})
			for e in _near(p, 0.8): if _hit(e, 1.4, "fire", 0.7): e.burn = 2.5
			if l.hot <= 0.0: f.puff(at + Vector3.UP * 0.4, Color(0.95, 0.97, 1, 0.7), 2.0, 2.4, 2.0); return false
		"earth":
			if pr: smash(pr, d); if pr.kind == "wall": g.fx.burst(at, 20, "#8d8f93"); return false
			for c in f.around(at, 0.5): f.split(c, 1.0); f.wet[c] *= 0.4
			_break(p, 0.9)
			if l.step > 0.85:
				l.step -= 0.85; rock(p + side * randf_range(-0.35, 0.35), randf_range(0.45, 0.8) + l.gone * 0.035); g.arts.debris(at, 7, 0.7, 0.8); g._shake = maxf(g._shake, 0.12)
				if randi() % 2 == 0: f.puff(at + Vector3.UP * 0.2, Color(0.45, 0.36, 0.27, 0.5), 1.2, 1.2, 0.6)
			for e in _near(p, 0.9):
				if _hit(e, 1.7, "earth", 0.7): e.k = Vector3(d.x, 0, d.y) * 3.0; if not e.boss: e.vy = 6.0; e.air = maxf(e.get("air", 0.0), 0.05); e.daze = 0.9
	if l.gone < l.max: return true
	if l.kind == "earth":
		mark("mark_earth", p, 3.0, 9.0); for c in f.around(at, 1.25): f.split(c, 1.0)
		g.sfx.play("boom", 0.6); g.arts.debris(at, 18, 1.0, 1.1); g.vfx.ring(at, 3.0, "#f0c088", 0.45, {"deep": "#6a4020"})
	return false

func spike(p: Vector2, h: float, life: float, lean: Vector2) -> void:
	if spikes.size() > 220: return
	if not _meshes.has("ice"):
		var k := MeshKit.new(); var r := 0.15; var a := []
		for i in 6: a.append(Vector3(cos(TAU * i / 6) * r, 0, sin(TAU * i / 6) * r))
		for i in 6: var b: Vector3 = a[i]; var c: Vector3 = a[(i + 1) % 6]; var u := Vector3(0, 0.68, 0); k.quad(b, c, c * 0.8 + u, b * 0.8 + u, b + c, Color.WHITE); k.tri(b * 0.8 + u, c * 0.8 + u, Vector3(0.02, 1, 0.01), b + c, Color.WHITE)
		_meshes.ice = k.commit()
	var n := MeshInstance3D.new(); n.mesh = _meshes.ice; n.material_override = _ice; add_child(n); n.position = _up(p, -0.08); n.rotation = Vector3(lean.y * 0.6, randf() * TAU, -lean.x * 0.6) if lean != Vector2.ZERO else Vector3(0, randf() * TAU, randf_range(-0.1, 0.1)); n.scale = Vector3(0.01, 0.01, 0.01)
	spikes.append({"n": n, "t": 0.0, "h": h, "w": randf_range(0.9, 1.5) * (0.65 + h * 0.5), "life": life * randf_range(0.9, 1.15)})

## 땅에 남는 자국(mark_*)과 퍼지는 고리(ring_*). 그림은 openvfx.ai의 CC0 에셋
func mark(id: String, p: Vector2, size: float, life: float, glow := 0.0) -> void:
	if marks.size() > 40: marks[0].n.queue_free(); marks.pop_front()
	var ring := id.begins_with("ring")
	if not _paint.has(id):
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/mark.gdshader"); m.set_shader_parameter("tex", load("res://art/%s.png" % id)); m.set_shader_parameter("cells", 4.0 if ring else 1.0); m.set_shader_parameter("glow", glow); _paint[id] = m
	if not _meshes.has("flat"): var q := PlaneMesh.new(); q.size = Vector2.ONE; _meshes.flat = q
	var n := MeshInstance3D.new(); n.mesh = _meshes.flat; n.material_override = _paint[id]; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(n)
	var w := g.world; var up := Vector3(w.height(p.x - 0.5, p.y) - w.height(p.x + 0.5, p.y), 1.0, w.height(p.x, p.y - 0.5) - w.height(p.x, p.y + 0.5)).normalized(); var side := up.cross(Vector3.BACK).normalized() # 비탈에 맞춰 눕힌다
	n.transform = Transform3D(Basis(side, up, side.cross(up)) * Basis(Vector3.UP, 0.0 if ring else randf() * TAU) * Basis.from_scale(Vector3(size, 1, size)), _up(p, 0.3 if ring else 0.05 + randf() * 0.02)); marks.append({"n": n, "t": 0.0, "life": life, "ring": ring})

func _shards(at: Vector3, n: int) -> void:
	for i in n: _chunk(at + Vector3(randf_range(-0.3, 0.3), randf_range(0.3, 1.2), randf_range(-0.3, 0.3)), Vector3(randf_range(-4, 4), randf_range(1, 5), randf_range(-4, 4)), "shard")
	g.fx.burst(at + Vector3.UP * 0.6, 8, "#dff4ff", {"k": Fx.STAR, "spd": 3.0, "up": 3.0, "glow": 1.3, "size": 0.22}); g.sfx.play("shatter", 0.8)

func rock(p: Vector2, h: float) -> void:
	if not _meshes.has("rock0"): make_rocks()
	_rock_up(p, h)

func make_rocks() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	for i in 3: var k := MeshKit.new(); k.rock(Transform3D(Basis.from_euler(Vector3(0.2, i, 0.15)).scaled(Vector3(0.44, 0.95, 0.44)), Vector3.ZERO), "#8a7460", "#8a7460", rng); _meshes["rock%d" % i] = k.commit()

func _rock_up(p: Vector2, h: float) -> void:
	var n := MeshInstance3D.new(); n.mesh = _meshes["rock%d" % (randi() % 3)]; n.material_override = _stone; add_child(n); n.position = _up(p, -1.2); n.rotation.y = randf() * TAU; n.scale = Vector3.ONE * h * 1.35; g.world.block(p.x, p.y, 0.34)
	rocks.append({"n": n, "p": p, "t": 0.0, "h": h})

## 튀어 나가는 조각
func _chunk(at: Vector3, v: Vector3, kind: String) -> void: g.fx._p.append({"x": at, "v": v, "g": 11.0, "s": randf_range(0.18, 0.42), "l": randf_range(0.5, 1.1), "t": 0.0, "c": Color(0.42, 0.74, 1.15) if kind == "shard" else Color(Color(0.3, 0.17, 0.08) * randf_range(0.7, 1.4), 1.0), "k": Fx.SHARD if kind == "shard" else Fx.CHIP, "r": randf()})

# ── 번개 ─────────────────────────────────────
func thunder(at: Vector3, jumps: int) -> void:
	var first := {}; var far := 3.2
	for e in _near(_flat(at), 3.2): var d := Vector2(e.p.x - at.x, e.p.z - at.z).length(); if d < far: far = d; first = e
	var hit := Vector3(at.x, g.world.height(at.x, at.z), at.z) if first.is_empty() else first.a.position as Vector3
	_bolt([hit + Vector3(randf_range(-1, 1), 11, -1.5), hit], 0.34); g.sfx.play("thunder", 0.6); g._shake = maxf(g._shake, 0.18); g.fx.burst(hit + Vector3.UP * 0.3, 18, "#a8c0ff", {"k": Fx.STREAK, "spd": 8.0, "up": 7.0, "size": 0.13, "glow": 2.4, "life": 0.4, "g": 14.0}); g.vfx.flash(hit + Vector3.UP * 0.5, 1.9, "#7088ff", 0.12); g.fx.burst(hit, 5, "#3a3a48", {"k": Fx.DUST, "r": 0.6, "spd": 0.8, "up": 1.4, "size": 0.8, "life": 1.0, "g": -0.6, "a": 0.45}); _break(_flat(hit), 1.0)
	var k := f.at(hit.x, hit.z); mark("ring_bolt", _flat(hit), 4.2, 0.55, 2.2)
	if k >= 0 and f.wet[k] < 0.12 and f.ice[k] < 0.3: mark("mark_stone", _flat(hit), 1.8, 7.0)
	if k >= 0 and f.wet[k] < 0.12: for c in f.around(hit, 0.9): f.burnt[c] = 1.0; f.act[c] = true
	for w in whirls: if w.kind == "water" and w.froze <= 0.0 and _flat(hit).distance_to(w.p) < 6.0: w.shock = 3.5; say("bolt", "번개 품은 회오리"); _bolt([hit + Vector3.UP * 7, _up(w.p, 3)], 0.3)
	var pool := f.wetland(k); var done := [] # 물이 이어진 곳에는 전기가 모두 퍼진다
	if pool.size() > 3:
		var set := {}
		for c in pool: f.shock[c] = 1.0; set[c] = true
		for e in g.mobs: if e.dead <= 0.0 and not e.hide and set.has(f.at(e.p.x, e.p.z)): done.append(e.a.get_instance_id()); e.daze = 1.0; g.damage(e, 1.9, false); g.fx.burst(e.a.position + Vector3.UP * 0.6, 8, "#c8d8ff", {"glow": 2.8, "life": 0.3})
	if first.is_empty(): return
	var e := first; var mul := 2.0
	for i in jumps: # 가까운 적에게 옮겨붙는다
		if not e.a.get_instance_id() in done: done.append(e.a.get_instance_id()); e.daze = 0.5; g.damage(e, mul, false)
		mul *= 0.82; var next := {}; var gap := 5.5
		for o in g.mobs: if o.dead <= 0.0 and not o.hide and not o.a.get_instance_id() in done: var d := Vector2(o.p.x - e.p.x, o.p.z - e.p.z).length(); if d < gap: gap = d; next = o
		if next.is_empty(): break
		_bolt([e.a.position + Vector3.UP * 0.7, next.a.position + Vector3.UP * 0.7], 0.3); e = next

func _bolt(ends: Array, life: float) -> void:
	var n := MeshInstance3D.new(); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.material_override = _spark(); add_child(n)
	var l := OmniLight3D.new(); l.light_color = Color("#a8b8ff"); l.omni_range = 9.0; l.light_energy = 5.0; l.position = (ends[1] as Vector3) + Vector3.UP; n.add_child(l)
	_bolts.append({"n": n, "l": l, "ends": ends, "t": 0.0, "next": 0.0, "life": life})

func _spark() -> ShaderMaterial:
	if not _paint.has("bolt"): var m := ShaderMaterial.new(); m.shader = load("res://shaders/bolt.gdshader"); _paint.bolt = m
	return _paint.bolt

func _zig(b: Dictionary) -> void:
	var v := PackedVector3Array(); var c := PackedVector2Array(); var right := g.cam.global_basis.x
	var run := func(a: Vector3, z: Vector3, wide: float, rough: float) -> Array:
		var n := maxi(3, int(a.distance_to(z) / 0.55)); var pts := [a]
		for i in range(1, n): pts.append(a.lerp(z, i / float(n)) + Vector3(randf_range(-1, 1), randf_range(-0.6, 0.6), randf_range(-0.5, 0.5)) * rough)
		pts.append(z)
		for i in n: # 한 줄기: 가운데는 희고 바깥은 푸르게 번진다
			var d: Vector3 = pts[i + 1] - pts[i]; var s := d.cross(g.cam.global_basis.z).normalized() * wide * 2.0; var o := d * 0.06
			for q: Array in [[pts[i] - s - o, 0.0], [pts[i] + s - o, 1.0], [pts[i + 1] + s + o, 1.0], [pts[i] - s - o, 0.0], [pts[i + 1] + s + o, 1.0], [pts[i + 1] - s + o, 0.0]]: v.append(q[0]); c.append(Vector2(0.5, q[1]))
		return pts
	var main: Array = run.call(b.ends[0], b.ends[1], 0.1, 0.32)
	for i in 3: var s: Vector3 = main[randi() % main.size()]; run.call(s, s + right * randf_range(-2, 2) * 0.8 + Vector3.DOWN * randf_range(0.2, 1.4), 0.045, 0.2)
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_TEX_UV] = c; var mesh := ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); b.n.mesh = mesh

# ── 떠 있는 칼 ───────────────────────────────
func _hot() -> ShaderMaterial:
	if not _paint.has("hot"): var m := ShaderMaterial.new(); m.shader = load("res://shaders/hot.gdshader"); _paint.hot = m
	return _paint.hot

func _blades(kind: String, n: int) -> void:
	g.vfx.sigil(g.pos, 2.4, INFO[kind].c, 1.0, 3.0 if kind == "ice" else 5.0, 1.6)
	if not _meshes.has("blade"):
		var k := MeshKit.new(); var w := Color.WHITE # 끝으로 갈수록 좁아지는 칼날, 휜 코등이, 손잡이
		for s: float in [-1.0, 1.0]:
			for u: float in [-1.0, 1.0]:
				var hint := Vector3(s, u, 0.1); var edge := [Vector3(s * 0.13, 0, -0.42), Vector3(s * 0.10, 0, 0.0), Vector3(s * 0.145, 0, 0.55), Vector3(0, 0, 1.15)]; var mid := [Vector3(0, u * 0.045, -0.42), Vector3(0, u * 0.04, 0.0), Vector3(0, u * 0.045, 0.55), Vector3(0, 0, 1.15)]
				for q in 2: k.quad(edge[q], mid[q], mid[q + 1], edge[q + 1], hint, w)
				k.tri(edge[2], mid[2], edge[3], hint, w)
			k.tube(Vector3(0, 0, -0.45), Vector3(s * 0.24, 0, -0.40), 0.05, 0.045, w, 6); k.tube(Vector3(s * 0.24, 0, -0.40), Vector3(s * 0.34, 0, -0.28), 0.045, 0.008, w, 6)
		k.tube(Vector3(0, 0, -0.45), Vector3(0, 0, -0.78), 0.035, 0.035, w, 6); k.tube(Vector3(0, 0, -0.76), Vector3(0, 0, -0.86), 0.055, 0.04, w, 6, true); _meshes.blade = k.commit()
	for i in n:
		var m := MeshInstance3D.new(); m.mesh = _meshes.blade; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m)
		if kind == "ice": m.material_override = _ice
		else: m.material_override = _hot()
		g.vfx.trail(m, "#ff8a2a" if kind == "fire" else "#a8dcff", 0.3, 0.2, 0.7)
		blades.append({"n": m, "kind": kind, "i": i, "of": n, "t": 0.0, "fly": false, "v": Vector3.ZERO, "to": Vector3.ZERO})
	g.sfx.play("flare" if kind == "fire" else "cast")

func _blade(b: Dictionary, dt: float) -> bool:
	b.t += dt; var n: MeshInstance3D = b.n; var wait: float = (1.0 if b.kind == "fire" else 0.55) + b.i * 0.11; var me := g.hero.position
	if not b.fly:
		var grow := minf(1.0, b.t * 4.0)
		if b.kind == "fire": # 주인공을 두르고 도는 불꽃 칼
			var a: float = TAU * b.i / b.of + b.t * 3.2; var r := 2.7 * grow; n.position = me + Vector3(cos(a) * r, 0.75 + sin(a * 2.0) * 0.08, sin(a) * r); n.basis = Basis(Vector3.UP, atan2(-sin(a), cos(a))) * Basis(Vector3.RIGHT, -0.62) * Basis(Vector3.BACK, b.t * 2.0); n.scale = Vector3.ONE * maxf(0.01, grow)
			for e in _near(_flat(n.position), 0.7): if _hit(e, 0.7, "ring", 0.5): e.burn = 2.0
			if randf() < dt * 30.0: g.fx.burst(n.position, 1, "#ff8a3c", {"k": Fx.GLOW, "spd": 0.4, "up": 1.4, "g": -1.0, "size": 0.17, "glow": 2.3, "life": 0.5})
		else: # 등 뒤에 부채꼴로 떠오르는 얼음 칼
			var d: Vector3 = g.aim().dir; var s := Vector3(d.z, 0, -d.x); var o: float = b.i - (b.of - 1) / 2.0; var c := g.cam.global_basis; var lean := (c.y + c.x * o * 0.3).normalized(); n.position = me - d * 0.3 + c.x * o * 0.62 + Vector3.UP * (1.9 - absf(o) * 0.2) * grow; n.basis = Basis(lean.cross(c.z).normalized(), c.z, lean) * Basis.from_scale(Vector3.ONE * maxf(0.01, grow) * 0.95)
		if b.t > wait:
			b.fly = true; var a := g.aim(); var near := _near(_flat(a.at), 4.5); var at: Vector3 = near[b.i % near.size()].p if near else _reach(a.at, 9.0) + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)); b.to = Vector3(at.x, g.world.height(at.x, at.z) + 0.25, at.z); b.v = (b.to - n.position).normalized() * 21.0; b.far = n.position.distance_to(b.to); g.sfx.play("shoot", 0.7)
		return true
	n.position += b.v * dt; b.far -= 21.0 * dt; n.look_at(n.position - b.v); var p := _flat(n.position); g.fx.burst(n.position, 1, "#ff9a40" if b.kind == "fire" else "#dff4ff", {"spd": 0.3, "up": 0.3, "g": 0.0, "size": 0.12, "glow": 2.2, "life": 0.3}); var pr := prop_at(p, 0.5) if n.position.y < me.y + 1.4 else {}
	if b.far > 0.0 and pr.is_empty(): return true
	if pr: smash(pr, Vector2(b.v.x, b.v.z).normalized())
	var at := _up(p)
	if b.kind == "ice":
		_shards(at, 12); g.vfx.ring(at, 1.9, "#a8e0ff", 0.35, {"deep": "#2a6ab0"}); g.vfx.flash(at + Vector3.UP * 0.5, 2.0, "#b8e4ff", 0.15); for i in 5: var q := Vector2.from_angle(i * TAU / 5 + randf()) * 0.55; spike(p + q, randf_range(0.6, 1.1), 2.6, q * 0.9)
		_freeze_whirls(p); _break(p, 0.8)
		mark("mark_ice", p, 2.0, 7.0); for c in f.around(at, 1.1): f.chill(c, 0.95)
		for e in _near(p, 1.1): g.damage(e, 1.1, false); freeze(e, 1.6)
	else:
		g.vfx.blast(at + Vector3.UP * 0.3, 0.95, "#ff8a2a", "#3a1a14", 0.42); g.vfx.ring(at, 1.8, "#ffb050", 0.3); g.fx.burst(at + Vector3.UP * 0.3, 10, "#ff9a40", {"k": Fx.STREAK, "spd": 6.0, "up": 6.0, "size": 0.12, "glow": 2.2, "life": 0.45, "g": 12.0}); g.sfx.play("flare", 0.8)
		mark("mark_lava", p, 1.9, 8.0, 2.4); for c in f.around(at, 0.9): f.ignite(c, 5.0, true); f.burnt[c] = 1.0
		for e in _near(p, 1.3): g.damage(e, 1.0, false); e.burn = 3.0
	return false

# ── 적에게 남은 마법 ───────────────────────────
## 얼거나 휩쓸려 스스로 움직이지 못하면 참
func hold(e: Dictionary, dt: float) -> bool:
	if e.hide: return false
	var k := f.at(e.p.x, e.p.z); var a: Actor = e.a; var froze: float = e.get("froze", 0.0); var daze: float = e.get("daze", 0.0); var air: float = e.get("air", 0.0)
	var flow := Vector2(f.vx[k], f.vz[k]) if k >= 0 and f.wet[k] > 0.3 and f.ice[k] < 0.3 else Vector2.ZERO
	if froze <= 0.0 and flow.length() > 0.3 and not e.boss:
		e.flood = e.get("flood", 0.0) + dt # 처음엔 버티다가 균형을 잃으면 떠내려간다
		var firm: float = 0.3 + e.d.r * 0.5; var give := 0.12 if e.flood < firm else 0.85
		if e.flood >= firm: e.daze = 0.35; daze = 0.35; _hit(e, 0.45, "flood", 0.45)
		e.k = Vector3(flow.x, 0, flow.y) * 9.0 * give
	else: e.flood = maxf(0.0, e.get("flood", 0.0) - dt * 2.0)
	if air > 0.0 or e.get("vy", 0.0) > 0.0: e.vy = e.get("vy", 0.0) - 15.0 * dt if not _in_whirl(e) else 0.0; air = maxf(0.0, air + e.vy * dt); e.air = air; a.lift(air); if air <= 0.0: e.vy = 0.0; a.lift(0.0)
	e.froze = maxf(0.0, froze - dt); e.daze = maxf(0.0, daze - dt)
	if froze > 0.0 and e.froze <= 0.0: _shards(a.position, 7)
	var wet := k >= 0 and f.wet[k] > 0.3
	var base: Array = e.d.get("dye", [Color.WHITE, 0.0]); a.tint(Color(0.62, 0.9, 1.3) if froze > 0.0 else Color(1.5, 0.55, 0.16) if e.burn > 0.0 else Color(0.45, 0.7, 1.1) if wet and e.flood > 0.0 else base[0], 0.8 if froze > 0.0 else 0.7 if e.burn > 0.0 else 0.35 if wet and e.flood > 0.0 else base[1])
	a.rotation.z = lerpf(a.rotation.z, clampf(-e.k.x * 0.12, -0.7, 0.7) if daze > 0.0 or e.flood > 0.0 else 0.0, minf(1.0, dt * 10.0))
	if e.boss or froze <= 0.0 and daze <= 0.0: return false
	e.state = "chase" if e.state == "wind" else e.state; e.atk = 0.0; e.p += e.k * dt; e.k *= 1.0 - minf(1.0, dt * 5.0); e.p = g.world.collide(e.p, e.d.r, e.kind == "bat"); a.position = Vector3(e.p.x, g.world.height(e.p.x, e.p.z), e.p.z); e.hit = maxf(0.0, e.hit - dt * 6.0); a.flash(e.hit * 0.8)
	return true

func _in_whirl(e: Dictionary) -> bool: return whirls.any(func(w: Dictionary) -> bool: return w.froze <= 0.0 and Vector2(e.p.x, e.p.z).distance_to(w.p) < 2.8)

# ── 매 프레임 ────────────────────────────────
func tick(dt: float) -> void:
	_t += dt; label_t = maxf(0.0, label_t - dt); seen = maxf(0.0, seen - dt); for k: String in cds: cds[k] = maxf(0.0, cds[k] - dt)
	if _hurts.size() > 300: _hurts.clear()
	var yard := not g.here() and _flat(g.pos).distance_to(YARD) < 9.0 and g.started
	if yard and not _told: _told = true; g.hud.toast("마법 연습터  ·  숫자 3~8, 길게 누르면 큰 마법")
	if held != "":
		if g.busy(): clear()
		else: charge += dt; g._shoot = maxf(g._shoot, 0.45); var a := g.aim(); g.face = atan2(a.dir.x, a.dir.z)
	_ring.visible = held != ""
	if _ring.visible: # 발밑의 마법 고리. 다 차면 밝아진다
		var full := charge >= HOLD; var s := 0.9 + minf(1.0, charge / HOLD) * 1.1; _ring.position = g.hero.position + Vector3.UP * 0.34; _ring.scale = Vector3(s, 1, s); _ring.set_instance_shader_parameter("prog", 0.5); _ring.set_instance_shader_parameter("tint", Vfx.hue(INFO[held].c, 1.0 if not full else 1.5)); _ring.set_instance_shader_parameter("arc", Vector4(3.0 if not full else 6.0, 1.0 if not full else 3.0, 0.1 if not full else 0.4, 0))
		if full and not _full: g.vfx.ring(g.pos, 2.6, INFO[held].c, 0.35); g.vfx.flash(g.arts.chest(1.1), 1.4, INFO[held].c, 0.18)
		_full = full
		if randf() < dt * 34.0: var a := randf() * TAU; g.fx.burst(g.hero.position + Vector3(cos(a) * s, 0.2, sin(a) * s), 1, INFO[held].c, {"k": Fx.GLOW, "spd": 0.1, "up": 2.0, "g": -1.0, "size": 0.15, "glow": 2.2, "life": 0.6})
	for q: Array in _later.duplicate(): q[0] -= dt; if q[0] <= 0.0: _later.erase(q); q[1].call()
	jets = jets.filter(func(j: Dictionary) -> bool: return _jet(j, dt)); drops = drops.filter(func(q: Dictionary) -> bool: return _drop(q, dt)); lines = lines.filter(func(l: Dictionary) -> bool: return _line(l, dt))
	for w in whirls.duplicate(): if not _whirl(w, dt): whirls.erase(w)
	for b in blades.duplicate(): if not _blade(b, dt): b.n.queue_free(); blades.erase(b)
	for s in spikes.duplicate():
		s.t += dt; var up := minf(1.0, s.t * 9.0) * (1.0 + 0.12 * maxf(0.0, 1.0 - s.t * 4.0)); var left: float = s.life - s.t; s.n.scale = Vector3(s.w, s.h * up, s.w); s.n.set_instance_shader_parameter("fade", clampf(left * 2.0, 0.0, 1.0))
		if left <= 0.0: if randf() < 0.3: _chunk(s.n.position + Vector3.UP * 0.4, Vector3(randf_range(-1, 1), 1, randf_range(-1, 1)), "shard")
		if left <= 0.0: s.n.queue_free(); spikes.erase(s)
	for r in rocks.duplicate():
		r.t += dt; var up := minf(1.0, r.t * 7.0) - clampf((r.t - 7.0) / 1.2, 0.0, 1.0); r.n.position.y = g.world.height(r.p.x, r.p.y) - 1.2 + up * (0.95 + r.h * 0.35)
		if r.t > 8.2: g.world.unblock(r.p.x, r.p.y, 0.34); r.n.queue_free(); rocks.erase(r)
	for q in marks.duplicate():
		q.t += dt; var t: float = q.t / q.life; q.n.set_instance_shader_parameter("age", t); q.n.set_instance_shader_parameter("fade", 1.0 if q.ring else clampf((1.0 - t) * 3.0, 0.0, 1.0))
		if t >= 1.0: q.n.queue_free(); marks.erase(q)
	for b in _bolts.duplicate():
		b.t += dt; b.next -= dt
		if b.next <= 0.0: b.next = 0.05; _zig(b); b.l.light_energy = randf_range(2.0, 6.0)
		if b.t > b.life: b.n.queue_free(); _bolts.erase(b)
	for p in props:
		if p.kind != "fence": continue
		if p.broken:
			p.t += dt
			if p.t > 25.0 and _flat(g.pos).distance_to((p.a + p.b) / 2) > 2.0: _raise(p) # 누군가 다시 세워 둔다
		else:
			p.ice = maxf(0.0, p.ice - dt); p.push = maxf(0.0, p.push - dt * 12.0); var hot := false
			for i in 3: var q: Vector2 = (p.a as Vector2).lerp(p.b, i / 2.0); var k := f.at(q.x, q.y); hot = hot or f.fire[k] > 0.4
			if hot: p.burn += dt; g.fx.burst(_up((p.a as Vector2).lerp(p.b, randf()), 0.8), 1, "#ff9a35", {"spd": 0.3, "up": 1.5, "g": -1.0, "size": 0.14, "glow": 2.4, "life": 0.5}); if p.burn > 3.5: smash(p, Vector2.ZERO)
	_draw_foam()

## 물줄기의 물결과 거품
func _draw_foam() -> void:
	var n := 0
	for q in drops:
		if n >= 418: break
		var w: float = minf(1.0, q.t * 6.0) * clampf((q.life - q.t) * 3.0, 0.0, 1.0); var y: float = 0.16 + q.h * 0.9 + absf(sin(q.r * 20.0 + q.t * 9.0)) * 0.22
		_foam.set_instance_transform(n, Transform3D(Basis().scaled(Vector3.ONE * (0.5 + q.r * 0.45) * w), _up(q.p, y))); _foam.set_instance_color(n, [Color(0.06, 0.33, 0.62, 0.85), Color(0.16, 0.55, 0.85, 0.85), Color(0.85, 0.97, 1.0, 0.9)][int(q.r * 2.99)]); _foam.set_instance_custom_data(n, Color(q.r, 0.5, 0, 0)); n += 1
	_foam.visible_instance_count = n
