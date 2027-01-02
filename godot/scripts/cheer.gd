class_name Cheer
extends Node3D
## 몸짓, 따라다니는 길동무, 도트 효과 그림. 그림은 tools/kit의 공개 도구들로 만들었다.

# 몸짓 그림 줄: 0 춤, 1 만세, 2 끄덕, 3 팔짱, 4 앉기, 5 낮잠, 6 먹기, 7 뽑기
const LIST := [["춤추기", 0], ["만세", 1], ["끄덕이기", 2], ["팔짱", 3], ["앉아 쉬기", 4], ["낮잠", 5], ["쓰다듬기", 7]]
const FPS := [9.0, 11.0, 9.0, 5.0, 4.0, 3.0, 8.0, 9.0]
const TURNS := [0, 2, 1, 0, 0, 0, 1, 1] # 되풀이 횟수. 0이면 움직일 때까지
const PETS := ["", "고양이", "강아지", "아기 돼지"]
# 효과 그림: 칸 너비, 높이, 발 자리 x, y, 장면 수, 한 장면(밀리초), 되풀이, 크기, 한 점을 몇 배로 키웠나
const FX := {
	"sleep": [40, 48, 12, 46, 30, 80, true, 0.03, 4], "hearts": [40, 40, 20, 23, 20, 80, true, 0.026, 4], "level": [64, 96, 32, 88, 20, 70, false, 0.034, 4], "coin": [32, 32, 16, 16, 10, 60, false, 0.02, 4], "heal": [46, 48, 23, 38, 13, 70, false, 0.042, 4],
	"chest": [72, 80, 36, 58, 18, 70, false, 0.034, 4], "glint": [48, 48, 24, 24, 16, 75, true, 0.02, 4], "splash": [112, 80, 56, 66, 22, 70, false, 0.024, 4], "sprout": [64, 56, 32, 48, 30, 55, false, 0.024, 4], "dust": [68, 32, 24, 28, 13, 45, false, 0.03, 4],
	"crit": [96, 80, 48, 40, 11, 45, false, 0.026, 4], "poof": [48, 48, 24, 28, 13, 60, false, 0.037, 4], "stun": [48, 32, 24, 16, 16, 75, true, 0.026, 4], "note": [48, 48, 24, 44, 8, 90, true, 0.03, 4], "bubble": [24, 24, 12, 23, 8, 90, true, 0.026, 4],
}
var g: Game; var row := -1; var t := 0.0; var menu := false; var pet := 1; var _pet: Actor; var _at := Vector3.ZERO; var _hop := 0.0; var _walk := 0.0; var _rest := 0.0; var _clock := 0.0
var _live: Array[Dictionary] = []; var _coins: Array[Dictionary] = []; var _loop := {}; var _bar: Array[Rect2] = []
var _icons: Texture2D = load("res://art/emo_icons.png"); var _gold: Texture2D = load("res://art/drop_coin.png")

func setup(game: Game) -> void: g = game; adopt(pet)

# ── 길동무 ───────────────────────────────────
func adopt(i: int) -> void:
	pet = posmod(i, PETS.size()); if _pet: _pet.queue_free(); _pet = null
	if pet == 0: return
	_pet = Actor.new().setup("pet_%d" % (pet - 1), Vector2i(64, 64), 0.0245); add_child(_pet); _at = _beside(Vector3(1.1, 0, 0.3)); _hop = 0.45
func next_pet() -> void:
	adopt(pet + 1); g.sfx.play("pick"); g.hud.toast("길동무: %s" % PETS[pet] if pet else "길동무가 쉬러 갔습니다"); g.save()
	if _pet: burst("poof", _place(_at)); _hold("bubble", _pet, 0.95, 2.2)
## 곁에 설 자리. 물이나 벽이면 주인공 바로 옆에 선다
func _beside(d: Vector3) -> Vector3:
	for v: Vector3 in [d, d.rotated(Vector3.UP, PI), d * 0.4]:
		var p := g.pos + v; var q := g.world.collide(p, 0.2); if Vector2(p.x - q.x, p.z - q.z).length() < 0.05: return p
	return g.pos
