class_name Favors
extends Node3D
## 마을 사람들의 새 부탁 일곱 가지, 날마다 바뀌는 마을 게시판, 마을 잔치

const ROAD := [Vector2(12.8, 2.5), Vector2(15.4, 8.6), Vector2(19.0, 5.0), Vector2(23.0, 11.2), Vector2(27.2, 4.9)] # 길가 등불
const HIDE := [Vector2(45.6, -8.0), Vector2(35.3, 1.9), Vector2(39.2, 22.7)] # 소리가 숨는 곳
const CLUES := ["파란 지붕 집 뒤쪽에서 키득대는 소리가 났다", "대장간 화덕 뒤에서 그림자가 움직였다", "양 우리 안, 건초 옆이 수상하다"]
const MAIL := ["bori", "smith", "maru"]; const BOWL := ["haru", "mulsae", "maru"]
const SOUP := 26.0 # 수프가 식을 때까지(초)
const BIG := 50 # 물새가 바라는 물고기 크기(cm)
const BOARD := Vector2(41.9, 3.0)
const JOBS := [
	{"t": "게시판: 텃밭 채소를 뽑자", "n": 5, "k": "plant"}, {"t": "게시판: 버섯돌이를 쫓아내자", "n": 4, "k": "mushroom"}, {"t": "게시판: 물고기를 낚자", "n": 2, "k": "fish"},
	{"t": "게시판: 모닥불에서 요리하자", "n": 2, "k": "cook"}, {"t": "게시판: 돌등 멧돼지를 쫓아내자", "n": 4, "k": "boar"},
]
const SEATS := {"maru": 0.0, "bori": 0.9, "sori": 1.75, "dalrae": 2.6, "haru": 3.5, "smith": 4.35, "mulsae": 5.2, "dodam": 5.85}
const CHEER := {
	"bori": "수프도 꼬치도 잔뜩 있어! 오늘은 아무도 굶으면 안 돼.", "smith": "크흠, 난 이런 자리가 영 쑥스럽구먼. …고맙네.", "dalrae": "오늘만큼은 전부 공짜예요! 장부는 내일 쓸래요.",
	"sori": "불꽃이다! 나 저렇게 큰 꽃은 처음 봐!", "haru": "봐, 길 끝까지 불이 켜져 있어. 이제 밤길이 무섭지 않아.", "mulsae": "못에 불빛이 비치니 물고기들도 잔치인 줄 알겠구먼.", "dodam": "이 잔치 이야기를 편지에 써서 멀리멀리 보낼 거야!",
}
var g: Game
var soup := 0.0 # 남은 시간. 0이면 나르는 중이 아니다
var after := false # 잔치를 마치고도 아침까지는 모여 있는다
var _glow: Array[MeshInstance3D] = []; var _light: Array[OmniLight3D] = []; var _flags: Node3D; var _giggle := 0.0; var _rocket := 0.0

func setup(game: Game) -> void:
	g = game
	for p: Vector2 in ROAD: _post(p)
	_board(); _bunting()

func _mesh(k: MeshKit, m: Material, on: Node3D) -> MeshInstance3D: var n := MeshInstance3D.new(); n.mesh = k.commit(); n.material_override = m; on.add_child(n); return n

