class_name Heroes
extends Node3D
## 고를 수 있는 캐릭터 여덟 명: 능력치와 공격, 기술

# hp·mp·atk·spd는 해온을 1로 본 배율, crit은 치명타 확률, reach는 평타가 닿는 거리
# cell은 그림 한 칸의 크기, px는 도트 하나의 크기(없으면 0.036)
static func px(i: int) -> float: return LIST[i].get("px", 0.036)
const LIST := [
	{"name": "해온", "job": "숲 궁수", "cell": 144, "px": 0.018, "hp": 1.0, "mp": 1.0, "atk": 1.0, "spd": 1.0, "crit": 0.15, "cd": 0.42, "reach": 17.0, "sfx": "shoot", "desc": "멀리서 쏘고 구르며 거리를 벌린다. 처음이라면 가장 편하다.",
		"q": {"mp": 12, "cd": 3.0, "name": "세 갈래 화살", "tip": "화살 세 발을 부채꼴로 쏜다"}, "r": {"mp": 18, "cd": 6.0, "name": "불화살", "tip": "맞은 자리에서 크게 터진다"}, "t": {"mp": 30, "cd": 11.0, "name": "화살비", "tip": "넓은 자리에 화살이 쏟아진다"}},
	{"name": "라온", "job": "성문 검사", "cell": 176, "px": 0.018, "hp": 1.3, "mp": 0.9, "atk": 1.0, "spd": 1.0, "crit": 0.15, "cd": 0.42, "reach": 2.3, "sfx": "cast", "desc": "앞을 넓게 베고 방패로 밀고 들어간다. 튼튼하고 다루기 쉽다.",
		"q": {"mp": 12, "cd": 3.5, "name": "회전 베기", "tip": "몸 둘레를 한 바퀴 벤다"}, "r": {"mp": 16, "cd": 6.0, "name": "방패 돌진", "tip": "다치지 않고 돌진해 밀쳐 낸다"}, "t": {"mp": 28, "cd": 10.0, "name": "달빛 검기", "tip": "적을 꿰뚫는 검기 세 줄기를 날린다"}},
	{"name": "미르", "job": "별밤 마법사", "cell": 176, "px": 0.018, "hp": 0.8, "mp": 1.5, "atk": 1.1, "spd": 0.95, "crit": 0.15, "cd": 0.55, "reach": 15.0, "sfx": "cast", "desc": "넓은 자리를 한꺼번에 친다. 강하지만 몸이 약하다.",
		"q": {"mp": 14, "cd": 3.5, "name": "별 고리", "tip": "별빛 여덟 개가 사방으로 퍼진다"}, "r": {"mp": 20, "cd": 6.0, "name": "별똥별", "tip": "겨눈 자리에 별똥별이 떨어진다"}, "t": {"mp": 34, "cd": 11.0, "name": "은하수", "tip": "넓은 자리에 별이 쏟아진다"}},
	{"name": "하늬", "job": "바람 창잡이", "cell": 176, "px": 0.018, "hp": 1.1, "mp": 1.0, "atk": 1.0, "spd": 1.05, "crit": 0.15, "cd": 0.4, "reach": 3.5, "sfx": "cast", "desc": "길게 찔러 늘어선 적을 한 번에 꿰뚫는다.",
		"q": {"mp": 12, "cd": 3.2, "name": "연속 찌르기", "tip": "앞으로 길게 세 번 찌른다"}, "r": {"mp": 18, "cd": 6.0, "name": "매 내리꽂기", "tip": "뛰어올라 내려찍는다"}, "t": {"mp": 30, "cd": 11.0, "name": "회오리 창", "tip": "창을 돌리며 둘레를 계속 벤다"}},
	{"name": "그루", "job": "그림자 도적", "cell": 176, "px": 0.018, "hp": 0.9, "mp": 1.0, "atk": 0.95, "spd": 1.18, "crit": 0.32, "cd": 0.27, "reach": 1.9, "sfx": "cast", "desc": "가장 빠르고 치명타가 잦다. 바짝 붙어야 해서 조금 어렵다.",
		"q": {"mp": 10, "cd": 2.6, "name": "표창 던지기", "tip": "표창 다섯 개를 부채꼴로 던진다"}, "r": {"mp": 16, "cd": 5.0, "name": "그림자 밟기", "tip": "적의 등 뒤로 가 크게 벤다"}, "t": {"mp": 28, "cd": 10.0, "name": "칼춤", "tip": "빠르게 돌며 둘레를 계속 벤다"}},
	{"name": "단비", "job": "약초 치유사", "cell": 176, "px": 0.018, "hp": 1.0, "mp": 1.3, "atk": 0.92, "spd": 1.0, "crit": 0.15, "cd": 0.42, "reach": 15.0, "sfx": "cast", "desc": "스스로 상처를 고치며 오래 버틴다. 느긋하게 즐기기 좋다.",
		"q": {"mp": 12, "cd": 3.0, "name": "꽃씨 뿌리기", "tip": "꽃씨 네 알을 부채꼴로 쏜다"}, "r": {"mp": 24, "cd": 9.0, "name": "치유의 바람", "tip": "체력을 35% 되찾는다"}, "t": {"mp": 30, "cd": 11.0, "name": "가시덩굴", "tip": "땅에서 덩굴이 솟아 계속 찌른다"}},
	{"name": "바위", "job": "망치 전사", "cell": 176, "px": 0.018, "hp": 1.6, "mp": 0.8, "atk": 1.1, "spd": 0.9, "crit": 0.15, "cd": 0.72, "reach": 2.5, "sfx": "cast", "desc": "느리지만 가장 튼튼하고 한 방이 무겁다.",
		"q": {"mp": 12, "cd": 4.0, "name": "땅울림", "tip": "땅을 내리쳐 둘레를 모두 친다"}, "r": {"mp": 14, "cd": 12.0, "name": "돌 껍질", "tip": "6초 동안 피해를 반만 받는다"}, "t": {"mp": 26, "cd": 11.0, "name": "땅 가르기", "tip": "앞으로 땅이 차례로 터져 나간다"}},
	{"name": "여울", "job": "여우귀 방울무사", "cell": 176, "px": 0.018, "hp": 1.05, "mp": 1.15, "atk": 1.0, "spd": 1.08, "crit": 0.2, "cd": 0.38, "reach": 2.2, "sfx": "cast", "desc": "칼로 베면서 적을 쫓아가는 여우불을 함께 쓴다.",
		"q": {"mp": 14, "cd": 3.5, "name": "여우불", "tip": "적을 쫓아가는 불 세 개를 띄운다"}, "r": {"mp": 18, "cd": 11.0, "name": "방울 춤", "tip": "체력을 15% 되찾고 8초 동안 공격력이 오른다"}, "t": {"mp": 30, "cd": 11.0, "name": "여우불 고리", "tip": "불꽃 고리가 둘레를 계속 태운다"}},
]
var g: Game
var boost := 0.0; var guard := 0.0; var hop := 0.0; var charge := {}
var _later: Array = []; var _whirls: Array[Dictionary] = []; var _fades: Array[Dictionary] = []; var _mats := {}; var _meshes := {}

