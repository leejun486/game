class_name Folk
extends Node3D
## 주민과 동물, 말 걸기, 처음 부탁 세 가지(양, 약초, 꼬치). 나머지 부탁은 favors.gd

const PEOPLE := {
	"maru": ["언덕지기 마루", "elder", Vector2(8.3, 2.9), 0.0241],
	"bori": ["여관 주인 보리", "bori", Vector2(46.3, 0.3), 0.0241],
	"smith": ["대장장이 쇠돌", "smith", Vector2(40.5, 5.5), 0.0241],
	"dalrae": ["상인 달래", "dalrae", Vector2(47.3, 6.0), 0.0241],
	"sori": ["꼬마 소리", "sori", Vector2(41.6, 14.6), 0.0241],
	"haru": ["등지기 하루", "haru", Vector2(33.9, 6.3), 0.0241],
	"dodam": ["편지꾼 도담", "dodam", Vector2(35.2, 11.4), 0.0241],
	"mulsae": ["나루지기 물새", "mulsae", Vector2(9.2, -6.6), 0.0241],
}
const LOST := [Vector2(27, 15), Vector2(18, 17), Vector2(30, -22)]
const HERBS := [Vector2(13.5, -17.5), Vector2(20.5, -24), Vector2(28.5, -21), Vector2(32.8, -12), Vector2(30.6, -4.4), Vector2(15.2, 0.6)]
const SIDE := {
	"sheep": {"t": "소리의 잃어버린 양을 찾자", "n": 3, "who": "sori", "back": "소리에게 양을 찾았다고 알리자"},
	"herb": {"t": "달래에게 줄 바람풀을 모으자", "n": 5, "who": "dalrae", "back": "달래에게 바람풀을 전하자"},
	"cook": {"t": "피라미를 낚아 모닥불에서 꼬치를 굽자", "n": 1, "who": "bori", "back": "보리에게 생선 꼬치구이를 가져가자"},
	"lamp": {"t": "광장까지 길가 등불을 켜자", "n": 5, "who": "haru", "back": "하루에게 등불을 켰다고 알리자"},
	"mail": {"t": "도담의 편지를 전하자", "n": 3, "who": "dodam", "back": "도담에게 편지를 다 전했다고 알리자"},
	"hide": {"t": "소리를 찾자", "n": 3, "who": "sori", "back": ""},
	"soup": {"t": "식기 전에 수프를 전하자", "n": 3, "who": "bori", "back": "보리에게 수프를 다 전했다고 알리자"},
	"fish": {"t": "50cm가 넘는 물고기를 낚자", "n": 1, "who": "mulsae", "back": "물새에게 큰 물고기를 자랑하자"},
	"dish": {"t": "달래에게 줄 요리를 만들자", "n": 1, "who": "dalrae", "back": "달래에게 요리 두 가지를 가져가자"},
	"hunt": {"t": "돌등 멧돼지의 비늘을 모으자", "n": 6, "who": "smith", "back": "쇠돌에게 돌비늘을 가져가자"},
	"party": {"t": "잔치에서 이웃들과 이야기하자", "n": 4, "who": "maru", "back": "마루와 이야기하자"},
	"board": {"t": "게시판", "n": 1, "who": "", "back": "게시판에 다 했다고 적자"},
}
var g: Game
var at := {}
var _actors := {}
var _sheep: Array[Dictionary] = []
var _dog: Dictionary
var _herbs: Array[Dictionary] = []
var _t := 0.0; var _who := ""; var _said := 0.0

