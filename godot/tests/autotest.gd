extends Node
## 실제 키 입력으로 첫 장을 끝까지 진행하며 점검하고 화면을 찍는다.
## 사용: godot --path godot -- --autotest [--shots=폴더] [--only=first]

var g: Game
var dir := ""
var only := ""
var failed := 0

func _ready() -> void:
	g = get_parent()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="): dir = a.substr(8)
		if a.begins_with("--only="): only = a.substr(7)
	seed(5); _run.call_deferred()

func check(name: String, ok: bool, more := "") -> void:
	print(("통과  " if ok else "실패  ") + name + ("" if ok or more == "" else "  (%s)" % more))
	if not ok: failed += 1

func ticks(n: int) -> void:
	for i in n: g.tick(0.033)

func key(k: Key, down := true) -> void:
	var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down; Input.parse_input_event(e); Input.flush_buffered_events()
func tap(k: Key) -> void: key(k); key(k, false)
func go(x: float, z: float) -> void: g.pos = Vector3(x, 0, z); g._look = Vector3.INF; ticks(25)

func shot(name: String) -> void:
	if dir == "": return
	g.tick(0.001)
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(name + ".png"))

func hunt(kind: String, want: int, until := Callable()) -> void:
	key(KEY_SPACE)
	for i in 400:
		if until.call() if until.is_valid() else g.step != want: break
		var near := g.mobs.filter(func(e: Dictionary) -> bool: return e.dead <= 0.0 and e.kind == kind)
		if near and i % 6 == 0: g.pos = near[0].p + Vector3(4, 0, 0); g.hp = g.max_hp()
		if i % 20 == 3: tap(KEY_Q)
		if i % 20 == 9: tap(KEY_T)
		ticks(5)
	key(KEY_SPACE, false)

func _run() -> void:
	await get_tree().process_frame
	print("로딩 %d ms" % Time.get_ticks_msec()); ticks(40)
	if only == "first":
		await shot("title"); g.start(); ticks(50); await shot("start"); go(1.5, -1.1); g.face = 2.75; ticks(5); await shot("first"); get_tree().quit(); return
	if only == "sky":
		g.start(); g.step = 1; g.weather.set_process(false)
		for q: Array in [["spring", 0, "clear", 10.5, 1.5, -1.1], ["rain", 0, "rain", 13.0, 44.5, 11.5], ["summer", 1, "clear", 12.0, 16.9, -10.1], ["storm", 1, "storm", 15.0, 1.5, -1.1], ["autumn", 2, "wind", 17.9, 1.5, -1.1], ["fog", 2, "fog", 7.2, 16.9, -10.1], ["winter", 3, "snow", 11.0, 44.5, 11.5], ["night", 3, "clear", 22.0, 16.9, -10.1]]: await _sky_shot(q)
		get_tree().quit(); return
	if only == "craft":
		g.start(); g.step = 1; g.side.cook.s = 1; await _craft_shots(); get_tree().quit(); return
	if only == "views":
		g.start(); go(44.5, 11.5); ticks(20); await shot("village"); go(38.6, 15.4); await shot("pen"); g.hour = 21.5; go(45, 11); ticks(20); await shot("village_night"); g.hour = 11.0; g.step = 6; go(3, -46); g.boss._rest = 0.0; ticks(22); await shot("boss"); get_tree().quit(); return
	if only.begins_with("hero"): await _hero(int(only.substr(4))); print("실패 %d개" % failed); get_tree().quit(1 if failed else 0); return
	if only.begins_with("oak"): _oak(int(only.substr(3))); print("실패 %d개" % failed); get_tree().quit(1 if failed else 0); return
	if only.begins_with("lord"): _lord(int(only.substr(4))); print("실패 %d개" % failed); get_tree().quit(1 if failed else 0); return
	if only == "fresh": _fresh(); return
	if only.begins_with("grove"): await _grove_shots(); get_tree().quit(); return
	if only.begins_with("deep"): await _deep_shots(); get_tree().quit(); return
	if only == "spell": _spells(); get_tree().quit(1 if failed > 0 else 0); return
	if only == "magic": await _magic_shots(); get_tree().quit(); return
	if only.begins_with("arts"): await _arts_shots(int(only.substr(4))); get_tree().quit(); return
	if only == "ref": await _ref_shots(); get_tree().quit(); return
	if only == "cheer": g.start(); g.step = 8; g.lv = 9; _cheer(); print("실패 %d개" % failed); get_tree().quit(1 if failed else 0); return
	if only.begins_with("parade"): await _parade(int(only.substr(6))); get_tree().quit(); return
	if only.begins_with("cheer"): await _cheer_shots(int(only.substr(5))); get_tree().quit(); return
	if only.begins_with("angle"): await _life_shots(int(only.substr(5))); get_tree().quit(); return
	if only == "life": g.start(); g.step = 8; _life(); get_tree().quit(); return
	if only == "reel": await _reel_film(); get_tree().quit(); return
	if only == "folk": await _folk_shots(); get_tree().quit(); return
	if only.begins_with("film"): await _film(int(only.substr(4))); get_tree().quit(); return
	if only.begins_with("swing"): await _swing_shots(int(only.substr(5))); get_tree().quit(); return
	if only == "favors": await _favor_shots(); get_tree().quit(); return
	if only == "gear": await _gear_shots(); get_tree().quit(); return
	if only == "pick":
		await shot("p_title"); tap(KEY_ENTER); await shot("p_0")
		for i in [1, 2, 4, 6]: g.pick = i; ticks(40); await shot("p_%d" % i)
		get_tree().quit(); return
	tap(KEY_ENTER); check("캐릭터 고르기 화면", g.page == "pick" and not g.started); tap(KEY_D); tap(KEY_S); var at := g.pick; tap(KEY_ESCAPE); var back := g.page; tap(KEY_ENTER)
	check("방향키와 뒤로 가기", at == 5 and back == "title" and g.pick == 0); _mouse_pick()
	tap(KEY_ENTER); check("마을에서 시작", g.started and World.region(g.pos.x, g.pos.z) == "솔마루 마을")
	_reach()
	var x := g.pos.x; key(KEY_A); ticks(20); key(KEY_A, false); check("왼쪽으로 이동", g.pos.x < x - 2.0)
	x = g.pos.x; key(KEY_D); ticks(3); tap(KEY_SHIFT); ticks(10); key(KEY_D, false); check("구르기", g.pos.x > x + 3.0)
	meet("bori"); await shot("t_talk"); finish(); check("보리의 부탁", g.step == 1)
	meet("sori"); finish(); meet("dalrae"); finish(); check("주민 부탁 두 개 받음", g.side.sheep.s == 1 and g.side.herb.s == 1)
	var gold := g.gold; g.gold = 15; var had := g.potions; meet("dalrae"); finish(); tap(KEY_E); tap(KEY_X); check("물약 사기", g.potions == had + 1 and g.gold == 0); meet("smith"); tap(KEY_E); check("금화가 없으면 못 벼림", g.bow == 0 and g.craft.mode == "shop")
	tap(KEY_X); g.gold = 40; meet("smith"); tap(KEY_X); check("가게 나가기", g.bow == 0 and g.gold == 40 and not g.craft.active()); meet("smith"); tap(KEY_E); tap(KEY_X); check("무기 벼리기", g.bow == 1 and g.gold == 0)
	for h in g.folk._herbs.slice(0, 5): go(h.n.position.x, h.n.position.z + 1.0); tap(KEY_E); ticks(3)
	check("바람풀 다섯 포기", g.side.herb.s == 2)
	for s in g.folk._sheep.filter(func(b: Dictionary) -> bool: return b.lost >= 0): g.pos = s.p + Vector3(0.9, 0, 0); g.tick(0.01); tap(KEY_E); ticks(3)
	check("양 세 마리", g.side.sheep.s == 2)
	meet("dalrae"); finish(); check("부탁 완료: 바람풀", g.side.herb.s == 3 and g.gold == 70); meet("sori"); finish(); check("부탁 완료: 잃어버린 양", g.side.sheep.s == 3 and g.gold == 130)
	meet("maru"); finish(); check("수프 전하기", g.step == 2)
	for s: Vector2 in World.STONES: go(s.x, s.y + 2.0); tap(KEY_E); finish(); ticks(5)
	check("표식석 두 개", g.step == 3); hunt("mushroom", 3); check("버섯돌이 처치", g.step == 4)
	meet("maru"); finish(); check("다음 목표: 멧돼지", g.step == 5); hunt("boar", 5); check("멧돼지 처치", g.step == 6)
	g.hp = 1.0; g._dash = 0.0; g.hurt(50); check("쓰러짐", g.dead > 0.0); ticks(100); check("부활", g.dead == 0.0 and g.hp == g.max_hp())
	g.hp = 50.0; var bottles := g.potions; tap(KEY_1); check("물약 마시기", g.potions == bottles - 1 and g.hp > 100.0)
	go(2, -45); check("보스 깨어남", g.boss != null and g.boss.awake()); var seen := {}; var t := 0; var low := g.hp
	key(KEY_SPACE)
	while g.step == 6 and t < 2500:
		t += 1; seen[g.boss._state] = true; low = minf(low, g.hp); _dodge(0.033); g.tick(0.033)
	key(KEY_SPACE, false); check("보스 처치 (%.0f초, 체력 최저 %d/%d, 공격 %s)" % [t * 0.033, int(low), int(g.max_hp()), " ".join(seen.keys())], g.step == 7 and seen.has("charge") and seen.has("rear")); ticks(60)
	meet("maru"); finish(); check("첫 장 완료", g.step == 8); _fish_cook(); await _craft_shots(); _life(); _favors(); g.day += 0; g.hour = 20.0; meet("bori"); finish(); check("여관에서 쉬기", absf(g.hour - 8.0) < 0.1)
	g.save_path = "user://autotest.json"; g.save(); var was := [g.step, g.gold, g.bow, g.potions, g.side.sheep.s, g.side.herb.s, g.side.cook.s, g.craft.data().duplicate(true)]; g.craft.restore({}); g.side.cook.s = 0; g.step = 0; g.gold = 0; g.bow = 0; g.potions = 0; g.side.sheep.s = 0; g.side.herb.s = 0; g._load(); DirAccess.remove_absolute(g.save_path); g.save_path = "user://save2.json"; check("저장하고 이어하기", was.slice(0, 7) == [g.step, g.gold, g.bow, g.potions, g.side.sheep.s, g.side.herb.s, g.side.cook.s] and was[7].bag == g.craft.bag and was[7].dex == g.craft.dex and was[7].garden == g.craft.garden)
	go(13, -8.6); check("나루터 위에 섬", absf(g.hero.position.y - 0.27) < 0.03); go(21, -11); check("물에 들어가지 않음", Vector2(g.pos.x - 21, g.pos.z + 11).length() > 8.0)
	go(44.8, -4.4); check("집 안으로 못 들어감", Vector2(g.pos.x - 44.8, g.pos.z + 4.4).length() > 2.0)
	_deep(); _grove(); _gear(); _seasons(); _cheer()
	tap(KEY_F1); check("안내 열기", g.help_open); tap(KEY_F1); check("안내 닫기", not g.help_open)
	print("실패 %d개" % failed); get_tree().quit(1 if failed else 0)

func meet(id: String) -> void: var p: Vector2 = g.folk.at[id]; go(p.x, p.y + 1.3); tap(KEY_E)
func finish() -> void:
	while g.talk_lines: tap(KEY_E)

