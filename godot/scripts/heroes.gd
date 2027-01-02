class_name Heroes
extends Node3D
## 고를 수 있는 캐릭터 여덟 명: 능력치와 공격, 기술

# hp·mp·atk·spd는 해온을 1로 본 배율, crit은 치명타 확률, reach는 평타가 닿는 거리
# cell은 그림 한 칸의 크기, px는 도트 하나의 크기(없으면 0.036)
static func px(i: int) -> float: return LIST[i].get("px", 0.036)
const LIST := [
	{"name": "해온", "job": "숲 궁수", "cell": 176, "px": 0.0241, "hp": 1.0, "mp": 1.0, "atk": 1.0, "spd": 1.0, "crit": 0.15, "cd": 0.42, "reach": 17.0, "sfx": "shoot", "desc": "멀리서 쏘고 구르며 거리를 벌린다. 처음이라면 가장 편하다.",
		"q": {"mp": 12, "cd": 3.0, "name": "세 갈래 화살", "tip": "화살 세 발을 부채꼴로 쏜다"}, "r": {"mp": 18, "cd": 6.0, "name": "불화살", "tip": "맞은 자리에서 크게 터진다"}, "t": {"mp": 30, "cd": 11.0, "name": "화살비", "tip": "넓은 자리에 화살이 쏟아진다"}},
	{"name": "라온", "job": "성문 검사", "cell": 176, "px": 0.0241, "hp": 1.3, "mp": 0.9, "atk": 1.0, "spd": 1.0, "crit": 0.15, "cd": 0.42, "reach": 2.3, "sfx": "cast", "desc": "앞을 넓게 베고 방패로 밀고 들어간다. 튼튼하고 다루기 쉽다.",
		"q": {"mp": 12, "cd": 3.5, "name": "회전 베기", "tip": "몸 둘레를 한 바퀴 벤다"}, "r": {"mp": 16, "cd": 6.0, "name": "방패 돌진", "tip": "다치지 않고 돌진해 밀쳐 낸다"}, "t": {"mp": 28, "cd": 10.0, "name": "달빛 검기", "tip": "적을 꿰뚫는 검기 세 줄기를 날린다"}},
	{"name": "미르", "job": "별밤 마법사", "cell": 176, "px": 0.0241, "hp": 0.8, "mp": 1.5, "atk": 1.1, "spd": 0.95, "crit": 0.15, "cd": 0.55, "reach": 15.0, "sfx": "cast", "desc": "넓은 자리를 한꺼번에 친다. 강하지만 몸이 약하다.",
		"q": {"mp": 14, "cd": 3.5, "name": "별 고리", "tip": "별빛 여덟 개가 사방으로 퍼진다"}, "r": {"mp": 20, "cd": 6.0, "name": "별똥별", "tip": "겨눈 자리에 별똥별이 떨어진다"}, "t": {"mp": 34, "cd": 11.0, "name": "은하수", "tip": "넓은 자리에 별이 쏟아진다"}},
	{"name": "하늬", "job": "바람 창잡이", "cell": 176, "px": 0.0241, "hp": 1.1, "mp": 1.0, "atk": 1.0, "spd": 1.05, "crit": 0.15, "cd": 0.4, "reach": 3.5, "sfx": "cast", "desc": "길게 찔러 늘어선 적을 한 번에 꿰뚫는다.",
		"q": {"mp": 12, "cd": 3.2, "name": "연속 찌르기", "tip": "앞으로 길게 세 번 찌른다"}, "r": {"mp": 18, "cd": 6.0, "name": "매 내리꽂기", "tip": "뛰어올라 내려찍는다"}, "t": {"mp": 30, "cd": 11.0, "name": "회오리 창", "tip": "창을 돌리며 둘레를 계속 벤다"}},
	{"name": "그루", "job": "그림자 도적", "cell": 176, "px": 0.0241, "hp": 0.9, "mp": 1.0, "atk": 0.95, "spd": 1.18, "crit": 0.32, "cd": 0.27, "reach": 1.9, "sfx": "cast", "desc": "가장 빠르고 치명타가 잦다. 바짝 붙어야 해서 조금 어렵다.",
		"q": {"mp": 10, "cd": 2.6, "name": "표창 던지기", "tip": "표창 다섯 개를 부채꼴로 던진다"}, "r": {"mp": 16, "cd": 5.0, "name": "그림자 밟기", "tip": "적의 등 뒤로 가 크게 벤다"}, "t": {"mp": 28, "cd": 10.0, "name": "칼춤", "tip": "빠르게 돌며 둘레를 계속 벤다"}},
	{"name": "단비", "job": "약초 치유사", "cell": 176, "px": 0.0241, "hp": 1.0, "mp": 1.3, "atk": 0.92, "spd": 1.0, "crit": 0.15, "cd": 0.42, "reach": 15.0, "sfx": "cast", "desc": "스스로 상처를 고치며 오래 버틴다. 느긋하게 즐기기 좋다.",
		"q": {"mp": 12, "cd": 3.0, "name": "꽃씨 뿌리기", "tip": "꽃씨 네 알을 부채꼴로 쏜다"}, "r": {"mp": 24, "cd": 9.0, "name": "치유의 바람", "tip": "체력을 35% 되찾는다"}, "t": {"mp": 30, "cd": 11.0, "name": "가시덩굴", "tip": "땅에서 덩굴이 솟아 계속 찌른다"}},
	{"name": "바위", "job": "망치 전사", "cell": 176, "px": 0.0241, "hp": 1.6, "mp": 0.8, "atk": 1.1, "spd": 0.9, "crit": 0.15, "cd": 0.72, "reach": 2.5, "sfx": "cast", "desc": "느리지만 가장 튼튼하고 한 방이 무겁다.",
		"q": {"mp": 12, "cd": 4.0, "name": "땅울림", "tip": "땅을 내리쳐 둘레를 모두 친다"}, "r": {"mp": 14, "cd": 12.0, "name": "돌 껍질", "tip": "6초 동안 피해를 반만 받는다"}, "t": {"mp": 26, "cd": 11.0, "name": "땅 가르기", "tip": "앞으로 땅이 차례로 터져 나간다"}},
	{"name": "여울", "job": "여우귀 방울무사", "cell": 176, "px": 0.0241, "hp": 1.05, "mp": 1.15, "atk": 1.0, "spd": 1.08, "crit": 0.2, "cd": 0.38, "reach": 2.2, "sfx": "cast", "desc": "칼로 베면서 적을 쫓아가는 여우불을 함께 쓴다.",
		"q": {"mp": 14, "cd": 3.5, "name": "여우불", "tip": "적을 쫓아가는 불 세 개를 띄운다"}, "r": {"mp": 18, "cd": 11.0, "name": "방울 춤", "tip": "체력을 15% 되찾고 8초 동안 공격력이 오른다"}, "t": {"mp": 30, "cd": 11.0, "name": "여우불 고리", "tip": "불꽃 고리가 둘레를 계속 태운다"}},
]
var g: Game
var boost := 0.0; var guard := 0.0; var hop := 0.0; var charge := {}
var _later: Array = []; var _whirls: Array[Dictionary] = []; var _flies: Array[Dictionary] = []; var _mats := {}; var _around: Array[Node3D] = []; var _kind := ""; var _combo := 0; var _rest := 0.0; var _a := 0.0