func _post(p: Vector2) -> void:
	var k := MeshKit.new(); var y := g.world.height(p.x, p.y); var b := Vector3(p.x, y, p.y); var wood := "#5a3e2c"
	for i in 5: k.at(b + Vector3(cos(i * 1.26) * 0.22, 0.08, sin(i * 1.26) * 0.22), Vector3(0.26, 0.24, 0.22), World.STONE[i], Vector3(0, i * 1.26, 0), 0.5)
	k.at(b + Vector3(0, 1.15, 0), Vector3(0.14, 2.3, 0.14), wood); k.at(b + Vector3(0.24, 2.2, 0), Vector3(0.72, 0.1, 0.1), wood); k.at(b + Vector3(0.14, 1.98, 0), Vector3(0.07, 0.46, 0.07), wood, Vector3(0, 0, -0.8))
	var c := b + Vector3(0.5, 1.82, 0); k.at(c + Vector3(0, 0.24, 0), Vector3(0.4, 0.08, 0.4), "#2e2a30"); k.at(c + Vector3(0, 0.31, 0), Vector3(0.24, 0.08, 0.24), "#2e2a30"); k.at(c + Vector3(0, -0.22, 0), Vector3(0.34, 0.06, 0.34), "#2e2a30")
	for s: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]: k.at(c + Vector3(s.x * 0.14, 0, s.y * 0.14), Vector3(0.04, 0.42, 0.04), "#2e2a30")
	_mesh(k, g.world._solid, self); g.world.block(p.x, p.y, 0.24); k = MeshKit.new(); k.at(c, Vector3(0.24, 0.38, 0.24), "#ffffff")
	var m := StandardMaterial3D.new(); m.albedo_color = Color("#3c444c"); m.emission = Color("#ffb45a"); m.emission_enabled = true; m.emission_energy_multiplier = 0.0; _glow.append(_mesh(k, m, self))
	var l := OmniLight3D.new(); l.position = c + Vector3(0, -0.1, 0.1); l.omni_range = 9.0; l.omni_attenuation = 1.3; l.light_color = Color("#ffae58"); l.visible = false; add_child(l); _light.append(l)

func _board() -> void:
	var k := MeshKit.new(); var b := Vector3(BOARD.x, g.world.height(BOARD.x, BOARD.y), BOARD.y); var wood := "#6d4630"
	for s: float in [-0.95, 0.95]: k.at(b + Vector3(s, 0.95, 0), Vector3(0.15, 1.9, 0.15), wood); g.world.block(BOARD.x + s, BOARD.y, 0.25)
	g.world.block(BOARD.x, BOARD.y, 0.35)
	for i in 4: k.at(b + Vector3(0, 0.75 + i * 0.27, 0), Vector3(1.85, 0.25, 0.08), ["#a87448", "#9a683e", "#b07c50", "#a06e44"][i])
	for s: float in [-1.0, 1.0]:
		for i in 6: k.at(b + Vector3(-1.05 + i * 0.42, 2.0, s * 0.2), Vector3(0.41, 0.08, 0.5), ["#4d6a50", "#55755a", "#466048"][i % 3], Vector3(s * 0.55, 0, 0))
	for q: Array in [[-0.6, 1.3, 0.36, 0.44, "#fff4d8", 0.08], [-0.12, 1.2, 0.34, 0.5, "#f4e2b8", -0.06], [0.34, 1.34, 0.32, 0.36, "#ffe9e0", 0.1], [0.68, 1.12, 0.3, 0.42, "#e8f2e0", -0.1], [-0.5, 0.82, 0.4, 0.24, "#f4e2b8", -0.05], [0.28, 0.84, 0.36, 0.26, "#fff4d8", 0.06]]:
		k.at(b + Vector3(q[0], q[1], 0.06), Vector3(q[2], q[3], 0.02), q[4], Vector3(0, 0, q[5])); k.at(b + Vector3(q[0], q[1] + q[3] * 0.38, 0.08), Vector3(0.06, 0.06, 0.03), "#d8433a")
		for i in 3: k.at(b + Vector3(q[0], q[1] + 0.06 - i * 0.07, 0.072), Vector3(q[2] * 0.66, 0.02, 0.01), "#8a7458", Vector3(0, 0, q[5]))
	_mesh(k, g.world._solid, self)