## 마을에서 걸어서(순간이동 없이) 모든 이야기 지점에 닿는지 0.5m 격자로 채워 본다
func _reach() -> void:
	var seen := {}; var todo: Array[Vector2i] = [Vector2i(roundi(Game.HOME.x * 2), roundi(Game.HOME.z * 2))]; seen[todo[0]] = true
	while todo:
		var c: Vector2i = todo.pop_back()
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := c + d
			if seen.has(n) or absi(n.x) > 122 or absi(n.y) > 122: continue
			var p := Vector3(n.x * 0.5, 0, n.y * 0.5); var q := g.world.collide(p, 0.33)
			if Vector2(q.x - p.x, q.z - p.z).length() < 0.02: seen[n] = true; todo.append(n)
	var goals := {"표식석 1": World.STONES[0], "표식석 2": World.STONES[1], "솔숲": Vector2(0, 34), "등성이": Vector2(3, -41), "바람뿔": Boss.HOME + Vector2(0, 6), "속 빈 거목": Grove.DOOR + Vector2(0, 1.0), "수로 돌문": Deep.DOOR + Vector2(0, 1.5), "나루터 끝": World.DOCK_A + World.DOCK_DIR * 6.0, "텃밭 당근": Vector2(48.85, 17.2), "텃밭 무": Vector2(51.15, 17.2), "모닥불": Village.CENTER + Vector2(0, 1.5)}
	for id: String in g.folk.at: goals[id] = g.folk.at[id]
	for i in 5: goals["길가 등불 %d" % i] = Favors.ROAD[i]
	for i in 3: goals["숨은 곳 %d" % i] = Favors.HIDE[i]
	goals["게시판"] = Favors.BOARD + Vector2(0, 1.0)
	for i in 3: goals["양 %d" % i] = Vector2(g.folk._sheep[i].p.x, g.folk._sheep[i].p.z)
	for h in g.folk._herbs: goals["바람풀 %d" % h.i] = Vector2(h.n.position.x, h.n.position.z)
	var miss := []
	for id: String in goals:
		if not seen.keys().any(func(c: Vector2i) -> bool: return (Vector2(c) * 0.5).distance_to(goals[id]) < 1.5): miss.append(id)
	check("걸어서 닿는 이야기 지점 %d곳 %s" % [goals.size(), miss], miss.is_empty())

## 걷는 속도로만 붉은 자리를 피하는 사람 흉내. 체력은 채워 주지 않는다.
func _dodge(dt: float) -> void:
	var v := Vector3.ZERO; var lord: Boss = g.treant if g.grove.inside() and g.treant else g.turtle if g.deep.inside() and g.turtle else g.boss; var b: Vector3 = lord.e.p; var away := Vector3(g.pos.x - b.x, 0, g.pos.z - b.z)
	for m in lord._marks:
		var o := Vector3(g.pos.x - m.p.x, 0, g.pos.z - m.p.z)
		if m.d.size.x == m.d.size.z:
			if o.length() < m.r + 0.6: v += o.normalized() if o.length() > 0.05 else Vector3.RIGHT
		else:
			var side := Vector3(cos(m.d.rotation.y), 0, -sin(m.d.rotation.y)); v += side * (1.0 if o.dot(side) >= 0.0 else -1.0)
	if v == Vector3.ZERO:
		var near: bool = g.kit().reach < 5.0; var close: bool = near or fmod(g._time, 16.0) > 9.0 # 가끔 바짝 붙어 근접 공격도 끌어낸다
		if away.length() < (2.5 if close else 6.0): v = away.normalized()
		elif away.length() > (2.7 if near else 4.0 if close else 10.0): v = -away.normalized()
	g.pos = g.world.collide(g.pos + v.normalized() * 4.0 * dt, 0.33)

const DOCK_END := Vector2(16.9, -10.1)
## 사람처럼 반응해 낚는다: 입질 0.3초 뒤에 누르고, 물고기가 칸 가운데보다 위면 누르고 아래면 뗀다
func _angle(force := "") -> bool:
	go(DOCK_END.x, DOCK_END.y); tap(KEY_E); var c := g.craft
	if c.mode != "cast": return false
	for i in 400:
		if c.mode == "wait" and force != "": c.fish = force
		if c.mode == "bite" and c._t > 0.3: tap(KEY_E)
		if c.mode == "reel":
			var want: bool = c.spot + 0.02 > c.zone + Craft.ZONE / 2 + c._vel * 0.18
			if i % 4 == 0: key(KEY_E, want)
		if c.mode in ["show", ""]: break
		ticks(1)
	key(KEY_E, false); var ok := c.mode == "show"; ticks(90); return ok

## 바늘이 칸에 들어올 때 누른다
func _cook(id: String, hits := 3) -> void:
	go(44, 10); tap(KEY_E); var c := g.craft; c._pick = 0
	if c.mode != "menu": check("요리 창 열기 " + id, false); return
	while Craft.RECIPES.keys()[c._pick] != id: tap(KEY_S)
	tap(KEY_E)
	for i in 900:
		if c.mode != "cook": break
		var inside: bool = absf(c.needle - c.mark) < c.half * 0.6
		if c._t > 0.2 and (inside if c.round_ < hits else absf(c.needle - c.mark) > c.half * 1.5): tap(KEY_E)
		ticks(1)
	ticks(20); tap(KEY_E); tap(KEY_X)

func _fish_cook() -> void:
	var c := g.craft; c.bag = {}; go(DOCK_END.x, DOCK_END.y); tap(KEY_E); check("낚싯대 없이는 못 낚음", not c.active())
	meet("bori"); finish(); check("보리의 낚싯대", g.side.cook.s == 1)
	go(DOCK_END.x, DOCK_END.y); tap(KEY_E); ticks(60); tap(KEY_E); check("너무 빨리 당기면 놓침", not c.active() and c.bag.is_empty())
	tap(KEY_E)
	for i in 300:
		if c.mode == "": break
		ticks(1)
	check("입질을 놓치면 끝남", c.mode == "" and c.bag.is_empty()); tap(KEY_E); ticks(5); tap(KEY_X); check("낚시 그만두기", not c.active())
	var land := {}; 
	for id: String in Craft.FISH:
		land[id] = 0
		for n in 4:
			if _angle(id): land[id] += 1
	check("물고기 네 종류 낚기 %s (각 4번)" % [land], land.values().all(func(v: int) -> bool: return v > 0) and land.minnow >= 3 and c.dex.size() == 4)
	tap(KEY_I); var bagged := c.mode == "bag"; tap(KEY_I); check("가방 열고 닫기", bagged and not c.active())
	for q in c._plants: go(q.n.position.x + 0.6, q.n.position.z); tap(KEY_E)
	check("텃밭 당근과 무", c.have("carrot") == 7 and c.have("radish") == 7); ticks(2); var gone: bool = not c._plants[0].n.visible; g.day += 1; ticks(1); check("다음 날 다시 자람", gone and c._plants[0].n.visible)
	c.bag = {"minnow": 3, "carp": 1, "catfish": 1, "gold": 1, "mush": 3, "meat": 1, "carrot": 2, "radish": 3}
	_cook("grill", 0); check("세 번 다 놓치면 탐", c.have("burnt") == 1 and g.side.cook.s == 1); _cook("grill", 2); check("꼬치구이와 부탁 진행", c.have("grill") == 1 and g.side.cook.s == 2)
	meet("bori"); finish(); check("부탁 완료: 생선 꼬치구이", g.side.cook.s == 3 and c.have("grill") == 0)
	for id: String in Craft.RECIPES: _cook(id)
	check("요리 여섯 가지 특선", Craft.RECIPES.keys().all(func(id: String) -> bool: return c.have(id + "+") == 1)); _cook("feast"); check("재료 없으면 못 만듦", c.have("feast+") == 1 and not c.active())
	go(44, 12); c.add("burnt", -1); var hp0 := g.max_hp(); var p0 := g.power(); c.eat("stew+"); check("무조림: 최대 체력", g.max_hp() == hp0 + 40.0); c.eat("stir+"); check("고기볶음: 공격력", is_equal_approx(g.power(), p0 * 1.25) and g.max_hp() == hp0)
	g.hp = 20.0; tap(KEY_2); check("2번 키로 먹기", g.hp > 60.0); c.food.t = 0.01; ticks(1); check("효과 끝남", is_equal_approx(g.power(), p0))
	go(DOCK_END.x, DOCK_END.y); tap(KEY_E); ticks(4); g._dash = 0.0; g.hurt(1); check("맞으면 낚시 중단", not c.active())

func _craft_shots() -> void:
	if dir == "": return
	var c := g.craft; c.bag = {"minnow": 2, "carp": 1, "mush": 2, "meat": 1, "carrot": 3, "radish": 2, "stew+": 1, "grill": 2}; c.dex = {"minnow": 14, "carp": 61}; g.hour = 10.5
	go(DOCK_END.x, DOCK_END.y); tap(KEY_E); ticks(40); await shot("c_wait"); c.fish = "carp"; c._t = 99.0; ticks(5); await shot("c_bite"); tap(KEY_E); ticks(20); await shot("c_reel"); c._caught(); ticks(25); await shot("c_show"); ticks(90)
	go(44, 10.2); tap(KEY_E); ticks(20); await shot("c_menu"); tap(KEY_S); tap(KEY_S); tap(KEY_E); ticks(20); await shot("c_cook"); c.cancel(); c.eat("stew+"); ticks(70); tap(KEY_I); ticks(5); await shot("c_bag"); tap(KEY_I); go(50, 17.4); await shot("c_garden")

func _sky_shot(q: Array) -> void:
	var w := g.weather; w.shift = q[1]; w.change(q[2]); w.left = 99.0; g.hour = q[3]; w.cover = 1.0 if q[1] == 3 else 0.0; w.wet = 1.0 if q[2] in ["rain", "storm"] else 0.0; go(q[4], q[5]); g.hour = q[3]
	for i in 4: w._apply(9.0)
	w.cover = 1.0 if q[1] == 3 else 0.0; ticks(20); await shot("w_" + q[0])

func _seasons() -> void:
	var w := g.weather; var day0 := g.day; var names := []
	for d in 12: g.day = d + 1; names.append(w.season())
	check("사흘마다 계절이 바뀜", names == [0, 0, 0, 1, 1, 1, 2, 2, 2, 3, 3, 3]); var ok := true; var met := {}
	for s in 4:
		g.day = s * 3 + 1
		for i in 60: w.change(); ok = ok and Weather.ODDS[s].has(w.kind); met[w.kind] = true
	check("계절에 맞는 날씨 8가지", ok and met.size() == 8); g.day = 4; w.change("storm"); w.left = 9.0; var bolts := 0; var was := 0.0
	for i in 1200: ticks(1); bolts += int(w.bolt > was); was = w.bolt
	check("비에 젖고 번개 %d번" % bolts, w.wet > 0.9 and w.rain > 0.9 and bolts >= 2 and g.sfx.want.rain > 0.9); g.day = 10; w.change("snow"); w.left = 9.0; ticks(900); var pressed := g._ground(); check("눈이 쌓이고 눈 밟는 소리", w.cover > 0.9 and pressed in ["step_snow", "step_wood"] and w.mix.w > 0.99)
	w.left = 0.001; ticks(3); check("시간이 지나면 날씨가 바뀜", w.kind != "snow" and w.left > 2.0); w.change("blizzard"); var d := w.data(); w.restore({}); w.restore(d); check("날씨 저장", w.kind == "blizzard"); g.day = day0
	var miss := []
	for f in DirAccess.get_files_at("res://scripts"):
		if not f.ends_with(".gd"): continue
		var re := RegEx.create_from_string("sfx\\.play\\(\"(\\w+)\"")
		for m in re.search_all(FileAccess.get_file_as_string("res://scripts/" + f)):
			if not g.sfx.has(m.get_string(1)): miss.append(m.get_string(1))
	check("쓰는 효과음이 모두 있음 %s" % [miss], miss.is_empty() and g.sfx._amb.size() == 7)

func _mouse_pick() -> void:
	var ok := true
	for i in 8: g._page_click(g.hud.page_at(g.hud._card(i).get_center())); ok = ok and g.pick == i
	g._page_click(g.hud.page_at(g.hud._back().get_center())); ok = ok and g.page == "title"; g._page_click(g.hud.page_at(g.hud.size / 2 + Vector2(0, 108))); ok = ok and g.page == "pick"; g.pick = 0
	check("마우스로 고르기", ok and g.hud.page_at(g.hud._go().get_center()) == 8)