# 캐릭터마다 기술의 빛깔: 밝은 쪽, 어두운 쪽
const HUE := [["#d8f08a", "#3f7a2a"], ["#9cdcff", "#2450a0"], ["#c8a8ff", "#4a2a9a"], ["#a0ffdc", "#1f7f78"], ["#c09aff", "#35206a"], ["#ffa8cc", "#a0386a"], ["#ffc070", "#7a4420"], ["#ffa04a", "#a02c14"]]
func hue() -> String: return HUE[g.who][0]
func deep() -> String: return HUE[g.who][1]

func clear() -> void:
	boost = 0.0; guard = 0.0; hop = 0.0; charge = {}; _later.clear(); _whirls.clear(); _halo("")
	for q in _flies: if is_instance_valid(q.n): q.n.queue_free()
	_flies.clear()
func after(t: float, f: Callable) -> void: _later.append([t, f])
func chest(y := 0.8) -> Vector3: return g.hero.position + Vector3.UP * y * 1.38 # 키에 맞춘 가슴 높이

func _mat(c: String) -> StandardMaterial3D:
	if not _mats.has(c): var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = Color(c).srgb_to_linear() * 2.2; m.albedo_color.a = 1.0; _mats[c] = m
	return _mats[c]

# ── 땅 ───────────────────────────────────────
## 풀을 눕힌다. spin이 0이면 바깥으로, 아니면 둘레로
func blow(at: Vector3, r: float, k := 1.0, spin := 0.0) -> void:
	var f := g.field; var c := Vector2(at.x, at.z)
	for i in f.around(at, r):
		var v := (f.spot(i) - c).normalized(); var d := v if spin == 0.0 else Vector2(-v.y, v.x) * spin + v * 0.3; f.vx[i] = d.x * k; f.vz[i] = d.y * k; f.act[i] = true
func crack(at: Vector3, r: float, k := 1.0) -> void: for i in g.field.around(at, r): g.field.split(i, k)
func burn(at: Vector3, r: float, far: float) -> void: for i in g.field.around(at, r): g.field.ignite(i, far, true)
func debris(at: Vector3, n: int, r: float, k := 1.0) -> void:
	g.fx.burst(at + Vector3.UP * 0.1, n, "#8a6a48", {"k": Fx.CHIP, "r": r * 0.6, "spd": 3.5 * k, "up": 6.0 * k, "size": 0.2, "life": 0.8, "g": 13.0}); g.fx.burst(at + Vector3.UP * 0.15, int(n * 0.7), "#b8a07c", {"k": Fx.DUST, "r": r * 0.7, "spd": 3.0 * k, "up": 1.2, "size": 0.75, "life": 0.9, "g": -0.3, "a": 0.5, "drag": 2.5})
func jolt(shake: float, stop := 0.0) -> void: g._shake = maxf(g._shake, shake); g.stop = maxf(g.stop, stop)

# ── 때리기 ───────────────────────────────────
func _in(e: Dictionary, at: Vector3, r: float) -> bool: return e.dead <= 0.0 and Vector2(e.p.x - at.x, e.p.z - at.z).length() < r + e.d.r