## 잔치 날 모닥불 위로 건 깃발 줄과 작은 등. 그 뒤로도 마을에 남는다
func _bunting() -> void:
	_flags = Node3D.new(); add_child(_flags); var k := MeshKit.new(); var bulb := MeshKit.new(); var hub := Vector3(44, 5.6, 8)
	k.at(Vector3(hub.x, 0, hub.z) + Vector3(0, 5.55, 0), Vector3(0.3, 0.1, 0.3), "#c89a4c")
	for p: Vector3 in [Vector3(38.2, 3.3, 3.2), Vector3(50.6, 3.3, 3.4), Vector3(39.6, 3.4, 13.4), Vector3(49.4, 3.4, 13.2)]:
		var y := g.world.height(p.x, p.z); k.at(Vector3(p.x, y + 1.9, p.z), Vector3(0.12, 3.8, 0.12), "#6d4630"); k.at(Vector3(p.x, y + 3.85, p.z), Vector3(0.24, 0.16, 0.24), "#e0b04c"); var a := Vector3(p.x, y + 3.7, p.z); var n := 16; var was := a; var yaw := -atan2(hub.z - a.z, hub.x - a.x)
		for i in range(1, n + 1):
			var f := float(i) / n; var q := a.lerp(hub, f) + Vector3.DOWN * sin(f * PI) * 0.85; k.tube(was, q, 0.018, 0.018, MeshKit.col("#e8dcc0"), 4)
			if i < n and i % 4 != 0:
				var d := (q - was).normalized() * 0.17; var c := MeshKit.col(["#d8433a", "#f0b840", "#4f9a8a", "#f4ecd8", "#8a5ab0"][i % 5], 0.9); var nor := Vector3(sin(yaw), 0, cos(yaw))
				k.tri(q - d, q + d, q + Vector3.DOWN * 0.46, nor, c); k.tri(q + d, q - d, q + Vector3.DOWN * 0.46, -nor, c)
			elif i < n: k.at(q + Vector3.DOWN * 0.08, Vector3(0.1, 0.08, 0.1), "#3a3038"); bulb.at(q + Vector3.DOWN * 0.24, Vector3(0.2, 0.26, 0.2), "#ffffff")
			was = q
	_mesh(k, g.world._solid, _flags); _mesh(bulb, g.world.lamp_mat, _flags).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _flags.visible = false

# ── 부탁의 상태 ───────────────────────────────
func s(id: String) -> int: return g.side[id].s
func has(dish: String) -> String: return dish if g.craft.have(dish) else dish + "+" if g.craft.have(dish + "+") else ""
## 아직 받지 않은 부탁이 열렸는지
func open(id: String) -> bool:
	if s(id) != 0: return false
	match id:
		"lamp": return g.step >= 1
		"mail": return g.step >= 2
		"hide": return s("sheep") == 3
		"soup": return g.step >= 2 and s("cook") == 3
		"fish": return s("cook") >= 1
		"dish": return s("herb") == 3 and s("cook") >= 1
		"hunt": return g.step >= 5
		"party": return Folk.SIDE.keys().all(func(k: String) -> bool: return k in ["party", "board"] or s(k) == 3)
	return false
## 이 주민이 새로 부탁하려는 것
func offer(who: String) -> String:
	for id: String in ["party", "mail", "lamp", "hide", "soup", "fish", "dish", "hunt"]:
		if (who == "bori" if id == "party" else Folk.SIDE[id].who == who) and open(id): return id # 잔치는 보리가 부른다
	return ""
func fest() -> bool: return s("party") in [1, 2] or after
## 이 주민에게 건넬 편지나 수프가 있는지
func parcel(who: String) -> String:
	if s("mail") == 1 and who in MAIL and not MAIL.find(who) in g.side.mail.got: return "mail"
	if soup > 0.0 and who in BOWL and not BOWL.find(who) in g.side.soup.got: return "soup"
	return ""
func cold() -> bool: return s("soup") == 1 and soup <= 0.0

func sign(who: String) -> String:
	if s("party") == 1: return "" if who == "maru" or SEATS.keys().find(who) in g.side.party.got else "!"
	if s("party") == 2: return "?" if who == "maru" else ""
	if parcel(who) != "": return "?"
	for id: String in ["mail", "lamp", "fish", "dish", "hunt", "soup"]:
		if s(id) == 2 and Folk.SIDE[id].who == who: return "?"
	return "!" if offer(who) != "" or who == "bori" and cold() else ""
func board_sign() -> String: return "" if g.step < 2 or fest() else "?" if s("board") == 2 else "!" if s("board") == 0 and g.side.board.day != g.day else ""

