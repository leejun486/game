class_name Field
extends Node3D
## 땅을 0.5m 칸으로 나눠 불, 물, 얼음, 그을음, 물살을 계산한다. 마법은 이 칸을 바꾸고, 풀과 땅 그림은 이 칸을 보고 변한다.

const N := 320; const CELL := 0.5; const BEAT := 0.1
const MAX_FIRE := 420; const MAX_PUFF := 260
const SIDES := [1, -1, N, -N]

var g: Game
var fire := PackedFloat32Array(); var wet := PackedFloat32Array(); var ice := PackedFloat32Array(); var burnt := PackedFloat32Array(); var heat := PackedFloat32Array()
var fuel := PackedFloat32Array(); var gen := PackedFloat32Array(); var vx := PackedFloat32Array(); var vz := PackedFloat32Array(); var dug := PackedFloat32Array(); var shock := PackedFloat32Array()
var act := {}; var burning := 0; var origin := Vector2(-80, -80)
var _quiet := 0.0 # 김 소리가 겹치지 않게
var steams := 0 # 지금까지 물과 열이 만난 횟수
var _place: Place; var _acc := 0.0
var _a := Image.create_empty(N, N, false, Image.FORMAT_RGBA8); var _b := Image.create_empty(N, N, false, Image.FORMAT_RGBA8); var _ta: ImageTexture; var _tb: ImageTexture
var _flames: MultiMesh; var _puffs: MultiMesh; var _puff: Array[Dictionary] = []; var _lights: Array[OmniLight3D] = []

func setup(game: Game) -> void:
	g = game; _ta = ImageTexture.create_from_image(_a); _tb = ImageTexture.create_from_image(_b)
	_blank(); _flames = _sheet("flame", MAX_FIRE); _puffs = _sheet("puff", MAX_PUFF)
	for m in g.world.soils: m.set_shader_parameter("field_a", _ta); m.set_shader_parameter("field_b", _tb); m.set_shader_parameter("field_o", Vector4(origin.x, origin.y, 1, 0))
	for i in 3: var l := OmniLight3D.new(); l.light_color = Color("#ff8a3a"); l.omni_range = 8.0; l.visible = false; add_child(l); _lights.append(l)

func _blank() -> void:
	for n: String in ["fire", "wet", "ice", "burnt", "heat", "fuel", "gen", "vx", "vz", "dug", "shock"]: var p := PackedFloat32Array(); p.resize(N * N); p.fill(-1.0 if n == "fuel" else 0.0); set(n, p)
	act.clear(); burning = 0; _a.fill(Color(0, 0, 0, 0)); _b.fill(Color(0.5, 0.5, 0, 0)); _ta.update(_a); _tb.update(_b)
	if _flames: _flames.visible_instance_count = 0

func _sheet(shader: String, count: int) -> MultiMesh:
	var q := QuadMesh.new(); q.size = Vector2.ONE; var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = q; mm.instance_count = count; mm.visible_instance_count = 0
	var node := MultiMeshInstance3D.new(); node.multimesh = mm; var m := ShaderMaterial.new(); m.shader = load("res://shaders/%s.gdshader" % shader); node.material_override = m; node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; node.custom_aabb = AABB(Vector3(-100, -20, -100), Vector3(700, 60, 200)); add_child(node); return mm

# ── 칸 ───────────────────────────────────────
func at(x: float, z: float) -> int:
	var i := floori((x - origin.x) / CELL); var j := floori((z - origin.y) / CELL)
	return j * N + i if i > 0 and j > 0 and i < N - 1 and j < N - 1 else -1
func spot(k: int) -> Vector2: return origin + Vector2(k % N + 0.5, k / N + 0.5) * CELL
func spot3(k: int) -> Vector3: var p := spot(k); return Vector3(p.x, g.world.height(p.x, p.y), p.y)
func read(layer: PackedFloat32Array, p: Vector3) -> float: var k := at(p.x, p.z); return layer[k] if k >= 0 else 0.0
## 둘레 r 안의 칸들
func around(p: Vector3, r: float) -> Array[int]:
	var out: Array[int] = []; var n := ceili(r / CELL)
	for j in range(-n, n + 1):
		for i in range(-n, n + 1):
			if Vector2(i, j).length() * CELL <= r: var k := at(p.x + i * CELL, p.z + j * CELL); if k >= 0: out.append(k)
	return out
func _fuel(k: int) -> float:
	if fuel[k] < 0.0:
		var p := spot(k); var w := g.world; var v := 0.0
		if Grove.at(p.x): v = 1.6
		elif not Deep.under(p.x) and p.length() > 6.2 and Vector2(p.x - World.POND.x, p.y - World.POND.z).length() > World.POND_R - 0.4: v = lerpf(3.0, 0.0, smoothstep(0.25, 0.5, w.dirt(p.x, p.y)))
		fuel[k] = v * randf_range(0.75, 1.25)
	return fuel[k]

