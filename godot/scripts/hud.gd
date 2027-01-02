class_name Hud
extends Control
## 체력, 목표, 지도, 기술, 대화, 제목 화면을 그린다. 기준 화면 1920x1080

const INK := Color("#1a100c"); const CREAM := Color("#fff6e2"); const BRASS := Color("#ffe3a3")
var game: Game
var _bold: FontFile = load("res://fonts/Galmuri11-Bold.ttf"); var _small: FontFile = load("res://fonts/Galmuri9.ttf")
var _tex := {}; var _map: ColorRect; var _over: Control; var _pops: Array[Dictionary] = []; var _toast := ""; var _toast_t := 0.0; var _region := ""; var _title := 1.0; var _picked := false; var _panel: StyleBoxTexture; var _t := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE
	for n: String in ["ui_portrait", "ui_bar_hp", "ui_bar_hp_fill", "ui_bar_mp", "ui_bar_mp_fill", "ui_map", "ui_clock", "ui_plate", "ui_skill", "ui_skill_big", "ui_key", "ui_panel", "ic_q", "ic_r", "ic_t", "ic_gold", "ic_potion"]: _tex[n] = load("res://art/%s.png" % n)
	for i in range(1, 8):
		_tex["ui_portrait_%d" % i] = load("res://art/ui_portrait_%d.png" % i)
		for k: String in ["q", "r", "t"]: _tex["ic_%s_%d" % [k, i]] = load("res://art/ic_%s_%d.png" % [k, i])
	_panel = StyleBoxTexture.new(); _panel.texture = _tex.ui_panel; _panel.set_texture_margin_all(22)
	_map = ColorRect.new(); _map.size = Vector2(254, 254); _map.mouse_filter = MOUSE_FILTER_IGNORE; var m := ShaderMaterial.new(); m.shader = load("res://shaders/minimap.gdshader"); m.set_shader_parameter("surface", load("res://art/surface.png")); _map.material = m; add_child(_map)
	_over = Control.new(); _over.mouse_filter = MOUSE_FILTER_IGNORE; _over.draw.connect(_draw_over); add_child(_over); _over.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func toast(s: String) -> void: _toast = s; _toast_t = 2.2
func pop(at: Vector3, s: String, c: Color) -> void: _pops.append({"at": at + Vector3(randf_range(-0.25, 0.25), 0, 0), "s": s, "c": c, "t": 0.0})

var fade := 0.0; var _here: Place
func step(dt: float) -> void:
	fade = maxf(0.0, fade - dt * 1.4)
	_t += dt; _toast_t = maxf(0.0, _toast_t - dt)
	for p in _pops: p.t += dt
	_pops = _pops.filter(func(p: Dictionary) -> bool: return p.t < 0.95)
	if game.started: _title = maxf(0.0, _title - dt * 1.6)
	var r := World.region(game.pos.x, game.pos.z)
	if r != _region:
		if _region != "" and game.started: toast(r)
		_region = r
	_map.position = Vector2(size.x - 286, 42); _map.visible = game.started; (_map.material as ShaderMaterial).set_shader_parameter("centre", Vector2(game.pos.x, game.pos.z))
	var here := game.here()
	if here and here != _here: var m := _map.material as ShaderMaterial; var a := here.plan_rect; m.set_shader_parameter("plan", here.plan_tex); m.set_shader_parameter("area", Vector4(a.position.x, a.position.y, a.size.x, a.size.y))
	_here = here; queue_redraw(); _over.queue_redraw(); _over.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if game.page == "pick" else CanvasItem.TEXTURE_FILTER_PARENT_NODE

