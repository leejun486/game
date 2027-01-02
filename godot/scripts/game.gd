class_name Game
extends Node3D
## 솔바람 언덕: 조작, 전투, 이야기, 시점, 낮과 밤

var save_path := "user://save2.json" # 자동 검사는 다른 파일을 쓴다
const KINDS := {
	"mushroom": {"hp": 46, "dmg": 8, "speed": 2.3, "xp": 18, "gold": [4, 11], "r": 0.42, "h": 1.15, "cell": Vector2i(48, 48), "px": 0.033},
	"boar": {"hp": 105, "dmg": 15, "speed": 3.3, "xp": 38, "gold": [10, 22], "r": 0.6, "h": 1.5, "cell": Vector2i(72, 64), "px": 0.036},
	"slime": {"hp": 88, "dmg": 14, "speed": 2.2, "xp": 34, "gold": [8, 18], "r": 0.45, "h": 1.15, "cell": Vector2i(240, 240), "px": 0.0074, "wild": true},
	"moss": {"hp": 190, "dmg": 6, "speed": 1.7, "xp": 4, "gold": [0, 2], "r": 0.45, "h": 1.15, "cell": Vector2i(240, 240), "px": 0.0078, "tame": true},
	"frog": {"hp": 76, "dmg": 15, "speed": 1.9, "xp": 38, "gold": [10, 20], "r": 0.42, "h": 1.1, "cell": Vector2i(48, 48), "px": 0.034, "wild": true},
	"bat": {"hp": 54, "dmg": 12, "speed": 4.2, "xp": 30, "gold": [7, 15], "r": 0.36, "h": 1.7, "cell": Vector2i(64, 48), "px": 0.034, "wild": true},
	"golem": {"hp": 330, "dmg": 27, "speed": 1.5, "xp": 95, "gold": [30, 48], "r": 0.75, "h": 2.5, "cell": Vector2i(80, 80), "px": 0.037, "wild": true},
	"burr": {"hp": 125, "dmg": 19, "speed": 2.7, "xp": 52, "gold": [14, 24], "r": 0.42, "h": 1.15, "cell": Vector2i(48, 48), "px": 0.033, "wild": true},
	"spore": {"hp": 145, "dmg": 17, "speed": 2.0, "xp": 55, "gold": [15, 26], "r": 0.45, "h": 1.45, "cell": Vector2i(48, 48), "px": 0.034, "wild": true},
	"wisp": {"hp": 105, "dmg": 17, "speed": 2.6, "xp": 56, "gold": [15, 26], "r": 0.38, "h": 1.7, "cell": Vector2i(48, 48), "px": 0.032, "wild": true},
	"stump": {"hp": 480, "dmg": 30, "speed": 1.3, "xp": 135, "gold": [42, 64], "r": 0.7, "h": 2.3, "cell": Vector2i(64, 64), "px": 0.037, "wild": true},
	"treant": {"hp": 7600, "dmg": 46, "speed": 1.5, "xp": 650, "gold": [340, 400], "r": 1.3, "h": 4.3, "cell": Vector2i(112, 112), "px": 0.044},
	"turtle": {"hp": 3800, "dmg": 28, "speed": 1.7, "xp": 420, "gold": [220, 260], "r": 1.35, "h": 2.9, "cell": Vector2i(112, 96), "px": 0.04},
	"ram": {"hp": 1500, "dmg": 26, "speed": 2.6, "xp": 260, "gold": [120, 150], "r": 1.15, "h": 2.9, "cell": Vector2i(112, 96), "px": 0.036},
}
const SPAWNS := {
	"mushroom": [Vector2(-3, 27), Vector2(5, 31), Vector2(-8, 36), Vector2(1, 40), Vector2(10, 38), Vector2(-14, 29), Vector2(-3, 47), Vector2(-24, 2), Vector2(24, 14)],
	"boar": [Vector2(3, -35), Vector2(12, -41), Vector2(-4, -45), Vector2(6, -52), Vector2(-12, -38)],
}
const QUEST := [
	{"t": "여관 주인 보리와 이야기하자", "d": "가운데 파란 지붕 집 앞에서 보리가 기다린다."},
	{"t": "마루에게 따뜻한 수프를 전하자", "d": "마을 서쪽 길 끝, 돌 광장에 언덕지기 마루가 있다."},
	{"t": "옛길의 표식석 문양 두 개를 읽자", "d": "서쪽 솔숲 옛길을 따라가면 이끼 낀 표식석이 있다.", "n": 2},
	{"t": "버섯돌이를 물리치자", "d": "남쪽 버섯 들판에서 버섯돌이들이 길을 막고 있다.", "n": 5, "kill": "mushroom"},
	{"t": "마루에게 돌아가 알리자", "d": "문양의 뜻을 마루에게 물어보자."},
	{"t": "돌등 멧돼지를 물리치자", "d": "북쪽 등성이의 멧돼지들이 바람길을 막고 있다.", "n": 3, "kill": "boar"},
	{"t": "등성이의 주인 바람뿔을 잠재우자", "d": "북쪽 끝 마당에 거대한 산양이 버티고 있다. 붉은 자리를 피하자.", "n": 1, "kill": "ram"},
	{"t": "마루에게 바람 소식을 전하자", "d": "바람뿔이 물러났다. 광장의 마루에게 돌아가자."},
	{"t": "마루에게 못의 소문을 듣자", "d": "광장의 마루가 줄어드는 물을 걱정하고 있다."},
	{"t": "동북쪽 골짜기의 돌문으로 들어가자", "d": "마을 서쪽 집 옆길을 따라 북쪽으로 가면 수도교가 보인다."},
	{"t": "수문 바퀴 세 개를 돌리자", "d": "바퀴를 돌리면 물에 잠긴 돌다리가 떠오른다.", "n": 3},
	{"t": "물길의 주인 돌거북을 잠재우자", "d": "가장 깊은 저수조에 돌거북이 웅크리고 있다. 붉은 자리를 피하자.", "n": 1, "kill": "turtle"},
	{"t": "마루에게 물 소식을 전하자", "d": "물길이 다시 흐른다. 광장의 마루에게 돌아가자."},
	{"t": "마루에게 붉은 숲 이야기를 듣자", "d": "철도 아닌데 서쪽 숲이 붉게 물들고 있다."},
	{"t": "속이 빈 거목으로 들어가자", "d": "서쪽 옛길, 뿌리 문양 표식석을 지나 더 가면 거목이 있다."},
	{"t": "꽃등 세 개에 빛 씨앗을 심자", "d": "가운데 꽃에서 받은 빛은 금방 꺼진다. 서둘러 나르자.", "n": 3},
	{"t": "뿌리의 주인 천년고목을 잠재우자", "d": "숲 가장 깊은 뜰에 천년고목이 서 있다. 붉은 자리를 피하자.", "n": 1, "kill": "treant"},
	{"t": "마루에게 뿌리 소식을 전하자", "d": "숲이 다시 숨을 쉰다. 광장의 마루에게 돌아가자."},
	{"t": "언덕을 자유롭게 둘러보자", "d": "셋째 장을 마쳤다. 마을 사람들의 부탁을 들어주자."},
]
const STONE_NAMES := ["바람 문양 표식석", "뿌리 문양 표식석"]
const START := Vector3(1.5, 0, -1.1)
const HOME := Vector3(45.2, 0, 3.6)
# 시각, 안개, 햇빛 색, 햇빛 세기, 주변광 색, 주변광 세기
const SKY := [
	[0.0, "#16264a", "#8ea6e0", 0.6, "#7088bc", 0.72], [5.0, "#26365c", "#8d9fe0", 0.5, "#6a80c0", 0.5], [6.6, "#d8ab8c", "#ffb070", 1.3, "#c5b8e0", 0.6],
	[9.0, "#9fc8ac", "#ffeac8", 1.75, "#bcdcff", 0.62], [15.0, "#a4caa4", "#ffe6bc", 1.75, "#bcdcff", 0.62], [18.0, "#dc9f74", "#ff9a55", 1.6, "#c9aee0", 0.62],
	[19.6, "#2b3560", "#98a6e0", 0.65, "#7488bc", 0.72], [24.0, "#16264a", "#8ea6e0", 0.6, "#7088bc", 0.72]]

static func _sides() -> Dictionary:
	var out := {}
	for id: String in Folk.SIDE: out[id] = {"s": 0, "got": []}
	out.board.k = 0; out.board.day = 0
	return out