func clear() -> void: boost = 0.0; guard = 0.0; hop = 0.0; charge = {}; _later.clear(); _whirls.clear()
func after(t: float, f: Callable) -> void: _later.append([t, f])

# ── 그림 ─────────────────────────────────────
func _mat(c: String) -> StandardMaterial3D:
	if not _mats.has(c): var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = Color(c).srgb_to_linear() * 2.2; m.albedo_color.a = 1.0; _mats[c] = m
	return _mats[c]

func _mesh(id: String) -> Mesh:
	if not _meshes.has(id):
		var k := MeshKit.new()
		match id:
			"orb": var s := SphereMesh.new(); s.radius = 0.2; s.height = 0.4; s.radial_segments = 8; s.rings = 4; _meshes[id] = s; return s
			"star": for r: float in [0.0, PI / 4]: k.at(Vector3.ZERO, Vector3(0.36, 0.12, 0.12), "#ffffff", Vector3(0, r, 0)); k.at(Vector3.ZERO, Vector3(0.12, 0.12, 0.36), "#ffffff", Vector3(0, r, 0))
			"knife": k.at(Vector3(0, 0, 0.1), Vector3(0.09, 0.03, 0.42), "#ffffff"); k.at(Vector3(0, 0, -0.16), Vector3(0.18, 0.05, 0.06), "#ffffff")
			"wave":
				for i in 9: var a := (i - 4) * 0.26; k.at(Vector3(sin(a) * 1.0, 0, cos(a) * 1.0 - 0.7), Vector3(0.3, 0.05, 0.34 - absf(i - 4) * 0.065), "#ffffff", Vector3(0, a, 0))
		_meshes[id] = k.commit()
	return _meshes[id]