static func _txt(on: Control, font: Font, p: Vector2, s: String, px: int, c: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	on.draw_string_outline(font, p, s, align, width, px, maxi(6, px / 4), Color(INK, c.a)); on.draw_string(font, p, s, align, width, px, c)
static func _mid(on: Control, font: Font, p: Vector2, s: String, px: int, c: Color) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x; _txt(on, font, Vector2(roundf(p.x - w / 2), p.y), s, px, c)

func _bar(frame: Texture2D, mask: Texture2D, p: Vector2, v: float, hi: Color, lo: Color) -> void:
	draw_texture(frame, p); v = clampf(v, 0.0, 1.0); var s := mask.get_size(); var w := (s.x - 16.0) * v
	for i in 2: draw_texture_rect_region(mask, Rect2(p + Vector2(0, s.y * 0.5 * i), Vector2(w, s.y * 0.5)), Rect2(0, s.y * 0.5 * i, w, s.y * 0.5), hi if i == 0 else lo)

## 지금 캐릭터의 그림
func _own(id: String, i := -1) -> Texture2D: i = game.who if i < 0 else i; return _tex[id if i == 0 else "%s_%d" % [id, i]]

func _draw() -> void:
	if not game.started: return
	# 상태
	_bar(_tex.ui_bar_hp, _tex.ui_bar_hp_fill, Vector2(122, 62), game.hp / game.max_hp(), Color("#e84a42"), Color("#b3242a")); _bar(_tex.ui_bar_mp, _tex.ui_bar_mp_fill, Vector2(122, 98), game.mp / game.max_mp(), Color("#5a9cf0"), Color("#2f62c4"))
	draw_rect(Rect2(128, 129, 176, 7), INK); draw_rect(Rect2(129, 130, 174.0 * game.xp / game.need_xp(), 5), Color("#e9c95d")); draw_texture(_own("ui_portrait"), Vector2(8, 14)); _mid(self, _small, Vector2(76, 162), str(game.lv), 20, CREAM)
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
		if s.s == 1 or s.s == 2: draw_circle(Vector2(28, y - 8), 7, INK); draw_circle(Vector2(28, y - 8), 5, Color("#7fd0c0")); _txt(self, _small, Vector2(52, y), ("%s (%d/%d)" % [d.t, s.got.size(), d.n] if s.s == 1 else d.back) if id in ["sheep", "herb", "cook"] else game.favors.line(id), 20, Color("#c8f4e8")); y += 30.0
	draw_texture(_tex.ic_potion, Vector2(size.x / 2 - 262, size.y - 128), Color.WHITE if game.potions > 0 else Color(0.4, 0.4, 0.4)); draw_texture(_tex.ui_skill, Vector2(size.x / 2 - 290, size.y - 156)); _txt(self, _bold, Vector2(size.x / 2 - 218, size.y - 62), str(game.potions), 24, CREAM); draw_texture(_tex.ui_key, Vector2(size.x / 2 - 282, size.y - 46)); _mid(self, _small, Vector2(size.x / 2 - 226, size.y - 22), "1 물약", 20, CREAM)
	var dish := game.craft.quick(); draw_circle(Vector2(size.x / 2 - 350, size.y - 92), 37, Color("#3a2a34")); draw_texture(_tex.ui_skill, Vector2(size.x / 2 - 414, size.y - 156)); draw_texture(_tex.ui_key, Vector2(size.x / 2 - 406, size.y - 46)); _mid(self, _small, Vector2(size.x / 2 - 350, size.y - 22), "2 요리", 20, CREAM)
	if dish != "": game.craft.icon(self, dish, Vector2(size.x / 2 - 374, size.y - 116), 2.0); _txt(self, _bold, Vector2(size.x / 2 - 342, size.y - 62), str(game.craft.have(dish)), 24, CREAM)
	var food: Dictionary = game.craft.food
	if food.id != "": game.craft.icon(self, food.id, Vector2(470, 56), 2.0); _txt(self, _small, Vector2(526, 78), Craft.RECIPES[food.id][4], 20, Color("#c8f4a8")); _txt(self, _small, Vector2(526, 103), "%d:%02d" % [int(food.t) / 60, int(food.t) % 60], 20, CREAM)
	var lord := game.lord()
	if lord:
		var w := 720.0; var x := size.x / 2 - w / 2; draw_rect(Rect2(x - 5, 61, w + 10, 26), INK); draw_rect(Rect2(x - 3, 63, w + 6, 22), Color("#b98850")); draw_rect(Rect2(x, 66, w, 16), INK); draw_rect(Rect2(x, 66, w * maxf(0.0, lord.e.hp / lord.e.d.hp), 16), Color("#d8403a")); draw_rect(Rect2(x, 66, w * maxf(0.0, lord.e.hp / lord.e.d.hp), 6), Color("#f47a5c")); _mid(self, _bold, Vector2(size.x / 2, 50), lord.name, 24, CREAM)
	_txt(self, _small, Vector2(18, size.y - 24), "F1 조작 안내 · C 장비 · V 몸짓", 20, CREAM)
	if game.gear.unseen: _txt(self, _small, Vector2(330, size.y - 24), "새 장비!", 20, Color("#ffd94a"))
	_skills()

## 여섯 원소. 짧게 누르면 작은 마법, 길게 누르면 큰 마법
func _elements() -> void:
	var mg := game.magic; var x := size.x / 2 + 262
	for i in 6:
		var k: String = Magic.KINDS[i]; var d: Dictionary = Magic.INFO[k]; var c := Vector2(x + i * 78, size.y - 84); var on: bool = mg.held == k; var low: bool = game.mp < d.mp
		draw_circle(c, 33, INK); draw_circle(c, 30, Color("#fff0b8") if on else Color("#b98850") if mg.last == k else Color("#6a5238")); draw_circle(c, 26, Color("#1b2430")); _glyph(k, c, Color(d.c).darkened(0.55 if low else 0.0)); var cd: float = mg.cds[k]
		if cd > 0.0:
			var pts := PackedVector2Array([c])
			for n in 25: pts.append(c + Vector2.from_angle(-PI / 2 - TAU * minf(1.0, cd / d.cd) * n / 24) * 26)
			if cd > 0.05: draw_colored_polygon(pts, Color(0.02, 0.02, 0.04, 0.72))
		if on: draw_arc(c, 30, -PI / 2, -PI / 2 + TAU * minf(1.0, mg.charge / Magic.HOLD), 30, Color.WHITE, 5)
		_mid(self, _bold, c + Vector2(0, 54), str(i + 3), 20, CREAM)
	if mg.label_t > 0.0:
		var a := minf(1.0, mg.label_t * 2.0); draw_rect(Rect2(36, 300, 5, 34), Color(0.5, 0.95, 1.0, a)); _txt(self, _bold, Vector2(52, 327), mg.label, 28, Color(CREAM, a))

func _glyph(k: String, c: Vector2, col: Color) -> void:
	var poly := func(a: Array, q := col) -> void: draw_colored_polygon(PackedVector2Array(a.map(func(p: Vector2) -> Vector2: return c + p)), q)
	match k:
		"water": draw_circle(c + Vector2(0, 5), 11, col); poly.call([Vector2(-10, 1), Vector2(0, -17), Vector2(10, 1)]); draw_arc(c + Vector2(0, 5), 6, 0.3, 1.6, 8, Color.WHITE, 2.5)
		"ice": for i in 3: var v := Vector2.from_angle(PI / 2 + i * PI / 3) * 17; draw_line(c - v, c + v, col, 4); for s: float in [-1.0, 1.0]: draw_line(c + v * 0.55 * s, c + v * 0.9 * s + v.orthogonal() * 0.28, col, 3); draw_line(c + v * 0.55 * s, c + v * 0.9 * s - v.orthogonal() * 0.28, col, 3)
		"fire": poly.call([Vector2(-12, 6), Vector2(-9, -5), Vector2(-4, 0), Vector2(1, -18), Vector2(6, -4), Vector2(10, -8), Vector2(12, 6), Vector2(6, 15), Vector2(-6, 15)]); poly.call([Vector2(-5, 9), Vector2(1, -3), Vector2(6, 9), Vector2(1, 14)], Color("#ffe48a") if col.v > 0.6 else col)
		"wind": for i in 3: var y := -9.0 + i * 9.0; var w: float = [13.0, 16.0, 10.0][i]; draw_line(c + Vector2(-w, y), c + Vector2(w - 5, y), col, 3.5); draw_arc(c + Vector2(w - 5, y - 4), 4, -PI / 2, PI / 2, 8, col, 3.5)
		"earth": poly.call([Vector2(-17, 13), Vector2(-8, -6), Vector2(-3, 2), Vector2(4, -15), Vector2(17, 13)]); draw_polyline(PackedVector2Array([c + Vector2(4, -10), c + Vector2(1, -1), c + Vector2(6, 4), c + Vector2(2, 13)]), Color("#3a2618"), 3)
		"bolt": poly.call([Vector2(3, -18), Vector2(-11, 3), Vector2(-1, 3)]); poly.call([Vector2(-4, 18), Vector2(11, -4), Vector2(0, -4)])

func _skills() -> void:
	_elements()
	var cx := size.x / 2; var y := size.y - 92; draw_line(Vector2(cx - 118, y + 62), Vector2(cx + 136, y + 62), INK, 7); draw_line(Vector2(cx - 118, y + 62), Vector2(cx + 136, y + 62), Color("#b98850"), 3)
	for q: Array in [["q", cx - 118, y, 1.0], ["r", cx, y, 1.0], ["t", cx + 128, y - 10, 1.18]]:
		var c := Vector2(q[1], q[2]); var s: Dictionary = game.kit()[q[0]]; var k: float = q[3]; var ic: Texture2D = _own("ic_" + q[0]); var low: bool = game.mp < s.mp; var sz := Vector2(84, 84) * k
		draw_texture_rect(ic, Rect2(c - sz / 2, sz), false, Color(0.45, 0.45, 0.55) if low else Color.WHITE); var cd: float = game.cds[q[0]]
		if cd > 0.0:
			var pts := PackedVector2Array([c]); var n := 40; var f: float = cd / s.cd
			for i in n + 1: pts.append(c + Vector2.from_angle(-PI / 2 - TAU * f * i / n) * sz.x * 0.49)
			draw_colored_polygon(pts, Color(0.02, 0.02, 0.04, 0.72))
		var fr: Texture2D = _tex.ui_skill_big if k > 1.0 else _tex.ui_skill; draw_texture(fr, c - fr.get_size() / 2)
		if cd > 0.0: _mid(self, _bold, c + Vector2(0, 13), "%.1f" % cd, 36, CREAM)
		var kp := Vector2(c.x - 56, y + 46); draw_texture(_tex.ui_key, kp); _txt(self, _small, kp + Vector2(22, 24), String(q[0]).to_upper(), 20, CREAM); var dp := kp + Vector2(52, 17); draw_colored_polygon(PackedVector2Array([dp + Vector2(0, -8), dp + Vector2(5, 2), dp + Vector2(0, 7), dp + Vector2(-5, 2)]), Color("#6ab8ff")); _txt(self, _small, kp + Vector2(61, 24), str(s.mp), 20, CREAM)

func _draw_over() -> void:
	if fade > 0.0: _over.draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.02, 0.03, minf(1.0, fade * 1.3)))
	if game.started: _map_marks(); _world_marks()
	if _toast_t > 0.0 and game.started: _mid(_over, _bold, Vector2(size.x / 2, size.y * 0.25), _toast, 36, Color(1.0, 0.92, 0.7, minf(1.0, _toast_t * 2.0)))
	if game.talk_lines:
		var r := Rect2(size.x / 2 - 430, size.y - 370, 860, 180); _over.draw_style_box(_panel, r); _txt(_over, _bold, r.position + Vector2(38, 50), game.talk_name, 24, Color("#ffd98a")); _over.draw_multiline_string(_bold, r.position + Vector2(38, 92), game.talk_lines[0], HORIZONTAL_ALIGNMENT_LEFT, 784, 24, 2, CREAM); _txt(_over, _small, r.position + Vector2(660, 156), "E 예 · X 아니요" if game.talk_ask and game.talk_lines.size() == 1 else "E · 클릭", 20, Color("#c9b898"))
	if game.craft.active() and not game.talk_lines: game.craft.draw(self)
	if not game.started and game.page == "pick": _draw_pick()
	elif _title > 0.0 and not (game.started and _picked): _draw_title(_title)
	_picked = game.page == "pick"
	if game.started: game.cheer.draw(self)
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
	_over.draw_texture(_tex.ui_plate, Vector2(size.x - 284, 330)); _mid(_over, _small, Vector2(size.x - 150, 361), "%s · %s" % [_region, _here.label if _here else game.weather.title()], 20, CREAM)