func ignite(k: int, far: float, strong := false) -> bool:
	if k < 0: return false
	if wet[k] > 0.12: _hiss(k, wet[k]); wet[k] = maxf(0.0, wet[k] - (0.5 if strong else 0.2)); act[k] = true; return false
	if ice[k] > 0.1: ice[k] = maxf(0.0, ice[k] - 0.6); wet[k] = minf(1.0, wet[k] + 0.25); act[k] = true; return false
	if burning >= MAX_FIRE - 20 or burnt[k] > 0.55 and not strong: return false
	if _fuel(k) <= 0.15:
		if not strong: return false
		fuel[k] = 0.5 # 맨땅에서는 마법의 불만 잠깐 탄다
	if fire[k] <= 0.0: burning += 1
	fire[k] = maxf(fire[k], 0.35); gen[k] = maxf(gen[k], far); act[k] = true; return true

func soak(k: int, v: float, flow := Vector2.ZERO) -> void:
	if k < 0: return
	if fire[k] > 0.05 or heat[k] > 0.25: _hiss(k, fire[k] + heat[k]); _out(k); heat[k] = maxf(0.0, heat[k] - 0.5)
	wet[k] = maxf(wet[k], v); act[k] = true
	if flow != Vector2.ZERO: vx[k] = flow.x; vz[k] = flow.y

func chill(k: int, v: float) -> void:
	if k < 0: return
	if fire[k] > 0.05 or heat[k] > 0.25: _hiss(k, 0.6); _out(k); heat[k] = 0.0; wet[k] = maxf(wet[k], 0.2); act[k] = true; return
	ice[k] = maxf(ice[k], minf(1.0, v * (1.5 if wet[k] > 0.15 else 1.0))); vx[k] = 0.0; vz[k] = 0.0; act[k] = true

func split(k: int, v: float) -> void:
	if k >= 0: dug[k] = maxf(dug[k], v); _out(k); act[k] = true

func _out(k: int) -> void:
	if fire[k] > 0.0: fire[k] = 0.0; burning -= 1

## 뜨거운 곳과 물이 닿은 바로 그 칸에서만 김이 난다
func _hiss(k: int, v: float) -> void:
	if Time.get_ticks_msec() * 0.001 > _quiet: _quiet = Time.get_ticks_msec() * 0.001 + 0.9; g.sfx.play("steam", 0.7)
	steams += 1; var p := spot3(k)
	if randf() < 0.3 + v * 0.3: puff(p + Vector3(randf_range(-0.2, 0.2), 0.2, randf_range(-0.2, 0.2)), Color(0.9, 0.95, 1.0, 0.5), randf_range(0.7, 1.3) * (0.7 + v * 0.5), randf_range(1.4, 2.6), 1.5 + v, Vector2(vx[k], vz[k]) * 1.6)

## 젖어 이어진 칸들을 따라 퍼진다
func wetland(k: int, most := 900) -> Array[int]:
	var out: Array[int] = []
	if k < 0 or wet[k] < 0.12: return out
	var seen := {k: true}; out.append(k); var i := 0
	while i < out.size() and out.size() < most:
		for s: int in SIDES:
			var n := out[i] + s
			if n > 0 and n < N * N and not seen.has(n) and wet[n] >= 0.12 and ice[n] < 0.5: seen[n] = true; out.append(n)
		i += 1
	return out

func puff(p: Vector3, c: Color, size: float, life: float, rise: float, drift := Vector2.ZERO) -> void:
	if _puff.size() < MAX_PUFF: _puff.append({"p": p, "c": c, "s": size, "l": life, "t": 0.0, "u": rise, "d": drift, "r": randf()})

func breeze() -> Vector2: return Vector2(-0.35, 0.12) * (0.6 + g.weather.wind * 2.0)

# ── 매 프레임 ────────────────────────────────
func tick(dt: float) -> void:
	var here := g.here()
	if here != _place: # 지역을 옮기면 땅을 새로 깐다
		_place = here; origin = Vector2(-80, -80) if here == null else Vector2(roundf(here.start.x) - 80.0, roundf(here.start.y) - 80.0); _blank()
		for m in g.world.soils: m.set_shader_parameter("field_o", Vector4(origin.x, origin.y, 1, 0))
	_acc = minf(_acc + dt, 0.3)
	while _acc >= BEAT: _acc -= BEAT; _beat()
	var w := breeze(); var n := 0
	for q in _puff.duplicate():
		q.t += dt
		if q.t > q.l: _puff.erase(q); continue
		q.p += Vector3(w.x + q.d.x, q.u, w.y + q.d.y) * dt; q.u *= 1.0 - dt * 0.5; q.d *= 1.0 - minf(1.0, dt * 1.5)
		var f: float = q.t / q.l; _puffs.set_instance_transform(n, Transform3D(Basis().scaled(Vector3.ONE * q.s * (0.5 + f * 1.3)), q.p)); _puffs.set_instance_color(n, Color(q.c, q.c.a * minf(1.0, f * 6.0) * (1.0 - f))); _puffs.set_instance_custom_data(n, Color(q.r, f, 0, 0)); n += 1
	_puffs.visible_instance_count = n