func line(id: String) -> String:
	var q: Dictionary = g.side[id]; var d: Dictionary = Folk.SIDE[id]
	if id == "board": var j: Dictionary = JOBS[q.k]; return "%s (%d/%d)" % [j.t, q.got.size(), j.n] if q.s == 1 else d.back
	if q.s == 2: return d.back
	if id == "hide": return "소리를 찾자 (%d/3) · %s" % [q.got.size(), CLUES[mini(q.got.size(), 2)]]
	if id == "soup" and soup <= 0.0: return "수프가 식었다. 보리에게 다시 받자"
	if id == "dish": return "달래에게 줄 요리를 만들자 · 들판 수프 %d/1, 버섯 고기볶음 %d/1" % [1 if has("soup") else 0, 1 if has("stir") else 0]
	return "%s (%d/%d)" % [d.t, q.got.size(), d.n]

func targets(id: String) -> Array:
	var q: Dictionary = g.side[id]; var at: Dictionary = g.folk.at
	if id == "board":
		if q.s == 2: return [BOARD]
		match JOBS[q.k].k:
			"plant": return [Vector2(50, 17.2)]
			"mushroom": return [Vector2(0, 34)]
			"fish": return [World.DOCK_A + World.DOCK_DIR * 6.0]
			"cook": return [Village.CENTER]
		return [Vector2(3, -41)]
	if q.s == 2: return [at[Folk.SIDE[id].who]]
	match id:
		"mail": return MAIL.filter(func(w: String) -> bool: return parcel(w) == "mail").map(func(w: String) -> Vector2: return at[w])
		"soup": return BOWL.filter(func(w: String) -> bool: return parcel(w) == "soup").map(func(w: String) -> Vector2: return at[w]) if soup > 0.0 else [at.bori]
		"lamp": return range(5).filter(func(i: int) -> bool: return not i in q.got).map(func(i: int) -> Vector2: return ROAD[i])
		"fish": return [World.DOCK_A + World.DOCK_DIR * 6.0]
		"dish": return [Village.CENTER]
		"hunt": return [Vector2(3, -41)]
	return []

func _take(id: String, tell := "부탁을 받았습니다") -> void: g.side[id].s = 1; g.side[id].got = []; g.sfx.play("quest"); g.hud.toast(tell); g.save()
func _add(id: String, v: int, n: int) -> void:
	var q: Dictionary = g.side[id]; q.got.append(v)
	if q.got.size() >= n: q.s = 2; g.sfx.play("quest"); g.hud.toast(Folk.SIDE[id].back)
	g.save()

## 바깥에서 일어난 일: 처치, 낚시(크기), 채소, 요리
func note(kind: String, size := 0) -> void:
	if s("hunt") == 1 and kind == "boar": _add("hunt", g.side.hunt.got.size(), Folk.SIDE.hunt.n)
	if s("fish") == 1 and kind == "fish" and size >= BIG: _add("fish", size, 1)
	if s("board") == 1 and JOBS[g.side.board.k].k == kind: _add("board", g.side.board.got.size(), JOBS[g.side.board.k].n)

# ── 할 수 있는 일 ─────────────────────────────
func near(p: Vector2) -> Dictionary:
	if s("lamp") == 1:
		for i in 5:
			if not i in g.side.lamp.got and p.distance_to(ROAD[i]) < 1.9: return {"label": "길가 등불 켜기", "lamp": i}
	if p.distance_to(BOARD) < 1.8 and not fest(): return {"label": "마을 게시판 보기", "board": true}
	return {}

func use(t: Dictionary) -> void:
	if t.has("lamp"):
		var i: int = t.lamp; g.face = atan2(ROAD[i].x - g.pos.x, ROAD[i].y - g.pos.z); g.sfx.play("read"); g.fx.burst(_light[i].position, 30, "#ffc868", {"glow": 2.4, "up": 2.0, "g": 1.0, "life": 1.0}); _add("lamp", i, 5)
	else: _read_board()