static var pick_now := -1 # 새로 시작할 때 고른 캐릭터를 장면을 다시 여는 동안 넘겨준다
var who := 0; var page := "title"; var menu := 0; var pick := 0; var renew := false # page: title, pick
var lv := 1; var xp := 0; var gold := 0; var hp := 120.0; var mp := 60.0
var bow := 0; var potions := 2; var side := _sides(); var fresh := true
var step := 0; var count := 0; var read: Array = []; var hour := 10.5; var day := 1
var pos := START; var face := 2.75; var started := false; var dead := 0.0; var night := 0.0
var cds := {"a": 0.0, "q": 0.0, "r": 0.0, "t": 0.0, "dash": 0.0}
var cam_yaw := 0.0; var cam_pitch := 0.43; var cam_dist := 10.5
var talk_name := ""; var talk_lines: Array = []; var talk_ask := false; var help_open := false
var mobs: Array[Dictionary] = []
var autotest := false; var _chests: Array = []

var world: World; var hud: Hud; var fx: Fx; var vfx := Vfx.new(); var stop := 0.0; var sfx: Sfx; var hero: Actor; var folk: Folk; var favors: Favors; var boss: Boss; var turtle: Boss; var treant: Boss; var deep: Deep; var grove: Grove; var foes: Foes; var craft := Craft.new(); var cheer := Cheer.new(); var arts := Heroes.new(); var gear := Gear.new(self); var weather := Weather.new(); var music: Music; var cam: Camera3D; var sun: DirectionalLight3D; var env: Environment; var attr: CameraAttributesPractical; var grade: ShaderMaterial
var _look := Vector3.INF; var _speed := 0.0; var _shoot := 0.0; var _dash := 0.0; var _dir := Vector3.ZERO; var _hurt := 0.0; var _shake := 0.0; var _time := 0.0; var _walk := 0.0; var _save_t := 0.0; var _mote := 0.0; var _fire := 0.0; var _drag := false; var _mouse_used := false; var _talk_done := Callable()
var _shots: Array[Dictionary] = []; var _rains: Array[Dictionary] = []; var _falling: Array[Dictionary] = []; var _arrow: ArrayMesh; var _arrow_mat: StandardMaterial3D;

var _high := 0.0
var field := Field.new(); var magic := Magic.new() # 땅의 상태와 원소 마법

func max_hp() -> float: return roundf((105.0 + lv * 15) * kit().hp) + craft.buff("hp") + gear.stat("hp")
func max_mp() -> float: return roundf((54.0 + lv * 6) * kit().mp) + gear.stat("mp")
func kit() -> Dictionary: return Heroes.LIST[who]
func need_xp() -> int: return 40 + lv * 35
func power() -> float: return (11.0 + lv * 3) * (1.0 + bow * 0.15) * (1.0 + craft.buff("atk")) * kit().atk * (1.0 + gear.stat("atk")) * (1.3 if arts.boost > 0.0 else 1.0)
func crit() -> float: return kit().crit + gear.stat("crit")
func pace() -> float: return kit().spd * (1.0 + craft.buff("speed") + gear.stat("spd"))
func hero_y() -> float: return hero.position.y

## PLAY.bat이 고른 가벼운 그래픽. 그림자, 계단 현상 제거, 먼 풀을 줄인다
var light := false; var _quiet := 0.0; var _ok_path := ""; var _frames := 0
func _ease() -> void:
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED; get_viewport().scaling_3d_scale = 0.8; RenderingServer.directional_shadow_atlas_set_size(2048, true)
	env.ssao_enabled = false; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; attr.dof_blur_near_enabled = false; world.lush = 0.5
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW)

func _ready() -> void:
	autotest = "--autotest" in OS.get_cmdline_user_args()
	for a in OS.get_cmdline_user_args():
		if a == "--only=fresh": save_path = "user://fresh.json"
		if a == "--light": light = true
		if a == "--ok": _ok_path = OS.get_executable_path().get_base_dir().path_join("ok.txt")
	if "--blank" in OS.get_cmdline_user_args(): _blank(); return
	_mark("기록 읽기")
	if not autotest or save_path == "user://fresh.json": _load()
	if pick_now >= 0: who = pick_now
	_mark("무대"); _stage(); _mark("땅"); world = World.new()
	if light: _ease()
	deep = world.deep; deep.g = self; deep.chests = _chests; deep.plan(); grove = world.grove; grove.g = self; grove.chests = deep.chests; grove.plan(); add_child(world); world.build(); world.add_child(deep); deep.build(self); world.add_child(grove); grove.build(self); foes = Foes.new(self)
	_mark("소리"); fx = Fx.new(); add_child(fx); sfx = Sfx.new(); add_child(sfx)
	_mark("주인공"); hero = Actor.new(); add_child(hero); add_child(vfx); add_child(arts); arts.g = self; add_child(field); field.setup(self); add_child(magic); magic.setup(self); vfx.setup(self); become(who)
	_mark("마을"); favors = Favors.new(); folk = Folk.new(); add_child(folk); folk.setup(self); add_child(favors); favors.setup(self); add_child(craft); craft.setup(self); add_child(cheer); cheer.setup(self); add_child(weather); weather.setup(self); music = Music.new(); add_child(music)
	for kind: String in SPAWNS:
		for p: Vector2 in SPAWNS[kind]: _spawn(kind, p)
	for p: Vector2 in [Vector2(46, 24), Vector2(47.6, 23.4), Vector2(51, 24.6), Vector2(52.6, 23.6), Vector2(54.4, 24.8), Vector2(49.4, 22.6)]: _spawn("moss", p)
	for kind: String in Deep.SPAWNS:
		for p: Vector2 in Deep.SPAWNS[kind]: _spawn(kind, p)
	for kind: String in Grove.SPAWNS:
		for p: Vector2 in Grove.SPAWNS[kind]: _spawn(kind, p)
	_arrow = _make_arrow()
	_arrow_mat = StandardMaterial3D.new(); _arrow_mat.vertex_color_use_as_albedo = true;
	_mark("화면 글자"); var layer := CanvasLayer.new(); add_child(layer); var r := ColorRect.new(); r.mouse_filter = Control.MOUSE_FILTER_IGNORE; grade = ShaderMaterial.new(); grade.shader = load("res://shaders/grade.gdshader"); r.material = grade; layer.add_child(r); r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud = Hud.new(); hud.game = self; var l2 := CanvasLayer.new(); l2.layer = 2; add_child(l2); l2.add_child(hud)
	hero.position = Vector3(pos.x, world.floor_y(pos.x, pos.z), pos.z)
	if pick_now >= 0: pick_now = -1; hp = max_hp(); mp = max_mp(); start()
	if autotest: add_child(load("res://tests/autotest.gd").new())
	_mark("준비 끝")

## 켜지지 않는 PC에서 어디까지 갔는지 알 수 있게 남긴다
func _mark(s: String) -> void: if not autotest: print("[단계] ", s)
## 게임 내용 없이 빈 창만 띄워 본다(PLAY.bat의 점검용)
func _blank() -> void:
	set_process(false); set_process_unhandled_input(false); print("[단계] 빈 창")
	for i in 90: await get_tree().process_frame
	print("[단계] 빈 창 정상"); get_tree().quit()

func become(i: int) -> void:
	var was := max_hp(); var wm := max_mp(); who = i; pick = i; hero.setup("hero" if i == 0 else "hero_%d" % i, Vector2i.ONE * kit().cell, Heroes.px(i)); hero.learn("hero" if i == 0 else "hero_%d" % i); gear.look(); arts.clear(); magic.clear(); hp = maxf(1.0, hp * max_hp() / was); mp = mp * max_mp() / wm

func _stage() -> void:
	env = Environment.new(); env.background_mode = Environment.BG_COLOR; env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.tonemap_white = 5.0; env.tonemap_exposure = 1.0
	env.ssao_enabled = true; env.ssao_radius = 0.7; env.ssao_intensity = 2.2; env.ssao_light_affect = 0.15
	env.glow_enabled = true; env.glow_intensity = 0.45; env.glow_bloom = 0.03; env.glow_hdr_threshold = 1.1; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.fog_enabled = true; env.fog_mode = Environment.FOG_MODE_DEPTH; env.fog_depth_begin = 24.0; env.fog_depth_end = 105.0; env.fog_depth_curve = 1.0; env.fog_density = 0.85; env.fog_sky_affect = 0.0
	env.adjustment_enabled = true; env.adjustment_contrast = 1.14; env.adjustment_saturation = 1.0; env.adjustment_brightness = 1.0
	var w := WorldEnvironment.new(); w.environment = env; add_child(w)
	sun = DirectionalLight3D.new(); sun.shadow_enabled = true; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS; sun.directional_shadow_max_distance = 75.0; sun.shadow_bias = 0.04; sun.shadow_normal_bias = 1.2; sun.shadow_blur = 0.8; add_child(sun)
	cam = Camera3D.new(); cam.fov = 40.0; cam.near = 0.5; cam.far = 170.0; attr = CameraAttributesPractical.new(); attr.dof_blur_far_enabled = true; attr.dof_blur_near_enabled = true; attr.dof_blur_amount = 0.11; cam.attributes = attr; add_child(cam); cam.current = true

