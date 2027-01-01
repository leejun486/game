class_name Treant
extends Boss
## 뿌리의 주인 천년고목. 발밑에서 뿌리를 솟게 하고, 땅속으로 파고들었다가 덮치고, 틈이 있는 뿌리 고리를 두른다.

var _n := 0
var _called := false

func _init(game: Game) -> void: super(game); home = Grove.ARENA; name = "뿌리의 주인 천년고목"; reach = 15.0
func reset() -> void: super(); _called = false; e.hide = false
func fell() -> void: super(); e.hide = false; g.fx.burst(e.a.position + Vector3.UP * 3.0, 160, "#ff8a5a", {"glow": 1.4, "up": 5.0, "spd": 7.0, "life": 2.4, "g": 1.6, "size": 0.14})

func _root(p: Vector3, size: float, life: float, kind := "root") -> void: var m := _mark(p, Vector2(size, size), 0.0, life, true); m.kind = kind

func tick(dt: float) -> void:
	var a: Actor = e.a; var to := Vector2(g.pos.x - e.p.x, g.pos.z - e.p.z); var d := to.length(); _t += dt; e.t += dt; var col := int(e.t * 1.4) % 2; var half: bool = e.hp < e.d.hp * 0.5
	if _state == "sleep":
		if d < 11.5 and g.dead <= 0.0: _state = "chase"; _rest = 1.5; g.hud.toast(name); g.sfx.play("roar")
	elif g.dead > 0.0 or Vector2(g.pos.x, g.pos.z).distance_to(home) > 22.0: reset()
	if half and not _called and _state == "chase":
		_called = true; g.hud.toast("천년고목이 등불 도깨비를 불러낸다"); g.sfx.play("roar")
		for s: float in [-1.0, 1.0]: g._spawn("wisp", home + Vector2(s * 7.0, 2.0)); g.mobs[-1].state = "chase"; g.mobs[-1].once = true; g.fx.burst(g.mobs[-1].p + Vector3.UP * 0.6, 24, "#ffb050", {"up": 4.0, "glow": 1.8})
	match _state:
		"chase":
			e.face = lerp_angle(e.face, atan2(to.x, to.y), minf(1.0, dt * 3.0)); _rest -= dt
			if d > 3.2: e.p += Vector3(sin(e.face), 0, cos(e.face)) * e.d.speed * dt; col = 2 + int(e.t * 5.0) % 4
			if _rest < 0.0:
				_t = 0.0; _hit = false; _n = 0; var r := randf()
				if d < 4.6 and r < 0.5: _state = "slam"; _dir = Vector3(to.x, 0, to.y).normalized(); e.face = atan2(_dir.x, _dir.z); _root(e.p + _dir * 2.4, 7.2, 1.0, "slam")
				elif r < 0.38: _state = "roots"
				elif r < 0.6:
					_state = "ring"; g.sfx.play("roar", 0.5)
					for i in 3:
						var gap := randf() * TAU; var n: int = [8, 13, 18][i]
						for k in n:
							var t := gap + TAU * k / n
							if absf(angle_difference(t, gap)) > 0.62: var p: Vector3 = e.p + Vector3(cos(t), 0, sin(t)) * (3.3 + i * 2.6); if Vector2(p.x, p.z).distance_to(home) < 13.0: _root(p, 2.5, 1.0 + i * 0.55)
				elif r < 0.82: _state = "dive"; g.sfx.play("roll")
				else:
					_state = "acorn"; _root(g.pos, 3.4, 1.0, "acorn")
					for i in (10 if half else 7): var o := Vector2.from_angle(randf() * TAU) * randf_range(2.0, 7.0); _root(g.pos + Vector3(o.x, 0, o.y), 3.0, 1.1 + i * 0.13, "acorn")
		"slam":
			col = 8 if _t < 1.0 else 9
			if _t > 1.7: _state = "chase"; _rest = 0.8 if half else 1.3
		"roots":
			col = 9
			if _n < (9 if half else 6) and _t > _n * 0.36: _n += 1; _root(g.pos, 3.0, 0.95)
			if _t > (4.2 if half else 3.2): _state = "chase"; _rest = 1.0
		"ring", "acorn":
			col = 8 if _t < 1.0 else 9
			if _t > 2.5: _state = "chase"; _rest = 0.7 if half else 1.1
		"dive":
			col = 6 if _t < 0.35 else 7
			if _t < 0.7 and fmod(_t, 0.1) < dt: g.fx.burst(e.a.position + Vector3.UP * 0.2, 10, "#8a6458", {"up": 3.0, "spd": 4.0, "size": 0.18})
			if _t > 0.7 and not e.hide and not _hit: e.hide = true
			if e.hide and _n == 0 and _t > 1.2: _n = 1; e.p = g.world.collide(g.pos, 1.3); _root(e.p, 6.6, 1.05, "burst")
			if _n == 1 and _t > 2.25: _hit = true; e.hide = false; col = 7 if _t < 2.4 else 8
			if _t > 3.0: _state = "chase"; _rest = 0.7 if half else 1.2
	for m: Dictionary in _marks.duplicate():
		m.t -= dt; (m.d as Decal).modulate.a = 0.65 + 0.35 * sin(m.t * 22.0)
		if m.t > 0.0: continue
		var big: bool = m.kind in ["slam", "burst"]; var mul: float = 1.0 if big else 0.62
		match m.kind:
			"root": g.foes.thrust(m.p, m.r)
			"acorn": g.fx.burst(m.p + Vector3.UP * 0.3, 16, "#d88a3c", {"spd": 4.0, "up": 4.5, "size": 0.18}); g.fx.burst(m.p + Vector3.UP * 0.5, 8, "#ff7a50", {"spd": 3.0, "up": 5.0, "g": 3.0}); g.sfx.play("hit", 0.6)
			_: g._shake = 0.4; g.sfx.play("boom"); g.fx.burst(m.p + Vector3.UP * 0.2, 60, "#9a7468", {"spd": 8.0, "up": 4.0, "size": 0.2}); g.fx.burst(m.p + Vector3.UP * 2.5, 30, "#ff7a50", {"spd": 5.0, "up": 4.0, "g": 2.5, "life": 1.4})
		if Vector2(g.pos.x - m.p.x, g.pos.z - m.p.z).length() < m.r + (0.0 if big else 0.1): g.hurt(roundi(e.d.dmg * mul * randf_range(0.9, 1.1)))
		m.d.queue_free(); _marks.erase(m)
	# 떨어지는 도토리
	for m in _marks:
		if m.kind == "acorn" and m.t < 0.5: g.fx.burst(m.p + Vector3.UP * m.t * 18.0, 1, "#e0a050", {"spd": 0.0, "up": 0.0, "size": 0.4, "life": 0.06, "g": 0.0})
	_rest_at(dt, a, col); a.visible = not e.hide
