class_name Hud
extends Control
## 체력, 목표, 지도, 기술, 대화, 제목 화면을 그린다. 기준 화면 1920x1080

const INK := Color("#1a100c"); const CREAM := Color("#fff6e2"); const BRASS := Color("#ffe3a3")
var game: Game
var _bold: FontFile = load("res://fonts/Galmuri11-Bold.ttf"); var _small: FontFile = load("res://fonts/Galmuri9.ttf")
var _tex := {}; var _map: ColorRect; var _over: Control; var _pops: Array[Dictionary] = []; var _toast := ""; var _toast_t := 0.0; var _region := ""; var _title := 1.0; var _panel: StyleBoxTexture; var _t := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE
	for n: String in ["ui_portrait", "ui_bar_hp", "ui_bar_hp_fill", "ui_bar_mp", "ui_bar_mp_fill", "ui_map", "ui_clock", "ui_plate", "ui_skill", "ui_skill_big", "ui_key", "ui_panel", "ic_q", "ic_r", "ic_t", "ic_gold", "ic_potion"]: _tex[n] = load("res://art/%s.png" % n)
	_panel = StyleBoxTexture.new(); _panel.texture = _tex.ui_panel; _panel.set_texture_margin_all(22)
	_map = ColorRect.new(); _map.size = Vector2(254, 254); _map.mouse_filter = MOUSE_FILTER_IGNORE; var m := ShaderMaterial.new(); m.shader = load("res://shaders/minimap.gdshader"); m.set_shader_parameter("surface", load("res://art/surface.png")); _map.material = m; add_child(_map)
	_over = Control.new(); _over.mouse_filter = MOUSE_FILTER_IGNORE; _over.draw.connect(_draw_over); add_child(_over); _over.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func toast(s: String) -> void: _toast = s; _toast_t = 2.2
func pop(at: Vector3, s: String, c: Color) -> void: _pops.append({"at": at + Vector3(randf_range(-0.25, 0.25), 0, 0), "s": s, "c": c, "t": 0.0})

func step(dt: float) -> void:
	_t += dt; _toast_t = maxf(0.0, _toast_t - dt)
	for p in _pops: p.t += dt
	_pops = _pops.filter(func(p: Dictionary) -> bool: return p.t < 0.95)
	if game.started: _title = maxf(0.0, _title - dt * 1.6)
	var r := World.region(game.pos.x, game.pos.z)
	if r != _region:
		if _region != "" and game.started: toast(r)
		_region = r
	_map.position = Vector2(size.x - 286, 42); _map.visible = game.started; (_map.material as ShaderMaterial).set_shader_parameter("centre", Vector2(game.pos.x, game.pos.z))
	queue_redraw(); _over.queue_redraw()