func _place(p: Vector3) -> Vector3: return Vector3(p.x, g.world.floor_y(p.x, p.z), p.z)
func _follow(dt: float) -> void:
	if _pet == null: return
	var d := Vector3(g.pos.x - _at.x, 0, g.pos.z - _at.z); var far := d.length(); var v := 0.0
	if far > 11.0: _at = _beside(Vector3(1.0, 0, 0.3)); far = 1.0
	elif far > (1.25 if _walk > 0.0 else 1.9): # 가까우면 기다리고, 멀어지면 뛰어서 따라온다
		v = clampf((far - 0.9) * 3.4, 1.2, 9.0); _at = g.world.collide(_at + d / far * v * dt, 0.2); _pet.facing = atan2(d.x, d.z)
	if v > 0.0 and far > 7.0: _hold("bubble", _pet, 0.95, 1.8) # 놓쳤다가 찾으면 반긴다
	_walk = _walk + dt * (4.0 + v * 1.9) if v > 0.0 else 0.0; _hop = maxf(0.0, _hop - dt); var col := int(_clock * 5.0) % 6
	if _hop > 0.0: col = 14 + int((0.45 - _hop) / 0.45 * 3.99)
	elif v > 0.0: col = 6 + int(_walk) % 8
	elif row == 0 or row == 1: _hop = 0.45 # 함께 들썩인다
	_pet.position = _pet.position.lerp(_place(_at), minf(1.0, dt * 18.0)) if _pet.position.distance_to(_at) < 4.0 else _place(_at); _pet.visible = not g.craft.mode in ["gear", "shop"]; _pet.show_frame(col, g.cam_yaw)

# ── 몸짓 ─────────────────────────────────────
func act(r: int, loud := false) -> void:
	if g.dead > 0.0 or not g.hero.can_emote(): return
	row = r; t = 0.0; _rest = 0.0
	if r == 7 and loud: # 길동무 쓰다듬기
		if _pet == null: row = -1; g.hud.toast("B 키로 길동무를 불러 보세요"); return
		var d := _at - g.pos; if Vector2(d.x, d.z).length() > 1.0: _at = _beside(Vector3(0.85, 0, 0.15).rotated(Vector3.UP, g.cam_yaw))
		_hop = 0.45; _hold("hearts", _pet, 0.8, 2.4); g.sfx.play("pick")
func stop() -> void:
	row = -1; for k: String in _loop.keys(): if not k in ["hearts", "bubble", "stun"]: _drop(k)
func toggle() -> void:
	if menu or not g.busy(): menu = not menu; g.sfx.play("talk")
func choose(i: int) -> void:
	menu = false
	if i < LIST.size() and not g.busy(): act(LIST[i][1], true)
func click(p: Vector2) -> void:
	for i in _bar.size(): if _bar[i].has_point(p): choose(i); return
	menu = false
## 주인공이 지금 보일 몸짓 칸. 없으면 -1
func pose(moving: bool, fighting: bool) -> int:
	if moving or fighting or g.dead > 0.0 or (g.craft.active() and row != 1):
		if row >= 0: stop()
		_rest = 0.0; if moving or fighting: menu = false
		return -1
	if row < 0: return -1
	var n := int(t * FPS[row])
	if TURNS[row] > 0 and n >= TURNS[row] * 10: stop(); return -1
	return Actor.EMO + row * 10 + n % 10

# ── 효과 그림 ─────────────────────────────────
func _sprite(id: String, size := 1.0) -> Sprite3D:
	var d: Array = FX[id]; var s := Sprite3D.new(); s.texture = load("res://art/px_%s.webp" % id); s.hframes = 8; s.vframes = maxi(1, roundi(s.texture.get_height() / float(d[1] * d[8]))); s.pixel_size = d[7] * size / d[8]; s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS; s.offset = Vector2(d[0] * 0.5 - d[2], d[3] - d[1] * 0.5) * d[8]; s.layers = 2; s.shaded = false; s.render_priority = 3; s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; return s
func burst(id: String, at: Vector3, size := 1.0) -> void:
	if _live.size() > 40: return
	var s := _sprite(id, size); add_child(s); s.position = at + g.cam.global_basis.z * 0.55; _live.append({"s": s, "id": id, "t": 0.0})
func _hold(id: String, on: Node3D, up: float, life := 1e9) -> void: # 되풀이하며 따라다니는 효과
	if _loop.has(id): _loop[id].life = life; return
	var s := _sprite(id); add_child(s); _loop[id] = {"s": s, "on": on, "up": up, "t": 0.0, "life": life}