func _make_arrow() -> ArrayMesh:
	var k := MeshKit.new(); k.at(Vector3.ZERO, Vector3(0.05, 0.05, 0.85), "#b0744a"); k.at(Vector3(0, 0, 0.45), Vector3(0.1, 0.1, 0.16), "#eef2f6"); k.at(Vector3(0, 0, -0.36), Vector3(0.17, 0.03, 0.2), "#e8434a"); k.at(Vector3(0, 0, -0.36), Vector3(0.03, 0.17, 0.2), "#e8434a")
	return k.commit()

# ── 저장 ─────────────────────────────────────
func save() -> void:
	if autotest and save_path == "user://save2.json": return
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify({"hero": who, "lv": lv, "xp": xp, "gold": gold, "hp": hp, "mp": mp, "step": step, "count": count, "read": read, "hour": hour, "day": day, "bow": bow, "potions": potions, "side": side, "chests": deep.chests, "craft": craft.data(), "gear": gear.data(), "pet": cheer.pet, "weather": weather.data(), "x": pos.x, "z": pos.z}))

func _load() -> void:
	if not FileAccess.file_exists(save_path): return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if not d is Dictionary: return
	who = clampi(int(d.get("hero", 0)), 0, Heroes.LIST.size() - 1); pick = who; lv = int(d.get("lv", 1)); xp = int(d.get("xp", 0)); gold = int(d.get("gold", 0)); hp = maxf(1.0, d.get("hp", 120.0)); mp = d.get("mp", 60.0); step = clampi(int(d.get("step", 0)), 0, QUEST.size() - 1); count = int(d.get("count", 0)); hour = d.get("hour", 10.5); day = int(d.get("day", 1)); pos = Vector3(d.get("x", START.x), 0, d.get("z", START.z))
	for i: Variant in d.get("read", []): read.append(int(i))
	craft.restore(d.get("craft", {})); cheer.pet = clampi(int(d.get("pet", 1)), 0, 3); weather.g = self; weather.restore(d.get("weather", {})); fresh = false; bow = int(d.get("bow", 0)); potions = int(d.get("potions", 0))
	for id: String in side:
		var q: Dictionary = d.get("side", {}).get(id, {}); side[id] = {"s": int(q.get("s", 0)), "got": (q.get("got", []) as Array).map(func(v: Variant) -> int: return int(v))}
		if id == "board": side[id].k = clampi(int(q.get("k", 0)), 0, Favors.JOBS.size() - 1); side[id].day = int(q.get("day", 0))
	_chests = (d.get("chests", []) as Array).map(func(v: Variant) -> int: return int(v))
	if deep: deep.chests = _chests; grove.chests = _chests
	gear.restore(d.get("gear", {}))
	if hero: gear.look()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and started and dead <= 0.0: save()

# ── 입력 ─────────────────────────────────────
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and not e.pressed and e.physical_keycode >= KEY_3 and e.physical_keycode <= KEY_8 and magic.held == Magic.KINDS[e.physical_keycode - KEY_3]: magic.release(); return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT and started: # 오른쪽 클릭은 마지막에 쓴 원소
		if e.pressed: magic.press(magic.last)
		else: magic.release()
		return
	if e is InputEventKey and e.pressed and not e.echo:
		var k: Key = e.physical_keycode
		if k == KEY_F1: help_open = not help_open; return
		if k == KEY_F2: weather.cycle_season(); return
		if k == KEY_F3: weather.cycle_weather(); return
		if k == KEY_ESCAPE and help_open: help_open = false; return
		if k == KEY_F11: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN); return
		if not started:
			_page_key(k); return
		if cheer.menu and k >= KEY_1 and k <= KEY_9: cheer.choose(k - KEY_1); return
		if cheer.menu and (k == KEY_ESCAPE or k == KEY_X): cheer.menu = false; return
		match k:
			KEY_V: cheer.toggle()
			KEY_B: if not busy(): cheer.next_pet()
			KEY_E: interact()
			KEY_Q: skill("q")
			KEY_R: skill("r")
			KEY_T: skill("t")
			KEY_SHIFT: dash()
			KEY_1: drink()
			KEY_2: if not busy(): craft.eat(craft.quick())
			KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8: magic.press(Magic.KINDS[k - KEY_3])
			KEY_I, KEY_TAB: craft.toggle_bag()
			KEY_C: craft.toggle_gear()
			KEY_A, KEY_LEFT: craft.side(-1)
			KEY_D, KEY_RIGHT: craft.side(1)
			KEY_W, KEY_UP: craft.move(-1)
			KEY_S, KEY_DOWN: craft.move(1)
			KEY_X, KEY_ESCAPE:
				if talk_lines and talk_ask: talk_lines = []; _talk_done = Callable(); sfx.play("talk")
				elif craft.active(): craft.escape()
			KEY_SPACE, KEY_ENTER:
				if talk_lines: next_talk()
				elif craft.active(): craft.press()
	elif e is InputEventMouseButton:
		_mouse_used = true
		if e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
			if help_open: help_open = false
			elif not started: _page_click(hud.page_at(e.position))
			elif talk_lines: next_talk()
			elif craft.active(): craft.click(e.position)
			elif cheer.menu: cheer.click(e.position); _quiet = 0.25
		elif e.button_index == MOUSE_BUTTON_MIDDLE: _drag = e.pressed # 오른쪽 클릭은 마법이라 휠 버튼으로 돌린다
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP: cam_dist = maxf(7.0, cam_dist - 0.8)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN: cam_dist = minf(22.0, cam_dist + 0.8)
	elif e is InputEventMouseMotion:
		if not started and hud.page_at(e.position) >= 0: _hover(hud.page_at(e.position))
		if _drag and not e.button_mask & MOUSE_BUTTON_MASK_MIDDLE: _drag = false # 창 밖에서 뗐을 때
		if _drag and started: cam_yaw -= e.relative.x * 0.004; cam_pitch = clampf(cam_pitch + e.relative.y * 0.0025, 0.18, 0.95)

# ── 첫 화면과 캐릭터 고르기 ─────────────────────
func choices() -> Array: return ["시작하기"] if fresh else ["이어서 하기", "캐릭터 바꾸기", "새로 시작"]
func _hover(i: int) -> void:
	if page == "title": menu = i

func _page_key(k: Key) -> void:
	var ok := k in [KEY_ENTER, KEY_SPACE, KEY_KP_ENTER]
	if page == "title":
		var n := choices().size()
		if k in [KEY_W, KEY_UP]: menu = posmod(menu - 1, n); sfx.play("talk")
		elif k in [KEY_S, KEY_DOWN]: menu = posmod(menu + 1, n); sfx.play("talk")
		elif ok: _page_click(menu)
		return
	if ok: confirm(); return
	if k == KEY_ESCAPE: page = "title"; sfx.play("talk"); return
	var to := pick
	if k in [KEY_A, KEY_LEFT]: to = posmod(pick - 1, 8)
	elif k in [KEY_D, KEY_RIGHT]: to = posmod(pick + 1, 8)
	elif k in [KEY_W, KEY_UP, KEY_S, KEY_DOWN]: to = (pick + 4) % 8
	if to != pick: pick = to; sfx.play("talk")

func _page_click(i: int) -> void:
	if i < 0: return
	if page == "title":
		if not fresh and i == 0: start()
		else: page = "pick"; renew = not fresh and i == 2; pick = who; sfx.play("read")
	elif i < 8: pick = i; sfx.play("talk")
	elif i == 8: confirm()
	else: page = "title"; sfx.play("talk")

## 고른 캐릭터로 시작한다. 새로 시작하면 지난 기록은 save2_old.json으로 옮겨 둔다
func confirm() -> void:
	if renew:
		if DirAccess.rename_absolute(save_path, save_path.replace(".json", "_old.json")) != OK and FileAccess.file_exists(save_path): hud.toast("지난 기록을 옮기지 못했습니다"); return
		pick_now = pick; get_tree().reload_current_scene.call_deferred(); return
	var was_new := fresh; become(pick)
	if was_new: hp = max_hp(); mp = max_mp()
	start(); save()