## 휘두른 자국: 부채꼴 띠가 잠깐 보였다가 사라진다
func arc(dir: Vector3, r0: float, r1: float, half: float, c: String, life := 0.26, at := Vector3.INF) -> void:
	var v := PackedVector3Array(); var col := PackedColorArray(); var n := 20; var base := Color(c).srgb_to_linear() * 1.5; var yaw := atan2(dir.x, dir.z)
	for i in n:
		var p := []; 
		for j in 2: var t := (i + j) / float(n); var a := yaw + (t * 2.0 - 1.0) * half; var f := Vector3(sin(a), 0, cos(a)); var thin := r1 - (r1 - r0) * sin(t * PI); p.append([f * thin, f * r1, t])
		for q: Array in [p[0][0], p[0][1], p[1][1], p[0][0], p[1][1], p[1][0]].map(func(x: Vector3) -> Array: return [x]): v.append(q[0])
		for t: float in [p[0][2], p[0][2], p[1][2], p[0][2], p[1][2], p[1][2]]: col.append(Color(base, 0.45 + 0.55 * t))
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_COLOR] = col; var mesh := ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.vertex_color_use_as_albedo = true; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var node := MeshInstance3D.new(); node.mesh = mesh; node.material_override = m; node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(node); node.position = (g.hero.position if at == Vector3.INF else at) + Vector3.UP * 0.75; _fades.append({"n": node, "m": m, "t": 0.0, "life": life})

# ── 때리기 ───────────────────────────────────
func _in(e: Dictionary, at: Vector3, r: float) -> bool: return e.dead <= 0.0 and Vector2(e.p.x - at.x, e.p.z - at.z).length() < r + e.d.r

func sweep(dir: Vector3, reach: float, half: float, mul: float, c := "#eaf6ff", push := 4.0) -> void:
	arc(dir, reach * 0.45, reach + 0.35, half, c)
	for e in g.mobs:
		if not _in(e, g.pos, reach): continue
		var to := Vector3(e.p.x - g.pos.x, 0, e.p.z - g.pos.z)
		if half < 3.0 and to.length() > e.d.r + 0.4 and absf(angle_difference(atan2(dir.x, dir.z), atan2(to.x, to.z))) > half + asin(clampf(e.d.r / to.length(), 0.0, 1.0)): continue
		e.k = to.normalized() * push; g.damage(e, mul)

func thrust(dir: Vector3, reach: float, mul: float) -> void:
	arc(dir, 0.3, reach + 0.3, 0.13, "#d8fff0", 0.16); g.fx.burst(g.hero.position + Vector3.UP * 0.8 + dir * reach, 4, "#c8ffe8", {"glow": 1.8, "spd": 1.0, "up": 0.6, "life": 0.3})
	for e in g.mobs:
		var to := Vector3(e.p.x - g.pos.x, 0, e.p.z - g.pos.z); var along := to.dot(dir)
		if e.dead <= 0.0 and along > -0.2 and along < reach + e.d.r and (to - dir * along).length() < e.d.r + 0.45: e.k = dir * 4.0; g.damage(e, mul)

func slam(at: Vector3, r: float, mul: float, c := "#c8a878") -> void:
	var p := Vector3(at.x, g.world.height(at.x, at.z) + 0.2, at.z); arc(Vector3.BACK, r * 0.7, r, PI, c, 0.32, p - Vector3.UP * 0.55); g.fx.burst(p, 40, c, {"spd": r * 1.8, "up": 3.5, "size": 0.16, "life": 0.6}); g._shake = maxf(g._shake, 0.2); g.sfx.play("boom", 0.8)
	for e in g.mobs:
		if _in(e, at, r): var to := Vector3(e.p.x - at.x, 0, e.p.z - at.z); e.k = to.normalized() * 6.0; g.damage(e, mul)

func bolt(dir: Vector3, mul: float, id: String, c: String, o := {}) -> void:
	var s := g.shoot(dir, mul, _mesh(id), _mat(c), o); s.trail = c

func whirl(life: float, r: float, mul: float, every: float, c: String, fire := false) -> void: _whirls.append({"t": 0.0, "life": life, "r": r, "mul": mul, "every": every, "tick": 0.0, "c": c, "fire": fire, "a": 0.0})
func rush(dir: Vector3, t: float, mul: float) -> void: g._dir = dir; g._dash = t; charge = {"mul": mul, "hit": [], "dir": dir}
func heal(part: float) -> void:
	var n := roundi(g.max_hp() * part); g.hp = minf(g.max_hp(), g.hp + n); g.hud.pop(g.hero.position + Vector3.UP * 1.9, "+%d" % n, Color("#9dff9a")); g.fx.burst(g.hero.position + Vector3.UP * 0.3, 40, "#a8ffb0", {"glow": 2.0, "up": 4.5, "spd": 2.0, "g": 1.0, "life": 1.0}); g.sfx.play("read")

