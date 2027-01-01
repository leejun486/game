class_name Boss
extends RefCounted
## 등성이의 주인 바람뿔. 붉은 표시가 뜬 자리를 벗어나면 모든 공격을 피할 수 있다.

const HOME := Vector2(2, -54)
var home := HOME; var name := "등성이의 주인 바람뿔"; var reach := 13.0
var g: Game
var e: Dictionary
var _state := "sleep"
var _t := 0.0
var _rest := 1.5
var _dir := Vector3.FORWARD
var _hit := false
var _marks: Array[Dictionary] = []
var _disc: ImageTexture
var _lane: ImageTexture

func _init(game: Game) -> void:
	g = game; _disc = _paint(true); _lane = _paint(false)

static func _paint(disc: bool) -> ImageTexture:
	var im := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var q := Vector2(x - 31.5, y - 31.5) / 32.0; var r := q.length() if disc else maxf(absf(q.x), absf(q.y))
			if r < 1.0: im.set_pixel(x, y, Color(1.0, 0.16, 0.1, 0.95 if r > 0.9 else 0.36))
	return ImageTexture.create_from_image(im)

func awake() -> bool: return _state != "sleep" and e.dead <= 0.0
func wake() -> void: if _state == "sleep": _state = "chase"; _rest = 1.2

func _mark(p: Vector3, size: Vector2, yaw: float, life: float, disc: bool) -> Dictionary:
	var d := Decal.new(); d.size = Vector3(size.x, 5, size.y); d.texture_albedo = _disc if disc else _lane; d.texture_emission = d.texture_albedo; d.emission_energy = 1.3; d.cull_mask = 1; d.upper_fade = 0.01; d.lower_fade = 0.01; d.position = Vector3(p.x, g.world.height(p.x, p.z), p.z); d.rotation.y = yaw; g.add_child(d)
	var m := {"d": d, "t": life, "p": p, "r": size.x / 2}; _marks.append(m); return m

func _clear() -> void:
	for m in _marks: m.d.queue_free()
	_marks.clear()

func reset() -> void: _clear(); _state = "sleep"; e.hp = float(e.d.hp); e.p = Vector3(home.x, 0, home.y); e.face = 0.0

func fell() -> void: _clear(); g.fx.burst(e.a.position + Vector3.UP * 1.2, 120, "#9ffff0", {"glow": 2.4, "up": 8.0, "spd": 6.0, "life": 1.6, "g": 2.0}); g._shake = 0.5; g.sfx.play("boom")

func tick(dt: float) -> void:
	var a: Actor = e.a; var to := Vector2(g.pos.x - e.p.x, g.pos.z - e.p.z); var d := to.length(); _t += dt; e.t += dt; var col := int(e.t * 1.6) % 2; var half: bool = e.hp < e.d.hp * 0.5
	if _state == "sleep":
		if d < 13.0 and g.dead <= 0.0: _state = "chase"; _rest = 1.2; g.hud.toast("등성이의 주인, 바람뿔"); g.sfx.play("roar")
	elif g.dead > 0.0 or Vector2(g.pos.x, g.pos.z).distance_to(home) > 30.0: reset()
	match _state:
		"chase":
			e.face = lerp_angle(e.face, atan2(to.x, to.y), minf(1.0, dt * 4.0)); _rest -= dt
			if d > 3.0: e.p += Vector3(sin(e.face), 0, cos(e.face)) * 2.6 * dt; col = 2 + int(e.t * 6.0) % 4
			if _rest < 0.0:
				_t = 0.0; _hit = false
				if half and randf() < 0.35: _state = "rocks"; for i in 5: var o := Vector2.from_angle(randf() * TAU) * (0.0 if i == 0 else randf_range(1.5, 5.0)); _mark(Vector3(g.pos.x + o.x, 0, g.pos.z + o.y), Vector2(3.4, 3.4), 0.0, 1.05 + i * 0.16, true)
				elif d > 5.0: _state = "aim"; _dir = Vector3(to.x, 0, to.y).normalized(); e.face = atan2(_dir.x, _dir.z); _mark(e.p + _dir * 7.0, Vector2(3.2, 14.0), e.face, 0.95, false)
				else: _state = "rear"; _mark(e.p, Vector2(9.6, 9.6), 0.0, 1.05, true)
		"aim":
			col = 6
			if fmod(_t, 0.12) < dt: g.fx.burst(e.a.position - _dir * 1.2, 3, "#b8a078", {"up": 1.6, "size": 0.14})
			if _t > 0.95: _state = "charge"; _t = 0.0; g.sfx.play("roll")
		"charge":
			col = 2 + int(e.t * 16.0) % 4 if _t < 0.3 else 7; e.p += _dir * 20.0 * dt; g.fx.burst(e.a.position + Vector3.UP * 0.2, 2, "#c8b088", {"up": 2.0, "size": 0.16})
			if not _hit and d < 2.0: _hit = true; g.hurt(roundi(e.d.dmg * randf_range(0.95, 1.15)))
			if _t > 0.62: _state = "chase"; _rest = 1.3 if half else 1.8
		"rear":
			col = 8
			if _t > 1.05:
				_state = "land"; _t = 0.0; g._shake = 0.4; g.sfx.play("boom"); g.fx.burst(e.a.position + Vector3.UP * 0.2, 60, "#bfa67c", {"spd": 9.0, "up": 3.0, "size": 0.2})
				if d < 4.8: g.hurt(roundi(e.d.dmg * randf_range(0.9, 1.1)))
		"land":
			col = 9
			if _t > 0.6: _state = "chase"; _rest = 1.2 if half else 1.7
		"rocks":
			col = 8 if _t < 0.9 else 9
			if _t > 1.9: _state = "chase"; _rest = 1.2
	for m: Dictionary in _marks.duplicate():
		m.t -= dt; (m.d as Decal).modulate.a = 0.65 + 0.35 * sin(m.t * 22.0)
		if m.t <= 0.0:
			if _state == "rocks" or m.r < 2.0:
				if m.r < 2.0 and m.d.size.x == m.d.size.z:
					g.fx.burst(Vector3(m.p.x, g.world.height(m.p.x, m.p.z) + 0.3, m.p.z), 26, "#8d979c", {"spd": 4.0, "up": 5.0, "size": 0.24}); g.sfx.play("hit")
					if Vector2(g.pos.x - m.p.x, g.pos.z - m.p.z).length() < m.r + 0.1: g.hurt(roundi(e.d.dmg * 0.7))
			m.d.queue_free(); _marks.erase(m)
	_rest_at(dt, a, col)

func _rest_at(dt: float, a: Actor, col: int) -> void:
	e.k = Vector3.ZERO; e.p = g.world.collide(e.p, 1.1); a.position = Vector3(e.p.x, g.world.height(e.p.x, e.p.z), e.p.z); a.facing = e.face; e.hit = maxf(0.0, e.hit - dt * 8.0); a.flash(e.hit * 0.35); a.show_frame(col, g.cam_yaw)