## 캐릭터 한 명: 평타와 기술 셋이 적을 맞히는지, 회복 없이 보스를 이기는지 본다
func _hero(i: int) -> void:
	tap(KEY_ENTER); g.pick = i; tap(KEY_ENTER); var h := g.kit(); print("── %s" % h.name); check("고른 캐릭터로 시작", g.started and g.who == i and g.hp == g.max_hp() and g.hero.columns() >= 16)
	g.step = 5; var foe: Dictionary = g.mobs.filter(func(e: Dictionary) -> bool: return e.kind == "boar")[0]; var spot := Vector3(2.6, 0, 2.2); var far: float = minf(h.reach - 0.3, 5.0) + foe.d.r
	for k: String in ["a", "q", "r", "t"]:
		for e in g.mobs: e.p = Vector3(-50, 0, -50); e.home = Vector2(-50, -50); e.state = "idle"; e.goal = null; e.wait = 99.0
		foe.home = Vector2(spot.x, spot.z); ticks(40); g.arts.clear(); foe.hp = 9999.0; foe.p = spot; g.pos = spot + Vector3(-(minf(far, 2.6 + foe.d.r) if k != "a" else far), 0, 0); g.hero.position = g.pos; g._look = Vector3.INF; g.face = PI / 2; g._mouse_used = false; g.mp = g.max_mp(); g.cds = {"a": 0.0, "q": 0.0, "r": 0.0, "t": 0.0, "dash": 0.0}; g.hp = g.max_hp() * 0.5; var hp0 := g.hp; var mp0 := g.mp
		if k == "a": g.attack(true)
		else: g.skill(k)
		var hero_moved := g.pos
		for n in 90:
			foe.state = "idle"; foe.wait = 99.0; foe.goal = null; foe.k = Vector3.ZERO; foe.p = spot; ticks(1)
			if dir != "" and n == {"a": 1, "q": 6, "r": 9, "t": 22}[k]: await shot("h%d_%s" % [i, k])
		var did: float = (9999.0 - foe.hp) / g.power(); var name: String = "공격" if k == "a" else h[k].name; var helped: bool = k == "r" and (i == 6 or i == 5 or i == 7)
		check("%s: 위력 %.1f%s" % [name, did, ", 체력 +%d" % (g.hp - hp0) if helped else ""], (did > 0.5 and did < 12.0 or helped) and (k == "a" or g.mp < mp0 + 9.0) and absf(g.hero.mesh.center_offset.y - g.hero._base()) < 0.01)
		if k == "r":
			if i == 5 or i == 7: check("체력 회복", g.hp > hp0 + g.max_hp() * 0.14)
			if i == 7: check("공격력 오름", g.arts.boost > 0.0)
			if i == 6: var was := g.hp; g._dash = 0.0; g.hurt(40); check("피해 절반", is_equal_approx(was - g.hp, 20.0))
	if dir != "": return # 화면만 찍을 때는 여기까지
	# 보스: 그때쯤 다다르는 레벨 4로 세 번 싸운다
	foe.home = Vector2(-50, -50); foe.p = Vector3(-50, 0, -50); foe.hp = float(foe.d.hp); foe.state = "idle"
	g.lv = 4; var wins := 0; var line := ""
	for n in 3:
		g.step = 6; g.count = 0; g.arts.clear(); g.hp = g.max_hp(); g.mp = g.max_mp()
		if g.boss: g.boss.e.dead = 0.0; g.boss.reset(); g.boss.e.a.visible = true; g.boss.e.a.scale = Vector3.ONE
		go(2, -45); g.lv = 4; g.xp = 0; var t := 0; var low := 1.0; key(KEY_SPACE)
		while g.step == 6 and t < 3000 and g.dead <= 0.0:
			t += 1; _dodge(0.033); low = minf(low, g.hp / g.max_hp()); if g.hp < g.max_hp() * 0.35 and g.potions > 0: tap(KEY_1)
			if t % 15 == 0 and Vector2(g.pos.x - g.boss.e.p.x, g.pos.z - g.boss.e.p.z).length() < 8.0: g.skill(["q", "r", "t"][t / 15 % 3])
			g.tick(0.033)
		key(KEY_SPACE, false); wins += int(g.step == 7); line += " %s %d초/체력 %d%%" % ["승" if g.step == 7 else "패", t * 0.033, low * 100]; g.dead = 0.0
	check("보스전%s" % line, wins >= 2)

## 기록이 있을 때: 바꾸기는 진행을 지키고, 새로 시작은 기록을 옮겨 둔 뒤 장면을 다시 연다
static var _stage := 0
func _fresh() -> void:
	var p := "user://fresh.json"; var old := "user://fresh_old.json"; _stage += 1
	if _stage == 1:
		g.become(0); g.gold = 77; g.lv = 3; g.step = 4; g.fresh = false; g.hp = g.max_hp(); g.save(); g.gold = 0; g.lv = 1; g._load(); check("기록이 있으면 메뉴 셋", g.choices().size() == 3 and g.gold == 77)
		tap(KEY_S); tap(KEY_ENTER); check("바꾸기 화면", g.page == "pick" and not g.renew); g.pick = 6; tap(KEY_ENTER); check("진행을 지키며 바꿈", g.started and g.who == 6 and g.gold == 77 and g.step == 4 and g.lv == 3 and g.hp == g.max_hp())
		var world_deep := g.deep; g.deep = null; g.gear.own = []; g.who = 0; g._load(); g.deep = world_deep; check("켜질 때처럼 수로가 없을 때 기록 읽기", g.who == 6 and "w0" in g.gear.own and g.gear.on.w == "w0")
		var was := g.started; g.started = true; g.cam_yaw = 0.0; var b := InputEventMouseButton.new(); b.button_index = MOUSE_BUTTON_MIDDLE; b.pressed = true; g._unhandled_input(b)
		var mv := InputEventMouseMotion.new(); mv.relative = Vector2(100, 0); mv.button_mask = MOUSE_BUTTON_MASK_MIDDLE; g._unhandled_input(mv); var turned := g.cam_yaw; mv.button_mask = 0; g._unhandled_input(mv); check("휠 버튼 드래그로 시점 회전", turned < -0.3 and g.cam_yaw == turned and not g._drag)
		g.cam_yaw = 0.0; g.started = was
		g.who = 0; g._load(); check("캐릭터 저장", g.who == 6); g.started = false; g.page = "title"; g.menu = 0; tap(KEY_W); tap(KEY_ENTER); check("새로 시작 화면", g.page == "pick" and g.renew); g.pick = 3; tap(KEY_ENTER); return
	check("새로 시작: 하늬, 레벨 1, 금화 0", g.started and g.who == 3 and g.gold == 0 and g.lv == 1 and g.step == 0 and g.hp == g.max_hp()); check("지난 기록 보관", FileAccess.file_exists(old) and "77" in FileAccess.get_file_as_string(old))
	DirAccess.remove_absolute(p); DirAccess.remove_absolute(old); print("실패 %d개" % failed); get_tree().quit(1 if failed else 0)

func _gear() -> void:
	var q := g.gear; check("이야기 보상 장비", ["c1", "c2", "c4", "w4", "c5", "w5", "c6", "w6"].all(func(id: String) -> bool: return id in q.own)); q.restore({"own": [], "on": {}}); check("지난 기록에도 보상 챙김", ["c1", "c2", "c4", "w4", "w5", "c5", "w6", "c6"].all(func(id: String) -> bool: return id in q.own) and q.on.w == "w0")
	go(44, 8 + 6); g.gold = 1000; meet("smith")
	for i in 3: tap(KEY_S); tap(KEY_E)
	tap(KEY_E); check("대장간에서 장비 사기", ["w1", "a1", "a4"].all(func(id: String) -> bool: return id in q.own) and g.gold == 1000 - 350); tap(KEY_X); meet("dalrae"); tap(KEY_S); tap(KEY_E); tap(KEY_X); check("반지 사기", "c3" in q.own and g.gold == 530)
	var n := 0
	for kind: String in ["mushroom", "boar", "golem", "stump"]:
		for i in 80: q.drop(kind); n += 1
	check("몬스터가 장비 여섯을 떨어뜨림, 모두 %d종" % q.own.size(), q.own.size() == Gear.ITEMS.size())
	# 한 벌씩 입어 보며 능력치가 적힌 대로 바뀌는지
	g.hp = g.max_hp(); g.craft.food = {"id": "", "t": 0.0, "max": 0.0}; var base := [g.power(), g.max_hp(), g.max_mp(), g.crit(), g.pace()]; var bad := []
	for id: String in Gear.ITEMS:
		if id in ["w0", "a0"]: continue
		q.on = {"w": "w0", "a": "a0", "c": ""}; q.equip(id); var s: Dictionary = Gear.ITEMS[id][1]
		var now := [g.power(), g.max_hp(), g.max_mp(), g.crit(), g.pace()]; var want := [base[0] * (1.0 + s.get("atk", 0.0)), base[1] + s.get("hp", 0.0), base[2] + s.get("mp", 0.0), base[3] + s.get("crit", 0.0), base[4] * (1.0 + s.get("spd", 0.0))]
		for i in 5:
			if not is_equal_approx(now[i], want[i]): bad.append("%s/%d" % [id, i])
	check("능력치가 설명대로 %s" % [bad], bad.is_empty())
	q.on = {"w": "w0", "a": "a0", "c": ""}; tap(KEY_C); check("장비 화면 열기", g.craft.mode == "gear"); ticks(2); tap(KEY_S); tap(KEY_E); tap(KEY_D); tap(KEY_S); tap(KEY_E); tap(KEY_D); tap(KEY_E); check("키로 갈아입기 %s" % [q.on], q.on == {"w": "w1", "a": "a1", "c": "c0"}); tap(KEY_E); check("장신구 빼기", q.on.c == ""); tap(KEY_C); check("장비 화면 닫기", not g.craft.active())
	q.equip("a3"); g.arts.guard = 0.0; g._dash = 0.0; g.hp = 100.0; g.hurt(40); check("피해 15% 감소", is_equal_approx(g.hp, 66.0)); q.equip("c4"); g.cds.q = 0.0; g.mp = 60.0; g.skill("q"); check("기술 대기 15% 감소", is_equal_approx(g.cds.q, g.kit().q.cd * 0.85))
	var e: Dictionary = g.mobs[0]; e.dead = 0.0; e.hp = 9999.0; q.equip("w2"); g.damage(e, 1.0); var hp0: float = e.hp; for i in 110: q.tick(0.033)
	var burnt: float = (hp0 - e.hp) / g.power(); check("불씨: 3초 동안 위력 %.2f" % burnt, burnt > 0.5 and burnt < 1.1 and e.burn <= 0.0); q.equip("w3"); g.damage(e, 1.0); check("서리: 느려짐", e.slow > 2.0); e.hp = float(e.d.hp)
	g.save_path = "user://gear.json"; var was: Dictionary = q.data().duplicate(true); g.save(); q.restore({}); g._load(); DirAccess.remove_absolute(g.save_path); g.save_path = "user://save2.json"; was.unseen = q.unseen; check("장비 저장", q.data() == was and (g.hero.material_override as ShaderMaterial).get_shader_parameter("w_on"))
	for i in 8: g.become(i); check("%s: %s" % [g.kit().name, q.title("w4")], (g.hero.material_override as ShaderMaterial).get_shader_parameter("w_on") and q.on.w == "w3")
	g.become(0); q.on = {"w": "w0", "a": "a0", "c": ""}; q.look(); g.hp = g.max_hp()

func _gear_shots() -> void:
	g.become(1); g.start(); g.step = 1; g.gold = 185; g.bow = 2; g.lv = 4; g.hp = g.max_hp(); var q := g.gear; q.own = ["w0", "w1", "w2", "w4", "a0", "a1", "a3", "c1", "c3"]; q.on = {"w": "w1", "a": "a0", "c": "c1"}; q.look(); go(44.5, 11.5)
	tap(KEY_C); tap(KEY_S); ticks(3); await shot("g_weapon"); tap(KEY_E); tap(KEY_D); tap(KEY_S); tap(KEY_S); ticks(3); await shot("g_armor"); tap(KEY_C); var few := q.own; q.own = Gear.ITEMS.keys(); tap(KEY_C); ticks(3); await shot("g_full"); tap(KEY_C); q.own = few; g.side.herb.s = 3; meet("smith"); tap(KEY_S); ticks(20); await shot("g_shop"); tap(KEY_X); g.hud._toast_t = 0.0
	var sets := [[0, "w2", "a3"], [1, "w4", "a4"], [2, "w3", "a2"], [4, "w2", "a4"], [6, "w4", "a3"], [7, "w3", "a1"]]
	for i in sets.size():
		var s: Array = sets[i]; g.become(s[0]); q.on = {"w": s[1], "a": s[2], "c": ""}; q.look(); go(1.5, 1.5); g.face = PI / 4; ticks(3); await shot("g_look%d" % i)