func _drop(id: String) -> void: if _loop.has(id): _loop[id].s.queue_free(); _loop.erase(id)
## 쓰러진 몬스터에게서 금화가 튀어 올랐다가 주인공에게 날아온다
func coins(at: Vector3, n: int) -> void:
	burst("poof", at + Vector3.UP * 0.5)
	for i in clampi(n, 1, 6):
		var s := Sprite3D.new(); s.texture = _gold; s.hframes = 3; s.frame = 0 if i < n - 3 or n < 5 else 1 + i % 2; s.pixel_size = 0.0066; s.billboard = BaseMaterial3D.BILLBOARD_ENABLED; s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS; s.layers = 2; s.shaded = false; add_child(s); s.position = at + Vector3.UP * 0.6
		var a := randf() * TAU; _coins.append({"s": s, "v": Vector3(cos(a) * randf_range(1.0, 2.2), randf_range(4.5, 6.5), sin(a) * randf_range(1.0, 2.2)), "t": -i * 0.05, "floor": g.world.floor_y(at.x, at.z) + 0.16})

func tick(dt: float) -> void:
	_clock += dt; t += dt; _follow(dt)
	if g.started and not g.busy() and row < 0 and g.nearest(10.0).is_empty(): # 가만히 두면 앉아 쉬고, 더 두면 존다
		_rest += dt
		if _rest > 20.0: act(4)
	elif row == 4 and t > 45.0: act(5)
	elif row >= 4 and row <= 5 and not g.nearest(5.0).is_empty(): stop()
	elif row < 0: _rest = 0.0
	if row == 0: _hold("note", g.hero, 1.75)
	else: _drop("note")
	if row == 5: _hold("sleep", g.hero, 0.75)
	else: _drop("sleep")
	for e in _live.duplicate():
		var d: Array = FX[e.id]; e.t += dt; var n := int(e.t * 1000.0 / d[5])
		if n >= d[4]: e.s.queue_free(); _live.erase(e)
		else: e.s.frame = n
	for k: String in _loop.keys():
		var e: Dictionary = _loop[k]; var d: Array = FX[k]; e.t += dt
		if e.t > e.life or not is_instance_valid(e.on): _drop(k); continue
		e.s.frame = int(e.t * 1000.0 / d[5]) % int(d[4]); e.s.position = e.on.position + Vector3.UP * e.up + g.cam.global_basis.z * 0.5 + g.cam.global_basis.x * (0.55 if k == "hearts" and row == 7 else 0.0) # 쓰다듬는 얼굴을 가리지 않게
	for c in _coins.duplicate():
		c.t += dt; if c.t < 0.0: continue
		var s: Sprite3D = c.s
		if c.t < 0.75:
			c.v.y -= 17.0 * dt; s.position += c.v * dt
			if s.position.y < c.floor: s.position.y = c.floor; c.v = Vector3(c.v.x * 0.5, absf(c.v.y) * 0.45, c.v.z * 0.5)
		else:
			var to: Vector3 = g.hero.position + Vector3.UP * 0.9; s.position = s.position.lerp(to, minf(1.0, dt * (4.0 + (c.t - 0.75) * 16.0)))
			if s.position.distance_to(to) < 0.35 or c.t > 2.0: burst("coin", s.position, 0.8); s.queue_free(); _coins.erase(c)
	for e in g.mobs: # 어질어질한 몬스터
		var k := "stun"; if e.dead <= 0.0 and not e.hide and e.get("daze", 0.0) > 0.45 and not _loop.has(k): _hold(k, e.a, e.d.h + 0.25, 0.9)

# ── 화면 ─────────────────────────────────────
func draw(h: Hud) -> void:
	if not menu: return
	var o := h._over; var n := LIST.size(); var r := Rect2(h.size.x / 2 - n * 54.0, h.size.y - 356, n * 108.0, 152); o.draw_style_box(h._panel, r.grow(16)); _bar.clear()
	for i in n:
		var q := Rect2(r.position + Vector2(i * 108 + 4, 0), Vector2(100, 148)); _bar.append(q); o.draw_rect(q, Color(0, 0, 0, 0.28)); var col := i if i < 6 else 5 + maxi(1, pet)
		o.draw_texture_rect_region(_icons, Rect2(q.position + Vector2(10, 10), Vector2(80, 80)), Rect2(col * 64, g.who * 64, 64, 64), Color.WHITE if i < 6 or pet > 0 else Color(0.4, 0.4, 0.4)); h._mid(o, h._small, q.position + Vector2(50, 112), LIST[i][0], 18, Hud.CREAM); h._mid(o, h._bold, q.position + Vector2(50, 138), str(i + 1), 20, Hud.BRASS)