## 휘둘러 벤다. 그림은 부르는 쪽에서 o로 고른다
func sweep(dir: Vector3, reach: float, half: float, mul: float, push := 4.0, o := {}) -> void:
	if not o.get("mute", false): g.vfx.slash(chest(0.7) - dir * 0.15, dir, reach + 0.75, maxf(half, 1.1) + 0.25, o.get("c", hue()), {"deep": o.get("deep", deep()), "flip": o.get("flip", false), "tilt": o.get("tilt", 0.0), "pitch": o.get("pitch", 0.0), "life": o.get("life", 0.27), "inner": o.get("inner", 0.4)})
	for e in g.mobs:
		if not _in(e, g.pos, reach): continue
		var to := Vector3(e.p.x - g.pos.x, 0, e.p.z - g.pos.z)
		if half < 3.0 and to.length() > e.d.r + 0.4 and absf(angle_difference(atan2(dir.x, dir.z), atan2(to.x, to.z))) > half + asin(clampf(e.d.r / to.length(), 0.0, 1.0)): continue
		e.k = to.normalized() * push; g.damage(e, mul)

func thrust(dir: Vector3, reach: float, mul: float, wide := 1.0) -> void:
	g.vfx.lance(chest(0.75) + dir * 0.35, dir, reach + 1.3, 0.72 * wide, hue(), 0.26); g.fx.burst(chest(0.75) + dir * reach * 0.6, 5, "#dcfff0", {"k": Fx.STREAK, "spd": 1.0, "up": 0.4, "dir": dir * 9.0, "size": 0.1, "glow": 1.8, "life": 0.25, "g": 0.0})
	for e in g.mobs:
		var to := Vector3(e.p.x - g.pos.x, 0, e.p.z - g.pos.z); var along := to.dot(dir)
		if e.dead <= 0.0 and along > -0.2 and along < reach + e.d.r and (to - dir * along).length() < e.d.r + 0.45: e.k = dir * 4.0; g.damage(e, mul)

func slam(at: Vector3, r: float, mul: float, c := "#ffc070") -> void:
	g.vfx.ring(at, r * 1.25, c, 0.5); jolt(0.22, 0.05); g.sfx.play("boom", 0.8)
	for e in g.mobs:
		if _in(e, at, r): var to := Vector3(e.p.x - at.x, 0, e.p.z - at.z); e.k = to.normalized() * 6.0; if not e.boss: e.vy = maxf(e.get("vy", 0.0), 4.0); e.air = maxf(e.get("air", 0.0), 0.05); e.daze = maxf(e.get("daze", 0.0), 0.35)
		if _in(e, at, r): g.damage(e, mul)

## 빛 덩이를 쏜다. kind: 0 구슬, 1 별, 2 꽃, 3 여우불
func bolt(dir: Vector3, mul: float, kind: int, c: String, size: float, o := {}) -> Dictionary:
	var n := g.vfx.ball(kind, c, size, o.get("deep", deep())); var s := g.shoot(dir, mul, n, o); g.vfx.trail(n, c, size * o.get("tail", 0.34), o.get("long", 0.24), 0.8); s.c = c; return s

func whirl(life: float, r: float, mul: float, every: float, kind: String) -> void: _whirls.append({"t": 0.0, "life": life, "r": r, "mul": mul, "every": every, "tick": 0.0, "kind": kind, "a": g.face, "n": 0})
func rush(dir: Vector3, t: float, mul: float, kind := "") -> void: g._dir = dir; g._dash = t; charge = {"mul": mul, "hit": [], "dir": dir, "kind": kind, "tick": 0.0}
func heal(part: float) -> void: var n := roundi(g.max_hp() * part); g.hp = minf(g.max_hp(), g.hp + n); g.hud.pop(g.hero.position + Vector3.UP * 1.9, "+%d" % n, Color("#9dff9a")); g.sfx.play("read")
## a에서 b로 날려 보내고, 닿으면 done을 부른다
func fly(n: Node3D, a: Vector3, b: Vector3, life: float, done: Callable, bow := 0.0) -> void:
	if n.get_parent() == null: add_child(n)
	n.position = a; _flies.append({"n": n, "a": a, "b": b, "t": 0.0, "life": life, "done": done, "bow": bow})

## 몸 둘레를 도는 것: 바위 껍질, 여우불
func _halo(kind: String) -> void:
	if kind == _kind: return
	_kind = kind
	for n in _around: n.queue_free()
	_around.clear()
	if kind == "stone":
		if not g.magic._meshes.has("rock0"): g.magic.make_rocks()
		for i in 6: var n := MeshInstance3D.new(); n.mesh = g.magic._meshes["rock%d" % (i % 3)]; n.material_override = g.magic._stone; n.scale = Vector3(0.62, 0.42, 0.34) * (0.95 + 0.25 * (i % 2)); add_child(n); _around.append(n)
	elif kind == "fox":
		for i in 3: var n := g.vfx.ball(3, "#ffb04a", 0.95, "#a02c14"); add_child(n); _around.append(n)