func start() -> void:
	if started: return
	started = true; cam_yaw = 0.0; face = 2.75
	if fresh: fresh = false; pos = HOME; face = 0.4; _look = Vector3.INF; hero.position = pos # 첫 시작은 마을에서
	sfx.play("quest"); hud.toast(World.region(pos.x, pos.z))

func _axis(neg: Key, neg2: Key, plus: Key, plus2: Key) -> float:
	return float(Input.is_physical_key_pressed(plus) or Input.is_physical_key_pressed(plus2)) - float(Input.is_physical_key_pressed(neg) or Input.is_physical_key_pressed(neg2))

func move_input() -> Vector3:
	var v := Vector2(_axis(KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT), _axis(KEY_W, KEY_UP, KEY_S, KEY_DOWN)).limit_length(1.0)
	return Vector3(v.x, 0, v.y).rotated(Vector3.UP, cam_yaw)

func busy() -> bool: return not started or dead > 0.0 or not talk_lines.is_empty() or help_open or craft.active()

# ── 공격과 기술 ───────────────────────────────
func nearest(reach: float) -> Dictionary:
	var best := {}
	for e in mobs:
		if e.dead > 0.0 or e.hide: continue
		var d := Vector2(e.p.x - pos.x, e.p.z - pos.z).length()
		if d < reach and sees(pos, e.p): reach = d; best = e
	return best

func aim(auto := false) -> Dictionary:
	if not auto and _mouse_used:
		var m := get_viewport().get_mouse_position(); var hit: Variant = Plane(Vector3.UP, hero_y() + 0.8).intersects_ray(cam.project_ray_origin(m), cam.project_ray_normal(m))
		if hit != null:
			var v := Vector3(hit.x - pos.x, 0, hit.z - pos.z)
			if v.length() > 0.1: return {"dir": v.normalized(), "at": pos + v.normalized() * clampf(v.length(), 1.0, 17.0)}
	var t := nearest(17.0)
	if t: return {"dir": Vector3(t.p.x - pos.x, 0, t.p.z - pos.z).normalized(), "at": t.p}
	var f := Vector3(sin(face), 0, cos(face)); return {"dir": f, "at": pos + f * 8.0}

var _casting := false
const BEAT := [0.035, 0.04, 0.04, 0.035, 0.045, 0.055, 0.07, 0.07, 0.07] # 준비 셋, 휘두르기 둘, 마무리 셋, 숨 고르기
const WINDUP := 0.115 # 젖혔다가 나가는 순간까지
var _act_t := 9.0; var _act_n := 0; var _act_k := 1.0
## 공격 동작을 시작한다. n: 몇 번째 베기, skip: 준비 동작을 얼마나 건너뛰나
func swing(n: int, k := 1.0, skip := 0.0) -> void: _act_n = n; _act_t = skip; _act_k = k
func _act_col() -> int:
	var t := _act_t / _act_k
	for i in BEAT.size():
		t -= BEAT[i]
		if t < 0.0: return Actor.ACT + (24 if i == 8 else _act_n * 8 + i)
	return -1
func _pose(dir: Vector3, spell := false) -> void: face = atan2(dir.x, dir.z); _shoot = 1.0; _casting = spell; sfx.play(kit().sfx); swing((1 if who == 0 else 2) if spell else 2, 1.0, 0.08)

func attack(auto := false) -> void:
	if busy() or cds.a > 0.0: return
	cds.a = kit().cd; var a := aim(auto)
	if kit().reach < 5.0: # 가까이서 싸우는 캐릭터는 코앞의 적에게 한 걸음 다가선다
		var t := nearest(kit().reach + 2.2)
		if t:
			var to := Vector3(t.p.x - pos.x, 0, t.p.z - pos.z); var gap: float = to.length() - t.d.r - 0.9
			if gap > 0.0 and (auto or to.normalized().dot(a.dir) > 0.6): pos = world.collide(pos + to.normalized() * minf(0.7, gap), 0.33)
	_pose(a.dir); var n := arts.combo(); swing(0 if who == 0 else n, 0.72 if who == 4 else 1.0); arts.after(WINDUP * _act_k, func() -> void: arts.basic(who, a.dir))

func skill(k: String) -> void:
	if busy() or cds[k] > 0.0: return
	if mp < kit()[k].mp: hud.toast("기력이 부족합니다"); return
	mp -= kit()[k].mp; cds[k] = kit()[k].cd * (1.0 - gear.stat("cd")); var a := aim(); _pose(a.dir)
	arts.skill(who, k, a)

func dash() -> void:
	if busy() or cds.dash > 0.0: return
	cds.dash = 1.0; _dash = 0.3; var v := move_input(); _dir = v.normalized() if v.length() > 0.1 else Vector3(sin(face), 0, cos(face)); face = atan2(_dir.x, _dir.z)
	fx.burst(hero.position + Vector3.UP * 0.1, 12, "#d9c39a", {"up": 1.0}); cheer.burst("dust", hero.position); sfx.play("roll")

## 날아가는 것: v 빠르기, life 시간, pierce 꿰뚫기, home 쫓아가기, fire 터지기, r 굵기
func shoot(dir: Vector3, mul: float, node: MeshInstance3D = null, o := {}) -> Dictionary:
	var fire: bool = o.get("fire", false); var m := node
	if m == null: m = MeshInstance3D.new(); m.mesh = _arrow; m.material_override = _arrow_mat; m.scale = Vector3.ONE * 1.25
	add_child(m); m.position = hero.position + Vector3.UP * 1.3 + dir * 0.6; m.rotation.y = atan2(dir.x, dir.z)
	var s := {"m": m, "dir": dir, "life": o.get("life", 0.85), "mul": mul, "fire": fire, "v": o.get("v", 24.0), "pierce": o.get("pierce", false), "home": o.get("home", false), "r": o.get("r", 0.4), "hit": [], "pop": o.get("pop", 0), "c": "#fff0c0"}; _shots.append(s); return s

## 겨눈 자리에 쏟아지는 기술. kind는 arrow 화살, star 별, vine 덩굴
func rain(at: Vector3, r: float, mul: float, kind: String) -> void: _rains.append({"at": at, "t": 0.0, "tick": 0.0, "next": 0.15, "r": r, "mul": mul, "kind": kind})

func _spawn(kind: String, at: Vector2) -> void:
	var d: Dictionary = KINDS[kind]; var a := Actor.new().setup(d.get("art", kind), d.cell, d.px); add_child(a)
	mobs.append({"kind": kind, "d": d, "a": a, "home": at, "p": world.collide(Vector3(at.x, 0, at.y), d.r), "hp": float(d.hp), "face": randf() * TAU, "t": randf() * 9.0, "state": "idle", "wait": randf() * 3.0, "goal": null, "atk": 0.0, "hit": 0.0, "dead": 0.0, "burn": 0.0, "slow": 0.0, "k": Vector3.ZERO, "mv": 0.0, "boss": null, "once": false, "struck": false, "mark": null, "hide": false})

func damage(e: Dictionary, mul: float, touch := true) -> void:
	if e.dead > 0.0 or e.hide: return
	var lucky: bool = touch and randf() < crit(); var n := roundi(power() * mul * randf_range(0.88, 1.12) * (1.8 if lucky else 1.0)); var top: Vector3 = e.a.position + Vector3.UP * e.d.h
	e.hp -= n; e.hit = 1.0
	if e.boss: e.boss.wake()
	elif e.state == "idle": e.state = "chase"
	hud.pop(top, str(n) + ("!" if lucky else ""), Color("#ffc93c") if lucky else Color.WHITE); fx.burst(e.a.position + Vector3.UP * 0.7, 7, {"boar": "#a0764f", "slime": "#8fdcff", "frog": "#a8e070", "bat": "#a684c0", "golem": "#a8b4b0", "turtle": "#a8b4b0", "burr": "#b06238", "spore": "#b080e0", "wisp": "#ffb050", "stump": "#a87c58", "treant": "#a87c58"}.get(e.kind, "#ff8b6b"))
	if touch: sfx.play("hit"); gear.touch(e); vfx.hit(e.a.position + Vector3.UP * minf(0.8, e.d.h * 0.45) + cam.global_basis.z * 0.5, Vector3(e.p.x - pos.x, 0, e.p.z - pos.z).normalized(), "#ffd860" if lucky else arts.hue(), lucky or mul >= 2.0); if lucky: stop = maxf(stop, 0.045); cheer.burst("crit", e.a.position + Vector3.UP * minf(1.0, e.d.h * 0.5) + cam.global_basis.z * 0.6)
	if e.hp > 0.0: return
	sfx.play("coin", 0.7)
	e.dead = 0.01; var g := randi_range(e.d.gold[0], e.d.gold[1]); g = roundi(g * (1.0 + gear.stat("gold"))); gold += g; hud.pop(top + Vector3.UP * 0.5, "+%d" % g, Color("#ffe08a")); cheer.coins(e.a.position, 2 + g / 8); gain_xp(e.d.xp)
	if e.boss: e.boss.fell()
	if e.d.has("wild"): foes.calm(e)
	craft.drop(e.kind, top + Vector3.UP); gear.drop(e.kind)
	if QUEST[step].get("kill", "") == e.kind: count += 1; _check()
	favors.note(e.kind)