func _read_board() -> void:
	var q: Dictionary = g.side.board; var who := "마을 게시판"; g.face = atan2(BOARD.x - g.pos.x, BOARD.y - g.pos.z)
	if g.step < 2: g.say(who, ["\"언덕지기 마루 어르신께 수프를 가져다줄 분을 찾습니다. 보리\""])
	elif q.s == 2: g.say(who, ["쪽지에 '다 했음'이라고 적자, 아래 달린 주머니에서 금화가 짤랑거린다."], func() -> void: g.folk._give("board", 80, 45, ""); q.s = 0; q.got = []; q.day = g.day; g.save())
	elif q.s == 1: g.say(who, ["아직 하고 있는 일이 있다.", line("board")])
	elif q.day == g.day: g.say(who, ["오늘 붙은 쪽지는 모두 떼었다. 내일 새 쪽지가 붙을 것이다."])
	else:
		var can := range(JOBS.size()).filter(func(i: int) -> bool: return (JOBS[i].k != "fish" or s("cook") >= 1) and (JOBS[i].k != "boar" or g.step >= 5)); var k: int = can[g.day % can.size()]
		g.say(who, [["\"텃밭 채소 다섯 개만 뽑아 주세요. 허리가 아파서요.\"", "\"버섯돌이가 길을 막아요. 네 마리만 쫓아 주세요.\"", "\"저녁거리로 물고기 두 마리 부탁해요.\"", "\"모닥불에서 아무 요리나 두 번만 해 주세요. 냄새만 맡아도 좋아요.\"", "\"등성이 멧돼지가 또 밭을 노려요. 네 마리만 쫓아 주세요.\""][k] + "\n이 쪽지를 뗄까?"], func() -> void: q.k = k; _take("board", "쪽지를 떼었습니다"), true)

# ── 대화 ─────────────────────────────────────
## 새 부탁과 얽힌 말이면 처리하고 true
func talk(id: String, who: String) -> bool:
	if fest(): _fest_talk(id, who); return true
	if s("hide") == 1 and id == "sori": _found(who); return true
	var p := parcel(id)
	if p != "": _hand(p, id, who); return true
	for k: String in ["mail", "lamp", "fish", "dish", "hunt", "soup"]:
		if s(k) == 2 and Folk.SIDE[k].who == id: _thank(k, who); return true
	if id == "bori" and cold(): g.say(who, ["어머, 식어 버렸구나. 괜찮아, 냄비에 아직 많이 있어.", "준비되면 바로 퍼 줄게. 자, 다시 뛰어!"], func() -> void: _pour()); return true
	var o := offer(id)
	if o != "": _ask(o, who); return true
	match id:
		"haru": g.say(who, [["아직 못 켠 등불이 있어? 서쪽 길가를 따라가 봐."], ["불 켜진 길을 보면 마음이 놓여. 돌아올 사람이 있다는 뜻이잖아."]][0 if s("lamp") == 1 else 1])
		"dodam": g.say(who, ["편지 세 통, 잘 부탁해! 마루 어르신은 서쪽 광장에 계셔."] if s("mail") == 1 else ["답장은 꼭 내가 가져다줄게. 편지꾼의 약속이야."])
		"mulsae": g.say(who, ["%dcm가 넘는 놈이면 되네. 잉어나 메기를 노려 보게." % BIG] if s("fish") == 1 else ["물은 서두르는 사람에게 아무것도 안 준다네."] if s("fish") == 3 else ["낚싯대는 여관의 보리가 갖고 있지. 하나 얻어 오면 재미난 걸 가르쳐 주겠네."])
		_: return false
	return true