func setup(game: Game) -> void:
	g = game
	for id: String in PEOPLE:
		var q: Array = PEOPLE[id]; var a := Actor.new().setup(q[1], Vector2i(128, 128), q[3]); add_child(a); var p: Vector2 = q[2]; a.position = Vector3(p.x, g.world.floor_y(p.x, p.y), p.y); a.facing = -1.0 if id == "maru" else 0.0; _actors[id] = a; at[id] = p
	for i in 5:
		var lost := i < 3; var c: Vector2 = LOST[i] if lost and g.side.sheep.s < 3 and not i in g.side.sheep.got else Village.PEN.get_center() + Vector2(i - 2, 0)
		_sheep.append(_beast("sheep", Vector2i(48, 48), 0.03, c, i if lost else -1))
	_dog = _beast("dog", Vector2i(48, 48), 0.028, Vector2(42.0, 10.6), -1)
	var m := MeshKit.new()
	for i in 7: m.box(Transform3D(Basis.from_euler(Vector3(0.5, i * TAU / 7, 0)), Vector3(sin(i * TAU / 7) * 0.1, 0.25, cos(i * TAU / 7) * 0.1)), Vector3(0.05, 0.5, 0.05), MeshKit.col("#58c8a8"))
	for i in 5: m.box(Transform3D(Basis.from_euler(Vector3(0.8, i * TAU / 5, 0)), Vector3(sin(i * TAU / 5) * 0.09, 0.56, cos(i * TAU / 5) * 0.09)), Vector3(0.1, 0.16, 0.05), MeshKit.col("#c8fff0"))
	var mesh := m.commit(); var mat := StandardMaterial3D.new(); mat.vertex_color_use_as_albedo = true; mat.emission_enabled = true; mat.emission = Color("#3ac8a8"); mat.emission_energy_multiplier = 0.5
	for i in HERBS.size():
		var n := MeshInstance3D.new(); n.mesh = mesh; n.material_override = mat; add_child(n); var c := g.world.collide(Vector3(HERBS[i].x, 0, HERBS[i].y), 0.5); n.position = Vector3(c.x, g.world.height(c.x, c.z), c.z); _herbs.append({"n": n, "i": i})

## 숨 쉬고 눈을 깜박이고, 말할 때는 입을 벌리며 손짓한다
func _live(a: Actor, id: String, dt: float) -> void:
	var t := _t + a.position.x * 1.7; var on: bool = not g.talk_lines.is_empty() and g.talk_name == PEOPLE[id][0]; var col := 0; var nod := 0.0
	if on:
		_said = _said + dt if _who == id else 0.0; _who = id; var open := fmod(_said, 0.26) < 0.14 and fmod(_said, 2.9) < 2.2; var k := fmod(_said, 4.2); nod = maxf(0.0, sin(_said * 4.4)) * 0.55
		col = (3 if open else 4) if k < 0.16 else (5 if open else 4) if k < 2.3 else 3 if k < 2.46 else 2 if open else 0
		if fmod(_said, 3.7) > 3.56: col = 6 if col >= 4 else 1
	elif _who == id: _who = ""
	elif g.favors.fest(): col = 7 if fmod(t, 3.0) < 1.1 else 4 if fmod(t, 3.0) < 2.0 else 0; nod = absf(sin(t * 3.0)) * 0.5
	elif fmod(t, 3.9) < 0.13 or fmod(t, 11.3) < 0.12: col = 1
	a.breathe(dt, 1.0, nod); a.show_frame(col, g.cam_yaw)

## 주민을 뚫고 지나가지 못하게 민다
func push(p: Vector3) -> Vector3:
	for id: String in at:
		var d := Vector2(p.x - at[id].x, p.z - at[id].y); var l := d.length()
		if l < 0.67 and l > 0.001: d *= 0.67 / l; p.x = at[id].x + d.x; p.z = at[id].y + d.y
	return p

func _beast(sheet: String, cell: Vector2i, px: float, c: Vector2, lost: int) -> Dictionary:
	var a := Actor.new().setup(sheet, cell, px); add_child(a); var p := g.world.collide(Vector3(c.x, 0, c.y), 0.4); a.facing = randf() * TAU
	return {"a": a, "home": Vector2(p.x, p.z), "p": p, "goal": null, "wait": randf() * 4.0, "lost": lost, "t": randf() * 5.0, "love": 0.0}

## 아직 풀밭에 남은 양인지
func _is_lost(s: Dictionary) -> bool: return s.lost >= 0 and g.side.sheep.s < 3 and not s.lost in g.side.sheep.got

func tick(dt: float) -> void:
	_t += dt
	for id: String in _actors:
		var a: Actor = _actors[id]; var d := Vector2(g.pos.x - a.position.x, g.pos.z - a.position.z)
		if d.length() < 3.5: a.facing = lerp_angle(a.facing, atan2(d.x, d.y), minf(1.0, dt * 6.0))
		_live(a, id, dt)
	for s in _sheep: _roam(s, dt, 2.2, 1.0)
	_roam(_dog, dt, 4.5, 2.4)
	for h in _herbs: h.n.visible = g.side.herb.s == 1 and not h.i in g.side.herb.got