func gain_xp(n: int) -> void:
	xp += n
	while xp >= need_xp():
		xp -= need_xp(); lv += 1; hp = max_hp(); mp = max_mp(); hud.toast("레벨 %d 달성" % lv); sfx.play("level"); fx.burst(hero.position + Vector3.UP * 0.3, 50, "#ffe58a", {"glow": 2.2, "up": 6.0, "spd": 2.5, "life": 1.1, "g": 4.0}); cheer.burst("level", hero.position); cheer.act(1)

func hurt(n: int) -> void:
	if dead > 0.0 or _dash > 0.0: return
	n = maxi(1, roundi(n * (0.5 if arts.guard > 0.0 else 1.0) * (1.0 - gear.stat("def")))); hp = maxf(0.0, hp - n); _hurt = 1.0; _shake = 0.22; hud.pop(hero.position + Vector3.UP * 1.9, "-%d" % n, Color("#ff7b6b")); sfx.play("hurt"); grove.jolt()
	if craft.active(): craft.cancel()
	if hp <= 0.0: dead = 2.6; hud.toast("쓰러졌습니다. 안전한 곳에서 다시 일어납니다")

func _boom(at: Vector3, mul: float) -> void:
	var p := Vector3(at.x, world.height(at.x, at.z) + 0.4, at.z); vfx.blast(p + Vector3.UP * 0.3, 1.9); vfx.ring(p, 3.4, "#ffb45a", 0.45, {"deep": "#a02c0c"}); vfx.flash(p + Vector3.UP * 0.4, 4.0, "#ffd890", 0.16); vfx.light(p + Vector3.UP * 1.5, "#ff9040", 6.0, 0.6, 10.0)
	fx.burst(p, 26, "#ff9a3a", {"k": Fx.STREAK, "spd": 8.0, "up": 8.0, "size": 0.14, "glow": 2.2, "life": 0.55, "g": 12.0}); fx.burst(p, 12, "#3a2e2c", {"k": Fx.DUST, "r": 1.0, "spd": 1.8, "up": 2.6, "size": 1.3, "g": -1.0, "life": 1.3, "a": 0.55}); fx.burst(p, 12, "#5a4636", {"k": Fx.CHIP, "spd": 5.0, "up": 7.0, "size": 0.2, "g": 14.0, "life": 0.8}); _shake = 0.3; stop = maxf(stop, 0.05); sfx.play("boom"); sfx.play("flare", 0.6)
	arts.burn(at, 1.5, 2.0); for k in field.around(at, 0.9): field.burnt[k] = 1.0; field.act[k] = true
	for e in mobs:
		if Vector2(e.p.x - at.x, e.p.z - at.z).length() < 2.8 + e.d.r: damage(e, mul)

# ── 이야기 ───────────────────────────────────
## 지금 있는 먼 지역. 바깥 지도면 null
func here() -> Place: return world.place(pos.x)
## 두 자리 사이를 벽이 가리는지
func sees(a: Vector3, b: Vector3) -> bool: var q := world.place(a.x); return q == null or q.sight(a, b)
func walled(p: Vector3) -> bool: var q := world.place(p.x); return q != null and q.solid(p.x, p.z, true)

## 깨어 있는 보스
func lord() -> Boss:
	for b: Boss in [boss, turtle, treant]:
		if b and b.awake(): return b
	return null

## 다른 곳으로 옮긴다(돌문, 계단)
func warp(to: Vector2, turn: float) -> void:
	pos = Vector3(to.x, 0, to.y); face = turn; _look = Vector3.INF; hud.fade = 1.0; hero.position = Vector3(to.x, world.floor_y(to.x, to.y), to.y); save()

## 땅속에서 땅 위를(또는 그 반대로) 가리킬 때는 드나드는 문을 가리킨다
func targets() -> Array:
	var h := here()
	return _goals().map(func(t: Vector2) -> Vector2: var q := world.place(t.x); return t if q == h else h.out if h else q.door)

func _goals() -> Array:
	match step:
		0: return [folk.at.bori]
		1, 4, 7, 8, 12, 13, 17: return [folk.at.maru]
		2: return range(2).filter(func(i: int) -> bool: return not i in read).map(func(i: int) -> Vector2: return World.STONES[i])
		3: return [Vector2(0, 34)]
		5: return [Vector2(3, -41)]
		6: return [Boss.HOME]
		9: return [Deep.START]
		10: return [Deep.VALVES[mini(count, 2)]]
		11: return [Deep.ARENA]
		14: return [Grove.START]
		15: return [Grove.LAMPS[mini(count, 2)] if grove.seed > 0.0 else Grove.POD]
		16: return [Grove.ARENA]
	return []

func near_target() -> Dictionary:
	var p := Vector2(pos.x, pos.z)
	for i in 2:
		if p.distance_to(World.STONES[i]) < 2.8: return {"label": STONE_NAMES[i] + " 읽기", "stone": i}
	for q: Place in [deep, grove]:
		var w := q.near()
		if w: return w
	var t := folk.near(); var c := craft.near()
	return c if t.is_empty() or t.has("beast") and c.get("craft", "") == "cook" else t # 모닥불 앞에서는 강아지보다 요리가 먼저

func drink() -> void:
	if busy() or potions <= 0: return
	if hp >= max_hp(): hud.toast("체력이 가득합니다"); return
	potions -= 1; hp = minf(max_hp(), hp + max_hp() * 0.5); sfx.play("read"); cheer.burst("heal", hero.position)

## 머리 위 표시: ! 새 이야기, ? 끝낸 부탁
func sign_of(id: String, old := false) -> String:
	var out := ""
	match id:
		"bori": out = "!" if step == 0 or side.cook.s == 0 else "?" if side.cook.s == 2 else ""
		"maru": out = "!" if step in [1, 8, 13] else "?" if step in [4, 7, 12, 17] else ""
		"sori", "dalrae": var s: int = side["sheep" if id == "sori" else "herb"].s; out = "!" if s == 0 else "?" if s == 2 else ""
	if old: return out
	return favors.sign(id) if favors.fest() or out == "" else out

func side_targets() -> Array:
	var out := []
	for id: String in side:
		if not side[id].s in [1, 2]: continue
		if not id in ["sheep", "herb", "cook"]: out.append_array(favors.targets(id))
		elif side[id].s == 2: out.append(folk.at[Folk.SIDE[id].who])
		elif id == "cook": out.append(Village.CENTER if craft.have("minnow") else World.DOCK_A + World.DOCK_DIR * 6.0)
		else:
			var all: Array = Folk.LOST if id == "sheep" else Folk.HERBS
			for i in all.size():
				if not i in side[id].got: out.append(all[i])
	return out

func say(who: String, lines: Array, done := Callable(), ask := false) -> void: talk_ask = ask; talk_name = who; talk_lines = lines.duplicate(); _talk_done = done; sfx.play("talk")
func next_talk() -> void:
	talk_lines.pop_front(); sfx.play("talk")
	if talk_lines.is_empty() and _talk_done.is_valid(): var f := _talk_done; _talk_done = Callable(); f.call()
func advance() -> void: step += 1; count = 0; sfx.play("quest"); hud.toast("새 목표"); save()
func _check() -> void:
	if QUEST[step].has("n") and count >= QUEST[step].n: advance()

func interact() -> void:
	if not started or dead > 0.0 or help_open: return
	if talk_lines: next_talk(); return
	if craft.active(): craft.press(); return
	var t := near_target()
	if t.has("stone"):
		var i: int = t.stone; var lines := ["세 갈래로 흐르는 바람 문양이다. 푸른 빛이 새어 나온다.", "\"바람은 북쪽 등성이에서 태어나 광장에서 쉰다.\""] if i == 0 else ["땅속으로 뻗은 뿌리 문양이다. 손을 대자 희미하게 따뜻하다.", "\"뿌리가 깊으면 바람을 두려워하지 않는다.\""]
		say(STONE_NAMES[i], lines, func() -> void:
			if step != 2 or i in read: return
			read.append(i); count = read.size(); var s: Vector2 = World.STONES[i]; fx.burst(Vector3(s.x, world.height(s.x, s.y) + 1.3, s.y + 0.6), 40, "#7df0ff", {"glow": 2.0, "g": -1.0, "life": 1.4}); sfx.play("read"); _check())
	elif t.has("place"): t.place.use(t)
	elif t.has("craft"): craft.use(t)
	elif t: folk.use(t)