func _ask(id: String, who: String) -> void:
	match id:
		"lamp": g.say(who, ["난 등지기 하루야. 마을에서 광장까지 길가 등불이 다섯 개 있는데, 바람이 멎은 뒤로 다 꺼져 버렸어.", "난 마을 등불을 지켜야 해서 멀리 못 가. 이 불씨로 길가 등불을 켜 줄래? 한번 켜면 다시는 안 꺼질 거야."], func() -> void: _take(id, "불씨를 받았습니다"))
		"mail": g.say(who, ["안녕! 난 편지꾼 도담이야. 그런데 신발 밑창이 떨어져서 꼼짝을 못 해.", "보리 아주머니, 쇠돌 아저씨, 그리고 광장의 마루 어르신. 이 편지 세 통만 전해 줄래?"], func() -> void: _take(id, "편지 세 통을 받았습니다"))
		"hide": g.say(who, ["양들이 돌아와서 심심하지 않아! 그래도 너랑 놀고 싶어. 우리 숨바꼭질하자!", "내가 세 번 숨을 테니까 다 찾아봐. 웃음소리가 들려도 모른 척하기 없기다!"], func() -> void: _take(id, "소리가 숨었습니다"); _vanish(g.folk._actors.sori.position))
		"soup": g.say(who, ["네 덕에 기운이 났으니 이번엔 내가 이웃을 챙길 차례야. 수프를 세 그릇 펐어.", "하루, 못가의 물새, 광장의 마루 어르신께 부탁해. 식기 전에, %d초 안에 뛰어야 해!" % int(SOUP)], func() -> void: _take(id); _pour())
		"fish": g.say(who, ["허허, 낚싯대를 메고 왔구먼. 나는 나루지기 물새라고 하네.", "이 못에는 오래 묵은 큰 놈들이 있지. %dcm가 넘는 물고기를 낚아 보게. 그럼 내 찌를 물려주겠네." % BIG], func() -> void: _take(id))
		"dish": g.say(who, ["바람풀 덕에 물약이 잘 팔려요! 이번엔 가게에 먹을 것도 놓아 볼까 해요.", "들판 수프 하나랑 버섯 고기볶음 하나만 만들어 주실래요? 마을 모닥불에서 끓이면 돼요."], func() -> void: _take(id))
		"hunt": g.say(who, ["자네, 멧돼지를 상대해 봤다지? 그놈들 등에 붙은 돌비늘이 쇠를 벼리는 데 그만이야.", "여섯 마리만 더 쫓아 주게. 비늘을 주워 오면 무기를 공짜로 한 단계 벼려 줌세."], func() -> void: _take(id))
		"party": g.say(who, ["있잖아, 우리 모두 너한테 신세를 졌더라. 그래서 몰래 준비했어.", "오늘 밤, 모닥불에서 마을 잔치를 열 거야! 주인공이 빠지면 안 되지. 지금 바로 갈까?"], func() -> void: _begin_fest(), true)

func _pour() -> void: g.side.soup.got = []; soup = SOUP; g.sfx.play("pot"); g.hud.toast("수프가 식기 전에 전하자!"); g.save()

func _hand(p: String, id: String, who: String) -> void:
	var l: Array
	if p == "mail": l = {"bori": ["어머, 편지? …멀리 사는 동생이 아기를 낳았대! 세상에, 정말 고마워."], "smith": ["흠, 스승님 글씨구먼. '아직도 망치를 거꾸로 쥐느냐'라니. 허허, 여전하시네."], "maru": ["옛 친구의 편지로군. '언덕에 다시 바람이 불거든 놀러 가겠네.' …눈이 침침해 잘 안 보이는구먼."]}[id]
	else: l = {"haru": ["우와, 아직 김이 나! 밤새 등불 지키려면 이게 최고야."], "mulsae": ["허허, 못바람에 언 손이 다 녹는구먼. 잘 먹겠네."], "maru": ["보리의 수프는 언제 먹어도 고향 맛이야. 뛰어왔는가? 숨 좀 돌리게."]}[id]
	var done := MAIL.find(id) if p == "mail" else BOWL.find(id)
	g.side[p].got.append(done); g.sfx.play("read" if p == "mail" else "eat") # 말이 끝나기 전에 시간이 다 되어도 전한 것은 전한 것
	if g.side[p].got.size() >= 3: g.side[p].s = 2; soup = 0.0 if p == "soup" else soup
	g.say(who, l, func() -> void:
		if g.side[p].s == 2: g.sfx.play("quest"); g.hud.toast(Folk.SIDE[p].back)
		g.save())