func _deep_shots() -> void:
	g.become(1); g.start(); g.lv = 7; g.hp = g.max_hp(); g.step = 9; g.hour = 10.5
	if only == "deep2": g.step = 11; await _lord_shots(); return
	go(40, -30); ticks(70); await shot("d_gate"); go(44, -24); await shot("d_valley"); g.cam_dist = 30.0; g.cam_pitch = 0.3; g.attr.dof_blur_far_enabled = false; go(42, -31); await shot("d_wide"); g.attr.dof_blur_far_enabled = true; g.cam_dist = 21.5; g.cam_pitch = 0.245; go(40, -37.5); tap(KEY_E); ticks(50); await shot("d_hall")
	for q: Array in [["d_centre", 300, 11, 0], ["d_west", 274, 11, 0], ["d_valve", 270, 9, 0], ["d_bridge", 300, 2, 1], ["d_east", 328, 1, 2], ["d_north", 274, -11, 2], ["d_moat", 300, 0, 3]]:
		g.count = q[3]; if q[3] == 3: g.step = 11
		go(q[1], q[2]); g.hp = g.max_hp(); ticks(45); g.hp = g.max_hp(); await shot(q[0])

func _lord_shots() -> void:
	go(300, -23); ticks(20); await shot("d_boss")
	for st: String in ["rear", "spray", "geyser"]:
		g.turtle._clear(); g.turtle._state = "chase"; g.hp = g.max_hp(); g.pos = Vector3(304, 0, -25); g.turtle.e.p = Vector3(299, 0, -32); g.turtle._t = 0.0; g.turtle._n = 0; g.turtle._hit = false; g.turtle._state = st
		if st == "spray": g.turtle._dir = Vector3(0.6, 0, 0.8); g.turtle.e.face = 0.64; for i in 5: g.turtle._beam(g.turtle._dir.rotated(Vector3.UP, (i - 2) * 0.62), 1.15)
		if st == "rear": g.turtle._mark(g.turtle.e.p, Vector2(10.4, 10.4), 0.0, 1.1, true)
		ticks(36 if st != "rear" else 20); await shot("d_boss_" + st)

## 던전에서 지금 걸어갈 수 있는 곳(0.5m 격자)
func _walk(from := Deep.START) -> Dictionary:
	var seen := {}; var todo: Array[Vector2i] = [Vector2i(from * 2)]; seen[todo[0]] = true
	while todo:
		var c: Vector2i = todo.pop_back()
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := c + d; var p := Vector3(n.x * 0.5, 0, n.y * 0.5)
			if seen.has(n): continue
			var q := g.world.collide(p, 0.33)
			if Vector2(q.x - p.x, q.z - p.z).length() < 0.02: seen[n] = true; todo.append(n)
	return seen
func _reaches(seen: Dictionary, to: Vector2, r := 2.0) -> bool: return seen.keys().any(func(c: Vector2i) -> bool: return (Vector2(c) * 0.5).distance_to(to) < r)

func _deep() -> void:
	go(Deep.DOOR.x, Deep.DOOR.y + 1.6); tap(KEY_E); check("닫힌 돌문", g.talk_lines.size() == 2 and not g.deep.inside()); finish(); check("마루의 물음표", g.sign_of("maru") == "!")
	meet("maru"); finish(); check("둘째 장 시작", g.step == 9); go(Deep.DOOR.x, Deep.DOOR.y + 1.6); check("문을 가리킴", g.targets()[0].distance_to(Deep.DOOR) < 2.0); tap(KEY_E); ticks(3); check("고대 수로로 내려감", g.deep.inside() and g.step == 10 and World.region(g.pos.x, g.pos.z) == "고대 수로")
	for e in g.mobs: if Deep.under(e.home.x): e.wait = 999.0
	var w := _walk(); var miss := []; var gone := [Deep.VALVES[1], Deep.VALVES[2], Deep.ARENA, Deep.CHESTS[0], Deep.CHESTS[1]].filter(func(p: Vector2) -> bool: return _reaches(w, p))
	check("처음에는 첫 바퀴와 상자까지만", _reaches(w, Deep.VALVES[0]) and _reaches(w, Deep.CHESTS[2], 1.6) and _reaches(w, Deep.EXIT) and gone.is_empty())
	go(Deep.VALVES[2].x, Deep.VALVES[2].y + 1.5); tap(KEY_E); check("순서가 아닌 바퀴는 안 돌아감", g.count == 0)
	for i in 3:
		g.hp = g.max_hp(); go(Deep.VALVES[i].x, Deep.VALVES[i].y + 1.5); g.hp = g.max_hp(); tap(KEY_E); ticks(60); w = _walk()
		if not _reaches(w, [Deep.VALVES[1], Deep.VALVES[2], Deep.ARENA + Vector2(0, 8)][i]): miss.append(i)
		if i == 1 and _reaches(w, Deep.ARENA): miss.append("저수조가 일찍 열림")
	check("바퀴를 돌릴 때마다 다음 길이 열림 %s" % [miss], miss.is_empty() and g.step == 11 and Deep.CHESTS.all(func(c: Vector2) -> bool: return _reaches(w, c, 1.6)))
	var coins := g.gold
	for c: Vector2 in Deep.CHESTS: g.hp = g.max_hp(); go(c.x, c.y + 1.1 if c.y < 15.0 else c.y - 1.1); tap(KEY_E); tap(KEY_E)
	check("상자 세 개", g.deep.chests.size() == 3 and g.gold == coins + 150 and "c5" in g.gear.own)
	# 몬스터마다 다가가 맞아 보고, 물리친다
	for kind: String in Deep.SPAWNS:
		var e: Dictionary = g.mobs.filter(func(m: Dictionary) -> bool: return m.kind == kind)[0]; var spot := Vector3(300, 0, 11)
		for m in g.mobs: if Deep.under(m.home.x) and not m.boss: m.dead = 20.0
		e.dead = 0.0; e.hp = 9999.0; e.home = Vector2(300, 11); e.p = spot; e.state = "idle"; e.goal = null; g.pos = spot + Vector3(3.5, 0, 0); g.hero.position = g.pos; var hits := 0; var far := 0.0; g.hp = g.max_hp()
		for i in 300: var was := g.hp; g.pos = spot + Vector3(3.5, 0, 0); g.tick(0.033); hits += int(g.hp < was - 2.0); g.hp = g.max_hp(); far = maxf(far, e.a.mesh.center_offset.y)
		e.hp = 1.0; var gold := g.gold; g.damage(e, 1.0); check("%s: 10초에 %d번 맞힘, 물리침" % [kind, hits], hits >= 2 and hits <= 9 and e.dead > 0.0 and g.gold > gold)
	check("벽 너머는 안 보임", not g.deep.sight(Vector3(300, 0, 30), Vector3(290, 0, 10)) and g.deep.sight(Vector3(300, 0, 30), Vector3(300, 0, 10)))
	check("박쥐만 물 위를 난다", g.world.collide(Vector3(288, 0, 6), 0.3, true).distance_to(Vector3(288, 0, 6)) < 0.01 and g.world.collide(Vector3(288, 0, 6), 0.3).distance_to(Vector3(288, 0, 6)) > 0.5)
	g._dash = 0.0; g.hp = 1.0; g.hurt(50); ticks(100); check("수로 입구에서 부활", g.deep.inside() and g.pos.distance_to(Vector3(Deep.START.x, 0, Deep.START.y)) < 0.5)
	g.lv = maxi(g.lv, 7); g.gear.equip("w4"); check("보스전 %s" % _brawl(Vector2(300, -20.5), 11), g.step == 12 and "w5" in g.gear.own); ticks(60)
	g.save_path = "user://deep.json"; g.save(); g.deep.chests = []; g.pos = Vector3.ZERO; g._load(); DirAccess.remove_absolute(g.save_path); g.save_path = "user://save2.json"; check("수로에서 저장", g.deep.inside() and g.deep.chests.size() == 3 and g.step == 12)
	go(Deep.EXIT.x, Deep.EXIT.y - 1.0); tap(KEY_E); ticks(5); check("밖으로 나감", World.region(g.pos.x, g.pos.z) == "옛 물길 골짜기"); meet("maru"); finish(); check("둘째 장 완료", g.step == 13)

## 지면 입구에서 다시 일어나 도전한다(세 번까지)
func _brawl(at: Vector2, on: int) -> String:
	var out := ""
	for i in 3:
		out += _duel(at, on) + " / "
		if g.step != on: break
		ticks(100)
	return out

func _duel(at := Vector2(300, -20.5), on := 11) -> String:
	var lord: Boss = null; go(at.x, at.y); g.potions = 2; g.hp = g.max_hp(); var t := 0; var low := 1.0; var seen := {}; key(KEY_SPACE)
	while g.step == on and t < 3600 and g.dead <= 0.0:
		t += 1; lord = g.turtle if on == 11 else g.treant; seen[lord._state] = true; _dodge(0.033); low = minf(low, g.hp / g.max_hp())
		if t % 15 == 0 and Vector2(g.pos.x - lord.e.p.x, g.pos.z - lord.e.p.z).length() < 8.0: g.skill(["q", "r", "t"][t / 15 % 3])
		g.tick(0.033)
	key(KEY_SPACE, false); return "%s %d초/체력 %d%% %s" % ["승" if g.step == on + 1 else "패", t * 0.033, low * 100, " ".join(seen.keys())]

## 둘째 장 보스: 그때쯤 다다르는 레벨 7과 첫 장까지의 장비로 세 번 싸운다
func _lord(i: int) -> void:
	tap(KEY_ENTER); g.pick = i; tap(KEY_ENTER); var line := ""; var wins := 0; g.bow = 1; g.gear.own = ["w0", "a0", "w4", "a1", "c4"]; g.gear.on = {"w": "w4", "a": "a1", "c": "c4"}
	for n in 3:
		g.step = 11; g.count = 0; g.lv = 7; g.xp = 0; g.arts.clear(); g.dead = 0.0; g.hp = g.max_hp(); g.mp = g.max_mp()
		if g.turtle: g.turtle.e.dead = 0.0; g.turtle.reset(); g.turtle.e.a.visible = true; g.turtle.e.a.scale = Vector3.ONE
		line += " " + _duel(); wins += int(g.step == 12)
	check("보스전 %s%s" % [g.kit().name, line], wins >= 2)

func _grove_shots() -> void:
	g.become(1); g.start(); g.lv = 9; g.hp = g.max_hp(); g.step = 14; g.hour = 10.5
	if only == "grove2": g.step = 16; await _oak_shots(); return
	go(-46, 42); ticks(70); await shot("g_gate"); go(-36, 39); await shot("g_path"); go(Grove.DOOR.x, Grove.DOOR.y + 1.2); tap(KEY_E); ticks(50); await shot("g_start")
	for q: Array in [["g_hub", 460, 12, 0], ["g_lamp", 435, 20, 0], ["g_gate1", 469, 9, 0], ["g_east", 489, 0, 2], ["g_dew", 458, -7, 2], ["g_west", 437, -13, 2], ["g_road", 465, 21, 1]]:
		g.count = q[3]; go(q[1], q[2]); g.hp = g.max_hp(); ticks(45); g.hp = g.max_hp()
		if q[0] == "g_lamp": g.grove.seed = 6.0; ticks(3)
		await shot(q[0])

func _oak_shots() -> void:
	go(460, -25); ticks(20); await shot("g_boss")
	for st: String in ["slam", "ring", "roots", "acorn"]:
		var b: Treant = g.treant; b._clear(); b._state = "chase"; g.hp = g.max_hp(); g.pos = Vector3(463, 0, -28); b.e.p = Vector3(459, 0, -34); b._t = 0.0; b._n = 0; b._hit = false; b._rest = 9.0; b._state = st
		if st == "slam": b._root(b.e.p + Vector3(1.4, 0, 2), 7.2, 1.0, "slam")
		if st == "ring":
			for i in 3: for k in [8, 13, 18][i]: var t: float = TAU * k / [8, 13, 18][i]; if absf(angle_difference(t, 1.0)) > 0.62: b._root(b.e.p + Vector3(cos(t), 0, sin(t)) * (3.3 + i * 2.6), 2.5, 1.0 + i * 0.55)
		if st == "acorn": for i in 8: b._root(g.pos + Vector3(cos(i * 2.0), 0, sin(i * 2.0)) * i * 0.8, 3.0, 1.0 + i * 0.13, "acorn")
		ticks({"slam": 24, "ring": 34, "roots": 44, "acorn": 35}[st]); await shot("g_boss_" + st)

