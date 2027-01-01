class_name Foes
extends RefCounted
## 수로와 뿌리숲 몬스터의 버릇: 뛰어드는 물방울이, 물을 뱉는 개구리, 덮치고 달아나는 박쥐, 땅을 내리치는 석상,
## 굴러오는 밤송이, 포자를 뿌리는 포자갓, 불꽃을 날리고 자리를 옮기는 등불 도깨비, 뿌리를 솟게 하는 그루터기 정령

var g: Game
var bolts: Array[Dictionary] = []; var clouds: Array[Dictionary] = []; var spikes: Array[Dictionary] = []
var _ball: SphereMesh; var _mat: StandardMaterial3D; var _hot: StandardMaterial3D; var _spike: ArrayMesh; var _wood: StandardMaterial3D; var _disc: ImageTexture = Boss._paint(true); var _lane: ImageTexture = Boss._paint(false)

func _init(game: Game) -> void:
	g = game; _ball = SphereMesh.new(); _ball.radius = 0.2; _ball.height = 0.4; _ball.radial_segments = 8; _ball.rings = 4; _mat = StandardMaterial3D.new(); _mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; _mat.albedo_color = Color(0.5, 1.3, 1.7)
	_hot = _mat.duplicate(); _hot.albedo_color = Color(3.0, 1.4, 0.4); _wood = StandardMaterial3D.new(); _wood.vertex_color_use_as_albedo = true; var k := MeshKit.new()
	for i in 7: var a := i * 2.4; var q := 0.0 if i == 0 else 0.55; var b := Vector3(cos(a) * q, -0.2, sin(a) * q); var t := Vector3(cos(a) * q * 1.5, 1.9 if i == 0 else 1.1 + 0.2 * (i % 3), sin(a) * q * 1.5); k.tube(b, b.lerp(t, 0.6), 0.2, 0.13, MeshKit.col("#6b4a52"), 6); k.tube(b.lerp(t, 0.6), t, 0.13, 0.0, MeshKit.col("#d8a088"), 6)
	_spike = k.commit()

func _shot(from: Vector3, dir: Vector3, v: float, dmg: float, hot: bool) -> void:
	var m := MeshInstance3D.new(); m.mesh = _ball; m.material_override = _hot if hot else _mat; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.add_child(m); m.position = from; bolts.append({"m": m, "v": dir * v, "t": 2.0, "dmg": dmg, "c": "#ffb050" if hot else "#9fe4ff"})

## 땅에서 뿌리가 솟는 모습
func thrust(p: Vector3, r: float) -> void:
	var m := MeshInstance3D.new(); m.mesh = _spike; m.material_override = _wood; g.add_child(m); m.position = Vector3(p.x, g.world.height(p.x, p.z), p.z); m.rotation.y = randf() * TAU; m.scale = Vector3(r / 1.1, 0.01, r / 1.1); spikes.append({"m": m, "t": 0.0, "p": p, "r": r, "dmg": 0, "mark": null}); g.fx.burst(m.position + Vector3.UP * 0.2, 12, "#9a7468", {"spd": 3.0, "up": 3.5, "size": 0.14}); g.sfx.play("hit", 0.5)
## 표시가 뜬 뒤 솟아 상처를 입히는 뿌리
func plant(p: Vector3, r: float, wait: float, dmg: int) -> void: spikes.append({"m": null, "t": -wait, "p": p, "r": r, "dmg": dmg, "mark": _mark(Vector3(p.x, g.world.height(p.x, p.z), p.z), r)})

func _mark(p: Vector3, r: float) -> Decal:
	var d := Decal.new(); d.size = Vector3(r * 2, 3, r * 2); d.texture_albedo = _disc; d.texture_emission = _disc; d.emission_energy = 1.3; d.cull_mask = 1; d.upper_fade = 0.01; d.lower_fade = 0.01; d.position = p; g.add_child(d); return d
func calm(e: Dictionary) -> void:
	if e.get("mark"): e.mark.queue_free(); e.mark = null
	e.a.lift(0.0)