# ── 평타 ─────────────────────────────────────
func combo() -> int: _combo = (_combo + 1) % 3 if _rest < 1.1 else 0; _rest = 0.0; return _combo
func basic(i: int, dir: Vector3) -> void:
	var flip := _combo % 2 == 0; var last := _combo == 2; var tilt: float = [-0.24, 0.24, 1.15][_combo]
	match i:
		0: var s := g.shoot(dir, 1.0); g.vfx.trail(s.m, "#fff2c4", 0.13, 0.16, 0.7); g.vfx.flash(chest(0.9) + dir * 0.7, 0.7, "#fff0b0", 0.1)
		1: sweep(dir, 2.3, 1.15, 1.4, 6.0 if last else 4.0, {"flip": flip, "tilt": tilt, "c": "#8ed2ff", "life": 0.32 if last else 0.25, "inner": 0.3 if last else 0.45})
		2: bolt(dir, 1.25, 0, "#a890ff", 0.85, {"v": 17.0, "life": 0.95, "tail": 0.5}); g.vfx.flash(chest(1.0) + dir * 0.7, 1.0, "#c8b0ff", 0.14)
		3: thrust(dir, 3.5, 1.3, 1.35 if last else 1.0)
		4:
			sweep(dir, 1.9, 0.95, 0.85, 1.5, {"flip": flip, "tilt": tilt if last else tilt * 2.0, "life": 0.2})
			if last: g.vfx.slash(chest(0.7), dir, 2.5, 1.2, hue(), {"deep": deep(), "flip": true, "tilt": -0.5, "life": 0.22})
		5: bolt(dir, 1.05, 2, "#ff9ac4", 0.75, {"v": 20.0, "life": 0.85, "pop": 2}); g.fx.burst(chest(0.9) + dir * 0.5, 3, "#ffc0dc", {"k": Fx.LEAF, "spd": 1.0, "up": 0.8, "dir": dir * 2.0, "size": 0.16, "life": 0.7, "g": 1.0})
		6: sweep(dir, 2.5, 1.0, 2.2, 7.0, {"flip": flip, "tilt": tilt, "life": 0.34, "inner": 0.25}); var at := g.pos + dir * 1.9; after(0.07, func() -> void: debris(g.vfx.ground(at), 8, 0.7, 0.7); crack(at, 0.55, 0.8); g.vfx.ring(at, 1.5, hue(), 0.3); jolt(0.1))
		7: sweep(dir, 2.2, 1.15, 1.2, 4.0, {"flip": flip, "tilt": tilt}); g.fx.burst(chest(0.6) + dir * 1.4, 6, "#ffa040", {"k": Fx.GLOW, "r": 0.8, "spd": 0.6, "up": 1.6, "size": 0.16, "glow": 2.0, "g": -1.0, "life": 0.45})