static func _txt(on: Control, font: Font, p: Vector2, s: String, px: int, c: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	on.draw_string_outline(font, p, s, align, width, px, maxi(6, px / 4), Color(INK, c.a)); on.draw_string(font, p, s, align, width, px, c)
static func _mid(on: Control, font: Font, p: Vector2, s: String, px: int, c: Color) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x; _txt(on, font, Vector2(roundf(p.x - w / 2), p.y), s, px, c)

func _bar(frame: Texture2D, mask: Texture2D, p: Vector2, v: float, hi: Color, lo: Color) -> void:
	draw_texture(frame, p); v = clampf(v, 0.0, 1.0); var s := mask.get_size(); var w := (s.x - 16.0) * v
	for i in 2: draw_texture_rect_region(mask, Rect2(p + Vector2(0, s.y * 0.5 * i), Vector2(w, s.y * 0.5)), Rect2(0, s.y * 0.5 * i, w, s.y * 0.5), hi if i == 0 else lo)

func _draw() -> void:
	if not game.started: return
	# 상태
	_bar(_tex.ui_bar_hp, _tex.ui_bar_hp_fill, Vector2(122, 62), game.hp / game.max_hp(), Color("#e84a42"), Color("#b3242a")); _bar(_tex.ui_bar_mp, _tex.ui_bar_mp_fill, Vector2(122, 98), game.mp / game.max_mp(), Color("#5a9cf0"), Color("#2f62c4"))
	draw_rect(Rect2(128, 129, 176, 7), INK); draw_rect(Rect2(129, 130, 174.0 * game.xp / game.need_xp(), 5), Color("#e9c95d")); draw_texture(_tex.ui_portrait, Vector2(8, 14)); _mid(self, _small, Vector2(76, 162), str(game.lv), 20, CREAM)
	_txt(self, _bold, Vector2(150, 88), "%d" % ceili(game.hp), 24, CREAM, HORIZONTAL_ALIGNMENT_RIGHT, 180); _txt(self, _small, Vector2(333, 87), "/%d" % game.max_hp(), 20, CREAM); _txt(self, _small, Vector2(150, 119), "%d/%d" % [game.mp, game.max_mp()], 20, CREAM, HORIZONTAL_ALIGNMENT_RIGHT, 160)
	draw_texture(_tex.ic_gold, Vector2(360, 102)); _txt(self, _small, Vector2(386, 119), str(game.gold), 20, CREAM)
	# 목표
	var q: Dictionary = Game.QUEST[game.step]; var gem := PackedVector2Array([Vector2(28, 205), Vector2(40, 217), Vector2(28, 229), Vector2(16, 217)]); draw_colored_polygon(gem, Color("#b98850")); gem.append(gem[0]); draw_polyline(gem, INK, 3.0)
	_txt(self, _bold, Vector2(52, 226), q.t + (" (%d/%d)" % [game.count, q.n] if q.has("n") else ""), 24, CREAM); var at := game.targets(); var where := "솔바람 언덕"; var here := Vector2(game.pos.x, game.pos.z)
	if at:
		at.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_to(here) < b.distance_to(here)); var d: Vector2 = at[0] - here
		where = "%s · 지도상 %s %dm" % [World.region(at[0].x, at[0].y), ["동쪽", "남동쪽", "남쪽", "남서쪽", "서쪽", "북서쪽", "북쪽", "북동쪽"][posmod(roundi(d.angle() / (PI / 4)), 8)], roundi(d.length())]
	_txt(self, _small, Vector2(52, 254), where, 20, BRASS); _txt(self, _small, Vector2(52, 281), q.d, 20, Color("#eee4d0")); var y := 322.0
	for id: String in Folk.SIDE:
		var s: Dictionary = game.side[id]; var d: Dictionary = Folk.SIDE[id]
		if s.s == 1 or s.s == 2: draw_circle(Vector2(28, y - 8), 7, INK); draw_circle(Vector2(28, y - 8), 5, Color("#7fd0c0")); _txt(self, _small, Vector2(52, y), "%s (%d/%d)" % [d.t, s.got.size(), d.n] if s.s == 1 else d.back, 20, Color("#c8f4e8")); y += 30.0
	draw_texture(_tex.ic_potion, Vector2(size.x / 2 - 262, size.y - 128), Color.WHITE if game.potions > 0 else Color(0.4, 0.4, 0.4)); draw_texture(_tex.ui_skill, Vector2(size.x / 2 - 290, size.y - 156)); _txt(self, _bold, Vector2(size.x / 2 - 218, size.y - 62), str(game.potions), 24, CREAM); draw_texture(_tex.ui_key, Vector2(size.x / 2 - 282, size.y - 46)); _mid(self, _small, Vector2(size.x / 2 - 226, size.y - 22), "1 물약", 20, CREAM)
	var dish := game.craft.quick(); draw_circle(Vector2(size.x / 2 - 350, size.y - 92), 37, Color("#3a2a34")); draw_texture(_tex.ui_skill, Vector2(size.x / 2 - 414, size.y - 156)); draw_texture(_tex.ui_key, Vector2(size.x / 2 - 406, size.y - 46)); _mid(self, _small, Vector2(size.x / 2 - 350, size.y - 22), "2 요리", 20, CREAM)
	if dish != "": game.craft.icon(self, dish, Vector2(size.x / 2 - 374, size.y - 116), 2.0); _txt(self, _bold, Vector2(size.x / 2 - 342, size.y - 62), str(game.craft.have(dish)), 24, CREAM)
	var food: Dictionary = game.craft.food
	if food.id != "": game.craft.icon(self, food.id, Vector2(470, 56), 2.0); _txt(self, _small, Vector2(526, 78), Craft.RECIPES[food.id][4], 20, Color("#c8f4a8")); _txt(self, _small, Vector2(526, 103), "%d:%02d" % [int(food.t) / 60, int(food.t) % 60], 20, CREAM)
	if game.boss and game.boss.awake():
		var w := 720.0; var x := size.x / 2 - w / 2; draw_rect(Rect2(x - 5, 61, w + 10, 26), INK); draw_rect(Rect2(x - 3, 63, w + 6, 22), Color("#b98850")); draw_rect(Rect2(x, 66, w, 16), INK); draw_rect(Rect2(x, 66, w * maxf(0.0, game.boss.e.hp / game.boss.e.d.hp), 16), Color("#d8403a")); draw_rect(Rect2(x, 66, w * maxf(0.0, game.boss.e.hp / game.boss.e.d.hp), 6), Color("#f47a5c")); _mid(self, _bold, Vector2(size.x / 2, 50), "등성이의 주인 바람뿔", 24, CREAM)
	_txt(self, _small, Vector2(18, size.y - 24), "F1 조작 안내", 20, CREAM)
	_skills()