func _world_marks() -> void:
	var cam := game.cam
	for e in game.mobs:
		if e.dead > 0.0 or e.hp >= e.d.hp or e.boss: continue
		var at: Vector3 = e.a.position + Vector3.UP * (e.d.h + 0.25)
		if cam.is_position_behind(at): continue
		var p := cam.unproject_position(at).round(); _over.draw_rect(Rect2(p - Vector2(36, 5), Vector2(72, 10)), INK); _over.draw_rect(Rect2(p - Vector2(34, 3), Vector2(68.0 * maxf(0.0, e.hp / e.d.hp), 6)), Color("#f0483c"))
	if game.grove.seed > 0.0: # 빛 씨앗이 꺼질 때까지 남은 시간
		var p := cam.unproject_position(game.hero.position + Vector3.UP * 3.05).round(); var f := game.grove.seed / Grove.SEED; _over.draw_rect(Rect2(p - Vector2(54, 8), Vector2(108, 16)), INK); _over.draw_rect(Rect2(p - Vector2(50, 4), Vector2(100.0 * f, 8)), Color("#ffd94a") if f > 0.3 else Color("#ff7a50"))
	if game.favors.soup > 0.0: # 수프가 식을 때까지 남은 시간
		var p := cam.unproject_position(game.hero.position + Vector3.UP * 3.05).round(); var f := game.favors.soup / Favors.SOUP; _over.draw_rect(Rect2(p - Vector2(54, 8), Vector2(108, 16)), INK); _over.draw_rect(Rect2(p - Vector2(50, 4), Vector2(100.0 * f, 8)), Color("#ffb050") if f > 0.3 else Color("#ff6a50")); _mid(_over, _small, p + Vector2(0, -14), "수프 %d초" % ceili(game.favors.soup), 20, CREAM)
	var note := game.favors.board_sign(); var board := Vector3(Favors.BOARD.x, game.world.height(Favors.BOARD.x, Favors.BOARD.y) + 2.5, Favors.BOARD.y)
	if note != "" and not cam.is_position_behind(board) and board.distance_to(game.pos) < 24.0: _mid(_over, _bold, cam.unproject_position(board) + Vector2(0, sin(_t * 4.0) * 4.0), note, 48, Color("#9ae8d8"))
	for id: String in game.folk.at: # 할 말이 있는 주민 머리 위 표시
		var sign: String = game.sign_of(id); var q: Vector2 = game.folk.at[id]; var a3 := Vector3(q.x, game.world.floor_y(q.x, q.y) + (2.4 if id == "sori" else 3.0), q.y)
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
	var list := game.choices()
	for i in list.size(): var on := i == game.menu; _mid(_over, _bold, c + Vector2(0, 120 + i * 62), ("▶ %s ◀" % list[i]) if on else list[i], 36, Color(1.0, 0.9, 0.65, a) if on else Color(0.86, 0.84, 0.78, a * 0.85))
	_mid(_over, _small, c + Vector2(0, 340), "위아래로 고르고 Enter · 마우스 클릭 · F1 조작 안내 · F11 전체 화면", 20, Color(CREAM, a))