# ── 기술 ─────────────────────────────────────
func skill(i: int, k: String, a: Dictionary) -> void:
	var dir: Vector3 = a.dir; var v := g.vfx
	match "%d%s" % [i, k]:
		"0q": # 세 갈래 화살
			v.flash(chest(0.9) + dir * 0.7, 1.5, hue(), 0.16); v.slash(chest(0.85), dir, 1.7, 0.9, hue(), {"deep": deep(), "life": 0.2})
			for o: float in [-0.2, 0.0, 0.2]: var s := g.shoot(dir.rotated(Vector3.UP, o), 1.15); v.trail(s.m, hue(), 0.24, 0.22); s.c = hue()
		"0r": # 불화살
			var s := g.shoot(dir, 2.1, null, {"fire": true}); var n := v.ball(3, "#ff8a24", 1.5, "#a01c08"); s.m.add_child(n); v.trail(s.m, "#ff7a1e", 0.55, 0.26); v.flash(chest(0.9) + dir * 0.7, 1.6, "#ffb050", 0.16); v.light(chest(1.0) + dir, "#ff9040", 1.5, 0.3); g.sfx.play("flare", 0.7)
		"0t": # 화살비: 하늘로 쏘아 올린 화살이 겨눈 자리에 쏟아진다
			v.sigil(a.at, 3.9, hue(), 2.5, 3.0, 0.5); v.flash(chest(1.3), 1.5, hue(), 0.2)
			for n in 5: after(n * 0.04, func() -> void: g.fx.burst(chest(1.3), 2, "#e8ffb0", {"k": Fx.STREAK, "spd": 1.0, "up": 2.0, "dir": Vector3.UP * 24.0 + dir * 5.0, "size": 0.22, "glow": 2.0, "life": 0.4, "g": 0.0}))
			g.rain(a.at, 3.5, 0.6, "arrow")
		"1q": # 회전 베기: 두 겹 칼바람이 한 바퀴 돌며 풀을 눕힌다
			sweep(dir, 3.1, PI, 2.1, 5.0, {"mute": true}); jolt(0.12, 0.04); g.sfx.play("gust", 0.6)
			v.slash(chest(0.65), dir, 3.7, PI, "#8ed2ff", {"deep": deep(), "life": 0.42, "tilt": 0.1, "inner": 0.5, "follow": true}); v.slash(chest(1.0), -dir, 2.9, PI, hue(), {"deep": deep(), "life": 0.36, "tilt": -0.14, "inner": 0.55, "follow": true})
			v.ring(g.pos, 3.9, "#e8f6ff", 0.45, {"deep": "#6a8ab0"}); blow(g.pos, 3.6, 1.0, 1.0); g.fx.burst(chest(0.2), 20, "#9ac050", {"k": Fx.LEAF, "r": 2.2, "spd": 4.0, "up": 3.0, "size": 0.16, "life": 0.9, "g": 3.0})
		"1r": # 방패 돌진
			rush(dir, 0.36, 2.0, "shield"); g.sfx.play("gust", 0.8); v.ring(g.pos, 1.7, hue(), 0.35); debris(g.hero.position, 6, 0.5, 0.5)
		"1t": # 달빛 검기: 지나간 땅이 베인다
			for n in 3: after(n * 0.16, func() -> void:
				g._shoot = 1.0; g.swing(n, 1.0, 0.08); g.sfx.play("cast"); g.sfx.play("gust", 0.5); v.slash(chest(0.8), dir, 2.4, 1.3, "#a4dcff", {"deep": deep(), "flip": n % 2 == 1, "tilt": [0.35, -0.35, 0.0][n], "life": 0.24})
				var m := MeshInstance3D.new()
				for q: Array in [[2.1, 0.0], [1.55, 0.14]]: var w := v.put(Vfx.SLASH, v.shape("arc"), Vector3(0, q[1], -1.3), 99.0, "#8ed4ff", deep(), Vector4(1.05, q[0] * 0.5, q[0], 0)); v.live.erase(w); w.n.reparent(m, false); w.n.set_instance_shader_parameter("prog", -1.0)
				var s := g.shoot(dir, 1.5, m, {"v": 19.0, "life": 0.7, "pierce": true, "r": 0.9}); s.c = hue(); s.cut = 0.0)
		"2q": # 별 고리
			v.sigil(g.pos, 2.2, "#ffe08a", 0.7, 5.0, 2.0); v.ring(g.pos, 3.2, "#ffe8a0", 0.4); v.light(chest(0.2), "#ffe0a0", 0.5, 0.4)
			for n in 8: bolt(dir.rotated(Vector3.UP, n * TAU / 8), 1.3, 1, "#ffd860", 1.15, {"v": 14.0, "life": 0.55, "pierce": true, "deep": "#c06a10", "long": 0.34, "pop": 1})
		"2r": # 별똥별
			var at := v.ground(a.at); v.sigil(at, 2.9, "#ffb45a", 0.75, 5.0, 1.5, 0.2); var n := v.ball(0, "#ffa238", 3.0, "#b02c08"); var core := v.ball(1, "#fff0b0", 2.2, "#ff9a30"); n.add_child(core); core.scale = Vector3.ONE; v.trail(n, "#ff8a2a", 1.5, 0.3); v.trail(core, "#fff0c0", 0.7, 0.2); g.sfx.play("flare", 0.8)
			fly(n, at + Vector3(-5.5, 11.0, -4.0), at + Vector3.UP * 0.4, 0.5, func() -> void:
				g._boom(at, 2.5); v.ring(at, 4.6, "#ffe0a0", 0.6); crack(at, 1.1); g.magic.mark("mark_lava", Vector2(at.x, at.z), 3.0, 8.0, 2.4); jolt(0.42, 0.07); debris(at, 16, 1.0, 1.2); g.fx.burst(at + Vector3.UP * 0.5, 16, "#ffe890", {"k": Fx.STAR, "spd": 5.0, "up": 6.0, "size": 0.34, "glow": 1.8, "life": 0.9, "g": 6.0})
				for q in 7: var w := Vector3.BACK.rotated(Vector3.UP, q * TAU / 7 + 0.3); v.stone(at + w * 1.5, randf_range(0.4, 0.7), w, 2.4))
		"2t": # 은하수
			v.sigil(a.at, 4.5, "#9468ff", 2.5, 6.0, 0.7, 0.3); v.light(a.at + Vector3.UP * 3.0, "#b8a0ff", 2.2, 2.4, 10.0); v.flash(chest(1.5), 2.0, "#d8c8ff", 0.25); g.rain(a.at, 4.0, 0.68, "star")
		"3q": # 연속 찌르기
			for n in 3: after(n * 0.13, func() -> void: g._shoot = 1.0; g.swing(0, 1.0, 0.11); g.sfx.play("gust", 0.6); thrust(dir, 4.4, 1.1, [1.2, 1.2, 1.9][n]); v.lance(chest(0.75) + dir * 0.3, dir.rotated(Vector3.UP, [-0.13, 0.13, 0.0][n]), 4.8, 0.55, "#e8fff4", 0.3); v.slash(chest(0.75) + dir * 1.2, dir, 1.0 + n * 0.25, 2.0, hue(), {"deep": deep(), "pitch": PI / 2, "life": 0.22, "inner": 0.7}); if n == 2: jolt(0.14, 0.05); gale(dir, 5.0))
		"3r": # 매 내리꽂기
			var t := clampf(Vector2(a.at.x - g.pos.x, a.at.z - g.pos.z).length() / 14.5, 0.14, 0.4); v.ring(g.pos, 1.9, hue(), 0.35); blow(g.pos, 1.8); rush(dir, t, 0.0, "hawk"); hop = t; charge.hop = t; v.trail(g.hero, hue(), 1.1, 0.24, 0.55); var mine: Dictionary = v._trails[-1]; g.sfx.play("gust")
			after(t, func() -> void:
				v._trails.erase(mine); slam(g.pos, 2.9, 2.3, hue()); v.pillar(g.pos, 1.6, 4.5, hue(), 0.35); v.wind(v.ground(g.pos), 2.0, 1.6, "#d8fff0", 0.5, 2.0); blow(g.pos, 3.6); crack(g.pos, 0.7); debris(v.ground(g.pos), 10, 0.8)
				g.fx.burst(chest(0.3), 26, "#e8fff6", {"k": Fx.LEAF, "r": 0.6, "spd": 6.0, "up": 5.0, "size": 0.26, "life": 1.1, "g": 3.0}))
		"3t": whirl(2.2, 3.0, 0.75, 0.28, "wind"); for q: Array in [[1.5, 2.2], [2.5, 1.7], [3.2, 1.0]]: var w := v.wind(g.hero.position, q[0], q[1], "#c8ffe8", 2.3, 2.6); w.follow = true; w.off = Vector3.UP * 0.1 # 회오리 창
		"4q": # 표창 던지기
			v.slash(chest(0.9), dir, 1.8, 1.1, hue(), {"deep": deep(), "life": 0.2})
			for n in 5: var m := MeshInstance3D.new(); m.mesh = v.shape("shuriken"); m.scale = Vector3.ONE * 1.5; var s := g.shoot(dir.rotated(Vector3.UP, (n - 2) * 0.15), 0.85, m, {"v": 26.0, "life": 0.6}); s.spin = 26.0; v.trail(m, hue(), 0.3, 0.16); s.c = hue()
		"4r": shadow(dir) # 그림자 밟기
		"4t": whirl(1.7, 2.5, 0.62, 0.17, "blade"); smoke(g.hero.position, 14); g.sfx.play("gust", 0.7) # 칼춤
		"5q": # 꽃씨 뿌리기
			g.fx.burst(chest(0.9) + dir * 0.5, 12, "#ffc0dc", {"k": Fx.LEAF, "spd": 2.0, "up": 1.5, "dir": dir * 4.0, "size": 0.2, "life": 0.8, "g": 1.5}); v.flash(chest(0.9) + dir * 0.6, 1.3, "#ffd0e4", 0.15)
			for n in 4: bolt(dir.rotated(Vector3.UP, (n - 1.5) * 0.17), 0.95, 2, ["#ff8abc", "#ffe070", "#c8a0ff", "#ffb090"][n], 1.0, {"v": 20.0, "life": 0.8, "pop": 2})
		"5r": # 치유의 바람: 불을 끄고 그을린 풀을 되살린다
			heal(0.35); v.sigil(g.pos, 3.4, "#9af08a", 1.5, 5.0, 0.8, 0.15); v.pillar(g.pos, 2.6, 4.2, "#b8ffa0", 0.9); v.ring(g.pos, 4.0, "#c8ffb0", 0.7); v.light(chest(1.2), "#a8ff90", 2.0, 0.9); var w := v.wind(g.hero.position, 1.5, 2.4, "#e0ffd0", 1.1, 2.0); w.follow = true; w.off = Vector3.ZERO
			g.fx.burst(chest(0.1), 26, "#ffc0e0", {"k": Fx.FLOWER, "r": 2.8, "spd": 0.5, "up": 3.0, "size": 0.26, "life": 1.5, "g": 0.6}); g.fx.burst(chest(0.1), 26, "#c8ff9a", {"k": Fx.GLOW, "r": 2.4, "spd": 0.3, "up": 3.0, "size": 0.16, "glow": 1.8, "life": 1.3, "g": -0.5}); g.sfx.play("gust", 0.4)
			var f := g.field
			for c in f.around(g.pos, 3.4): if f.fire[c] > 0.0: f._out(c)
			for c in f.around(g.pos, 3.4): f.burnt[c] = 0.0; f.dug[c] *= 0.2
		"5t": # 가시덩굴: 덩굴이 남아 적의 발을 묶는다
			v.sigil(a.at, 4.0, "#8ae060", 2.4, 4.0, -0.5); crack(a.at, 1.0, 0.6); g.sfx.play("quake", 0.6); jolt(0.16); g.rain(a.at, 3.6, 0.66, "vine")
			for n in 13: var q := Vector2.from_angle(n * 2.4) * sqrt(n / 13.0) * 3.3; after(0.1 + n * 0.035, func() -> void: var p: Vector3 = a.at + Vector3(q.x, 0, q.y); v.vine(p, randf_range(1.15, 1.9), 2.5); debris(v.ground(p), 3, 0.3, 0.6))
		"6q": # 땅울림: 바위가 둥글게 두 번 솟는다
			slam(g.pos, 3.5, 2.2); jolt(0.38, 0.08); g.sfx.play("quake"); crack(g.pos, 1.5); debris(g.hero.position, 22, 1.6, 1.1); v.flash(chest(0.3), 2.6, hue(), 0.2); g.magic.mark("mark_earth", Vector2(g.pos.x, g.pos.z), 4.6, 7.0)
			for row in 2: for n in 8 + row * 4: var w := Vector3.BACK.rotated(Vector3.UP, (n + row * 0.5) * TAU / (8 + row * 4)); var at: Vector3 = g.pos + w * (1.7 + row * 1.4); after(row * 0.1, func() -> void: v.stone(at, randf_range(0.55, 0.8) + row * 0.15, w, 1.5); crack(at, 0.5); g.fx.burst(v.ground(at), 2, "#8a6a48", {"k": Fx.CHIP, "spd": 2.0, "up": 5.0, "size": 0.2, "g": 12.0, "life": 0.7}))
		"6r": # 돌 껍질
			guard = 6.0; v.ring(g.pos, 2.4, hue(), 0.4); v.dome(g.hero.position, 1.5, "#ffd8a0", 0.7).merge({"follow": true, "off": Vector3.ZERO}); debris(g.hero.position, 14, 1.2, 0.9); crack(g.pos, 0.9, 0.7); g.sfx.play("quake", 0.7); jolt(0.12)
		"6t": # 땅 가르기
			g.sfx.play("quake"); v.slash(chest(0.8), dir, 3.0, 1.0, hue(), {"deep": deep(), "pitch": 0.5, "life": 0.3})
			for n in 5:
				var at: Vector3 = g.pos + dir * (1.8 + n * 2.0)
				after(n * 0.13, func() -> void:
					slam(at, 1.9, 1.5); crack(at, 1.1); debris(v.ground(at), 12, 0.9)
					for q in 4: var s := Vector3(dir.z, 0, -dir.x) * (q - 1.5) * 0.62; v.stone(at + s + dir * randf_range(-0.4, 0.4), (0.75 + n * 0.14) * (1.15 - absf(q - 1.5) * 0.25), s * 0.6 + dir * 0.35, 2.2))
		"7q": # 여우불
			v.flash(chest(0.9), 1.6, "#ffc060", 0.2); g.sfx.play("flare", 0.6)
			for n in 3: bolt(dir.rotated(Vector3.UP, (n - 1) * 0.7), 1.25, 3, "#ff9a30", 1.35, {"v": 13.0, "life": 1.5, "home": true, "deep": "#a82408", "tail": 0.4, "long": 0.4, "pop": 3})
		"7r": # 방울 춤
			boost = 8.0; heal(0.15); g.sfx.play("coin", 0.7); v.sigil(g.pos, 2.8, "#ffd060", 1.3, 4.0, 1.6, 0.15); v.pillar(g.pos, 1.8, 3.6, "#ffd890", 0.6)
			for n in 3: after(n * 0.16, func() -> void: v.ring(g.pos, 2.2 + n * 0.8, "#ffe090", 0.5); g.sfx.play("coin", 0.4))
			g.fx.burst(chest(0.4), 18, "#ffe080", {"k": Fx.STAR, "r": 1.0, "spd": 2.5, "up": 3.5, "size": 0.32, "glow": 1.7, "life": 1.0, "g": 2.5})
		"7t": # 여우불 고리
			whirl(2.6, 3.2, 0.7, 0.3, "fire"); g.sfx.play("flare"); v.ring(g.pos, 3.8, "#ffb050", 0.4)
			for q: Array in [[3.0, 1.7], [2.55, 1.1]]: var w := v.wall(g.pos, q[0], q[1], "#ff8420", "#8a1a06", 2.7); w.follow = true; w.off = Vector3.DOWN * 0.1
			v.light(chest(1.5), "#ff9a50", 2.2, 2.6, 8.0)