func _can(d: float, r: float) -> bool: return d < r and g.dead <= 0.0
func _back(e: Dictionary) -> bool:
	if g.dead > 0.0 or Vector2(e.p.x, e.p.z).distance_to(e.home) > 20.0: e.state = "idle"; e.goal = e.home; e.wait = 15.0; e.hp = float(e.d.hp); return true
	return false

## 쫓는 동안의 움직임. 걷는 빠르기(0~1, 음수는 물러섬)를 돌려준다
func think(e: Dictionary, to: Vector2, d: float, dt: float) -> float:
	var a: Actor = e.a; var mv := 0.0; var slow := 0.5 if e.slow > 0.0 else 1.0; var turn := lerp_angle(e.face, atan2(to.x, to.y), minf(1.0, dt * 8.0)); e.atk += dt
	match e.kind:
		"slime":
			if e.state == "chase":
				if _back(e): return 0.0
				e.face = turn; mv = 1.0
				if d < 3.8 and e.atk > 1.0: e.state = "wind"; e.atk = 0.0; e.wait = clampf(d - 0.4, 0.2, 3.3) * 2.0; e.struck = false
			elif e.atk > 0.5:
				var t: float = (e.atk - 0.5) / 0.5; a.lift(sin(minf(t, 1.0) * PI) * 1.3)
				if t < 1.0: e.p = g.world.collide(e.p + Vector3(sin(e.face), 0, cos(e.face)) * e.wait * dt * slow, e.d.r)
				elif not e.struck:
					e.struck = true; g.sfx.play("splash", 0.6); g.fx.burst(e.a.position + Vector3.UP * 0.1, 16, "#8fdcff", {"up": 2.5, "glow": 1.3})
					if _can(d, e.d.r + 0.95): g.hurt(roundi(e.d.dmg * randf_range(0.85, 1.15)))
				if t > 1.6: e.state = "chase"; e.atk = 0.0; a.lift(0.0)
		"frog":
			if e.state == "chase":
				if _back(e): return 0.0
				e.face = turn; mv = 1.0 if d > 8.0 or not g.sees(e.p, g.pos) else -1.0 if d < 3.6 else 0.0
				if d < 9.5 and e.atk > 1.9 / slow and g.sees(e.p, g.pos): e.state = "wind"; e.atk = 0.0; e.struck = false
			else:
				e.face = turn if e.atk < 0.45 else e.face
				if e.atk > 0.6 and not e.struck:
					e.struck = true; g.sfx.play("bite"); _shot(e.p + Vector3(sin(e.face) * 0.5, 0.7, cos(e.face) * 0.5), Vector3(sin(e.face), 0, cos(e.face)), 7.5, e.d.dmg, false)
				if e.atk > 1.0: e.state = "chase"; e.atk = randf() * 0.6
		"bat":
			a.lift(0.75 + sin(e.t * 5.0) * 0.16)
			if e.state == "chase":
				if _back(e): return 0.0
				if e.atk < 1.4: e.face = lerp_angle(e.face, atan2(-to.x, -to.y) + sin(e.t * 2.0) * 1.3, minf(1.0, dt * 5.0)); mv = 0.8 if d < 5.5 else 0.0 # 치고 빠진다
				else:
					e.face = turn; mv = 1.0
					if d < 2.9: e.state = "wind"; e.atk = 0.0; e.struck = false
			else:
				if e.atk > 0.4 and e.atk < 0.7: e.p = g.world.collide(e.p + Vector3(sin(e.face), 0, cos(e.face)) * 9.5 * dt * slow, e.d.r, true); a.lift(0.35)
				if e.atk > 0.4 and not e.struck and e.atk < 0.75 and _can(d, e.d.r + 0.6): e.struck = true; g.hurt(roundi(e.d.dmg * randf_range(0.85, 1.15)))
				if e.atk > 0.85: e.state = "chase"; e.atk = 0.0
		"golem":
			if e.state == "chase":
				if _back(e): return 0.0
				e.face = lerp_angle(e.face, atan2(to.x, to.y), minf(1.0, dt * 4.0)); mv = 1.0 if d > 2.0 else 0.0
				if d < 2.5 and e.atk > 0.9: e.state = "wind"; e.atk = 0.0; e.struck = false; e.mark = _mark(e.p + Vector3(sin(e.face), 0, cos(e.face)) * 1.3, 2.3)
			else:
				if e.get("mark"): e.mark.modulate.a = 0.65 + 0.35 * sin(e.atk * 22.0)
				if e.atk > 1.0 and not e.struck:
					e.struck = true; var c: Vector3 = e.p + Vector3(sin(e.face), 0, cos(e.face)) * 1.3; g.sfx.play("boom", 0.7); g._shake = maxf(g._shake, 0.2); g.fx.burst(c + Vector3.UP * 0.1, 34, "#9aa8a6", {"spd": 5.0, "up": 2.5, "size": 0.15}); calm(e)
					if Vector2(g.pos.x - c.x, g.pos.z - c.z).length() < 2.4: g.hurt(roundi(e.d.dmg * randf_range(0.9, 1.1)))
				if e.atk > 1.8: e.state = "chase"; e.atk = 0.0
		"burr":
			if e.state == "chase":
				if _back(e): return 0.0
				e.face = turn; mv = 1.0 if d > 1.4 else 0.0
				if d < 6.0 and e.atk > 1.2 and g.sees(e.p, g.pos): e.state = "wind"; e.atk = 0.0; e.struck = false; var m := _mark(e.p + Vector3(to.x, 0, to.y).normalized() * 3.4, 1.0); m.size = Vector3(1.3, 3, 6.8); m.rotation.y = atan2(to.x, to.y); m.texture_albedo = _lane; m.texture_emission = _lane; e.mark = m; e.face = atan2(to.x, to.y)
			elif e.atk < 0.65: a.lift(absf(sin(e.atk * 24.0)) * 0.08)
			else:
				if e.get("mark"): calm(e); g.sfx.play("roll", 0.6)
				if e.atk < 1.3:
					e.p = g.world.collide(e.p + Vector3(sin(e.face), 0, cos(e.face)) * 10.0 * dt * slow, e.d.r); g.fx.burst(e.a.position + Vector3.UP * 0.1, 1, "#c8905c", {"up": 1.6})
					if not e.struck and _can(d, e.d.r + 0.5): e.struck = true; g.hurt(roundi(e.d.dmg * randf_range(0.85, 1.15)))
				if e.atk > 1.9: e.state = "chase"; e.atk = 0.0
		"spore":
			if e.state == "chase":
				if _back(e): return 0.0
				e.face = turn; mv = 1.0 if d > 1.8 else 0.0
				if d < 2.9 and e.atk > 1.4: e.state = "wind"; e.atk = 0.0; e.struck = false
			else:
				if e.atk > 0.75 and not e.struck: e.struck = true; clouds.append({"p": Vector3(e.p.x, 0, e.p.z), "t": 3.0, "tick": 0.0, "dmg": e.d.dmg}); g.sfx.play("splash", 0.4); g.fx.burst(e.a.position + Vector3.UP * 0.9, 34, "#c890f0", {"spd": 3.5, "up": 2.0, "g": 1.0, "size": 0.14, "life": 1.0})
				if e.atk > 1.5: e.state = "chase"; e.atk = -1.2
		"wisp":
			a.lift(0.35 + sin(e.t * 3.0) * 0.12)
			if e.state == "chase":
				if _back(e): return 0.0
				e.face = turn; mv = 1.0 if d > 7.5 or not g.sees(e.p, g.pos) else -0.8 if d < 3.6 else 0.0
				if d < 9.0 and e.atk > 1.8 / slow and g.sees(e.p, g.pos): e.state = "wind"; e.atk = 0.0; e.struck = false
			else:
				if e.atk < 0.45: e.face = turn
				if e.atk > 0.6 and not e.struck:
					e.struck = true; g.sfx.play("pick")
					for i in 3: var f: float = e.face + (i - 1) * 0.3; _shot(e.p + Vector3(sin(f) * 0.4, 0.8, cos(f) * 0.4), Vector3(sin(f), 0, cos(f)), 6.5, e.d.dmg, true)
				if e.atk > 1.15: # 뿅 사라졌다가 옆에서 나타난다
					var t := atan2(-to.x, -to.y) + randf_range(0.6, 1.5) * (1.0 if randf() < 0.5 else -1.0); var q := g.pos + Vector3(sin(t), 0, cos(t)) * 5.5; e.state = "chase"; e.atk = randf() * 0.4
					if not g.walled(q) and g.sees(q, g.pos): g.fx.burst(e.a.position + Vector3.UP * 0.9, 16, "#ffb050", {"glow": 2.0}); e.p = q; g.fx.burst(q + Vector3.UP * 0.9, 16, "#ffb050", {"glow": 2.0})
		"stump":
			if e.state == "chase":
				if _back(e): return 0.0
				e.face = lerp_angle(e.face, atan2(to.x, to.y), minf(1.0, dt * 4.0)); mv = 1.0 if d > 4.0 else 0.0
				if d < 9.0 and e.atk > 1.7 and g.sees(e.p, g.pos): e.state = "wind"; e.atk = 0.0; e.n = 0
			else:
				if e.n < 3 and e.atk > 0.6 + e.n * 0.45: e.n += 1; plant(g.pos, 1.35, 0.85, e.d.dmg)
				if e.atk > 2.4: e.state = "chase"; e.atk = 0.0
	return mv

