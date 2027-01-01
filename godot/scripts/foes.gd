class_name Foes
extends RefCounted
## 고대 수로 몬스터의 버릇: 뛰어드는 물방울이, 물을 뱉는 개구리, 덮치고 달아나는 박쥐, 땅을 내리치는 석상

var g: Game
var bolts: Array[Dictionary] = []
var _ball: SphereMesh; var _mat: StandardMaterial3D; var _disc: ImageTexture = Boss._paint(true)

func _init(game: Game) -> void:
	g = game; _ball = SphereMesh.new(); _ball.radius = 0.2; _ball.height = 0.4; _ball.radial_segments = 8; _ball.rings = 4; _mat = StandardMaterial3D.new(); _mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; _mat.albedo_color = Color(0.5, 1.3, 1.7)

func _mark(p: Vector3, r: float) -> Decal:
	var d := Decal.new(); d.size = Vector3(r * 2, 3, r * 2); d.texture_albedo = _disc; d.texture_emission = _disc; d.emission_energy = 1.3; d.cull_mask = 1; d.upper_fade = 0.01; d.lower_fade = 0.01; d.position = p; g.add_child(d); return d
func calm(e: Dictionary) -> void:
	if e.get("mark"): e.mark.queue_free(); e.mark = null
	e.a.lift(0.0)

func _can(d: float, r: float) -> bool: return d < r and g.dead <= 0.0
func _back(e: Dictionary) -> bool:
	if g.dead > 0.0 or Vector2(e.p.x, e.p.z).distance_to(e.home) > 20.0: e.state = "idle"; e.goal = e.home; e.wait = 15.0; e.hp = float(e.d.hp); return true
	return false