## 앞으로 부는 세찬 바람: 풀이 눕는다
func gale(dir: Vector3, far: float) -> void:
	var f := g.field; var d := Vector2(dir.x, dir.z); var me := Vector2(g.pos.x, g.pos.z)
	for i in f.around(g.pos + dir * far * 0.5, far * 0.6): var v := f.spot(i) - me; if v.dot(d) > 0.0 and absf(v.cross(d)) < 1.3: f.vx[i] = d.x; f.vz[i] = d.y; f.act[i] = true

func smoke(at: Vector3, n: int) -> void: g.fx.burst(at + Vector3.UP * 0.6, n, "#4a3a78", {"k": Fx.DUST, "r": 0.4, "spd": 1.6, "up": 1.0, "size": 0.9, "life": 0.7, "g": -0.5, "a": 0.75}); g.fx.burst(at + Vector3.UP * 0.6, n / 2, "#b48aff", {"k": Fx.GLOW, "r": 0.5, "spd": 1.5, "up": 1.5, "size": 0.14, "glow": 2.0, "life": 0.6, "g": -0.5})

func shadow(dir: Vector3) -> void:
	var v := g.vfx; var e := g.nearest(9.0); var from := g.hero.position; smoke(from, 16); v.ghost("#7a4ad0", 0.55); g.sfx.play("gust", 0.7)
	if e.is_empty(): g._dir = dir; g._dash = 0.3; charge = {"mul": 0.0, "hit": [], "dir": dir, "kind": "shadow", "tick": 0.0}; return
	var to := Vector3(e.p.x - g.pos.x, 0, e.p.z - g.pos.z).normalized(); g.pos = g.world.collide(e.p + to * (e.d.r + 0.7), 0.33); g.hero.position = Vector3(g.pos.x, g.world.floor_y(g.pos.x, g.pos.z), g.pos.z); g.face = atan2(-to.x, -to.z); g._dash = 0.05
	for n in 4: v.ghost("#9a6af0", 0.25 + n * 0.07, from.lerp(g.hero.position, (n + 1) / 5.0), 0.5)
	smoke(g.hero.position, 10); var at: Vector3 = e.a.position + Vector3.UP * 0.7
	for n in 2: after(n * 0.06, func() -> void: v.slash(at + to * 1.2, -to, 2.9, 1.3, "#e0c8ff", {"deep": deep(), "flip": n == 1, "tilt": [0.75, -0.75][n], "life": 0.3, "inner": 0.3}))
	v.flash(at, 3.0, "#e0c0ff", 0.24); jolt(0.16, 0.07); g.damage(e, 2.9)