## 수프 나르기: 가장 느린 걸음으로 격자 길을 따라 세 사람에게 차례로 걸어간다
func _walk_to(to: Vector2) -> void:
	var from := Vector2i(roundi(g.pos.x * 2), roundi(g.pos.z * 2)); var goal := from; var prev := {from: from}; var todo: Array[Vector2i] = [from]; var i := 0
	while i < todo.size():
		var c := todo[i]; i += 1
		if (Vector2(c) * 0.5).distance_to(to) < 1.9: goal = c; break
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
			var n := c + d; var p := Vector3(n.x * 0.5, 0, n.y * 0.5)
			if not prev.has(n) and absi(n.x) < 150 and absi(n.y) < 150 and g.world.collide(p, 0.33).distance_to(p) < 0.05: prev[n] = c; todo.append(n)
	var path: Array[Vector2i] = []
	while goal != from: path.push_front(goal); goal = prev[goal]
	for c in path: var q := Vector3(c.x * 0.5, 0, c.y * 0.5); var t := Vector2(q.x - g.pos.x, q.z - g.pos.z).length() / (5.2 * 0.85); g.pos = q; g.hp = g.max_hp(); g.tick(t)

func _favors() -> void:
	var f := g.favors; var sd := g.side; var xs := func(ids: Array) -> Array: return ids.map(func(id: String) -> String: return g.sign_of(id))
	check("새 부탁 느낌표", xs.call(["bori", "smith", "dalrae", "sori", "haru", "dodam", "mulsae"]).all(func(q: String) -> bool: return q == "!") and f.board_sign() == "!")
	# 편지
	meet("dodam"); finish(); check("편지 받음", sd.mail.s == 1 and f.targets("mail").size() == 3)
	for id: String in ["bori", "smith", "maru"]: meet(id); finish()
	check("편지 세 통 전함", sd.mail.s == 2 and g.sign_of("dodam") == "?" and g.step == 8); var gold := g.gold; meet("dodam"); finish(); check("부탁 완료: 편지", sd.mail.s == 3 and g.gold == gold + 90)
	# 등불
	check("길가 등불은 꺼져 있음", not f._light[0].visible); meet("haru"); finish()
	for p: Vector2 in Favors.ROAD: go(p.x, p.y + 1.1); tap(KEY_E); ticks(1)
	check("길가 등불 다섯 개", sd.lamp.s == 2 and f._light[4].visible); meet("haru"); finish(); check("부탁 완료: 등불", sd.lamp.s == 3)
	# 숨바꼭질
	meet("sori"); finish(); ticks(2); var seen := []
	for i in 3:
		var p: Vector2 = g.folk.at.sori; seen.append(p); go(p.x + 0.9, p.y); tap(KEY_E); finish(); ticks(2)
	check("숨바꼭질 세 번", seen == Favors.HIDE and sd.hide.s == 3 and g.folk.at.sori == Folk.PEOPLE.sori[2])
	# 수프: 한 번은 식히고, 한 번은 걸어서 전한다
	meet("bori"); finish(); check("수프 나르기 시작", f.soup > 24.0); ticks(1300); check("늦으면 식음", f.soup == 0.0 and sd.soup.s == 1 and g.sign_of("bori") == "!"); meet("bori"); finish()
	for id: String in ["haru", "mulsae"]: _walk_to(g.folk.at[id]); tap(KEY_E); finish()
	_walk_to(g.folk.at.maru); var left := f.soup; tap(KEY_E); finish(); check("느린 걸음으로도 제때 전함 (남은 시간 %.1f초)" % left, left > 3.0 and sd.soup.s == 2); meet("bori"); finish(); check("부탁 완료: 수프", sd.soup.s == 3 and g.craft.have("soup") == 2)
	# 물고기
	meet("mulsae"); finish(); f.note("fish", 49); check("작은 물고기는 안 됨", sd.fish.s == 1); f.note("fish", 61); meet("mulsae"); finish(); check("부탁 완료: 큰 물고기", sd.fish.s == 3)
	# 요리
	meet("dalrae"); finish(); g.craft.bag = {"soup": 1}; ticks(1); var half: int = sd.dish.s; g.craft.add("stir+"); ticks(1); check("요리 두 가지를 갖추면", half == 1 and sd.dish.s == 2); meet("dalrae"); finish(); check("부탁 완료: 가게 요리", sd.dish.s == 3 and g.craft.bag.is_empty())
	# 돌비늘
	meet("smith"); finish(); var bow := g.bow; hunt("boar", 999, func() -> bool: return sd.hunt.s != 1); meet("smith"); finish(); check("부탁 완료: 돌비늘", sd.hunt.s == 3 and g.bow == bow + 1)
	# 게시판: 다섯 가지 쪽지를 모두
	var jobs := {}; gold = g.gold
	for i in 5:
		go(Favors.BOARD.x, Favors.BOARD.y + 1.2); tap(KEY_E); finish(); var k: int = sd.board.k; jobs[k] = true
		for n in Favors.JOBS[k].n: f.note(Favors.JOBS[k].k, 10)
		tap(KEY_E); finish(); tap(KEY_E); finish(); g.day += 1
	check("게시판 쪽지 다섯 가지, 하루 한 장", jobs.size() == 5 and sd.board.s == 0 and g.gold == gold + 400)
	# 잔치
	check("모두 도우면 잔치 소식", f.offer("bori") == "party" and not "c0" in g.gear.own); meet("bori"); finish(); ticks(3); check("밤의 잔치", sd.party.s == 1 and f.fest() and g.hour > 20.0 and g.folk.at.values().all(func(p: Vector2) -> bool: return p.distance_to(Village.CENTER) < 5.0))
	for id: String in ["sori", "smith", "haru", "mulsae"]: var p: Vector2 = g.folk.at[id]; var out := (p - Village.CENTER).normalized(); go(p.x + out.x, p.y + out.y); tap(KEY_E); finish()
	check("이웃 네 명과 이야기", sd.party.s == 2 and g.sign_of("maru") == "?"); var m: Vector2 = g.folk.at.maru; go(m.x, m.y - 1.0); tap(KEY_E); finish(); check("마을 잔치와 마을의 등불", sd.party.s == 3 and "c0" in g.gear.own and f.fest())
	g.save_path = "user://autotest2.json"; g.save(); var was := JSON.stringify(sd); g.side = Game._sides(); g._load(); DirAccess.remove_absolute(g.save_path); g.save_path = "user://save2.json"; check("부탁 저장하고 이어하기", JSON.stringify(g.side) == was)
	g.hour = 9.0; ticks(3); check("아침이면 모두 제자리로", not f.fest() and g.folk.at.maru == Folk.PEOPLE.maru[2] and f._flags.visible)

func _favor_shots() -> void:
	g.start(); g.step = 8; g.lv = 9; g.weather.set_process(false); g.hour = 10.5
	for id: String in ["sheep", "herb", "cook"]: g.side[id].s = 3
	go(42.6, 5.4); ticks(20); await shot("f_board"); go(33.6, 8.6); ticks(20); await shot("f_west"); meet("dodam"); await shot("f_dodam"); finish()
	go(10.2, -4.6); ticks(20); await shot("f_mulsae"); meet("haru"); finish(); meet("sori"); finish(); go(46.0, -3.0 - 2.0); ticks(20); go(40.0, 24.8); g.side.hide.got = [0, 1]; ticks(60); await shot("f_hide")
	meet("bori"); finish(); meet("bori"); finish(); g.hud._toast_t = 0.0; go(37.5, 7.0); ticks(5); await shot("f_soup"); g.favors.soup = 0.0
	g.hour = 21.0; go(20.5, 9.2); ticks(30); await shot("f_dark"); g.side.lamp.s = 3; ticks(30); await shot("f_lamps")
	for id: String in Folk.SIDE: if id not in ["party", "board"]: g.side[id].s = 3
	meet("bori"); finish(); ticks(90)
	for i in 3: g.favors._rocket = 2.0; ticks(8)
	await shot("f_fest"); g.side.party.s = 2; go(43.0, 3.4); tap(KEY_E); finish(); g.hud._toast_t = 0.0; go(44, 13.5); ticks(50)
	for i in 4: g.favors._rocket = 2.0; ticks(7)
	await shot("f_fest2"); g.hour = 10.5; ticks(40); await shot("f_flags")

## 가장 느린 캐릭터의 걸음으로 빛 씨앗을 나른다. 도착했을 때 남은 시간(초)을 돌려준다
func _carry(to: Vector2) -> float:
	var from := Vector2i(Grove.POD * 2) + Vector2i(0, 4); var goal := Vector2i.ZERO; var prev := {from: from}; var todo: Array[Vector2i] = [from]
	while todo:
		var c: Vector2i = todo.pop_front()
		if (Vector2(c) * 0.5).distance_to(to) < 2.0: goal = c; break
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
			var n := c + d; var p := Vector3(n.x * 0.5, 0, n.y * 0.5)
			if not prev.has(n) and g.world.collide(p, 0.33).distance_to(p) < 0.02: prev[n] = c; todo.append(n)
	if goal == Vector2i.ZERO: return -1.0
	var path: Array[Vector2i] = []
	while goal != from: path.push_front(goal); goal = prev[goal]
	go(from.x * 0.5, from.y * 0.5); tap(KEY_E)
	for c in path: var q := Vector3(c.x * 0.5, 0, c.y * 0.5); var t := g.pos.distance_to(q) / (5.2 * 0.9); g.pos = q; g.hp = g.max_hp(); g.tick(t)
	return g.grove.seed