# ── 매 프레임 ────────────────────────────────
func _process(dt: float) -> void:
	_frames += 1
	if _frames in [1, 2, 10, 30, 60]: _mark("그림 %d장째" % _frames)
	if _frames == 60 and _ok_path != "": # 화면이 무사히 떴다고 PLAY.bat에 알린다
		var f := FileAccess.open(_ok_path, FileAccess.WRITE)
		if f: f.store_string("ok"); f.close()
	if not autotest: # 크게 맞힌 순간 아주 잠깐 멈칫한다
		stop = maxf(0.0, stop - dt); tick(minf(dt, 0.05) * (0.08 if stop > 0.0 else 1.0))

func tick(dt: float) -> void:
	_time += dt
	if not help_open: _play(dt)
	weather.tick(dt); sfx.step(dt); _sky(); _camera(dt)
	fx.step(dt); hud.step(dt); gear.step()
	grade.set_shader_parameter("night", 0.0 if here() else night); grade.set_shader_parameter("hurt", _hurt)

func _play(dt: float) -> void:
	hour += dt * 24.0 / 1080.0
	if hour >= 24.0: hour -= 24.0; day += 1
	for k: String in cds: cds[k] = maxf(0.0, cds[k] - dt)
	_act_t += dt; _shoot = maxf(0.0, _shoot - dt * 3.0); _hurt = maxf(0.0, _hurt - dt * 2.0); _shake = maxf(0.0, _shake - dt); _dash = maxf(0.0, _dash - dt)
	if dead > 0.0:
		dead -= dt
		if dead <= 0.0: dead = 0.0; hp = max_hp(); mp = max_mp(); _look = Vector3.INF; pos = Vector3(here().start.x, 0, here().start.y) if here() else HOME if Vector2(pos.x, pos.z).distance_to(Village.CENTER) < 30.0 else START; save()
	elif started:
		hp = minf(max_hp(), hp + dt * (0.6 if nearest(9.0) else 3.0)); mp = minf(max_mp(), mp + dt * (9.0 if Vector2(pos.x, pos.z).distance_to(Magic.YARD) < 10.0 else 3.2)) # 연습터에서는 기력이 빨리 찬다
		_save_t += dt
		if _save_t > 8.0: _save_t = 0.0; save()
	var v := Vector3.ZERO if busy() else move_input()
	if _dash > 0.0: pos += _dir * dt * 14.5
	else: pos += v * dt * 5.2 * pace() * (0.5 if _shoot > 0.3 else 1.0)
	pos = world.collide(pos, 0.33); _speed = v.length()
	if _speed > 0.1 and _shoot < 0.3 and _dash <= 0.0: face = atan2(v.x, v.z)
	for e in mobs:
		if e.dead > 0.0 or dead > 0.0 or e.hide: continue
		var d := Vector2(pos.x - e.p.x, pos.z - e.p.z); var r: float = e.d.r + 0.25
		if d.length() < r and d.length() > 0.01: d = d.normalized() * (r - d.length()); pos.x += d.x; pos.z += d.y
	if not here(): pos = world.collide(folk.push(pos), 0.33)
	hero.position = Vector3(pos.x, lerpf(hero.position.y, world.floor_y(pos.x, pos.z), minf(1.0, dt * 14.0)), pos.z); RenderingServer.global_shader_parameter_set("player_pos", hero.position)
	var was := floori(_walk / 3.0); _walk += dt * 10.5 * _speed
	if floori(_walk / 3.0) != was and _dash <= 0.0: sfx.play(_ground(), 0.8)
	hero.facing = face; var col := int(_time * 1.6) % 2
	if hero.columns() >= 30: col = hero.idle(dt, _speed <= 0.1 and _dash <= 0.0 and _shoot <= 0.0)
	if dead > 0.0: col = Actor.ACT + 29 if hero.acts() else 11
	elif arts.charge: col = Actor.ACT + 25 if hero.acts() else 9
	elif _dash > 0.0: col = 10 + int((0.3 - _dash) / 0.3 * 3.99)
	elif hero.acts() and _act_col() >= 0: col = _act_col()
	elif hero.acts() and magic.held != "": col = Actor.ACT + 26
	elif hero.acts() and _shoot > 0.5: col = Actor.ACT + 27 # 기술을 이어 쓰는 동안
	elif _shoot > 0.0 and not hero.acts(): col = (9 if _shoot > 0.55 else 8) if not _casting or hero.columns() < 18 else 17 if _shoot > 0.35 else 16
	elif magic.held != "" and hero.columns() >= 18: col = 16 # 마법을 모으는 동안 지팡이를 든다
	elif _speed > 0.1:
		col = 2 + int(_walk) % 6
		if hero.columns() >= 24 and fmod(_walk, 1.0) >= 0.5: col += 16 # 촘촘한 걷기 그림은 사이 장면까지 쓴다
	if craft.pose() >= 0 and dead <= 0.0: col = craft.pose()
	var mood := cheer.pose(_speed > 0.1 or _dash > 0.0, _shoot > 0.0 or _hurt > 0.0 or arts.charge or magic.held != ""); if mood >= 0: col = mood
	hero.breathe(dt, 0.0 if dead > 0.0 or _dash > 0.0 or cheer.row == 5 else 0.55 if mood >= 0 else 0.35 if _speed > 0.1 or _shoot > 0.0 else 1.0, 0.0, _speed > 0.5 or _dash > 0.0)
	hero.show_frame(col, cam_yaw); cheer.tick(dt); craft.tick(dt); arts.tick(dt); vfx.tick(dt); magic.tick(dt); field.tick(dt); gear.tick(dt)
	_quiet = maxf(0.0, _quiet - dt) # 몸짓을 고른 클릭은 공격이 아니다
	if started and _quiet <= 0.0 and not cheer.menu and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): attack()
	if Input.is_physical_key_pressed(KEY_SPACE): attack(true)
	if step == 6 and boss == null: _spawn("ram", Boss.HOME); boss = Boss.new(self); boss.e = mobs[-1]; boss.e.boss = boss; boss.reset()
	if step == 11 and turtle == null: _spawn("turtle", Deep.ARENA); turtle = Turtle.new(self); turtle.e = mobs[-1]; turtle.e.boss = turtle; turtle.reset()
	if step == 16 and treant == null: _spawn("treant", Grove.ARENA); treant = Treant.new(self); treant.e = mobs[-1]; treant.e.boss = treant; treant.reset()
	var spot := here()
	for e in mobs.duplicate():
		if spot == null and world.place(e.home.x) == null: e.hide = favors.fest() # 잔치 동안에는 몬스터도 쉰다
		if world.place(e.home.x) == spot and not (spot == null and e.hide): _mob(e, dt)
		else: e.a.visible = false
	foes.tick(dt); deep.tick(dt); grove.tick(dt); folk.tick(dt); favors.tick(dt); music.want("boss" if lord() else spot.song if spot else "night" if night > 0.6 else "village" if Vector2(pos.x, pos.z).distance_to(Village.CENTER) < 17.0 else ["spring", "summer", "autumn", "winter"][weather.season()])
	_arrows(dt); _ambient(dt); world.thin(pos)

## 발밑에 맞는 발소리
func _ground() -> String:
	if here(): return "step_stone" if deep.inside() else "step_grass"
	if world._on_dock(pos.x, pos.z): return "step_wood"
	if weather.cover > 0.5: return "step_snow"
	if weather.wet > 0.5: return "step_wet"
	return "step_stone" if Vector2(pos.x, pos.z).length() < 5.7 or world.dirt(pos.x, pos.z) > 0.45 else "step_grass"