func _skills() -> void:
	var cx := size.x / 2; var y := size.y - 92; draw_line(Vector2(cx - 118, y + 62), Vector2(cx + 136, y + 62), INK, 7); draw_line(Vector2(cx - 118, y + 62), Vector2(cx + 136, y + 62), Color("#b98850"), 3)
	for q: Array in [["q", cx - 118, y, 1.0], ["r", cx, y, 1.0], ["t", cx + 128, y - 10, 1.18]]:
		var c := Vector2(q[1], q[2]); var s: Dictionary = Game.SKILLS[q[0]]; var k: float = q[3]; var ic: Texture2D = _tex["ic_" + q[0]]; var low: bool = game.mp < s.mp; var sz := Vector2(84, 84) * k
		draw_texture_rect(ic, Rect2(c - sz / 2, sz), false, Color(0.45, 0.45, 0.55) if low else Color.WHITE); var cd: float = game.cds[q[0]]
		if cd > 0.0:
			var pts := PackedVector2Array([c]); var n := 40; var f: float = cd / s.cd
			for i in n + 1: pts.append(c + Vector2.from_angle(-PI / 2 - TAU * f * i / n) * sz.x * 0.49)
			draw_colored_polygon(pts, Color(0.02, 0.02, 0.04, 0.72))
		var fr: Texture2D = _tex.ui_skill_big if k > 1.0 else _tex.ui_skill; draw_texture(fr, c - fr.get_size() / 2)
		if cd > 0.0: _mid(self, _bold, c + Vector2(0, 13), "%.1f" % cd, 36, CREAM)
		var kp := Vector2(c.x - 56, y + 46); draw_texture(_tex.ui_key, kp); _txt(self, _small, kp + Vector2(22, 24), s.key, 20, CREAM); var dp := kp + Vector2(52, 17); draw_colored_polygon(PackedVector2Array([dp + Vector2(0, -8), dp + Vector2(5, 2), dp + Vector2(0, 7), dp + Vector2(-5, 2)]), Color("#6ab8ff")); _txt(self, _small, kp + Vector2(61, 24), str(s.mp), 20, CREAM)

func _draw_over() -> void:
	if game.started: _map_marks(); _world_marks()
	if _toast_t > 0.0 and game.started: _mid(_over, _bold, Vector2(size.x / 2, size.y * 0.25), _toast, 36, Color(1.0, 0.92, 0.7, minf(1.0, _toast_t * 2.0)))
	if game.talk_lines:
		var r := Rect2(size.x / 2 - 430, size.y - 370, 860, 180); _over.draw_style_box(_panel, r); _txt(_over, _bold, r.position + Vector2(38, 50), game.talk_name, 24, Color("#ffd98a")); _over.draw_multiline_string(_bold, r.position + Vector2(38, 92), game.talk_lines[0], HORIZONTAL_ALIGNMENT_LEFT, 784, 24, 2, CREAM); _txt(_over, _small, r.position + Vector2(660, 156), "E 예 · X 아니요" if game.talk_ask and game.talk_lines.size() == 1 else "E · 클릭", 20, Color("#c9b898"))
	if game.craft.active() and not game.talk_lines: game.craft.draw(self)
	if _title > 0.0: _draw_title(_title)
	if game.help_open: _draw_help()