func _roam(b: Dictionary, dt: float, reach: float, speed: float) -> void:
	b.t += dt; b.love = maxf(0.0, b.love - dt); var a: Actor = b.a; var col := 0
	if b.love > 0.0: col = int(b.t * 8.0) % 2 if b == _dog else 0
	elif b.goal != null:
		var d: Vector2 = b.goal - Vector2(b.p.x, b.p.z); b.wait -= dt
		if d.length() < 0.25 or b.wait < 0.0: b.goal = null; b.wait = randf_range(1.5, 5.0)
		else: a.facing = lerp_angle(a.facing, atan2(d.x, d.y), minf(1.0, dt * 6.0)); b.p += Vector3(sin(a.facing), 0, cos(a.facing)) * speed * dt; col = 2 + int(b.t * 7.0) % 4
	else:
		b.wait -= dt; col = (1 if fmod(b.t, 6.0) > 3.0 else 0) if b != _dog else int(b.t * 5.0) % 2
		if b.wait < 0.0: b.goal = b.home + Vector2.from_angle(randf() * TAU) * randf() * reach; b.wait = 5.0
	b.p = g.world.collide(b.p, 0.3); a.position = Vector3(b.p.x, g.world.height(b.p.x, b.p.z), b.p.z); a.show_frame(col, g.cam_yaw)

## 지금 손이 닿는 대상
func near() -> Dictionary:
	var p := Vector2(g.pos.x, g.pos.z); var best := 2.3; var out := {}
	for id: String in at:
		var d := p.distance_to(at[id])
		if d < best: best = d; out = {"label": "소리 찾았다!" if id == "sori" and g.side.hide.s == 1 else PEOPLE[id][0] + "에게 말 걸기", "npc": id}
	if out: return out
	out = g.favors.near(p)
	if out: return out
	for s in _sheep:
		var d := p.distance_to(Vector2(s.p.x, s.p.z))
		if d < best and d < 1.7: best = d; out = {"label": "길 잃은 양 데려가기" if g.side.sheep.s == 1 and _is_lost(s) else "양 쓰다듬기", "beast": s}
	if p.distance_to(Vector2(_dog.p.x, _dog.p.z)) < minf(best, 1.7): best = 1.7; out = {"label": "강아지 쓰다듬기", "beast": _dog}
	for h in _herbs:
		if h.n.visible and p.distance_to(Vector2(h.n.position.x, h.n.position.z)) < 1.7: out = {"label": "바람풀 캐기", "herb": h}
	return out

func use(t: Dictionary) -> void:
	if t.has("npc"): _talk(t.npc)
	elif t.has("lamp") or t.has("board"): g.favors.use(t)
	elif t.has("herb"):
		g.side.herb.got.append(t.herb.i); g.sfx.play("pick"); g.fx.burst(t.herb.n.position + Vector3.UP * 0.4, 16, "#8dffe0", {"glow": 1.8, "up": 2.5}); _progress("herb")
	elif t.has("beast"):
		var b: Dictionary = t.beast; g.face = atan2(b.p.x - g.pos.x, b.p.z - g.pos.z); b.love = 2.0; b.goal = null; g.sfx.play("dog" if b == _dog else "sheep")
		for i in 3: g.hud.pop(b.a.position + Vector3(randf_range(-0.4, 0.4), 0.8 + i * 0.25, 0), "♥", Color("#ff8a9c"))
		if b != _dog and g.side.sheep.s == 1 and _is_lost(b):
			g.side.sheep.got.append(b.lost); g.fx.burst(b.a.position + Vector3.UP * 0.5, 20, "#ffffff", {"up": 3.0}); b.home = Village.PEN.get_center() + Vector2(b.lost - 1, 0); b.p = Vector3(b.home.x, 0, b.home.y); g.hud.toast("양이 우리로 돌아갔습니다"); _progress("sheep")