# ── 캐릭터 고르기 ─────────────────────────────
func _frame() -> Rect2: return Rect2(size / 2 - Vector2(840, 470), Vector2(1680, 940))
func _card(i: int) -> Rect2: return Rect2(_frame().position + Vector2(44 + i % 4 * 228, 112 + i / 4 * 372), Vector2(214, 356))
func _go() -> Rect2: return Rect2(_frame().position + Vector2(1190, 850), Vector2(446, 62))
func _back() -> Rect2: return Rect2(_frame().position + Vector2(980, 850), Vector2(196, 62))

## 마우스가 가리키는 것: 첫 화면은 메뉴 번호, 고르기 화면은 카드 0~7, 시작 8, 뒤로 9
func page_at(p: Vector2) -> int:
	if game.page == "title":
		for i in game.choices().size():
			if Rect2(size / 2 + Vector2(-220, 78 + i * 62), Vector2(440, 60)).has_point(p): return i
		return -1
	for i in 8:
		if _card(i).has_point(p): return i
	return 8 if _go().has_point(p) else 9 if _back().has_point(p) else -1

func _doll(i: int, foot: Vector2, k: float, col: int, row: int) -> void:
	k *= Heroes.px(i) / 0.036 * 0.88; var n: float = Heroes.LIST[i].cell; if not _tex.has("doll_%d" % i): _tex["doll_%d" % i] = load("res://art/hero%s_s.webp" % ("" if i == 0 else "_%d" % i))
	var c: float = _tex["doll_%d" % i].get_height() / 8.0; _over.draw_texture_rect_region(_tex["doll_%d" % i], Rect2(foot - Vector2(n / 2, n - 0.18 / Heroes.px(i)) * k, Vector2(n, n) * k), Rect2(Vector2(col, row) * c, Vector2(c, c)))