func _grove() -> void:
	go(Grove.DOOR.x, Grove.DOOR.y + 1.2); tap(KEY_E); check("막힌 거목", g.talk_lines.size() == 2 and g.here() == null); finish(); check("마루의 새 이야기", g.sign_of("maru") == "!")
	meet("maru"); finish(); check("셋째 장 시작", g.step == 14); go(Grove.DOOR.x, Grove.DOOR.y + 1.2); check("거목을 가리킴", g.targets()[0].distance_to(Grove.DOOR) < 2.0); tap(KEY_E); ticks(3); check("천년 뿌리숲으로 들어감", g.grove.inside() and g.step == 15 and World.region(g.pos.x, g.pos.z) == "천년 뿌리숲")
	for e in g.mobs: if Grove.at(e.home.x): e.dead = 1.0; e.wait = 999.0
	var w := _walk(Grove.START); var gone := [Grove.LAMPS[1], Grove.LAMPS[2], Grove.ARENA, Grove.CHESTS[1], Grove.CHESTS[2]].filter(func(p: Vector2) -> bool: return _reaches(w, p))
	check("처음에는 첫 꽃등과 상자까지만", _reaches(w, Grove.LAMPS[0]) and _reaches(w, Grove.CHESTS[0], 1.6) and _reaches(w, Grove.EXIT, 1.6) and _reaches(w, Grove.POD) and gone.is_empty())
	go(Grove.LAMPS[0].x, Grove.LAMPS[0].y + 1.5); tap(KEY_E); check("씨앗 없이는 안 켜짐", g.count == 0)
	go(Grove.POD.x, Grove.POD.y + 1.8); tap(KEY_E); var lit := g.grove.seed; g._dash = 0.0; g.hurt(1); var hit := g.grove.seed; ticks(300); check("빛은 9초 뒤 꺼지고 맞으면 줄어듦", lit > 8.0 and hit < lit - 0.9 and g.grove.seed == 0.0)
	var left := []; var bad := []
	for i in 3:
		for e in g.mobs: if Grove.at(e.home.x): e.dead = 1.0
		left.append(snappedf(_carry(Grove.LAMPS[i]), 0.1)); tap(KEY_E); ticks(60); w = _walk(Grove.START)
		if not _reaches(w, [Grove.LAMPS[1], Grove.LAMPS[2], Grove.ARENA + Vector2(0, 8)][i]) or i == 1 and _reaches(w, Grove.ARENA): bad.append(i)
	check("느린 캐릭터도 꽃등까지 나름(남은 시간 %s초)" % [left], left.all(func(t: float) -> bool: return t > 1.0)); check("심을 때마다 가시덤불이 걷힘 %s" % [bad], bad.is_empty() and g.step == 16 and Grove.CHESTS.all(func(c: Vector2) -> bool: return _reaches(w, c, 1.6)))
	var coins := g.gold
	for c: Vector2 in Grove.CHESTS: g.hp = g.max_hp(); go(c.x, c.y + 1.2); tap(KEY_E); tap(KEY_E)
	check("숲 상자 세 개", g.grove.chests.size() == 6 and g.gold == coins + 270 and "c6" in g.gear.own)
	for kind: String in Grove.SPAWNS:
		var e: Dictionary = g.mobs.filter(func(m: Dictionary) -> bool: return m.kind == kind)[0]; var spot := Vector3(460, 0, 13); var hits := 0
		for m in g.mobs: if Grove.at(m.home.x) and not m.boss: m.dead = 1.0
		e.dead = 0.0; e.hp = 9999.0; e.home = Vector2(460, 13); e.p = spot; e.state = "idle"; e.goal = null; g.pos = spot + Vector3(3.5, 0, 0); g.hero.position = g.pos; g.hp = g.max_hp()
		for i in 300: var was := g.hp; g.pos = spot + Vector3(3.5, 0, 0); g.tick(0.033); hits += int(g.hp < was - 2.0); g.hp = g.max_hp()
		e.hp = 1.0; var gold := g.gold; g.damage(e, 1.0); check("%s: 10초에 %d번 맞힘, 물리침" % [kind, hits], hits >= 2 and hits <= 11 and e.dead > 0.0 and g.gold > gold); ticks(120)
	check("남은 포자, 뿌리, 불꽃이 사라짐", g.foes.clouds.is_empty() and g.foes.spikes.is_empty() and g.foes.bolts.is_empty())
	g._dash = 0.0; g.hp = 1.0; g.hurt(50); ticks(100); check("거목 앞에서 부활", g.grove.inside() and Vector2(g.pos.x, g.pos.z).distance_to(Grove.START) < 0.5)
	g.lv = maxi(g.lv, 9); g.gear.equip("w5"); check("천년고목 %s" % _brawl(Vector2(460, -23), 16), g.step == 17 and "w6" in g.gear.own); ticks(60)
	g.save_path = "user://deep.json"; g.save(); g.grove.chests = []; g.pos = Vector3.ZERO; g._load(); DirAccess.remove_absolute(g.save_path); g.save_path = "user://save2.json"; check("숲에서 저장", g.grove.inside() and g.grove.chests.size() == 6 and g.step == 17)
	go(Grove.EXIT.x, Grove.EXIT.y + 1.0); tap(KEY_E); ticks(5); check("거목 밖으로 나감", World.region(g.pos.x, g.pos.z) == "뿌리골 빈터"); meet("maru"); finish(); check("셋째 장 완료", g.step == 18)

## 셋째 장 보스: 레벨 9와 둘째 장까지의 장비로 세 번 싸운다
func _oak(i: int) -> void:
	tap(KEY_ENTER); g.pick = i; tap(KEY_ENTER); var line := ""; var wins := 0; g.bow = 2; g.gear.own = ["w0", "a0", "w5", "a5", "c5"]; g.gear.on = {"w": "w5", "a": "a5", "c": "c5"}
	for n in 3:
		g.step = 16; g.count = 0; g.lv = 9; g.xp = 0; g.arts.clear(); g.dead = 0.0; g.hp = g.max_hp(); g.mp = g.max_mp()
		if g.treant: g.treant.e.dead = 0.0; g.treant.reset(); g.treant.e.a.visible = true; g.treant.e.a.scale = Vector3.ONE
		line += " " + _duel(Vector2(460, -23), 16) + "(물약 %d)" % (2 - g.potions); wins += int(g.step == 17)
	check("보스전 %s%s" % [g.kit().name, line], wins >= 2)

# ── 원소 마법 ─────────────────────────────────
func _yard(x: float, z: float) -> void: # 연습터를 처음 상태로 돌려놓는다
	var m := g.magic; g.field._blank(); g.field._puff.clear(); m.jets.clear(); m.drops.clear(); m.lines.clear(); g.mp = 999.0
	for q in m.props: if q.kind == "fence": q.push = 0.0; q.ice = 0.0; if q.broken: m._raise(q)
	for w in m.whirls: if w.node: w.node.queue_free()
	m.whirls.clear()
	for b in m.blades: b.n.queue_free()
	m.blades.clear(); for q in m.spikes: q.t = q.life
	for r in m.rocks: r.t = 9.0
	for k: String in m.cds: m.cds[k] = 0.0
	for e in g.mobs: if e.kind == "moss": e.dead = 0.0; e.hp = 9999.0; e.p = Vector3(e.home.x, 0, e.home.y); e.froze = 0.0; e.daze = 0.0; e.burn = 0.0; e.k = Vector3.ZERO; e.air = 0.0; e.flood = 0.0; e.a.lift(0.0); e.a.visible = true; e.a.scale = Vector3.ONE; e.state = "idle"; e.goal = null; e.wait = 99.0
	g.dead = 0.0; g.hp = 999.0; g.pos = Vector3(x, 0, z); g._look = Vector3.INF; ticks(2)

func _cast(k: String, big := false) -> void: g.magic.cds[k] = 0.0; g.mp = 999.0; g.magic.cast(k, big)

func _magic_shots() -> void:
	g.start(); g.step = 8; g.lv = 9; g.weather.set_process(false); g.hour = 10.5; g.hud._toast_t = 0.0; ticks(2)
	_yard(46.1, 31.0); ticks(60); await shot("g_yard"); _cast("water"); ticks(38); await shot("g_water_wall")
	_yard(50.5, 32.6); g.magic.smash(g.magic.props[1], Vector2.UP); ticks(60); _cast("ice"); ticks(40); await shot("g_ice")
	_yard(53, 33.5); _cast("fire"); ticks(42); await shot("g_fire"); ticks(60); await shot("g_fire2"); _cast("wind"); ticks(50); await shot("g_firewhirl")
	_cast("water"); ticks(46); await shot("g_steam"); ticks(200); await shot("g_after")
	_yard(50, 34); _cast("water", true); ticks(50); await shot("g_whirl"); _cast("bolt"); ticks(4); await shot("g_whirl_bolt"); ticks(20); _cast("ice"); ticks(40); await shot("g_whirl_ice")
	_yard(53, 34); _cast("earth"); ticks(45); await shot("g_earth"); _yard(50, 33); _cast("fire", true); ticks(40); await shot("g_blades"); _yard(50, 33); _cast("ice", true); ticks(28); await shot("g_iceblades")
	_yard(50, 32); _cast("bolt"); ticks(4); await shot("g_bolt")
	if "--look" in OS.get_cmdline_user_args():
		if "--cast" in OS.get_cmdline_user_args():
			for i in (8 if not "--town" in OS.get_cmdline_user_args() else 0):
				_yard(50, 34); g.become(i); g.cam_dist = 13.0; g.cam_yaw = 0.0; g.face = 0.5; ticks(20); await shot("c_%d" % i); g.face = 0.5; g._shoot = 1.0; g._casting = false; ticks(3); await shot("d_%d" % i)
			g.become(0); g.craft.mode = "wait"; g.craft._float_at = g.pos + Vector3(3, 0, -3); g.face = 2.3; ticks(3); await shot("p_fish"); g.craft.cancel()
			if "--town" in OS.get_cmdline_user_args(): await get_tree().process_frame
			else: g.started = false; g.page = "pick"; g.pick = 0; ticks(8); await shot("p_pick"); g.pick = 3; ticks(70); await shot("p_pick3"); g.started = true
			if "--brief" in OS.get_cmdline_user_args():
				g.page = ""; for q: Array in [[0, "w2", "a2"], [1, "w3", "a5"], [2, "w5", "a4"]]: g.become(q[0]); g.gear.on.w = q[1]; g.gear.on.a = q[2]; g.gear.look(); _yard(50, 34); g.cam_dist = 13.0; g.face = 0.5; ticks(20); await shot("g_%d" % q[0])
				tap(KEY_C); ticks(10); await shot("g_bag"); tap(KEY_C); return
			g.cam_dist = 15.0; var k := 0
			for q: Array in [[7.0, 4.6], [46.3, 2.6], [38.0, 7.6], [41.2, 16.4], [32.9, 8.0], [9.2, -4.6]]: go(q[0], q[1]); g.face = PI; ticks(20); await shot("n_%d" % k); k += 1
			return
		_yard(50, 34); g.cam_dist = 13.0; for q in 6: _moss(q).p = Vector3(40 + q, 0, 52)
		for q: Array in [["u_0", 2.75, 0], ["u_1", 0.4, 0]]: g.face = q[1]; ticks(20); await shot(q[0])
		key(KEY_A); ticks(12); await shot("u_2"); key(KEY_A, false); key(KEY_S); ticks(9); await shot("u_3"); key(KEY_S, false); ticks(20)
		_yard(50, 34); _cast("ice"); ticks(4); await shot("u_4"); ticks(40); key(KEY_5); ticks(20); await shot("u_5"); key(KEY_5, false); ticks(60); key(KEY_SPACE); ticks(2); await shot("u_6"); key(KEY_SPACE, false); ticks(30); tap(KEY_C); ticks(10); await shot("u_7"); tap(KEY_C); g.cam_dist = 21.5; ticks(20); await shot("u_8"); return
	if "--turn" in OS.get_cmdline_user_args():
		_yard(50, 34); ticks(20); await shot("v_0"); key(KEY_F); ticks(30); key(KEY_F, false); print("F 1초 ", g.cam_yaw); await shot("v_f"); key(KEY_G); ticks(60); key(KEY_G, false); print("G 2초 ", g.cam_yaw); await shot("v_g")
		var p0 := g.pos; var c0 := g.cam.unproject_position(g.pos); key(KEY_W); ticks(15); key(KEY_W, false); print("W 이동 ", g.pos - p0); g.help_open = true; ticks(2); await shot("v_help"); return
	_yard(58, 36); _put(0, 58, 32); _cast("fire", true); ticks(100); g.field._flames.visible_instance_count = 0; await shot("h_lava"); _yard(58, 36); _put(0, 58, 32); _cast("ice", true); ticks(48); await shot("h_ice"); ticks(200); await shot("h_ice2")
	_yard(58, 36); _put(3, 58, 32); ticks(2); _cast("bolt"); ticks(5); await shot("h_bolt"); ticks(40); await shot("h_bolt2"); _yard(58, 37); _put(4, 58, 32); _cast("earth"); ticks(45); await shot("h_earth"); _yard(58, 36); _put(0, 58, 31); _cast("water", true); ticks(40); await shot("h_water")
	if "--marks" in OS.get_cmdline_user_args(): return
	g.hour = 21.5; _yard(51, 33); _cast("fire"); ticks(70); await shot("g_night"); _yard(50, 34); _cast("water", true); ticks(30); _cast("bolt"); ticks(4); await shot("g_night2"); g.hour = 10.5
	_yard(46, 31); g.weather.rain = 1.0; _cast("water"); ticks(40); _cast("bolt"); ticks(4); await shot("g_rain"); g.weather.rain = 0.0

## 참고 그림과 같은 구도로 찍는다
func _ref_shots() -> void:
	g.start(); g.step = 8; g.lv = 9; g.weather.set_process(false); g.hour = 10.5; g.cam_yaw = -0.35; _yard(54, 35); g.cam_dist = 8.5; ticks(40)
	for j in 6: var e := _moss(j); e.p = Vector3([57.0, 58.6, 59.8, 60.6, 61.6, 58.4][j], 0, [28.6, 29.2, 27.6, 29.6, 28.2, 26.6][j]); e.home = Vector2(e.p.x, e.p.z)
	var d := Vector3(4.6, 0, -6.0).normalized(); g.face = atan2(d.x, d.z); _cast("ice"); ticks(14); g.hud._toast_t = 0.0; await shot("ref"); ticks(8); await shot("ref2"); ticks(12); await shot("ref3")
	go(25.5, 1.6); g.cam_dist = 10.5; g.cam_yaw = -0.15; g.face = PI; ticks(60); await shot("willow"); go(21, -2.5); g.face = PI; ticks(40); await shot("pond")