func basic(i: int, dir: Vector3) -> void:
	match i:
		0: g.shoot(dir, 1.0)
		1: sweep(dir, 2.3, 1.15, 1.4)
		2: bolt(dir, 1.25, "orb", "#a8c8ff", {"v": 17.0, "life": 0.95})
		3: thrust(dir, 3.5, 1.3)
		4: sweep(dir, 1.9, 0.95, 0.85, "#d8d0ff", 1.5)
		5: bolt(dir, 1.05, "star", "#ffb0d0", {"v": 20.0, "life": 0.85})
		6: sweep(dir, 2.5, 1.0, 2.2, "#ffe0a8", 7.0); g.fx.burst(g.hero.position + dir * 1.9 + Vector3.UP * 0.15, 10, "#b09a78", {"up": 2.0, "size": 0.12})
		7: sweep(dir, 2.2, 1.15, 1.2, "#ffc890")

func skill(i: int, k: String, a: Dictionary) -> void:
	var dir: Vector3 = a.dir
	match "%d%s" % [i, k]:
		"0q": for o: float in [-0.2, 0.0, 0.2]: g.shoot(dir.rotated(Vector3.UP, o), 1.15)
		"0r": g.shoot(dir, 2.1, null, null, {"fire": true})
		"0t": g.rain(a.at, 3.5, 0.6)
		"1q": sweep(dir, 3.1, PI, 2.1); g.fx.burst(g.hero.position + Vector3.UP * 0.2, 24, "#d9c39a", {"spd": 5.0, "up": 1.2})
		"1r": rush(dir, 0.36, 2.0)
		"1t":
			for n in 3: after(n * 0.16, func() -> void: g._shoot = 1.0; g.sfx.play("cast"); bolt(dir, 1.5, "wave", "#a8e8ff", {"v": 19.0, "life": 0.7, "pierce": true, "r": 0.9}))
		"2q": for n in 8: bolt(dir.rotated(Vector3.UP, n * TAU / 8), 1.3, "star", "#ffe89a", {"v": 14.0, "life": 0.55, "pierce": true})
		"2r":
			var at: Vector3 = a.at; var ground := Vector3(at.x, g.world.height(at.x, at.z), at.z)
			for n in 10: after(n * 0.05, func() -> void: g.fx.burst(ground + Vector3(-0.4, 1.0, -0.2) * (10.0 - n), 9, "#ffd070", {"spd": 0.8, "up": 0.5, "g": 0.0, "size": 0.24, "glow": 2.6, "life": 0.3}))
			after(0.5, func() -> void: g._boom(ground, 2.5))
		"2t": g.rain(a.at, 4.0, 0.68, _mesh("star"), _mat("#ffe89a"), "#ffe89a")
		"3q": for n in 3: after(n * 0.13, func() -> void: g._shoot = 1.0; g.sfx.play("cast"); thrust(dir, 4.4, 1.1))
		"3r": g._dir = dir; g._dash = clampf(Vector2(a.at.x - g.pos.x, a.at.z - g.pos.z).length() / 14.5, 0.14, 0.4); hop = g._dash; charge = {"mul": 0.0, "hit": [], "dir": dir, "hop": g._dash}; after(g._dash, func() -> void: slam(g.pos, 2.9, 2.3, "#a8ffe0"))
		"3t": whirl(2.2, 3.0, 0.75, 0.28, "#b8ffe4")
		"4q": for n in 5: bolt(dir.rotated(Vector3.UP, (n - 2) * 0.15), 0.85, "knife", "#d8dcf0", {"v": 26.0, "life": 0.6})
		"4r":
			var e := g.nearest(9.0); g.fx.burst(g.hero.position + Vector3.UP * 0.7, 30, "#3c3458", {"up": 2.5, "size": 0.2})
			if e.is_empty(): g._dir = dir; g._dash = 0.3
			else:
				var to := Vector3(e.p.x - g.pos.x, 0, e.p.z - g.pos.z).normalized(); g.pos = g.world.collide(e.p + to * (e.d.r + 0.7), 0.33); g.hero.position.x = g.pos.x; g.hero.position.z = g.pos.z; g.face = atan2(-to.x, -to.z); g.fx.burst(g.hero.position + Vector3.UP * 0.7, 30, "#3c3458", {"up": 2.5, "size": 0.2}); arc(-to, 0.9, 2.6, 1.5, "#ff9ab0", 0.26); g._dash = 0.05; g.damage(e, 2.9)
		"4t": whirl(1.7, 2.5, 0.62, 0.17, "#d8d0ff")
		"5q": for n in 4: bolt(dir.rotated(Vector3.UP, (n - 1.5) * 0.17), 0.95, "star", ["#ffb0d0", "#fff0a0", "#b8ff9a", "#ffb0d0"][n], {"v": 20.0, "life": 0.8})
		"5r": heal(0.35)
		"5t": g.rain(a.at, 3.6, 0.66, null, null, "#8ad860", true)
		"6q": slam(g.pos, 3.5, 2.2)
		"6r": guard = 6.0; g.fx.burst(g.hero.position + Vector3.UP * 0.4, 36, "#a8b0b8", {"up": 4.0, "size": 0.2}); g.sfx.play("hit")
		"6t": for n in 5: var at: Vector3 = g.pos + dir * (1.8 + n * 2.0); after(n * 0.13, func() -> void: slam(at, 1.9, 1.5, "#e0a868"))
		"7q": for n in 3: bolt(dir.rotated(Vector3.UP, (n - 1) * 0.7), 1.25, "orb", "#ff9a50", {"v": 13.0, "life": 1.5, "home": true})
		"7r": boost = 8.0; heal(0.15); g.sfx.play("coin", 0.7)
		"7t": whirl(2.6, 3.2, 0.7, 0.3, "#ff9a50", true)