## 쫓는 동안의 움직임. 걷는 빠르기(0~1, 음수는 물러섬)를 돌려준다
func think(e: Dictionary, to: Vector2, d: float, dt: float) -> float:
	var a: Actor = e.a; var mv := 0.0; var slow := 0.5 if e.slow > 0.0 else 1.0; var turn := lerp_angle(e.face, atan2(to.x, to.y), minf(1.0, dt * 8.0)); e.atk += dt
	match e.kind:
		"slime":
			if e.state == "chase":
				if _back(e): return 0.0
				e.face = turn; mv = 1.0
				if d < 3.8 and e.atk > 1.0: e.state = "wind"; e.atk = 0.0; e.wait = clampf(d - 0.4, 0.2, 3.3) * 2.0; e.struck = false
			elif e.atk > 0.5:
				var t: float = (e.atk - 0.5) / 0.5; a.lift(sin(minf(t, 1.0) * PI) * 1.3)
				if t < 1.0: e.p = g.world.collide(e.p + Vector3(sin(e.face), 0, cos(e.face)) * e.wait * dt * slow, e.d.r)
				elif not e.struck:
					e.struck = true; g.sfx.play("splash", 0.6); g.fx.burst(e.a.position + Vector3.UP * 0.1, 16, "#8fdcff", {"up": 2.5, "glow": 1.3})
					if _can(d, e.d.r + 0.95): g.hurt(roundi(e.d.dmg * randf_range(0.85, 1.15)))
				if t > 1.6: e.state = "chase"; e.atk = 0.0; a.lift(0.0)
		"frog":
			if e.state == "chase":
				if _back(e): return 0.0
				e.face = turn; mv = 1.0 if d > 8.0 or not g.deep.sight(e.p, g.pos) else -1.0 if d < 3.6 else 0.0
				if d < 9.5 and e.atk > 1.9 / slow and g.deep.sight(e.p, g.pos): e.state = "wind"; e.atk = 0.0; e.struck = false
			else:
				e.face = turn if e.atk < 0.45 else e.face
				if e.atk > 0.6 and not e.struck:
					e.struck = true; g.sfx.play("bite"); var m := MeshInstance3D.new(); m.mesh = _ball; m.material_override = _mat; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.add_child(m); m.position = e.p + Vector3(sin(e.face) * 0.5, 0.7, cos(e.face) * 0.5); bolts.append({"m": m, "v": Vector3(sin(e.face), 0, cos(e.face)) * 7.5, "t": 2.0, "dmg": e.d.dmg})
				if e.atk > 1.0: e.state = "chase"; e.atk = randf() * 0.6
		"bat":
			a.lift(0.75 + sin(e.t * 5.0) * 0.16)
			if e.state == "chase":
				if _back(e): return 0.0
				if e.atk < 1.4: e.face = lerp_angle(e.face, atan2(-to.x, -to.y) + sin(e.t * 2.0) * 1.3, minf(1.0, dt * 5.0)); mv = 0.8 if d < 5.5 else 0.0 # 치고 빠진다
				else:
					e.face = turn; mv = 1.0
					if d < 2.9: e.state = "wind"; e.atk = 0.0; e.struck = false
			else:
				if e.atk > 0.4 and e.atk < 0.7: e.p = g.world.collide(e.p + Vector3(sin(e.face), 0, cos(e.face)) * 9.5 * dt * slow, e.d.r, true); a.lift(0.35)
				if e.atk > 0.4 and not e.struck and e.atk < 0.75 and _can(d, e.d.r + 0.6): e.struck = true; g.hurt(roundi(e.d.dmg * randf_range(0.85, 1.15)))
				if e.atk > 0.85: e.state = "chase"; e.atk = 0.0
		"golem":
			if e.state == "chase":
				if _back(e): return 0.0
				e.face = lerp_angle(e.face, atan2(to.x, to.y), minf(1.0, dt * 4.0)); mv = 1.0 if d > 2.0 else 0.0
				if d < 2.5 and e.atk > 0.9: e.state = "wind"; e.atk = 0.0; e.struck = false; e.mark = _mark(e.p + Vector3(sin(e.face), 0, cos(e.face)) * 1.3, 2.3)
			else:
				if e.get("mark"): e.mark.modulate.a = 0.65 + 0.35 * sin(e.atk * 22.0)
				if e.atk > 1.0 and not e.struck:
					e.struck = true; var c: Vector3 = e.p + Vector3(sin(e.face), 0, cos(e.face)) * 1.3; g.sfx.play("boom", 0.7); g._shake = maxf(g._shake, 0.2); g.fx.burst(c + Vector3.UP * 0.1, 34, "#9aa8a6", {"spd": 5.0, "up": 2.5, "size": 0.15}); calm(e)
					if Vector2(g.pos.x - c.x, g.pos.z - c.z).length() < 2.4: g.hurt(roundi(e.d.dmg * randf_range(0.9, 1.1)))
				if e.atk > 1.8: e.state = "chase"; e.atk = 0.0
	return mv

## 준비 자세와 때리는 자세
func pose(e: Dictionary) -> int:
	var hit: float = {"slime": 0.5, "frog": 0.6, "bat": 0.4, "golem": 1.0}[e.kind]
	return 6 if e.atk < hit else 7 if e.atk < hit + 0.45 else 0

func tick(dt: float) -> void:
	for b: Dictionary in bolts.duplicate():
		var m: MeshInstance3D = b.m; b.t -= dt; m.position += b.v * dt; m.position.y = 0.7 + sin(b.t * 9.0) * 0.06; g.fx.burst(m.position, 1, "#9fe4ff", {"spd": 0.3, "up": 0.2, "g": 2.0, "size": 0.09, "life": 0.3, "glow": 1.4})
		var hit: bool = Vector2(m.position.x - g.pos.x, m.position.z - g.pos.z).length() < 0.55 and g._dash <= 0.0
		if hit: g.hurt(roundi(b.dmg * randf_range(0.85, 1.15)))
		if hit or b.t <= 0.0 or g.deep.solid(m.position.x, m.position.z, true): g.fx.burst(m.position, 12, "#9fe4ff", {"up": 2.0, "glow": 1.3}); m.queue_free(); bolts.erase(b)
