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

func check(name: String, ok: bool) -> void:
	print(("통과  " if ok else "실패  ") + name)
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

func hunt(kind: String, want: int) -> void:
	key(KEY_SPACE)
	for i in 400:
		if g.step != want: break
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
		await shot("title"); g.start(); ticks(50); await shot("first"); get_tree().quit(); return
	if only == "views":
		g.start(); go(12.5, -8.4); g.face = 1.2; await shot("pond"); go(7, 3.6); await shot("elder"); g.hour = 21.5; go(1.5, 1); await shot("night"); g.hour = 18.2; go(-3, -14); await shot("dusk"); get_tree().quit(); return
	tap(KEY_ENTER); check("시작", g.started)
	var x := g.pos.x; key(KEY_D); ticks(30); key(KEY_D, false); check("오른쪽으로 이동", g.pos.x > x + 3.0)
	x = g.pos.x; key(KEY_A); ticks(3); tap(KEY_SHIFT); ticks(10); key(KEY_A, false); check("구르기", g.pos.x < x - 3.5)
	go(7, 3.6); tap(KEY_E); check("대화 시작", g.talk_lines.size() == 3); await shot("t_talk")
	for i in 3: tap(KEY_E)
	check("첫 목표 완료", g.step == 1)
	for s: Vector2 in World.STONES: go(s.x, s.y + 2.0); tap(KEY_E); tap(KEY_E); tap(KEY_E); ticks(5)
	check("표식석 두 개", g.step == 2); go(-3, 31); tap(KEY_R); check("불화살 기력 소모", g.mp < g.max_mp() - 10); ticks(6); await shot("t_fire"); ticks(80); g.mp = g.max_mp(); tap(KEY_T); ticks(22); await shot("t_rain")
	hunt("mushroom", 2); check("버섯돌이 처치", g.step == 3); check("경험치 획득", g.lv > 1 or g.xp > 0)
	go(7, 3.6); var gold := g.gold; for i in 3: tap(KEY_E)
	check("보상과 다음 목표", g.step == 4 and g.gold == gold + 60); hunt("boar", 4); check("멧돼지 처치와 첫 장 완료", g.step == 5); go(4, -37); ticks(20); await shot("t_boar")
	g.hp = 1.0; g._dash = 0.0; g.hurt(50); check("쓰러짐", g.dead > 0.0); ticks(100); check("부활", g.dead == 0.0 and g.hp == g.max_hp() and Vector2(g.pos.x, g.pos.z).length() < 4.0)
	go(13, -8.6); check("나루터 위에 섬", absf(g.hero.position.y - 0.27) < 0.03); go(21, -11); check("물에 들어가지 않음", Vector2(g.pos.x - 21, g.pos.z + 11).length() > 8.0)
	tap(KEY_F1); check("안내 열기", g.help_open); await shot("t_help"); tap(KEY_F1); check("안내 닫기", not g.help_open)
	print("실패 %d개" % failed); get_tree().quit(1 if failed else 0)