func _mob(e: Dictionary, dt: float) -> void:
	var a: Actor = e.a; e.t += dt; var wild: bool = e.d.has("wild")
	if e.dead > 0.0:
		e.dead += dt; a.scale = Vector3(1.0 + e.dead * 0.8, maxf(0.02, 1.0 - e.dead * 2.4), 1); a.flash(0.6); a.visible = e.dead < 0.42
		if e.boss and e.dead > 1.0: return
		if e.once and e.dead > 1.0: a.queue_free(); mobs.erase(e); return
		if e.dead > (40.0 if wild else 14.0): e.dead = 0.0; e.hp = float(e.d.hp); e.state = "idle"; e.p = world.collide(Vector3(e.home.x, 0, e.home.y), e.d.r); a.visible = true; a.scale = Vector3.ONE
		return
	a.visible = true; if magic.hold(e, dt): return
	if e.boss: e.boss.tick(dt); return
	var to := Vector2(pos.x - e.p.x, pos.z - e.p.z); var d := to.length(); var mv := 0.0
	match e.state:
		"idle":
			if e.kind == "wisp": a.lift(0.35 + sin(e.t * 3.0) * 0.12)
			if e.kind == "bat": a.lift(0.9 + sin(e.t * 4.0) * 0.16)
			if e.d.has("tame") and e.hp >= e.d.hp: d = 99.0 # 연습터의 이끼 물방울은 먼저 덤비지 않는다
			if d < (5.5 if e.kind == "golem" else 7.5) and dead <= 0.0 and started and sees(e.p, pos): e.state = "chase"; e.atk = 0.0
			elif e.kind == "golem" and e.goal == null: pass # 건드리기 전에는 석상인 척한다
			elif e.goal != null:
				var g: Vector2 = e.goal - Vector2(e.p.x, e.p.z); e.wait -= dt
				if g.length() < 0.4 or e.wait < 0.0: e.goal = null; e.wait = randf_range(1, 4)
				else: e.face = lerp_angle(e.face, atan2(g.x, g.y), dt * 5.0); mv = 0.4
			else:
				e.wait -= dt
				if e.wait < 0.0: e.goal = e.home + Vector2(randf_range(-3.5, 3.5), randf_range(-3.5, 3.5)); e.wait = 5.0
		"chase", "wind" when wild: mv = foes.think(e, to, d, dt)
		"chase":
			if dead > 0.0 or Vector2(e.p.x, e.p.z).distance_to(e.home) > 24.0: e.state = "idle"; e.goal = e.home; e.wait = 15.0; e.hp = float(e.d.hp)
			else:
				e.face = lerp_angle(e.face, atan2(to.x, to.y), minf(1.0, dt * 8.0))
				if d < e.d.r + 0.95: e.state = "wind"; e.atk = 0.0
				else: mv = 1.0
		"wind": # 웅크렸다가 들이받는다. 준비 동작 동안 구르면 피할 수 있다
			var was: float = e.atk; e.atk += dt
			if was < 0.5 and e.atk >= 0.5 and d < e.d.r + 1.35: hurt(roundi(e.d.dmg * randf_range(0.85, 1.15)))
			if e.atk > 1.1: e.state = "chase"
	e.p += Vector3(sin(e.face), 0, cos(e.face)) * mv * e.d.speed * (0.5 if e.slow > 0.0 else 1.0) * dt + e.k * dt; e.k *= 1.0 - minf(1.0, dt * 9.0)
	for o in mobs:
		if is_same(o, e) or o.dead > 0.0: continue
		var q := Vector2(e.p.x - o.p.x, e.p.z - o.p.z); var r: float = e.d.r + o.d.r
		if q.length() < r and q.length() > 0.01: q = q.normalized() * (r - q.length()) * 0.5; e.p.x += q.x; e.p.z += q.y
	e.p = world.collide(e.p, e.d.r, e.kind == "bat"); var lunge: float = maxf(0.0, 0.45 - absf(e.atk - 0.55) * 2.5) if e.state == "wind" and not wild else 0.0
	a.position = Vector3(e.p.x, world.height(e.p.x, e.p.z), e.p.z) + Vector3(sin(e.face), 0, cos(e.face)) * lunge; a.facing = e.face; e.hit = maxf(0.0, e.hit - dt * 6.0); a.flash(e.hit * 0.42)
	var col := int(e.t * 2.0) % 2
	if e.state == "wind" and wild: col = foes.pose(e)
	elif e.state == "wind": col = 6 if e.atk < 0.42 else 7 if e.atk < 0.72 else 0
	elif mv != 0.0 or e.kind in ["bat", "wisp"]: col = 2 + int(e.t * (9.0 if mv > 0.5 else 5.0)) % 4
	a.show_frame(col, cam_yaw)

func _arrows(dt: float) -> void:
	for s: Dictionary in _shots.duplicate():
		var m: MeshInstance3D = s.m; s.life -= dt; var end: bool = s.life <= 0.0
		if s.home:
			var best := {}; var far := 12.0
			for e in mobs:
				var d := Vector2(e.p.x - m.position.x, e.p.z - m.position.z).length()
				if e.dead <= 0.0 and d < far: far = d; best = e
			if best: s.dir = (s.dir as Vector3).lerp(Vector3(best.p.x - m.position.x, 0, best.p.z - m.position.z).normalized(), minf(1.0, dt * 7.0)).normalized()
		if walled(m.position): end = true
		m.position += s.dir * s.v * dt; m.position.y = lerpf(m.position.y, world.height(m.position.x, m.position.z) + 0.95, minf(1.0, dt * 10.0))
		m.rotation.y = atan2(s.dir.x, s.dir.z) if not s.has("spin") else m.rotation.y + s.spin * dt
		if s.fire or s.pop == 3: fx.burst(m.position, 2 if s.fire else 1, "#ff9a35", {"k": Fx.GLOW, "spd": 0.8, "up": 0.9, "g": -1.0, "size": 0.2, "glow": 2.2, "life": 0.45})
		elif s.pop == 1 and randf() < 0.5: fx.burst(m.position, 1, "#ffe890", {"k": Fx.STAR, "spd": 0.6, "up": 0.5, "g": 1.0, "size": 0.24, "glow": 1.6, "life": 0.5})
		elif s.pop == 2 and randf() < 0.5: fx.burst(m.position, 1, s.c, {"k": Fx.LEAF, "spd": 0.6, "up": 0.4, "g": 1.2, "size": 0.16, "life": 0.8})
		if s.has("cut"): # 검기가 지나간 땅은 길게 베인다
			s.cut += s.v * dt
			if s.cut > 0.3: s.cut = 0.0; var side := Vector3(s.dir.z, 0, -s.dir.x); arts.crack(m.position, 0.34, 0.9); for o: float in [-1.1, 1.1]: fx.burst(m.position + side * o - Vector3.UP * 0.6, 1, "#9ac850", {"k": Fx.LEAF, "spd": 1.5, "up": 3.0, "dir": side * o * 2.0, "size": 0.16, "life": 0.7, "g": 4.0})
		for e in mobs:
			if e.dead <= 0.0 and Vector2(e.p.x - m.position.x, e.p.z - m.position.z).length() < e.d.r + s.r and not e.a.get_instance_id() in s.hit:
				s.hit.append(e.a.get_instance_id()); end = end or not s.pierce
				if not s.fire: damage(e, s.mul); e.k = s.dir * 5.0
				if not s.pierce: break
		if end:
			if s.fire: _boom(m.position, s.mul)
			else: _pop(s, m.position)
			m.queue_free(); _shots.erase(s)
	for r: Dictionary in _rains.duplicate():
		r.t += dt; r.tick += dt
		if r.t > r.next and r.t < 1.95:
			r.next = r.t + {"arrow": 0.03, "star": 0.04, "vine": 0.09}[r.kind]; var q: Vector2 = Vector2.from_angle(randf() * TAU) * sqrt(randf()) * r.r; var to := Vector3(r.at.x + q.x, world.height(r.at.x + q.x, r.at.z + q.y), r.at.z + q.y)
			match r.kind:
				"vine": fx.burst(to + Vector3.UP * 0.1, 3, ["#8ad860", "#c8f080", "#ff9ac0"][randi() % 3], {"k": Fx.LEAF, "spd": 1.5, "up": 4.0, "size": 0.2, "life": 0.8, "g": 4.0})
				"arrow":
					var m := MeshInstance3D.new(); m.mesh = _arrow; m.material_override = _arrow_mat; m.scale = Vector3.ONE * 1.3; add_child(m); var from := to + Vector3(-2.2, 10.0, 1.6); m.look_at_from_position(from, from * 2.0 - to); vfx.trail(m, "#e4f8a8", 0.13, 0.13, 0.75); _falling.append({"m": m, "v": (to - from).normalized() * 34.0, "to": to, "kind": "arrow", "t": 0.0})
				"star":
					var c: String = ["#ffe070", "#c8a8ff", "#9ad8ff"][randi() % 3]; var m := vfx.ball(1, c, randf_range(1.0, 1.7), "#5a3ab0"); add_child(m); var from := to + Vector3(-4.0, 10.0, -2.5); m.position = from; vfx.trail(m, c, 0.42, 0.26); _falling.append({"m": m, "v": (to - from).normalized() * 25.0, "to": to, "kind": "star", "t": 0.0, "c": c})
		if r.tick > 0.3 and r.t > 0.35:
			r.tick = 0.0
			for e in mobs:
				if Vector2(e.p.x - r.at.x, e.p.z - r.at.z).length() < r.r + e.d.r: damage(e, r.mul)
		if r.t > 2.1: _rains.erase(r)
	for w: Dictionary in _falling.duplicate():
		var m: MeshInstance3D = w.m
		if w.t > 0.0: w.t += dt; if w.t > 1.3: m.position.y -= dt * 1.5; if w.t > 1.9: _falling.erase(w); m.queue_free() # 땅에 박힌 화살
		if w.t > 0.0: continue
		m.position += w.v * dt
		if m.position.y > w.to.y + 0.25: continue
		m.position = w.to + Vector3.UP * 0.25
		if w.kind == "arrow": w.t = 0.01; fx.burst(w.to + Vector3.UP * 0.1, 2, "#a8c060", {"k": Fx.LEAF, "spd": 1.4, "up": 2.4, "size": 0.13, "life": 0.5}); fx.burst(w.to + Vector3.UP * 0.1, 1, "#c0a880", {"k": Fx.DUST, "spd": 0.5, "up": 0.6, "size": 0.5, "life": 0.5, "g": 0.0, "a": 0.45})
		else: vfx.flash(m.position, 1.7, w.c, 0.16); vfx.ring(w.to, 1.15, w.c, 0.3); fx.burst(m.position, 4, w.c, {"k": Fx.STAR, "spd": 3.0, "up": 3.5, "size": 0.26, "glow": 1.7, "life": 0.55}); arts.crack(w.to, 0.3, 0.6); _falling.erase(w); m.queue_free()

