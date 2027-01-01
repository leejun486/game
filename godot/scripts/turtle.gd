class_name Turtle
extends Boss
## 물길의 주인 돌거북. 껍데기로 들어가 세 번 미끄러지고, 발밑에서 물기둥을 올리고, 갈라진 물살을 뿜는다.

var _n := 0
var _called := false

func _init(game: Game) -> void: super(game); home = Deep.ARENA; name = "물길의 주인 돌거북"; reach = 15.0
func reset() -> void: super(); _called = false

func _beam(dir: Vector3, life: float, wide := 2.0) -> void: _mark(e.p + dir * 8.0, Vector2(wide, 16.0), atan2(dir.x, dir.z), life, false)
func _aim() -> void:
	_dir = Vector3(g.pos.x - e.p.x, 0, g.pos.z - e.p.z).normalized(); _state = "aim"; _t = 0.0; _hit = false; _beam(_dir, 0.9, 3.2)

func tick(dt: float) -> void:
	var a: Actor = e.a; var to := Vector2(g.pos.x - e.p.x, g.pos.z - e.p.z); var d := to.length(); _t += dt; e.t += dt; var col := int(e.t * 1.4) % 2; var half: bool = e.hp < e.d.hp * 0.5
	if _state == "sleep":
		if d < 11.0 and g.dead <= 0.0: _state = "chase"; _rest = 1.4; g.hud.toast(name); g.sfx.play("roar")
	elif g.dead > 0.0 or Vector2(g.pos.x, g.pos.z).distance_to(home) > 24.0: reset()
	if half and not _called and _state == "chase": _called = true; g.hud.toast("돌거북이 물방울이를 불러낸다"); g.sfx.play("roar"); for s: float in [-1.0, 1.0]: g._spawn("slime", home + Vector2(s * 7.0, 3.0)); g.mobs[-1].state = "chase"; g.mobs[-1].once = true; g.fx.burst(g.mobs[-1].p + Vector3.UP * 0.4, 24, "#8fdcff", {"up": 4.0, "glow": 1.5})
	match _state:
		"chase":
			e.face = lerp_angle(e.face, atan2(to.x, to.y), minf(1.0, dt * 2.6)); _rest -= dt
			if d > 3.4: e.p += Vector3(sin(e.face), 0, cos(e.face)) * e.d.speed * dt; col = 2 + int(e.t * 5.0) % 4
			if _rest < 0.0:
				_t = 0.0; _hit = false; _n = 0; var r := randf()
				if d < 4.2 and r < 0.6: _state = "rear"; _mark(e.p, Vector2(10.4, 10.4), 0.0, 1.1, true)
				elif r < 0.45: _n = 3 if half else 2; _aim(); g.sfx.play("roll")
				elif r < 0.75: _state = "geyser"
				else:
					_state = "spray"; _dir = Vector3(to.x, 0, to.y).normalized(); e.face = atan2(_dir.x, _dir.z)
					for i in 5: _beam(_dir.rotated(Vector3.UP, (i - 2) * 0.62), 1.15)
		"aim":
			col = 6; a.lift(absf(sin(_t * 30.0)) * 0.06)
			if _t > 0.9: _state = "slide"; _t = 0.0; a.lift(0.0); g.sfx.play("boom", 0.6)
		"slide":
			col = 7; e.face += dt * 22.0; e.p += _dir * 21.0 * dt; g.fx.burst(e.a.position + Vector3.UP * 0.1, 3, "#a8e4f8", {"up": 2.2, "size": 0.14, "glow": 1.2})
			if not _hit and d < 2.1: _hit = true; g.hurt(roundi(e.d.dmg * randf_range(0.9, 1.1)))
			if _t > 0.62:
				_n -= 1
				if _n > 0: _aim()
				else: _state = "land"; _t = 0.0
		"rear":
			col = 8
			if _t > 1.1:
				_state = "land"; _t = 0.0; g._shake = 0.4; g.sfx.play("boom"); g.fx.burst(e.a.position + Vector3.UP * 0.2, 70, "#a8d8e4", {"spd": 9.0, "up": 3.0, "size": 0.2})
				if d < 5.2: g.hurt(roundi(e.d.dmg * randf_range(0.9, 1.1)))
		"land":
			col = 9
			if _t > 0.7: _state = "chase"; _rest = 1.1 if half else 1.6
		"geyser":
			col = 8 if fmod(_t, 0.5) < 0.25 else 0
			if _n < (7 if half else 5) and _t > _n * 0.42: _n += 1; _mark(g.pos, Vector2(3.6, 3.6), 0.0, 1.0, true)
			if _t > 4.0: _state = "chase"; _rest = 0.9
		"spray":
			col = 8 if _t < 1.0 else 9
			if _t > 1.15 and not _hit:
				_hit = true; g.sfx.play("splash"); g.sfx.play("boom", 0.6); g._shake = 0.25
				for i in 5:
					var v := _dir.rotated(Vector3.UP, (i - 2) * 0.62); for k in 60: g.fx.burst(e.p + v * (1.4 + k * 0.24) + v.cross(Vector3.UP) * randf_range(-0.9, 0.9), 2, "#4cc0ec" if k % 3 else "#d8f6ff", {"spd": 1.5, "up": 3.6, "size": 0.15, "glow": 1.2})
					var o := Vector3(g.pos.x - e.p.x, 0, g.pos.z - e.p.z)
					if o.dot(v) > 0.0 and absf(o.cross(v).y) < 1.1: g.hurt(roundi(e.d.dmg * 0.85))
			if _t > 1.8: _state = "chase"; _rest = 1.0 if half else 1.5
	for m: Dictionary in _marks.duplicate():
		m.t -= dt; (m.d as Decal).modulate.a = 0.65 + 0.35 * sin(m.t * 22.0)
		if m.t > 0.0: continue
		if m.d.size.x == m.d.size.z and m.r < 2.0:
			for k in 8: g.fx.burst(m.p + Vector3(0, k * 0.35, 0), 6, "#b8f0ff", {"spd": 1.4, "up": 6.0, "size": 0.2, "glow": 1.3})
			g.sfx.play("splash")
			if Vector2(g.pos.x - m.p.x, g.pos.z - m.p.z).length() < m.r + 0.1: g.hurt(roundi(e.d.dmg * 0.7))
		m.d.queue_free(); _marks.erase(m)
	_rest_at(dt, a, col)