func _map_marks() -> void:
	var c := Vector2(size.x - 159, 169); var here := Vector2(game.pos.x, game.pos.z); var k := 254.0 / 62.0
	for h: Array in Village.HOUSES:
		var d: Vector2 = (h[0] - here) * k
		if d.length() < 114.0: _over.draw_rect(Rect2(c + d - Vector2(h[2], h[3]) * k / 2, Vector2(h[2], h[3]) * k), Color(h[6]).lightened(0.1))
	for t: Vector2 in game.side_targets():
		var d := ((t - here) * k).limit_length(112.0); _over.draw_circle(c + d, 7, INK); _over.draw_circle(c + d, 5, Color("#7ff0d8"))
	for e in game.mobs:
		var d := (Vector2(e.p.x, e.p.z) - here) * k
		if e.dead <= 0.0 and d.length() < 120.0: _over.draw_circle(c + d, 5, INK); _over.draw_circle(c + d, 3.5, Color("#f04a3c"))
	var cone := PackedVector2Array([c]); for i in 9: cone.append(c + Vector2.from_angle(-PI / 2 - game.cam_yaw + (i - 4) * 0.13) * 52.0)
	_over.draw_colored_polygon(cone, Color(1, 1, 1, 0.16))
	for t: Vector2 in game.targets():
		var d := ((t - here) * k).limit_length(112.0); var p := PackedVector2Array([c + d + Vector2(0, -11), c + d + Vector2(8, 0), c + d + Vector2(0, 11), c + d + Vector2(-8, 0)]); _over.draw_colored_polygon(p, Color("#ffd94a")); p.append(p[0]); _over.draw_polyline(p, INK, 2.5)
	var f := Vector2(sin(game.face), cos(game.face)); var s := Vector2(-f.y, f.x); var a := PackedVector2Array([c + f * 14, c - f * 10 + s * 9, c - f * 5, c - f * 10 - s * 9]); _over.draw_colored_polygon(a, Color("#ee4636")); a.append(a[0]); _over.draw_polyline(a, Color.WHITE, 2.0)
	_over.draw_texture(_tex.ui_map, c - Vector2(156, 156)); for q: Array in [["N", 0, -133], ["E", 133, 0], ["S", 0, 133], ["W", -133, 0]]: _mid(_over, _small, c + Vector2(q[1], q[2] + 7), q[0], 20, CREAM)
	# 시계
	var w := Vector2(size.x - 306, 288); var day_c := Color("#6fb0e0").lerp(Color("#1c2a58"), game.night); _over.draw_circle(w, 62, day_c); _over.draw_circle(w + Vector2(0, 62 * 0.1), 52, Color(day_c.lightened(0.2), 0.5)); _over.draw_texture(_tex.ui_clock, w - Vector2(78, 78)); var sun_c := Color("#ffd35c") if game.night < 0.5 else Color("#eef3ff"); _over.draw_circle(w + Vector2(0, -32), 12, INK); _over.draw_circle(w + Vector2(0, -32), 10, sun_c)
	if game.night >= 0.5: _over.draw_circle(w + Vector2(5, -35), 8, day_c)
	_mid(_over, _bold, w + Vector2(0, 12), "%02d:%02d" % [int(game.hour), int(fmod(game.hour, 1.0) * 6) * 10], 24, CREAM); _mid(_over, _small, w + Vector2(0, 38), game.weather.date(), 20, CREAM)
	_over.draw_texture(_tex.ui_plate, Vector2(size.x - 284, 330)); _mid(_over, _small, Vector2(size.x - 150, 361), "%s · %s" % [_region, game.weather.title()], 20, CREAM)