## 준비 자세와 때리는 자세
func pose(e: Dictionary) -> int:
	if e.kind == "burr": return 6 if e.atk < 0.65 else 6 + int(e.atk * 14.0) % 2 if e.atk < 1.3 else 0
	var hit: float = {"slime": 0.5, "frog": 0.6, "bat": 0.4, "golem": 1.0, "spore": 0.75, "wisp": 0.6, "stump": 0.6}[e.kind]
	return 6 if e.atk < hit else 7 if e.atk < hit + (1.6 if e.kind == "stump" else 0.45) else 0

func tick(dt: float) -> void:
	for b: Dictionary in bolts.duplicate():
		var m: MeshInstance3D = b.m; b.t -= dt; m.position += b.v * dt; m.position.y = 0.7 + sin(b.t * 9.0) * 0.06; g.fx.burst(m.position, 1, b.c, {"spd": 0.3, "up": 0.2, "g": 2.0, "size": 0.09, "life": 0.3, "glow": 1.4})
		var hit: bool = Vector2(m.position.x - g.pos.x, m.position.z - g.pos.z).length() < 0.55 and g._dash <= 0.0
		if hit: g.hurt(roundi(b.dmg * randf_range(0.85, 1.15)))
		if hit or b.t <= 0.0 or g.walled(m.position): g.fx.burst(m.position, 12, b.c, {"up": 2.0, "glow": 1.3}); m.queue_free(); bolts.erase(b)
	for c: Dictionary in clouds.duplicate():
		c.t -= dt; c.tick -= dt; var gr := g.world.height(c.p.x, c.p.z)
		if randf() < dt * 60.0: var q := Vector2.from_angle(randf() * TAU) * sqrt(randf()) * 2.2; g.fx.burst(Vector3(c.p.x + q.x, gr + 0.1, c.p.z + q.y), 1, "#b070e0", {"spd": 0.3, "up": 0.9, "g": -0.2, "size": 0.2, "life": 1.0})
		if c.tick <= 0.0 and Vector2(g.pos.x - c.p.x, g.pos.z - c.p.z).length() < 2.3: c.tick = 0.9; g.hurt(roundi(c.dmg * 0.6))
		if c.t <= 0.0: clouds.erase(c)
	for s: Dictionary in spikes.duplicate():
		s.t += dt
		if s.t < 0.0: s.mark.modulate.a = 0.65 + 0.35 * sin(s.t * 22.0); continue
		if s.m == null: # 표시가 끝나면 솟는다
			s.mark.queue_free(); spikes.erase(s); thrust(s.p, s.r)
			if Vector2(g.pos.x - s.p.x, g.pos.z - s.p.z).length() < s.r + 0.1: g.hurt(roundi(s.dmg * randf_range(0.9, 1.1)))
			continue
		s.m.scale.y = maxf(0.01, minf(1.0, s.t * 9.0) * (1.0 if s.t < 0.55 else 1.0 - (s.t - 0.55) * 4.0))
		if s.t > 0.8: s.m.queue_free(); spikes.erase(s)