# ── 매 프레임 ────────────────────────────────
func tick(dt: float) -> void:
	boost = maxf(0.0, boost - dt); guard = maxf(0.0, guard - dt); _rest += dt; _a += dt
	for q: Array in _later.duplicate():
		q[0] -= dt
		if q[0] <= 0.0: _later.erase(q); if g.dead <= 0.0: q[1].call()
	for q in _flies.duplicate():
		q.t += dt; var f: float = minf(1.0, q.t / q.life); q.n.position = (q.a as Vector3).lerp(q.b, f * f * 0.5 + f * 0.5) + Vector3.UP * sin(f * PI) * q.bow
		if f >= 1.0: _flies.erase(q); q.n.queue_free(); if g.dead <= 0.0: q.done.call()
	if charge: _charge(dt)
	for w: Dictionary in _whirls.duplicate(): _spin(w, dt)
	_halo("stone" if guard > 0.0 else "fox" if boost > 0.0 else "")
	for i in _around.size():
		var n := _around[i]
		if _kind == "stone": var a := _a * 1.5 + i * TAU / 6; n.position = g.hero.position + Vector3(cos(a) * 1.0, 0.45 + 0.4 * (i % 2) + sin(_a * 2.0 + i) * 0.07, sin(a) * 1.0) * minf(1.0, guard * 3.0); n.rotation = Vector3(0.2, -a + PI / 2, 0.1)
		else: var a := _a * 2.6 + i * TAU / 3; n.position = g.hero.position + Vector3(cos(a) * 0.85, 0.75 + sin(_a * 3.0 + i * 2.0) * 0.18, sin(a) * 0.85); n.scale = Vector3.ONE * 0.95 * minf(1.0, boost * 2.0)
	if boost > 0.0 and randf() < dt * 10.0: g.fx.burst(chest(0.2), 1, "#ffb060", {"k": Fx.GLOW, "r": 0.5, "spd": 0.2, "up": 1.6, "g": -0.5, "size": 0.13, "glow": 2.0, "life": 0.6})