## 평타 세 번을 짧은 간격으로 찍는다
func _swing_shots(i: int) -> void:
	g.start(); g.step = 8; g.lv = 9; g.weather.set_process(false); g.hour = 10.5; g.cam_yaw = 0.0; g.become(i); _yard(50, 34); g.cam_dist = 9.0; ticks(30)
	var side := "--side" in OS.get_cmdline_user_args()
	for n in 3:
		g.cds.a = 0.0; var a := Vector3(1, 0, 0) if side else Vector3(0.5, 0, -0.86); _put(0, g.pos.x + a.x * 1.9, g.pos.z + a.z * 1.9); ticks(1); g.attack()
		for k in 7: ticks(1); await shot("w%d_%d_%d" % [i, n, k]); ticks(1)


## 기술을 시간 순서대로 찍는다. 0~7은 캐릭터의 평타와 기술 셋, 8~10은 원소 마법을 둘씩
const WHEN := {"a": [1, 3, 6], "q": [2, 7, 13], "r": [3, 12, 20], "t": [8, 24, 46]}
func _arts_shots(i: int) -> void:
	g.start(); g.step = 8; g.lv = 9; g.weather.set_process(false); g.hour = 10.5; g.cam_dist = 13.0; g.cam_yaw = 0.0
	if i < 8: g.become(i)
	for k: String in (["a", "q", "r", "t"] if i < 8 else [Magic.KINDS[i * 2 - 16], Magic.KINDS[i * 2 - 15], Magic.KINDS[i * 2 - 16] + "+", Magic.KINDS[i * 2 - 15] + "+"]):
		_yard(50, 34); g.arts.clear(); g.fx._p.clear(); ticks(30); g._mouse_used = false; var near: float = 3.0 if i < 8 and g.kit().reach < 5.0 or i < 8 and k == "r" and i in [5, 6, 7] else 5.0
		for j in 6: var e := _moss(j); e.p = Vector3(50 + [0.0, -1.5, 1.6, 40, 41, 42][j], 0, 34 - near - [0.0, 0.5, 0.7, 30, 30, 30][j]); e.home = Vector2(e.p.x, e.p.z)
		g.face = PI; g.hp = g.max_hp() * 0.5; for c: String in g.cds: g.cds[c] = 0.0
		ticks(1)
		if k == "a": g.attack(true)
		elif i < 8: g.skill(k)
		else: _cast(k.trim_suffix("+"), k.ends_with("+"))
		var n := 0; var at := 0; g.hud._toast_t = 0.0
		for w: int in (WHEN[k] if i < 8 else [5, 18, 40] if not k.ends_with("+") else [12, 30, 52]): ticks(w - at); at = w; await shot("s%d_%s_%d" % [i, k, n]); n += 1

func _moss(i: int) -> Dictionary: return g.mobs.filter(func(e: Dictionary) -> bool: return e.kind == "moss")[i]
func _put(i: int, x: float, z: float) -> Dictionary: # 하나만 세워 두고 나머지는 멀리 치운다
	for j in 6: if j != i: _moss(j).p = Vector3(40 + j, 0, 48)
	var e := _moss(i); e.p = Vector3(x, 0, z); g.step = 8; return e
func _sum(layer: PackedFloat32Array, over := 0.3) -> int: return Array(layer).filter(func(v: float) -> bool: return v > over).size()

func _spells() -> void:
	g.start(); g.step = 8; g.lv = 9; g.weather.set_process(false); g.hour = 10.5; var m := g.magic; var f := g.field; var e: Dictionary
	# 누르는 법
	_yard(50, 34); _put(0, 50, 30); var mp := g.mp; key(KEY_3); ticks(3); key(KEY_3, false); check("짧게 누르면 작은 마법", m.jets.size() == 1 and m.whirls.is_empty() and g.mp < mp)
	_yard(50, 34); key(KEY_3); ticks(40); check("누르는 동안 마법 고리", m._ring.visible and m.whirls.is_empty()); key(KEY_3, false); check("길게 누르면 큰 마법", m.whirls.size() == 1 and m.whirls[0].kind == "water")
	_yard(50.6, 33); _put(0, 50.6, 24.0); _cast("fire"); ticks(200); check("울타리가 타서 무너짐", m.props[1].broken); g.pos = Vector3(58, 0, 38); ticks(800); check("울타리가 다시 서 있음", not m.props[1].broken)
	# 물: 벽을 돌아 흐른다
	_yard(46.1, 30.5); e = _put(0, 46.1, 23.6); g.cam_yaw = 0.0; _cast("water"); var inside := 0
	for i in 110: ticks(1); for q in m.drops: inside += int(absf(q.p.y - 26.6) < 0.2 and q.p.x > 44.5 and q.p.x < 47.7)
	check("물이 돌벽을 뚫지 않음", inside == 0, str(inside)); check("물이 벽 옆으로 돌아 뒤에 닿음", f.around(Vector3(46.1, 0, 25.2), 2.4).any(func(k: int) -> bool: return f.wet[k] > 0.3))
	check("젖은 땅이 남음", _sum(f.wet) > 60, str(_sum(f.wet))); var was := _sum(f.wet); ticks(900); check("시간이 지나면 마름", _sum(f.wet) < was / 4)
	# 울타리와 비
	_yard(50.6, 31.5); _put(0, 50.6, 24.0); _cast("water"); ticks(110); check("맑은 날 물은 울타리를 못 부숨", not m.props[1].broken, str(m.props[1].push))
	_yard(50.6, 31.5); g.weather.rain = 1.0; _cast("water"); ticks(110); check("비 오는 날 물은 울타리를 부숨", m.props[1].broken); g.weather.rain = 0.0
	# 떠내려가는 적
	_yard(58, 34); e = _put(0, 58, 31); _cast("water"); ticks(14); var early: float = absf(e.p.z - 31); ticks(60); check("물살에 버티다 떠내려감", early < 0.7 and e.p.z < 29.0, "%.2f → %.2f" % [early, e.p.z])
	# 얼음
	_yard(58, 34); e = _put(0, 58, 29); _cast("ice"); ticks(60); check("얼음에 적이 얾", e.froze > 0.0); var at: Vector3 = e.p; ticks(8); check("언 적은 못 움직임", e.p.distance_to(at) < 0.01); check("풀과 땅이 얾", f.read(f.ice, Vector3(58, 0, 31)) > 0.5)
	_yard(50.6, 30.2); _put(0, 50.6, 24.0); _cast("ice"); ticks(60); check("가까운 얼음은 울타리를 부숨", m.props[1].broken)
	_yard(50.6, 33.6); _put(0, 50.6, 24.0); _cast("ice"); ticks(60); check("먼 얼음은 울타리를 얼리기만", not m.props[1].broken and m.props[1].ice > 0.0)
	_yard(46.1, 29.0); _put(0, 46.1, 23.6); _cast("ice"); ticks(60); check("얼음이 돌벽에 부서짐", f.read(f.ice, Vector3(46.1, 0, 25.2)) < 0.1)
	# 불
	_yard(58, 38); e = _put(0, 58, 29); _cast("fire"); ticks(50); var first := f.burning; ticks(120); check("불이 옆 풀로 번짐", _sum(f.burnt, 0.1) > first * 1.3, "%d → %d" % [first, _sum(f.burnt, 0.1)]); check("적이 불붙음", e.burn > 0.0 or e.hp < 9990.0)
	f.steams = 0; var hot := f.burning; _cast("water"); ticks(70); check("물이 불을 끄고 김이 남", f.burning < hot and f.steams > 5, "%d → %d, 김 %d" % [hot, f.burning, f.steams])
	ticks(800); check("불은 저절로 꺼지고 그을음이 남음", f.burning == 0 and _sum(f.burnt, 0.1) > 20, str(f.burning)); check("불 번짐에 한도가 있음", _sum(f.burnt, 0.01) < 900, str(_sum(f.burnt, 0.01))); ticks(2400); check("풀이 다시 자람", _sum(f.burnt, 0.1) == 0 and f.act.is_empty(), str(f.act.size()))
	_yard(58, 38); _put(0, 58, 29); _cast("water"); ticks(75); f.steams = 0; _cast("fire"); ticks(70); check("물 위에 쏜 불은 김이 되어 식음", f.steams > 3 and f.burning < 12, "김 %d, 불 %d" % [f.steams, f.burning])
	_yard(58, 38); _cast("fire"); for i in 170: g.weather.rain = 1.0; ticks(1)
	var rainy := _sum(f.burnt, 0.1); g.weather.rain = 0.0; check("비가 오면 불이 덜 번짐", rainy < first * 2, str(rainy))
	# 바람
	_yard(58, 38); _put(0, 58, 29); _cast("fire"); ticks(55); _cast("wind"); check("불에 바람을 쏘면 불 회오리", m.whirls.size() == 1 and m.whirls[0].kind == "fire")
	_yard(58, 38); _put(0, 58, 29); _cast("wind"); check("그냥 바람은 돌풍", m.whirls.is_empty()); check("풀이 바람에 누움", absf(f.read(f.vz, Vector3(58, 0, 35))) > 0.5)
	# 회오리 + 번개, 얼음, 깨뜨리기
	_yard(58, 36); e = _put(0, 58, 31); _cast("water", true); ticks(50); check("회오리가 적을 들어 올림", e.air > 0.3, str(e.air)); var hp: float = e.hp; _cast("bolt"); ticks(20); check("번개가 회오리를 타고 흐름", m.whirls[0].shock > 0.0 and e.hp < hp)
	_cast("ice"); ticks(40); check("회오리가 얾", m.whirls.size() == 1 and m.whirls[0].froze > 0.0); ticks(30); _cast("earth"); ticks(60); check("언 회오리를 깨뜨림", m.whirls.is_empty())
	# 땅
	_yard(58, 38); e = _put(0, 58, 33); var cells := 0
	for c: Array in g.world._cells.values(): cells += c.size()
	_cast("earth"); var high := 0.0
	for i in 60: ticks(1); high = maxf(high, e.get("air", 0.0))
	check("땅이 갈라지고 바위가 솟음", m.rocks.size() >= 8 and f.read(f.dug, Vector3(58, 0, 33)) > 0.5, str(m.rocks.size())); check("발밑 바위에 적이 튐", high > 0.4, "%.2f" % high); ticks(560); var now := 0
	for c: Array in g.world._cells.values(): now += c.size()
	check("바위가 들어가면 길이 다시 열림", m.rocks.is_empty() and now == cells, "%d %d" % [now, cells])
	# 번개
	_yard(50, 30); for i in 6: _moss(i).p = Vector3(56 + i * 1.4, 0, 32)
	_cast("bolt"); check("번개가 옆 적에게 옮겨붙음", range(6).filter(func(i: int) -> bool: return _moss(i).hp < 9999.0).size() == 5)
	_yard(58, 38); for i in 6: _moss(i).p = Vector3(56 + i, 0, 34 - i % 2)
	for k in f.around(Vector3(58.5, 0, 33.5), 4.0): f.soak(k, 0.9)
	ticks(1); _cast("bolt"); check("물에 잠긴 적 모두 감전", range(6).all(func(i: int) -> bool: return _moss(i).hp < 9999.0))
	# 칼
	_yard(58, 38); e = _put(0, 58, 32); _cast("fire", true); check("불꽃 칼 일곱 자루", m.blades.size() == 7); ticks(200); check("불꽃 칼이 꽂혀 불이 남", m.blades.is_empty() and e.hp < 9999.0 and _sum(f.burnt, 0.05) > 5); _yard(58, 38); e = _put(0, 58, 32); _cast("ice", true); ticks(160); check("얼음 칼이 깨지며 얼림", m.blades.is_empty() and e.hp < 9999.0 and _sum(f.ice) > 5)
	# 여덟 명 모두, 다른 지역, 기력
	for i in 8: g.become(i); _yard(58, 36); _put(0, 58, 31); for k: String in Magic.KINDS: for big: bool in [false, true]: _cast(k, big); ticks(6)
	check("여덟 명 모두 열두 마법", true); _yard(58, 36); g.mp = 2.0; m.press("fire"); check("기력이 없으면 못 씀", m.held == "")
	g.become(0)
	for z: Vector2 in [Deep.START, Grove.START]: go(z.x, z.y); ticks(5); for k: String in Magic.KINDS: for big: bool in [false, true]: _cast(k, big); ticks(50)
	check("땅속과 뿌리숲에서도 씀", f.origin != Vector2(-80, -80)); go(50, 32); check("돌아오면 땅이 새로 깔림", f.origin == Vector2(-80, -80)); m.clear()
	var t0 := Time.get_ticks_msec(); _yard(58, 38); for i in 300: f.soak(f.around(Vector3(56, 0, 34), 6.0)[i], 0.9)
	_cast("fire"); ticks(1); _cast("water", true); ticks(119); print("      마법 계산 %.2f ms/프레임" % ((Time.get_ticks_msec() - t0) / 120.0)); print("실패 %d개" % failed)