func _draw_pick() -> void:
	var f := _frame(); var h: Dictionary = Heroes.LIST[game.pick]; _over.draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.04, 0.03, 0.62)); _over.draw_style_box(_panel, f); _txt(_over, _bold, f.position + Vector2(46, 78), "누구와 떠날까요?", 48, Color("#ffd98a"))
	if game.renew: _txt(_over, _small, f.position + Vector2(470, 74), "처음부터 다시 시작합니다. 지난 기록은 따로 보관됩니다.", 20, Color("#ffb09a"))
	for i in 8:
		var r := _card(i); var on := i == game.pick; _over.draw_rect(r, Color("#ffd98a") if on else Color("#4a382c")); _over.draw_rect(r.grow(-4), Color("#5f8052") if on else Color("#35402f")); _over.draw_rect(Rect2(r.position + Vector2(4, 272), Vector2(206, 80)), Color("#2a1e18"))
		var t := fmod(_t, 3.0); var col := int(_t * 1.6 + i * 0.5) % 2
		if on: col = 2 + int(_t * 9.0) % 6 if t < 1.8 else 9 if fmod(t, 0.4) < 0.2 else 8
		_over.draw_circle(r.position + Vector2(107, 250), 46, Color(0, 0, 0, 0.0)); _doll(i, r.position + Vector2(107, 258), 4.0, col, 1 if on else 0)
		_mid(_over, _bold, r.position + Vector2(107, 312), Heroes.LIST[i].name, 36, CREAM if on else Color("#d8ccb8")); _mid(_over, _small, r.position + Vector2(107, 340), Heroes.LIST[i].job, 20, BRASS if on else Color("#a89880"))
	var x := f.position.x + 980; var y := f.position.y; _over.draw_rect(Rect2(x, y + 112, 250, 330), Color("#4a382c")); _over.draw_rect(Rect2(x + 4, y + 116, 242, 322), Color("#5f8052")); _doll(game.pick, Vector2(x + 125, y + 418), 4.9, int(_t * 1.6) % 2, int(_t * 1.2) % 8)
	_txt(_over, _bold, Vector2(x + 274, y + 152), h.name, 48, CREAM); _txt(_over, _bold, Vector2(x + 274, y + 190), h.job, 24, BRASS)
	var bars := [["체력", h.hp / 1.6], ["기력", h.mp / 1.5], ["공격", _force(h)], ["속도", (h.spd - 0.6) / 0.6]]
	for i in 4: var b := Vector2(x + 274, y + 228 + i * 36); _txt(_over, _small, b + Vector2(0, 16), bars[i][0], 20, CREAM); _over.draw_rect(Rect2(b + Vector2(58, 0), Vector2(320, 18)), INK); _over.draw_rect(Rect2(b + Vector2(61, 3), Vector2(314 * clampf(bars[i][1], 0.05, 1.0), 12)), [Color("#e8584c"), Color("#5a9cf0"), Color("#f0a040"), Color("#8cd060")][i])
	_txt(_over, _small, Vector2(x + 274, y + 394), "공격 거리", 20, CREAM); _txt(_over, _small, Vector2(x + 372, y + 394), "멀리" if h.reach > 5.0 else "가까이 (조금 길게)" if h.reach > 3.0 else "가까이", 20, BRASS); _over.draw_multiline_string(_bold, Vector2(x, y + 484), h.desc, HORIZONTAL_ALIGNMENT_LEFT, 660, 24, 2, CREAM)
	for i in 3:
		var k: String = ["q", "r", "t"][i]; var p := Vector2(x, y + 556 + i * 92); _over.draw_texture_rect(_own("ic_" + k, game.pick), Rect2(p, Vector2(76, 76)), false); _txt(_over, _bold, p + Vector2(94, 32), "%s  %s" % [k.to_upper(), h[k].name], 24, Color("#ffd98a")); _txt(_over, _small, p + Vector2(94, 62), h[k].tip, 20, CREAM)
	for q: Array in [[_go(), "이 캐릭터로 시작  Enter", Color("#7a5a24")], [_back(), "뒤로  Esc", Color("#3c3028")]]: var r: Rect2 = q[0]; _over.draw_rect(r, BRASS if q[0] == _go() else Color("#8a7458")); _over.draw_rect(r.grow(-4), q[2]); _mid(_over, _bold, r.get_center() + Vector2(0, 9), q[1], 24, CREAM)
	_txt(_over, _small, f.position + Vector2(46, 890), "방향키나 마우스로 고릅니다. 나중에 첫 화면에서 진행을 지키며 바꿀 수도 있습니다.", 20, Color("#c9b898"))