func _beat() -> void:
	if act.is_empty(): return
	var air := breeze(); var rain: float = g.weather.rain if _place == null else 0.0; var catch: float = (0.16 + g.weather.wind * 0.1) * (1.0 - rain * 0.9) * (0.35 if g.weather.cover > 0.4 and _place == null else 1.0) * [1.0, 1.2, 1.35, 0.8][g.weather.season()]
	var n := 0; var mid: Array[Vector3] = []; var lit: Array[int] = []
	for k: int in act.keys():
		var f := fire[k]
		if f > 0.0:
			fuel[k] = maxf(0.0, _fuel(k) - BEAT * (1.0 + rain)); f = minf(1.0, f + 0.14) if fuel[k] > 0.0 else f - 0.16; heat[k] = 1.0; burnt[k] = minf(1.0, burnt[k] + 0.07)
			if f > 0.5 and gen[k] > 0.0:
				for s: int in SIDES:
					var with := air.dot(Vector2(s, 0) if absi(s) == 1 else Vector2(0, signi(s))) # 바람을 따라 더 잘 번진다
					if randf() < catch * (1.0 + with * 1.1) and fire[k + s] <= 0.0 and burnt[k + s] < 0.3 and _fuel(k + s) > 0.5: lit.append(k + s); lit.append(int(gen[k]) - 1)
			if f <= 0.0: fire[k] = 0.0; burning -= 1
			else: fire[k] = f
			if n < MAX_FIRE:
				var p := spot3(k); var r := fposmod(k * 0.6180339, 1.0); var tall := 0.75 + r * 0.95
				_flames.set_instance_transform(n, Transform3D(Basis().scaled(Vector3(0.85 + r * 0.35, tall * (0.45 + f * 0.75), 1)), p + Vector3((r - 0.5) * 0.3, -0.06, (fposmod(r * 7.0, 1.0) - 0.5) * 0.3))); _flames.set_instance_custom_data(n, Color(r, f, 0, 0)); n += 1
				if k % 29 == 0: mid.append(p)
			if randf() < 0.035: var p := spot3(k); puff(p + Vector3.UP * 0.9, Color(0.13, 0.12, 0.13, 0.42), randf_range(0.8, 1.5), randf_range(1.6, 3.0), 1.7)
			if randf() < 0.03: g.fx.burst(spot3(k) + Vector3.UP * 0.5, 1, "#ffb050", {"spd": 0.7, "up": 2.2, "g": -0.6, "size": 0.06, "glow": 2.6, "life": 1.1})
		else:
			heat[k] = maxf(0.0, heat[k] - 0.025)
			if heat[k] > 0.25 and wet[k] > 0.1: _hiss(k, 0.3); heat[k] -= 0.2
			burnt[k] = maxf(0.0, burnt[k] - 0.0022)
			if burnt[k] <= 0.02 and fuel[k] >= 0.0 and heat[k] <= 0.0: fuel[k] = -1.0; gen[k] = 0.0 # 풀이 다시 자랐다
		if ice[k] > 0.0:
			ice[k] = maxf(0.0, ice[k] - 0.011)
			if ice[k] < 0.3 and ice[k] > 0.0: wet[k] = maxf(wet[k], 0.13) # 녹으면 젖는다
		elif wet[k] > 0.0: wet[k] = maxf(0.0, wet[k] - 0.0065 * (1.0 - rain * 0.8))
		vx[k] *= 0.94; vz[k] *= 0.94; dug[k] = maxf(0.0, dug[k] - 0.0045); shock[k] = maxf(0.0, shock[k] - 0.13)
		var i := k % N; var j := k / N; _a.set_pixel(i, j, Color(fire[k], wet[k], ice[k], burnt[k])); _b.set_pixel(i, j, Color(vx[k] * 0.5 + 0.5, vz[k] * 0.5 + 0.5, dug[k], shock[k]))
		if fire[k] + wet[k] + ice[k] + burnt[k] + heat[k] + dug[k] + shock[k] <= 0.001: act.erase(k); _a.set_pixel(i, j, Color(0, 0, 0, 0)); _b.set_pixel(i, j, Color(0.5, 0.5, 0, 0))
	for i in range(0, lit.size(), 2): ignite(lit[i], lit[i + 1])
	_flames.visible_instance_count = n; _ta.update(_a); _tb.update(_b)
	for i in 3:
		_lights[i].visible = burning > 0 and i < mid.size()
		if _lights[i].visible: _lights[i].position = mid[i * mid.size() / 3] + Vector3.UP * 1.3; _lights[i].light_energy = randf_range(0.9, 1.3)
	# 불 위의 적은 불붙고, 젖은 적은 불이 꺼진다
	for e in g.mobs:
		if e.dead > 0.0 or e.hide: continue
		var k := at(e.p.x, e.p.z)
		if k < 0: continue
		if fire[k] > 0.3: e.burn = maxf(e.burn, 1.6)
		elif wet[k] > 0.3 and e.burn > 0.0: e.burn = 0.0; _hiss(k, 0.8)