func _thank(id: String, who: String) -> void:
	match id:
		"lamp": g.say(who, ["봤어! 길 끝까지 불빛이 이어졌더라. 밤에 꼭 한번 걸어 봐.", "이건 등불지기들이 나눠 갖는 금화야. 이제 너도 반쯤은 등지기네."], func() -> void: g.folk._give(id, 100, 70, ""))
		"mail": g.say(who, ["벌써 다 전했어? 너 편지꾼 해도 되겠다!", "다들 좋아했지? 그 얼굴 보려고 이 일을 하는 거야. 자, 배달 삯이랑 물약이야."], func() -> void: g.potions += 2; g.folk._give(id, 90, 60, ", 물약 2병"))
		"soup": g.say(who, ["한 그릇도 안 식었다고? 정말 바람처럼 달렸구나!", "네 몫도 따로 남겨 뒀어. 들판 수프 두 그릇, 가방에 넣어 둘게."], func() -> void: g.craft.add("soup", 2); g.folk._give(id, 100, 70, ", 들판 수프 둘"))
		"fish": g.say(who, ["%dcm! 내가 젊었을 때 놓친 놈이 바로 그놈이야." % (g.side.fish.got[0] if g.side.fish.got else BIG), "약속대로 내 찌를 주지. 입질을 오래 붙들어 주고, 줄도 잘 안 풀린다네."], func() -> void: g.folk._give(id, 110, 80, ", 물새의 찌"))
		"dish":
			var a := has("soup"); var b := has("stir"); g.say(who, ["냄새만 맡아도 손님이 몰려오겠어요! 바로 진열할게요.", "재료값이랑 수고비예요. 물약도 챙겨 가세요, 단골손님!"], func() -> void: g.craft.add(a, -1); g.craft.add(b, -1); g.potions += 3; g.folk._give(id, 140, 90, ", 물약 3병"))
		"hunt": g.say(who, ["좋은 비늘이야. 단단하면서도 결이 살아 있어. 무기 이리 줘 보게.", "…됐네! 이놈이 자네 손에서 오래 버텨 줄 게야."], func() -> void:
			var top := g.bow >= 5; g.bow = mini(5, g.bow + 1); g.sfx.play("pot"); g.fx.burst(g.hero.position + Vector3.UP, 26, "#ffc860", {"glow": 2.2, "up": 4.0}); g.folk._give(id, 270 if top else 120, 90, "" if top else ", 무기 %d단계" % g.bow))

# ── 숨바꼭질 ──────────────────────────────────
func _vanish(p: Vector3) -> void: g.fx.burst(p + Vector3.UP * 0.6, 36, "#9ad06a", {"up": 3.5, "spd": 2.5, "life": 0.9}); g.sfx.play("roll")
func _found(who: String) -> void:
	var n: int = g.side.hide.got.size(); var p: Vector3 = g.folk._actors.sori.position
	g.say(who, [["앗, 벌써 찾았어? 이번엔 진짜 어려운 데 숨을 거야!"], ["에이, 또 들켰네! 웃음을 못 참겠어. 마지막 한 번!"], ["항복! 넌 눈이 정말 좋구나.", "재밌었어! 이건 내가 모은 반짝이는 금화야. 다음에 또 놀자!"]][n], func() -> void:
		g.side.hide.got.append(n); _vanish(p)
		if n == 2: g.folk._give("hide", 80, 60, "")
		else: g.sfx.play("quest"); g.hud.toast("소리가 다시 숨었습니다 (%d/3)" % (n + 1)); g.save())

# ── 잔치 ─────────────────────────────────────
func _begin_fest() -> void:
	_take("party", "마을 잔치가 시작됐습니다"); g.hour = 20.5; g.weather.change("clear"); g.pos = Vector3(44, 0, 12.6); g.face = PI; g._look = Vector3.INF; g.hud.fade = 1.0; g.save()