## 평타의 초당 위력을 막대 길이로
func _force(h: Dictionary) -> float: return [1.0, 1.4, 1.25, 1.3, 0.85, 1.05, 2.2, 1.2][Heroes.LIST.find(h)] * h.atk * (1.0 + h.crit * 0.8) / h.cd / 4.3

func _draw_help() -> void:
	_over.draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.5)); var r := Rect2(size / 2 - Vector2(340, 338), Vector2(680, 676)); _over.draw_style_box(_panel, r); _txt(_over, _bold, r.position + Vector2(48, 66), "조작 안내", 36, Color("#ffd98a")); var y := 120.0
	for q: Array in [["W A S D", "이동"], ["Shift", "구르기 (공격을 피할 수 있음)"], ["왼쪽 클릭", "공격 (누르고 있으면 계속)"], ["Space", "가까운 적 공격"], ["Q · R · T", "%s · %s · %s" % [game.kit().q.name, game.kit().r.name, game.kit().t.name]], ["3 ~ 8", "원소 마법 (길게 누르면 큰 마법)"], ["E", "말 걸기, 낚시, 요리, 채집"], ["1 · 2 · I · C", "물약 · 요리 먹기 · 가방 · 장비"], ["F · G", "시점 회전 (휠 버튼 드래그도 됨)"], ["오른쪽 클릭", "마지막에 쓴 마법"], ["휠 · F11", "확대 · 전체 화면"], ["V · B", "몸짓 고르기 · 길동무 바꾸기"], ["F2 · F3", "계절 · 날씨 바꿔 보기"]]:
		_txt(_over, _bold, r.position + Vector2(48, y), q[0], 24, BRASS); _txt(_over, _bold, r.position + Vector2(240, y), q[1], 24, CREAM); y += 39.5
	_txt(_over, _small, r.position + Vector2(48, 646), "F1 또는 클릭으로 닫기", 20, Color("#c9b898"))