## 날아가던 것이 닿아 터지는 모습: 1 별, 2 꽃, 3 여우불
func _pop(s: Dictionary, p: Vector3) -> void:
	match s.pop:
		1: fx.burst(p, 6, "#ffe890", {"k": Fx.STAR, "spd": 3.0, "up": 2.5, "size": 0.28, "glow": 1.7, "life": 0.5})
		2: fx.burst(p, 3, s.c, {"k": Fx.FLOWER, "spd": 1.6, "up": 3.0, "size": 0.3, "life": 0.9, "g": 4.0}); fx.burst(p, 8, s.c, {"k": Fx.LEAF, "spd": 3.0, "up": 3.0, "size": 0.2, "life": 0.9, "g": 3.0})
		3: vfx.blast(p, 0.75, "#ff9a30", "#6a1c0c", 0.35); arts.burn(p, 0.5, 1.0); sfx.play("flare", 0.5)

func _ambient(dt: float) -> void:
	_fire += dt; _mote += dt
	if _fire > 0.045:
		_fire = 0.0
		for f in world.fires:
			if f.distance_to(hero.position) < 36.0: fx.burst(f + Vector3(randf_range(-0.22, 0.22), 0, randf_range(-0.22, 0.22)), 1, ["#ff7a22", "#ffb53a", "#ffdc70"][randi() % 3], {"spd": 0.25, "up": 1.5, "g": -0.6, "size": 0.15, "glow": 2.2, "life": 0.65})
	if randf() < dt * 7.0:
		for c in world.village.chimneys:
			if randf() < 0.5: fx.burst(c, 1, "#c8ccd0", {"spd": 0.2, "up": 0.9, "g": -0.35, "size": 0.26, "life": 2.6})
	if _mote > 0.09 and not here():
		_mote = 0.0; var x := pos.x + randf_range(-13, 13); var z := pos.z + randf_range(-14, 6)
		fx.burst(Vector3(x, world.height(x, z) + randf_range(0.5, 2.5), z), 1, "#c8ff7a" if night > 0.5 and weather.mix.w < 0.5 else "#fff6d0", {"spd": 0.6, "up": 0.4, "g": -0.05, "size": 0.05, "life": 4.0, "glow": 3.0 if night > 0.5 else 1.3})
	if here(): return
	for i in 2: var on := 2.6 if i in read else 1.0 + sin(_time * 2.4) * 0.35; world.glyphs[i].albedo_color = Color(0.25 * on, 0.8 * on, on)

func _sky() -> void:
	var i := 0
	while SKY[i + 1][0] <= hour: i += 1
	var a: Array = SKY[i]; var b: Array = SKY[i + 1]; var k: float = (hour - a[0]) / (b[0] - a[0]); var fog := Color(a[1]).lerp(Color(b[1]), k)
	env.fog_light_color = fog; env.background_color = fog; sun.light_color = Color(a[2]).lerp(Color(b[2]), k); sun.light_energy = lerpf(a[3], b[3], k); env.ambient_light_color = Color(a[4]).lerp(Color(b[4]), k); env.ambient_light_energy = lerpf(a[5], b[5], k)
	night = 1.0 - smoothstep(5.2, 7.0, hour) * (1.0 - smoothstep(17.8, 19.3, hour))
	var from := Vector3(-25, 42, 14) if night > 0.9 else Vector3(-sin((clampf((hour - 6.0) / 12.5, 0, 1) - 0.5) * 1.7) * 38.0 - 24.0, 42, 9)
	if night <= 0.9: from.y = lerpf(20.0, 44.0, sin(clampf((hour - 5.5) / 13.5, 0.0, 1.0) * PI)) # 아침저녁에는 그림자가 길다
	env.ambient_light_energy *= 1.0 - night * 0.22; weather.tint(env, sun)
	sun.look_at_from_position(from, Vector3.ZERO)
	if here(): here().sky(env, sun)
	var f := 0.9 + sin(_time * 11.0) * 0.06 + sin(_time * 17.3) * 0.05
	for l in world.lamps: l.light_energy = (0.35 + night * 5.5) * f; l.visible = l.position.distance_to(hero.position) < 45.0
	world.lamp_mat.emission_energy_multiplier = 0.25 + night * 3.0

var _lift := 0.0; var _ahead := Vector3.ZERO
func _camera(dt: float) -> void:
	if not started: cam_yaw = sin(_time * 0.12) * 0.3
	elif not craft.active() and talk_lines.is_empty(): cam_yaw += (float(Input.is_physical_key_pressed(KEY_F)) - float(Input.is_physical_key_pressed(KEY_G))) * dt * 1.6
	var want := Vector3(pos.x, hero.position.y + 0.35, pos.z); _look = want if _look == Vector3.INF else _look.lerp(want, minf(1.0, dt * 7.0))
	_high = move_toward(_high, 1.0 if started and not here() and (Vector2(pos.x, pos.z).distance_to(Magic.YARD) < 11.0 or magic.seen > 0.0) else 0.0, dt * 0.7) # 마법을 쓸 때는 바뀐 땅이 보이게 카메라를 올린다
	var tilt := maxf(cam_pitch, here().tilt) if here() else maxf(cam_pitch, lerpf(cam_pitch, 0.50, smoothstep(0.0, 1.0, _high))) # 땅속에서는 더 위에서 내려다본다
	var c := _look + Vector3(sin(cam_yaw) * cos(tilt), sin(tilt), cos(cam_yaw) * cos(tilt)) * cam_dist
	c.y = maxf(c.y, world.height(c.x, c.z) + 1.4)
	if _shake > 0.0: c += Vector3(randf_range(-0.5, 0.5), randf_range(-0.5, 0.5), 0) * _shake
	_lift = move_toward(_lift, 1.7 if started and favors.fest() and Vector2(pos.x, pos.z).distance_to(Village.CENTER) < 16.0 else 1.3 if not magic.whirls.is_empty() else 0.0, dt * 1.6) # 잔치에서는 밤하늘이 보이게
	var ahead := Vector3(-sin(cam_yaw), 0, -cos(cam_yaw)) * (2.3 if started and talk_lines.is_empty() else 0.0); _ahead = _ahead.lerp(ahead, minf(1.0, dt * 4.0)); c += _ahead # 앞을 더 넓게 본다
	c.y = maxf(c.y, world.height(c.x, c.z) + 1.4)
	cam.look_at_from_position(c, _look + _ahead + Vector3.UP * _lift)
	var d := c.distance_to(_look); attr.dof_blur_far_distance = d + 6.0; attr.dof_blur_far_transition = 20.0; attr.dof_blur_near_distance = d - 5.0; attr.dof_blur_near_transition = 6.5