func _progress(id: String) -> void:
	var q: Dictionary = g.side[id]
	if q.got.size() >= SIDE[id].n and q.s == 1: q.s = 2; g.sfx.play("quest"); g.hud.toast(SIDE[id].back)
	g.save()

func _give(id: String, coin: int, xp: int, extra: String) -> void:
	g.side[id].s = 3; g.gold += coin; g.gain_xp(xp); g.sfx.play("coin"); g.sfx.play("level"); g.hud.toast("부탁 완료! 금화 %d닢%s" % [coin, extra]); g.cheer.act(1); g.save()

func _talk(id: String) -> void:
	var who: String = PEOPLE[id][0]; var a: Actor = _actors[id]; g.face = atan2(a.position.x - g.pos.x, a.position.z - g.pos.z)
	var main: bool = g.sign_of(id, true) != "" # 큰 이야기와 처음 부탁이 먼저
	if (not main or g.favors.fest() or g.favors.parcel(id) != "" or id == "sori" and g.side.hide.s == 1) and g.favors.talk(id, who): return
	match id:
		"bori":
			if g.step == 0: g.say(who, ["일어났구나! 마침 잘됐다. 수프를 끓였는데 언덕지기 마루 어르신이 벌써 사흘째 안 내려오셔.", "식기 전에 이 도시락을 광장까지 가져다줄래? 마을에서 서쪽으로 길을 따라가면 돼.", "가기 전에 꼬마 소리랑 달래도 만나 봐. 다들 도움이 필요한 눈치더라."], g.advance)
			elif g.side.cook.s == 0: g.say(who, ["수프 심부름 고마워! 그런데 나도 이틀째 끼니를 걸렀지 뭐야.", "이 낚싯대를 줄게. 물거울 못 나루터에서 피라미를 낚아서, 마을 모닥불에 꼬치를 구워다 주겠니?", "텃밭의 당근이랑 무도 마음껏 뽑아 써. 요리를 먹으면 힘이 날 거야."], func() -> void: g.side.cook.s = 1; g.sfx.play("quest"); g.hud.toast("낚싯대를 받았습니다"); g.save())
			elif g.side.cook.s == 2:
				var dish := "grill" if g.craft.have("grill") else "grill+"
				if g.craft.have(dish) == 0: g.say(who, ["어머, 네가 다 먹어 버렸구나? 괜찮아, 한 꼬치만 더 구워다 줘."])
				else: g.say(who, ["으음, 겉은 바삭하고 속은 촉촉해! 정말 잘 구웠구나.", "이걸로 재료를 더 사렴. 모닥불은 언제든 써도 돼."], func() -> void: g.craft.add(dish, -1); g.craft.add("mush"); g.craft.add("meat"); _give("cook", 80, 50, ", 향버섯, 멧돼지 고기"))
			else: g.say(who, ["푹 쉬고 갈래? 아침까지 재워 줄게. 값은 안 받아."], func() -> void: g.hp = g.max_hp(); g.mp = g.max_mp(); g.day += 1 if g.hour > 8.0 else 0; g.hour = 8.0; g.hud.toast("푹 쉬었습니다. 아침이 밝았습니다"); g.save(), true)
		"smith":
			g.gear.open("smith")
		"dalrae":
			match int(g.side.herb.s):
				0: g.say(who, ["어머, 손님! 물약을 만들 바람풀이 똑 떨어졌지 뭐예요.", "물거울 못 둘레에 푸르게 빛나는 풀이에요. 다섯 포기만 캐다 주실래요?"], func() -> void: g.side.herb.s = 1; g.sfx.play("quest"); g.hud.toast("부탁을 받았습니다"); g.save())
				2: g.say(who, ["이 향기! 틀림없는 바람풀이네요. 약속한 값에 물약도 얹어 드릴게요."], func() -> void: g.potions += 3; _give("herb", 70, 45, ", 물약 3병"); g.gear.catch_up(true))
				_: g.gear.open("dalrae")
		"sori":
			match int(g.side.sheep.s):
				0: g.say(who, ["흑, 우리 문을 열어 뒀더니 양 세 마리가 나가 버렸어!", "두 마리는 서쪽 길 아래 풀밭에, 한 마리는 못 건너편에서 봤어. 찾으면 쓰다듬어 줘. 그럼 집으로 올 거야."], func() -> void: g.side.sheep.s = 1; g.sfx.play("quest"); g.hud.toast("부탁을 받았습니다"); g.save())
				1: g.say(who, ["양들은 겁이 많으니까 살살 다가가야 해!"])
				2: g.say(who, ["와, 다 돌아왔어! 고마워! 이거 내 보물인데 줄게."], func() -> void: _give("sheep", 60, 40, ""); g.gear.catch_up(true))
				_: g.say(who, ["양들이 너를 좋아하나 봐. 강아지 콩이도!"])
		"maru": _maru(who)