func _fest_talk(id: String, who: String) -> void:
	if id != "maru": g.say(who, [CHEER[id]], func() -> void:
		var i := SEATS.keys().find(id)
		if s("party") == 1 and not i in g.side.party.got: _add("party", i, Folk.SIDE.party.n))
	elif s("party") == 1: g.say(who, ["이렇게 모두 모인 게 얼마 만인가. 먼저 이웃들과 이야기 나누고 오게."])
	elif s("party") == 2: g.say(who, ["처음 왔을 때를 기억하나? 이 마을에는 꺼진 등불과 식은 수프뿐이었지.", "지금은 보게. 자네가 나른 편지와 불씨가 모두를 이 모닥불 앞으로 데려왔네.", "이 등불은 마을 사람들이 함께 만든 걸세. 어디에 있든 돌아올 길을 비춰 줄 게야."], func() -> void: after = true; g.folk._give("party", 300, 250, ""); g.gear.catch_up(true); _rocket = -6.0)
	else: g.say(who, ["오늘 밤은 길게 두세. 불꽃이 참 곱구먼."])

func _seat(id: String) -> Vector2: return Village.CENTER + Vector2(cos(SEATS[id] - PI / 2) * 4.5, sin(SEATS[id] - PI / 2) * 3.3)

func tick(dt: float) -> void:
	if soup > 0.0 and not g.busy():
		soup -= dt
		if soup <= 0.0: soup = 0.0; g.sfx.play("hurt"); g.hud.toast("수프가 식어 버렸습니다"); g.save()
	if s("dish") in [1, 2]: g.side.dish.s = 2 if has("soup") != "" and has("stir") != "" else 1
	var far := Vector2(g.pos.x, g.pos.z).distance_to(Village.CENTER)
	if s("party") in [1, 2] and g.night < 0.9 and absf(g.hour - 21.0) > 2.0: g.hour = 20.5 # 잔치가 끝날 때까지는 밤
	if after and (g.hour > 5.0 and g.hour < 18.0 or far > 34.0): after = false
	# 사람들의 자리
	for id: String in g.folk.at:
		var to: Vector2 = _seat(id) if fest() else HIDE[g.side.hide.got.size()] if id == "sori" and s("hide") == 1 and g.side.hide.got.size() < 3 else Folk.PEOPLE[id][2]
		if to != g.folk.at[id]:
			g.folk.at[id] = to; var a: Actor = g.folk._actors[id]; a.position = Vector3(to.x, g.world.floor_y(to.x, to.y), to.y)
			if fest(): a.facing = atan2(Village.CENTER.x - to.x, Village.CENTER.y - to.y)
	# 숨은 소리의 웃음
	_giggle += dt
	if s("hide") == 1 and _giggle > 2.6 and g.started and Vector2(g.pos.x, g.pos.z).distance_to(g.folk.at.sori) < 11.0: _giggle = 0.0; g.hud.pop(g.folk._actors.sori.position + Vector3.UP * 1.6, "키득키득", Color("#ffe08a")); g.sfx.play("talk", 0.5)
	# 길가 등불
	for i in 5:
		var on: bool = s("lamp") == 3 or i in g.side.lamp.got; var m := _glow[i].material_override as StandardMaterial3D; m.albedo_color = Color("#fff0cc") if on else Color("#3c444c"); m.emission_energy_multiplier = 0.9 + g.night * 2.6 if on else 0.0
		_light[i].visible = on and _light[i].position.distance_to(g.hero.position) < 45.0; _light[i].light_energy = (0.35 + g.night * 5.5) * (0.94 + sin(g._time * 7.0 + i * 2.0) * 0.06)
	_flags.visible = s("party") >= 1
	if fest() and far < 30.0:
		_rocket += dt
		if _rocket > 0.9 or _rocket < 0.0 and randf() < dt * 4.0:
			_rocket = minf(_rocket, 0.0) if _rocket < 0.0 else randf() * 0.5
			g.fx.bloom(Vector3(44 + randf_range(-10, 10), randf_range(6.6, 8.6), randf_range(-7, -1)), 70, ["#ff6a5a", "#ffd060", "#7ce8ff", "#c88aff", "#9af07a", "#ffb0d0"][randi() % 6]); g.sfx.play("boom", 0.22)