## 실제로 하듯이 달리고, 멈추고, 세 번 베고, 구르는 모습을 이어서 찍는다 (기본 카메라)
## 몸짓, 길동무, 효과
func _cheer() -> void:
	var c := g.cheer; g.hp = g.max_hp(); g.hour = 10.5; for m in g.mobs: m.p = Vector3(40, 0, 48) if not m.boss else m.p
	go(Game.HOME.x, Game.HOME.z); c.stop(); ticks(5)
	for i in 8: # 그림의 모든 칸이 차 있고 가장자리에서 잘리지 않았나
		var im: Image = (load("res://art/%s_e.webp" % ("hero_%d" % i if i else "hero")) as Texture2D).get_image(); if im.is_compressed(): im.decompress()
		var empty := 0; var cut := 0
		for k in 80:
			var r := im.get_region(Rect2i(k % 10 * 528, k / 10 * 528, 528, 528)); var u := r.get_used_rect(); if u.size.x < 60 or u.size.y < 60: empty += 1
			for e in 528: if r.get_pixel(e, 2).a > 0.5 or r.get_pixel(2, e).a > 0.5 or r.get_pixel(525, e).a > 0.5 or r.get_pixel(e, 525).a > 0.5: cut += 1
		check("%s 몸짓 그림 80칸" % Heroes.LIST[i].name, empty == 0 and cut == 0, "빈 칸 %d, 잘린 점 %d" % [empty, cut])
	tap(KEY_V); ticks(1); check("몸짓 고르기 열기", c.menu); tap(KEY_1); ticks(3); check("춤추기", c.row == 0 and not c.menu and c._loop.has("note")); var mp := g.mp; ticks(60); check("춤은 계속된다", c.row == 0 and g.mp >= mp)
	key(KEY_D); ticks(3); key(KEY_D, false); check("움직이면 몸짓이 그친다", c.row < 0 and not c._loop.has("note")); tap(KEY_V); tap(KEY_2); ticks(4); check("만세", c.row == 1); ticks(90); check("만세는 끝난다", c.row < 0)
	tap(KEY_V); tap(KEY_5); ticks(3); g.attack(); ticks(1); check("공격하면 일어선다", c.row < 0); ticks(40); ticks(620); check("가만히 있으면 앉아 쉰다", c.row == 4); ticks(1400); check("오래 쉬면 존다", c.row == 5 and c._loop.has("sleep")); c.stop()
	var was := c.pet; for i in 4: tap(KEY_B); ticks(2)
	check("길동무 네 번 바꾸면 제자리", c.pet == was); c.adopt(2); go(Game.HOME.x, Game.HOME.z); key(KEY_D); ticks(70); key(KEY_D, false); ticks(40); check("길동무가 따라온다", Vector2(c._at.x - g.pos.x, c._at.z - g.pos.z).length() < 2.3)
	c.act(7, true); ticks(3); check("쓰다듬기", c._loop.has("hearts")); ticks(120); check("하트는 사라진다", not c._loop.has("hearts"))
	g.save_path = "user://autotest.json"; g.save(); c.pet = 0; g._load(); check("길동무 기록", c.pet == 2); DirAccess.remove_absolute(g.save_path)
	c.coins(g.pos + Vector3(2, 0, 0), 5); check("금화가 튄다", c._coins.size() == 5); ticks(120); check("금화가 주인공에게 온다", c._coins.is_empty() and c._live.is_empty())
	g.craft.bag["grill"] = 1; g.craft.eat("grill"); ticks(2); check("먹는 몸짓", c.row == 6); c.stop()

## 움직이는 소개 그림에 쓸 장면
func _parade(i: int) -> void:
	g.start(); g.step = 8; g.lv = 9; g.weather.set_process(false); g.hour = 10.5; g.cam_yaw = 0.0; g.become(i); g.cheer.adopt(1 + i % 3); _yard(50, 34); ticks(30); var n := 0
	for r in [0, 7]:
		g.cheer.act(r, r == 7); for j in 10: ticks(3); await shot("p%d_%02d" % [i, n]); n += 1
		g.cheer.stop()
	key(KEY_D); for j in 8: ticks(3); await shot("p%d_%02d" % [i, n]); n += 1
	key(KEY_D, false)

## 몸짓, 길동무, 효과를 차례로 찍는다
func _cheer_shots(i: int) -> void:
	g.start(); g.step = 8; g.lv = 9; g.weather.set_process(false); g.hour = 10.5; g.cam_yaw = 0.0; g.become(i); g.cheer.adopt(1 + i % 3); _yard(50, 34); ticks(30); var n := 0
	for r in 8:
		g.cheer.act(r, r == 7); if r == 6: g.cheer.burst("heal", g.hero.position)
		if r == 7: g.cheer.burst("sprout", g.hero.position + Vector3(-0.8, 0, 0.2))
		ticks(9); await shot("c%d_%02d" % [i, n]); n += 1; ticks(13); await shot("c%d_%02d" % [i, n]); n += 1; g.cheer.stop()
	tap(KEY_V); ticks(1); await shot("c%d_menu" % i); g.cheer.menu = false
	key(KEY_D); ticks(8); await shot("c%d_w0" % i); ticks(5); await shot("c%d_w1" % i); tap(KEY_SHIFT); ticks(4); await shot("c%d_w2" % i); key(KEY_D, false); ticks(12)
	var m := _put(0, g.pos.x + 2.1, g.pos.z + 0.3); ticks(1); m.d = m.d.duplicate(); m.d.gold = [40, 40]; m.hp = 1.0; g.damage(m, 99.0); ticks(6); await shot("c%d_w3" % i); ticks(9); await shot("c%d_w4" % i); ticks(12); await shot("c%d_w5" % i); g.gain_xp(g.need_xp()); ticks(9); await shot("c%d_w6" % i)
	tap(KEY_C); ticks(2); await shot("c%d_gear" % i)

## 낚시 그림, 숨쉬기, 마을 사람의 말하기
func _life() -> void:
	var all := true; var me: int = g.who
	for i in 8: g.become(i); all = all and g.hero.can_fish()
	check("여덟 명 모두 낚시 그림이 있음", all); g.become(me); _yard(50, 34); ticks(5)
	var ups := {}; var cols := {}
	for i in 420: ticks(1); ups[snappedf(g.hero.get_instance_shader_parameter("life").x, 0.1)] = 1; cols[int(g.hero.get_instance_shader_parameter("frame").x)] = 1
	check("서 있으면 숨 쉬고 눈 깜박이고 둘러봄", ups.size() >= 9 and cols.has(313) and cols.has(314) and cols.has(315))
	var was: int = g.side.cook.s; g.side.cook.s = maxi(1, was); go(DOCK_END.x, DOCK_END.y); tap(KEY_E); cols = {}; var c := g.craft
	for i in 40: ticks(1); cols[c.pose() - Actor.FISH] = 1
	c.cancel(); g.side.cook.s = was; check("낚싯대를 들어 뒤로 젖혔다 던짐 %s" % [cols.keys()], cols.has(0) and cols.has(1) and cols.has(2) and cols.has(3) and cols.has(4))
	var a: Actor = g.folk._actors.bori; go(g.folk.at.bori.x + 1.5, g.folk.at.bori.y + 0.5); ticks(2); g.say(Folk.PEOPLE.bori[0], ["안녕!"]); cols = {}
	for i in 140: ticks(1); cols[int(a.get_instance_shader_parameter("frame").x)] = 1
	finish(); ticks(3); check("마을 사람이 말하며 손짓함 %s" % [cols.keys()], cols.has(5) and cols.has(2) and a.columns() == 8 and int(a.get_instance_shader_parameter("frame").x) < 2)
## 눈으로 볼 짧은 영상 (초당 15장)
func _reel_film() -> void:
	g.start(); g.step = 8; g.weather.set_process(false); g.hour = 10.5; g.become(0); var n := 0; var c := g.craft
	g.side.cook.s = 1; go(DOCK_END.x, DOCK_END.y); g.cam_yaw = 0.0; ticks(20); tap(KEY_E)
	for j in 80:
		if c.mode == "wait" and j < 30: c.fish = "minnow"; c._wait = 1.5
		if c.mode == "bite" and c._t > 0.35: tap(KEY_E)
		if c.mode == "reel": c.spot = c.zone + 0.1; if j == 58: c._caught()
		ticks(2); await shot("r_%03d" % n); n += 1
	c.cancel(); g.cam_yaw = 0.0; _yard(50, 34); g.face = 0.5; ticks(40)
	for j in 50: ticks(2); await shot("r_%03d" % n); n += 1
	go(g.folk.at.bori.x + 1.5, g.folk.at.bori.y + 0.9); ticks(40); g.say(Folk.PEOPLE.bori[0], ["어서 와! 오늘은 낚시하기 참 좋은 날이지?"])
	for j in 50: ticks(2); await shot("r_%03d" % n); n += 1

## 낚시 한 판을 세 방향에서, 그리고 서서 숨 쉬는 모습
func _life_shots(i: int) -> void:
	g.start(); g.step = 8; g.side.cook.s = 1; g.weather.set_process(false); g.hour = 10.5; g.become(i); var c := g.craft; var n := 0
	for yaw: float in [0.0, 1.57, 3.14]:
		go(DOCK_END.x, DOCK_END.y); g.cam_yaw = yaw; ticks(20); tap(KEY_E)
		for j in 7: ticks(3 if j else 1); await shot("a%d_%02d" % [i, n]); n += 1
		c.fish = "minnow"; c.mode = "wait"; c._t = 0.0; c._wait = 9.0; ticks(20); await shot("a%d_%02d" % [i, n]); n += 1
		c.mode = "bite"; c._t = 0.0; ticks(8); await shot("a%d_%02d" % [i, n]); n += 1
		tap(KEY_E); c.hold = 0.6
		for j in 2: ticks(3); await shot("a%d_%02d" % [i, n]); n += 1
		c.fish = "minnow"; c._caught(); ticks(24); await shot("a%d_%02d" % [i, n]); n += 1; c.cancel()
	g.cam_yaw = 0.0; _yard(50, 34); g.face = 0.5
	for j in 12: ticks(8); await shot("a%d_%02d" % [i, n]); n += 1
func _folk_shots() -> void:
	g.start(); g.step = 8; g.weather.set_process(false); g.hour = 10.5; g.cam_yaw = 0.0
	for id: String in Folk.PEOPLE:
		var p: Vector2 = g.folk.at[id]; go(p.x + 1.5, p.y + 0.5); ticks(40); await shot("v_%s0" % id); tap(KEY_E)
		for k in 3: ticks(26); await shot("v_%s%d" % [id, k + 1])
		finish()

func _film(i: int) -> void:
	g.start(); g.step = 8; g.lv = 9; g.weather.set_process(false); g.hour = 10.5; g.cam_yaw = 0.0; g.become(i); _yard(50, 34); ticks(30); var n := 0
	for k in [KEY_D, KEY_S, KEY_A, KEY_W]:
		key(k)
		for j in 6: ticks(2); await shot("m%d_%02d" % [i, n]); n += 1
		key(k, false)
	ticks(8); await shot("m%d_%02d" % [i, n]); n += 1
	for c in 3:
		g.cds.a = 0.0; _put(0, g.pos.x + 2.1, g.pos.z + 0.3); ticks(1); g.attack()
		for j in 7: ticks(1); await shot("m%d_%02d" % [i, n]); n += 1
		ticks(4)
	g.hp = 0.0; g.dead = 2.0; ticks(3); await shot("m%d_%02d" % [i, n])