func _maru(who: String) -> void:
	match g.step:
		0: g.say(who, ["음? 마을에서 온 젊은이로군. 보리는 잘 있는가?"])
		1: g.say(who, ["오, 보리의 수프로군! 아직 따뜻해. 고맙네.", "내가 내려가지 못한 까닭이 있네. 이 언덕에 바람이 멎은 지 열흘째야.", "서쪽 옛길에 표식석 두 개가 있네. 거기 새겨진 문양을 읽어 주겠나?"], func() -> void: g.gold += 20; g.gain_xp(20); g.advance())
		4: g.say(who, ["바람과 뿌리라. 그렇다면 막힌 곳은 북쪽 등성이겠구먼.", "돌을 짊어진 멧돼지들이 바람길에 눌러앉은 게야. 이걸 받고 힘을 좀 더 써 주게."], func() -> void: g.gold += 60; g.potions += 1; g.advance())
		7: g.say(who, ["들리는가? 솔숲이 다시 노래하는구먼. 바람뿔도 제자리로 돌아갔어.", "자네 덕분이네. 마을 사람들도 이 바람을 느끼고 있을 게야.", "이건 바람뿔이 남기고 간 뿔 조각일세. 지니고 다니게."], func() -> void: g.gold += 150; g.gain_xp(120); g.advance(); g.gear.catch_up(true); g.hud.toast("첫 장 완료: 바람이 돌아오다"))
		8: g.say(who, ["바람이 돌아오니 이번엔 물소리가 이상하구먼. 물거울 못이 날마다 한 뼘씩 줄고 있네.", "동북쪽 골짜기에 옛사람들이 만든 수로가 있네. 그 안의 수문이 잠긴 게 틀림없어.", "돌문을 여는 말을 알려 주지. '물은 길을 기억한다.' 물약도 넉넉히 챙겨 가게."], func() -> void: g.potions += 2; g.advance())
		12: g.say(who, ["못에 물이 찰랑거리는구먼! 자네가 수문을 열었어.", "돌거북은 나쁜 짐승이 아닐세. 천 년 동안 물길을 지키느라 지쳤을 뿐이야. 이제 푹 쉬겠지.", "언덕도 물길도 자네에게 빚을 졌네."], func() -> void: g.gold += 250; g.gain_xp(220); g.advance(); g.hud.toast("둘째 장 완료: 물이 돌아오다"))
		13: g.say(who, ["물이 돌아오니 이번엔 서쪽 숲이 이상하구먼. 철도 아닌데 잎이 붉게 물들고 있네.", "자네가 읽은 두 번째 표식석 기억하나? '뿌리가 깊으면 바람을 두려워하지 않는다.' 그 너머에 속이 빈 거목이 있네.", "숲에 들어가거든 빛 씨앗을 받아 꽃등에 심게. 빛은 오래 머물지 않으니 서둘러야 하네."], func() -> void: g.potions += 3; g.advance())
		17: g.say(who, ["뿌리가 다시 깊은 숨을 쉬는구먼. 발밑이 따뜻하지 않은가?", "천년고목은 숲의 아픔을 혼자 짊어지고 있었네. 자네가 심은 빛이 그 짐을 덜어 준 게야.", "바람과 물과 뿌리. 세 문양이 모두 깨어났네. 이 언덕은 자네를 오래 기억할 걸세."], func() -> void: g.gold += 400; g.gain_xp(350); g.advance(); g.hud.toast("셋째 장 완료: 뿌리가 숨을 쉬다"))
		18: g.say(who, ["바람이 좋구먼. 쉬어 가게, 젊은이."])
		_: g.say(who, ["서두르지 말게. 언덕은 어디 가지 않으니."])