func _world_marks() -> void:
	var cam := game.cam
	for e in game.mobs:
		if e.dead > 0.0 or e.hp >= e.d.hp or e.kind == "ram": continue
		var at: Vector3 = e.a.position + Vector3.UP * (e.d.h + 0.25)
		if cam.is_position_behind(at): continue
		var p := cam.unproject_position(at).round(); _over.draw_rect(Rect2(p - Vector2(36, 5), Vector2(72, 10)), INK); _over.draw_rect(Rect2(p - Vector2(34, 3), Vector2(68.0 * maxf(0.0, e.hp / e.d.hp), 6)), Color("#f0483c"))
	for id: String in game.folk.at: # 할 말이 있는 주민 머리 위 표시
		var sign: String = game.sign_of(id); var q: Vector2 = game.folk.at[id]; var a3 := Vector3(q.x, game.world.floor_y(q.x, q.y) + 2.25, q.y)
		if sign != "" and not cam.is_position_behind(a3) and q.distance_to(Vector2(game.pos.x, game.pos.z)) < 24.0: _mid(_over, _bold, cam.unproject_position(a3) + Vector2(0, sin(_t * 4.0) * 4.0), sign, 48, Color("#ffd94a"))
	for q in _pops:
		if cam.is_position_behind(q.at): continue
		var p := cam.unproject_position(q.at + Vector3.UP * q.t * 1.3); _mid(_over, _bold, p.round(), q.s, 36 if q.t > 0.1 else 48, Color(q.c, minf(1.0, (0.95 - q.t) * 3.0)))
	var t := {} if game.busy() or game.dead > 0.0 else game.near_target()
	if t:
		var s: String = t.label; var w := _small.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 76; var r := Rect2(size.x / 2 - w / 2, size.y - 250, w, 48); _over.draw_style_box(_panel, r); _txt(_over, _bold, r.position + Vector2(20, 33), "E", 24, Color("#ffd98a")); _txt(_over, _small, r.position + Vector2(50, 32), s, 20, CREAM)

func _draw_title(a: float) -> void:
	_over.draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.08, 0.05, 0.34 * a)); var c := size / 2
	_mid(_over, _bold, c + Vector2(0, -150 + 7), "솔바람 언덕", 144, Color(0.36, 0.2, 0.1, a)); _mid(_over, _bold, c + Vector2(0, -150), "솔바람 언덕", 144, Color(1.0, 0.95, 0.8, a)); _mid(_over, _bold, c + Vector2(0, -80), "바람이 멎은 언덕에서, 표식석이 다시 노래하기를", 24, Color(CREAM, a))
	_mid(_over, _bold, c + Vector2(0, 260), "클릭하거나 Enter를 눌러 시작", 36, Color(1.0, 0.9, 0.65, a * (0.7 + 0.3 * sin(_t * 3.0)))); _mid(_over, _small, c + Vector2(0, 310), "WASD 이동 · 클릭 공격 · F1 조작 안내 · F11 전체 화면", 20, Color(CREAM, a))

func _draw_help() -> void:
	_over.draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.5)); var r := Rect2(size / 2 - Vector2(340, 294), Vector2(680, 588)); _over.draw_style_box(_panel, r); _txt(_over, _bold, r.position + Vector2(48, 66), "조작 안내", 36, Color("#ffd98a")); var y := 120.0
	for q: Array in [["W A S D", "이동"], ["Shift", "구르기 (공격을 피할 수 있음)"], ["왼쪽 클릭", "활쏘기 (누르고 있으면 연사)"], ["Space", "가까운 적 쏘기"], ["Q · R · T", "세 갈래 화살 · 불화살 · 화살비"], ["E", "말 걸기, 낚시, 요리, 채집"], ["1 · 2 · I", "물약 · 요리 먹기 · 가방"], ["오른쪽 드래그", "시점 회전"], ["휠 · F11", "확대 · 전체 화면"], ["F2 · F3", "계절 · 날씨 바꿔 보기"]]:
		_txt(_over, _bold, r.position + Vector2(48, y), q[0], 24, BRASS); _txt(_over, _bold, r.position + Vector2(240, y), q[1], 24, CREAM); y += 43.0
	_txt(_over, _small, r.position + Vector2(48, 558), "F1 또는 클릭으로 닫기", 20, Color("#c9b898"))