func _charge(dt: float) -> void:
	for e in g.mobs:
		if charge.mul > 0.0 and _in(e, g.pos, 1.0) and not e.a.get_instance_id() in charge.hit: charge.hit.append(e.a.get_instance_id()); e.k = charge.dir * 11.0; g.damage(e, charge.mul); g.vfx.ring(e.p, 2.2, hue(), 0.35); jolt(0.2, 0.06); g.sfx.play("boom", 0.5)
	charge.tick -= dt; var d: Vector3 = charge.dir
	if charge.tick <= 0.0:
		charge.tick = 0.06
		match charge.kind:
			"shield": g.vfx.ghost("#5a9ae8", 0.3, Vector3.INF, 0.5); g.vfx.slash(chest(0.75) + d * 0.2, d, 1.7, 1.25, "#c8ecff", {"deep": deep(), "life": 0.2, "inner": 0.45, "follow": true, "flip": randf() < 0.5, "tilt": randf_range(-0.2, 0.2)}); blow(g.pos, 1.3)
			"hawk": g.vfx.ghost("#70e8c0", 0.25, Vector3.INF, 0.5)
			"shadow": g.vfx.ghost("#8a5ae0", 0.35, Vector3.INF, 0.6); smoke(g.hero.position, 2)
		if charge.kind == "shield": g.fx.burst(chest(0.15), 3, "#c8b088", {"k": Fx.DUST, "r": 0.3, "spd": 1.0, "up": 0.8, "dir": -d * 2.0, "size": 0.6, "life": 0.6, "g": -0.2, "a": 0.5})
	var lift := 0.0
	if charge.has("hop"): lift = sin(clampf(1.0 - g._dash / charge.hop, 0.0, 1.0) * PI) * 1.9
	if g._dash <= 0.0: charge = {}; lift = 0.0
	g.hero.lift(lift)

func _spin(w: Dictionary, dt: float) -> void:
	w.t += dt; w.tick -= dt; w.a += dt * 15.0; g._shoot = maxf(g._shoot, 0.6); g.swing(0, 1.0, 0.16); g.face = w.a; var v := g.vfx; var out: Vector3 = Vector3.BACK.rotated(Vector3.UP, w.a)
	match w.kind:
		"wind": if randf() < dt * 30.0: g.fx.burst(chest(0.2), 1, ["#a8d060", "#e8fff0", "#7ab848"][randi() % 3], {"k": Fx.LEAF, "r": w.r, "spd": 2.0, "up": 4.0, "size": 0.2, "life": 0.8, "g": 1.5, "dir": out.cross(Vector3.UP) * 3.0})
		"fire":
			if randf() < dt * 40.0: var a := randf() * TAU; g.fx.burst(chest(0.4) + Vector3(cos(a), 0, sin(a)) * (w.r - 0.2), 1, "#ffa040", {"k": Fx.GLOW, "spd": 0.6, "up": 3.0, "g": -1.5, "size": 0.16, "glow": 2.2, "life": 0.7})
	if w.tick <= 0.0:
		w.tick = w.every; w.n += 1; g.sfx.play("cast", 0.5); jolt(0.05)
		match w.kind:
			"wind": v.slash(chest(0.6), out, w.r + 0.6, 2.4, "#d8fff0", {"deep": deep(), "life": 0.3, "tilt": randf_range(-0.12, 0.12), "inner": 0.6, "follow": true}); blow(g.pos, w.r + 0.5, 1.0, 1.0)
			"blade":
				var q := Vector3(randf_range(-0.9, 0.9), 0, randf_range(-0.9, 0.9))
				for n in 2: v.slash(chest(0.75) + q * n * 0.5, out if n == 0 else -out, w.r + 0.5, 1.6, ["#e8d8ff", "#b08aff"][n], {"deep": deep(), "life": 0.24, "tilt": randf_range(-0.6, 0.6), "flip": n == 1, "inner": 0.5, "follow": true})
				v.ghost("#8a5ae0", 0.26, g.hero.position + q, 0.45); smoke(g.hero.position + q, 1)
			"fire": for n in 10: var a: float = n * TAU / 10 + w.a; var p: Vector3 = g.pos + Vector3(cos(a), 0, sin(a)) * (w.r - 0.2); for c in g.field.around(p, 0.35): g.field.ignite(c, 1.0)
		for e in g.mobs:
			if _in(e, g.pos, w.r): g.damage(e, w.mul)
	if w.t > w.life or g.dead > 0.0: _whirls.erase(w)