func tick(dt: float) -> void:
	boost = maxf(0.0, boost - dt); guard = maxf(0.0, guard - dt)
	for q: Array in _later.duplicate():
		q[0] -= dt
		if q[0] <= 0.0: _later.erase(q); if g.dead <= 0.0: q[1].call()
	if charge:
		for e in g.mobs:
			if charge.mul > 0.0 and _in(e, g.pos, 1.0) and not e.a.get_instance_id() in charge.hit: charge.hit.append(e.a.get_instance_id()); e.k = charge.dir * 11.0; g.damage(e, charge.mul)
		g.fx.burst(g.hero.position + Vector3.UP * 0.2, 1, "#d9c39a", {"up": 1.0})
		var lift := 0.0
		if charge.has("hop"): lift = sin(clampf(1.0 - g._dash / charge.hop, 0.0, 1.0) * PI) * 1.7
		if g._dash <= 0.0: charge = {}; lift = 0.0
		g.hero.lift(lift)
	for w: Dictionary in _whirls.duplicate():
		w.t += dt; w.tick -= dt; w.a += dt * 15.0; g._shoot = maxf(g._shoot, 0.6); g.face = w.a
		if w.fire:
			for n in 3: var f := Vector3.BACK.rotated(Vector3.UP, w.a * 0.4 + n * TAU / 3); g.fx.burst(g.hero.position + f * (w.r - 0.4) + Vector3.UP * 0.5, 2, "#ff8a3c", {"spd": 0.5, "up": 1.0, "g": -1.0, "size": 0.2, "glow": 2.4, "life": 0.45})
		if w.tick <= 0.0:
			w.tick = w.every; arc(Vector3.BACK.rotated(Vector3.UP, w.a), w.r * 0.6, w.r + 0.2, 2.2, w.c, 0.2); g.sfx.play("cast", 0.6)
			for e in g.mobs:
				if _in(e, g.pos, w.r): g.damage(e, w.mul)
		if w.t > w.life or g.dead > 0.0: _whirls.erase(w)
	for f: Dictionary in _fades.duplicate():
		f.t += dt; f.m.albedo_color.a = clampf(1.6 * (1.0 - f.t / f.life), 0.0, 1.0)
		if f.t > f.life: f.n.queue_free(); _fades.erase(f)
	if guard > 0.0 and randf() < dt * 14.0: g.fx.burst(g.hero.position + Vector3(randf_range(-0.5, 0.5), randf_range(0.3, 1.5), randf_range(-0.5, 0.5)), 1, "#b8c0c8", {"spd": 0.2, "up": 0.3, "g": 0.0, "size": 0.14})
	if boost > 0.0 and randf() < dt * 14.0: g.fx.burst(g.hero.position + Vector3(randf_range(-0.5, 0.5), 0.3, randf_range(-0.5, 0.5)), 1, "#ffb060", {"spd": 0.2, "up": 1.6, "g": -0.5, "size": 0.1, "glow": 2.2})
