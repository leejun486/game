class_name Craft
extends Node3D
## 낚시, 요리, 텃밭, 가방, 먹은 요리의 효과

const ITEMS := {
	# 이름, 그림 칸, 설명
	"minnow": ["은빛 피라미", 0, "못 어디서나 잡히는 작은 물고기"], "carp": ["물거울 잉어", 1, "힘이 좋은 통통한 잉어"], "catfish": ["달빛 메기", 2, "밤에만 입질하는 메기"], "gold": ["황금 쏘가리", 3, "아주 드물게 잡히는 귀한 물고기"],
	"mush": ["향버섯", 4, "버섯돌이가 떨어뜨린다"], "meat": ["멧돼지 고기", 5, "멧돼지가 떨어뜨린다"], "carrot": ["당근", 6, "마을 텃밭에서 뽑는다"], "radish": ["무", 7, "마을 텃밭에서 뽑는다"],
	"grill": ["생선 꼬치구이", 8, ""], "stew": ["잉어 무조림", 9, ""], "stir": ["버섯 고기볶음", 10, ""], "soup": ["들판 수프", 11, ""], "spicy": ["메기 매운탕", 12, ""], "feast": ["황금 쏘가리찜", 13, ""], "burnt": ["탄 요리", 14, ""],
}
const RECIPES := {
	# 재료, 즉시 회복(비율), 효과, 지속 시간, 효과 설명
	"grill": [{"minnow": 1}, 0.4, {}, 0.0, "체력 40% 회복"],
	"soup": [{"carrot": 1, "radish": 1, "mush": 1}, 0.2, {"regen": 3.0}, 180.0, "체력과 기력이 빠르게 회복"],
	"stir": [{"mush": 1, "meat": 1}, 0.2, {"atk": 0.25}, 180.0, "공격력 25% 증가"],
	"stew": [{"carp": 1, "radish": 1}, 0.3, {"hp": 40.0}, 180.0, "최대 체력 40 증가"],
	"spicy": [{"catfish": 1, "carrot": 1}, 0.2, {"speed": 0.2}, 180.0, "이동 속도 20% 증가"],
	"feast": [{"gold": 1, "mush": 1, "radish": 1}, 1.0, {"regen": 3.0, "atk": 0.25, "hp": 40.0, "speed": 0.2}, 240.0, "위의 모든 효과"],
}
## 물고기: 크기 범위(cm), 힘(도망치는 속도)
const FISH := {"minnow": [8, 16, 0.55], "carp": [32, 68, 0.85], "catfish": [45, 90, 1.05], "gold": [38, 62, 1.35]}
const WINDOW := 1.0 # 입질에 반응할 수 있는 시간(초). 물새의 찌가 있으면 1.6배
const ZONE := 0.3
const INK := Color("#1a100c"); const CREAM := Color("#fff6e2"); const BRASS := Color("#ffe3a3"); const GOLD := Color("#ffd98a")

var g: Game
var bag := {}; var dex := {}; var garden := {}; var food := {"id": "", "t": 0.0, "max": 0.0}
var mode := ""; var fish := ""
var zone := 0.3; var spot := 0.3; var hold := 0.4 # 당기기: 내 칸, 물고기 위치, 진행
var dish := ""; var needle := 0.0; var good := 0; var round_ := 0; var mark := 0.6; var half := 0.1
var _t := 0.0; var _wait := 0.0; var _vel := 0.0; var _goal := 0.5; var _next := 0.0; var _pick := 0; var _result := ""; var _size := 0; var _dir := 1.0
var _float_at := Vector3.ZERO; var _bob: MeshInstance3D; var _rod: MeshInstance3D; var _line: Array[MeshInstance3D] = []; var _catch: Sprite3D
var _plants: Array[Dictionary] = []; var _shadows: Array[Dictionary] = []; var _rows: Array[Rect2] = []; var _tex: Texture2D = load("res://art/items.png")

func setup(game: Game) -> void:
	g = game
	var m := MeshKit.new(); m.at(Vector3(0, 0.05, 0), Vector3(0.17, 0.12, 0.17), "#f4f0e4"); m.at(Vector3(0, 0.14, 0), Vector3(0.14, 0.1, 0.14), "#e0403a"); m.at(Vector3(0, 0.25, 0), Vector3(0.035, 0.16, 0.035), "#e0403a"); _bob = _node(m)
	m = MeshKit.new(); m.tube(Vector3.ZERO, Vector3(0, 0, 1.1), 0.028, 0.02, MeshKit.col("#8a5a34"), 6); m.tube(Vector3(0, 0, 1.1), Vector3(0, 0, 2.1), 0.02, 0.009, MeshKit.col("#b88850"), 6); _rod = _node(m)
	for i in 8: var s := MeshKit.new(); s.at(Vector3(0, 0, 0.5), Vector3(0.014, 0.014, 1.0), "#f0f4f4"); _line.append(_node(s))
	_catch = Sprite3D.new(); _catch.texture = _tex; _catch.hframes = 16; _catch.pixel_size = 0.017; _catch.billboard = BaseMaterial3D.BILLBOARD_ENABLED; _catch.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR; _catch.layers = 2; add_child(_catch)
	# 텃밭의 당근과 무. 뽑으면 다음 날 다시 자란다
	for row in 2:
		for j in 7:
			var k := MeshKit.new()
			for q in 5: k.at(Vector3(cos(q * 1.26) * 0.09, 0.2, sin(q * 1.26) * 0.09), Vector3(0.1, 0.26, 0.05), "#5f9a3c" if q % 2 else "#86b84c", Vector3(0.45, -q * 1.26 + PI / 2, 0))
			k.at(Vector3(0, 0.08, 0), Vector3.ONE * 0.2, "#e8702e" if row == 0 else "#f2ecdc")
			var n := _node(k); var x := 47.0 + 0.7 + (row * 2 + 1) * 1.15; var z := 15.2 + 0.65 + j * 0.45; n.position = Vector3(x, 0.66, z); _plants.append({"n": n, "i": row * 7 + j, "id": "carrot" if row == 0 else "radish"})
	# 물속 물고기 그림자
	var sm := StandardMaterial3D.new(); sm.albedo_color = Color(0.01, 0.06, 0.12, 0.5); sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 7:
		var k := MeshKit.new(); var L := 0.28 + (i % 3) * 0.1
		for q in 8: k.tri(Vector3.ZERO, Vector3(cos(q * TAU / 8) * L * 0.34, 0, sin(q * TAU / 8) * L), Vector3(cos((q + 1) * TAU / 8) * L * 0.34, 0, sin((q + 1) * TAU / 8) * L), Vector3.UP, Color.WHITE)
		k.tri(Vector3(0, 0, -L * 0.8), Vector3(L * 0.32, 0, -L * 1.5), Vector3(-L * 0.32, 0, -L * 1.5), Vector3.UP, Color.WHITE)
		var n := _node(k); n.material_override = sm; n.visible = true; _shadows.append({"n": n, "a": i * 0.9, "r": 3.2 + (i * 1.7) - floorf(i * 1.7 / 4.2) * 4.2, "v": 0.1 + (i % 4) * 0.04})

func _node(k: MeshKit) -> MeshInstance3D:
	var n := MeshInstance3D.new(); n.mesh = k.commit(); n.material_override = g.world._solid; n.visible = false; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(n); return n

# ── 가방과 효과 ───────────────────────────────
func active() -> bool: return mode != ""
func have(id: String) -> int: return int(bag.get(id, 0))
func add(id: String, n := 1) -> void:
	bag[id] = have(id) + n
	if bag[id] <= 0: bag.erase(id)
func buff(k: String) -> float: return float(RECIPES[food.id][2].get(k, 0.0)) if food.id != "" else 0.0
func plain(id: String) -> String: return id.trim_suffix("+")
func title(id: String) -> String: return ("특선 " if id.ends_with("+") else "") + ITEMS[plain(id)][0]
func dishes() -> Array: return bag.keys().filter(func(id: String) -> bool: return RECIPES.has(plain(id)) or id == "burnt")
## 2번 칸에 놓이는 요리: 가장 먼저 만든 것
func quick() -> String: var d := dishes(); return d[0] if d else ""

func eat(id: String) -> void:
	if id == "" or have(id) <= 0: g.hud.toast("먹을 요리가 없습니다"); return
	add(id, -1); g.sfx.play("eat")
	if id == "burnt": g.hp = minf(g.max_hp(), g.hp + 5.0); g.hud.toast("씁쓸한 맛이 납니다"); return
	var r: Array = RECIPES[plain(id)]; var fine := id.ends_with("+")
	if r[3] > 0.0: var t: float = r[3] * (1.5 if fine else 1.0); food = {"id": plain(id), "t": t, "max": t}
	g.hp = minf(g.max_hp(), g.hp + g.max_hp() * r[1] * (1.5 if fine else 1.0)); g.cheer.act(6); g.cheer.burst("heal", g.hero.position); g.hud.toast("%s: %s" % [title(id), r[4]]); g.save()

func drop(kind: String, at: Vector3) -> void:
	var id: String = {"mushroom": "mush", "boar": "meat"}.get(kind, "")
	if id != "" and randf() < 0.7: add(id); g.hud.pop(at, ITEMS[id][0] + " +1", Color("#c8f4a8"))

func data() -> Dictionary: return {"bag": bag, "dex": dex, "garden": garden, "food": food}
func restore(d: Dictionary) -> void:
	bag = {}; dex = {}; garden = {}; food = {"id": "", "t": 0.0, "max": 0.0}
	for id: String in d.get("bag", {}):
		if ITEMS.has(plain(id)) and int(d.bag[id]) > 0: bag[id] = int(d.bag[id])
	for id: String in d.get("dex", {}):
		if FISH.has(id): dex[id] = int(d.dex[id])
	for i: String in d.get("garden", {}): garden[i] = int(d.garden[i])
	var f: Dictionary = d.get("food", {})
	if RECIPES.has(f.get("id", "")): food = {"id": f.id, "t": float(f.get("t", 0.0)), "max": maxf(1.0, float(f.get("max", 1.0)))}

# ── 할 수 있는 일 찾기 ─────────────────────────
func near() -> Dictionary:
	var p := Vector2(g.pos.x, g.pos.z)
	if p.distance_to(Village.CENTER) < 2.4: return {"label": "모닥불에서 요리하기", "craft": "cook"}
	for q in _plants:
		if q.n.visible and p.distance_to(Vector2(q.n.position.x, q.n.position.z)) < 1.1: return {"label": ITEMS[q.id][0] + " 뽑기", "craft": "plant", "plant": q}
	if p.distance_to(Vector2(World.POND.x, World.POND.z)) < World.POND_R + 0.7: return {"label": "낚시하기", "craft": "fish"}
	return {}

func use(t: Dictionary) -> void:
	match t.craft:
		"cook": mode = "menu"; _pick = 0; _rows.clear(); g.sfx.play("talk"); g.face = atan2(Village.CENTER.x - g.pos.x, Village.CENTER.y - g.pos.z)
		"plant": garden[str(t.plant.i)] = g.day; add(t.plant.id); g.sfx.play("pick"); g.hud.pop(t.plant.n.position + Vector3.UP * 0.5, ITEMS[t.plant.id][0] + " +1", Color("#c8f4a8")); g.fx.burst(t.plant.n.position, 10, "#6a4630", {"up": 2.0}); g.cheer.act(7); g.cheer.burst("sprout", t.plant.n.position - Vector3.UP * 0.1); g.favors.note("plant"); g.save()
		"fish":
			if g.side.cook.s == 0: g.hud.toast("낚싯대가 없습니다. 여관 주인 보리에게 물어봅시다"); return
			_cast()

# ── 낚시 ─────────────────────────────────────
func _cast() -> void:
	var c := Vector2(World.POND.x, World.POND.z); var p := Vector2(g.pos.x, g.pos.z); var d := (c - p).normalized(); var q := p + d * 3.6
	for i in 12: # 나루터와 물가를 피해 찌가 떨어질 자리를 찾는다
		var o := p + d.rotated((i + 1) / 2 * 0.3 * (1 if i % 2 else -1)) * 3.6
		if o.distance_to(c) < World.POND_R - 2.4 and not g.world._on_dock(o.x, o.y): q = o; break
	_float_at = Vector3(q.x, World.POND.y + 0.02, q.y); g.face = atan2(q.x - p.x, q.y - p.y); mode = "cast"; _t = 0.0; g.sfx.play("cast")

func _roll_fish() -> String:
	var r := randf()
	if r < 0.06: return "gold"
	if g.night > 0.5: return "catfish" if r < 0.5 else "carp" if r < 0.72 else "minnow"
	return "carp" if r < 0.42 else "minnow"

func cancel() -> void:
	mode = ""; _bob.visible = false; _rod.visible = false; _catch.visible = false
	for l in _line: l.visible = false

func _lose(why: String) -> void: g.hud.toast(why); cancel()

func _caught() -> void:
	var f: Array = FISH[fish]; _size = randi_range(f[0], f[1]); var best: bool = _size > int(dex.get(fish, 0)); dex[fish] = maxi(_size, int(dex.get(fish, 0))); add(fish); mode = "show"; _t = 0.0; _result = "%s %dcm%s" % [ITEMS[fish][0], _size, " · 최고 기록!" if best else ""]
	g.gain_xp(8 if fish == "minnow" else 16); g.sfx.play("level" if fish == "gold" else "quest"); g.fx.burst(_float_at, 34, "#c8f0ff", {"up": 5.0, "spd": 2.0}); g.cheer.burst("splash", _float_at); _catch.frame = ITEMS[fish][1]; g.favors.note("fish", _size); g.save()

func _held() -> bool: return Input.is_physical_key_pressed(KEY_E) or Input.is_physical_key_pressed(KEY_SPACE) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)

# ── 요리 ─────────────────────────────────────
func can(id: String) -> bool:
	for k: String in RECIPES[id][0]:
		if have(k) < RECIPES[id][0][k]: return false
	return true

func _begin(id: String) -> void:
	if not can(id): g.hud.toast("재료가 부족합니다"); return
	for k: String in RECIPES[id][0]: add(k, -RECIPES[id][0][k])
	dish = id; mode = "cook"; good = 0; round_ = 0; _next_round()

func _next_round() -> void: needle = 0.0; _dir = 1.0; half = 0.11 - round_ * 0.02; mark = randf_range(0.35, 0.85); _t = 0.0

func _stop_needle() -> void:
	if _t < 0.15: return
	if absf(needle - mark) <= half: good += 1; g.sfx.play("pot")
	else: g.sfx.play("hit", 0.5)
	g.fx.burst(Vector3(Village.CENTER.x, 1.4, Village.CENTER.y), 14, "#ffe0a0", {"up": 3.0, "glow": 1.6}); round_ += 1
	if round_ < 3: _next_round(); return
	var id := "burnt" if good == 0 else dish + ("+" if good == 3 else ""); add(id); mode = "done"; _t = 0.0; _result = "%s 완성!" % title(id) if good else "태워 버렸습니다"; _catch.frame = ITEMS[plain(id)][1]; g.sfx.play("level" if good == 3 else "quest" if good else "hurt"); g.gain_xp(6 + good * 4)
	if dish == "grill" and good > 0 and g.side.cook.s == 1: g.side.cook.got = [1]; g.folk._progress("cook")
	if good > 0: g.favors.note("cook")
	g.save()

# ── 입력 ─────────────────────────────────────
func press() -> void:
	if mode in ["gear", "shop"]: g.gear.press(); return
	match mode:
		"wait": _lose("너무 빨리 당겼습니다")
		"bite": mode = "reel"; zone = 0.35; spot = 0.45; hold = 0.4; _vel = 0.0; _next = 0.0; g.sfx.play("splash")
		"show": if _t > 0.6: cancel()
		"menu": _begin(RECIPES.keys()[_pick])
		"cook": _stop_needle()
		"done": if _t > 0.4: _catch.visible = false; mode = "menu"
		"bag":
			var d := dishes()
			if d: eat(d[mini(_pick, d.size() - 1)]); _pick = clampi(_pick, 0, maxi(0, dishes().size() - 1))

func side(by: int) -> void:
	if mode == "gear": g.gear.side(by)

func toggle_gear() -> void:
	if mode == "gear": g.sfx.play("talk"); cancel()
	elif mode == "bag" or mode == "" and not g.busy(): g.gear.open()

func move(by: int) -> void:
	if mode in ["gear", "shop"]: g.gear.move(by); return
	var n: int = RECIPES.size() if mode == "menu" else dishes().size() if mode == "bag" else 0
	if n > 0: _pick = posmod(_pick + by, n); g.sfx.play("talk")

func click(at: Vector2) -> void:
	if mode in ["gear", "shop"]: g.gear.click(at); return
	if mode in ["menu", "bag"]:
		for i in _rows.size():
			if _rows[i].has_point(at):
				if _pick == i: press()
				else: _pick = i; g.sfx.play("talk")
				return
	else: press()

func toggle_bag() -> void:
	if mode == "bag": cancel()
	elif mode == "gear" or mode == "" and not g.busy(): mode = "bag"; _pick = 0; _rows.clear(); g.sfx.play("talk")

func escape() -> void:
	if mode in ["cook", "show", "done"]: return # 결과가 정해지는 중에는 나가지 않는다
	g.sfx.play("talk"); cancel()

# ── 매 프레임 ────────────────────────────────
func tick(dt: float) -> void:
	_t += dt
	if food.id != "":
		food.t -= dt; var re := buff("regen"); g.hp = minf(g.max_hp(), g.hp + re * dt); g.mp = minf(g.max_mp(), g.mp + re * dt)
		if food.t <= 0.0: food = {"id": "", "t": 0.0, "max": 0.0}; g.hp = minf(g.hp, g.max_hp()); g.hud.toast("요리의 힘이 사라졌습니다")
	for q in _plants: q.n.visible = int(garden.get(str(q.i), -1)) < g.day
	for s in _shadows:
		s.a += s.v * dt; var r: float = s.r + sin(s.a * 3.0) * 0.5; var p := Vector3(World.POND.x + 1.2 + cos(s.a) * r, World.POND.y + 0.012, World.POND.z + sin(s.a) * r); var d: Vector3 = p - s.n.position
		if d.length() > 0.0001: s.n.rotation.y = lerp_angle(s.n.rotation.y, atan2(d.x, d.z), minf(1.0, dt * 4.0))
		s.n.position = p
	if g.dead > 0.0 and mode != "": cancel()
	match mode:
		"cast":
			if _t > CAST: mode = "wait"; _wait = randf_range(1.8, 5.5) * (1.0 - g.weather.rain * 0.4); _t = 0.0; fish = _roll_fish(); g.sfx.play("splash"); g.fx.burst(_float_at, 16, "#d8f4ff", {"up": 2.5, "spd": 1.2})
		"wait":
			if _t > _wait: mode = "bite"; _t = 0.0; g.sfx.play("bite"); g.fx.burst(_float_at, 14, "#ffffff", {"up": 2.4, "spd": 1.4})
		"bite":
			if _t > WINDOW * (1.6 if g.side.fish.s == 3 else 1.0): _lose("물고기가 미끼만 먹고 갔습니다")
		"reel": _reel(dt)
		"show":
			if _t > 2.6: cancel()
		"cook":
			needle += _dir * dt * (0.75 + round_ * 0.2)
			if needle > 1.0: needle = 1.0; _dir = -1.0
			elif needle < 0.0: needle = 0.0; _dir = 1.0
	if mode in ["menu", "cook", "done"] and randf() < dt * 9.0: g.fx.burst(Vector3(Village.CENTER.x, 1.45, Village.CENTER.y), 1, "#e8ecf0", {"spd": 0.3, "up": 0.9, "g": -0.4, "size": 0.2, "life": 1.6})
	_gear()

func _reel(dt: float) -> void:
	_vel = clampf(_vel + (3.0 if _held() else -3.0) * dt, -1.1, 1.1); zone += _vel * dt
	if zone < 0.0 or zone > 1.0 - ZONE: zone = clampf(zone, 0.0, 1.0 - ZONE); _vel = 0.0
	_next -= dt; var sp: float = FISH[fish][2]
	if _next <= 0.0: _next = randf_range(0.7, 1.7) / sp; _goal = clampf(spot + randf_range(-0.45, 0.45), 0.04, 0.96)
	spot = move_toward(spot, _goal, dt * sp * 0.55); var on := spot >= zone and spot <= zone + ZONE; hold = clampf(hold + dt * (0.27 if on else -0.1 if g.side.fish.s == 3 else -0.16), 0.0, 1.0)
	if randf() < dt * 12.0: g.fx.burst(_float_at, 3, "#e8faff", {"up": 2.0, "spd": 1.2})
	if hold >= 1.0: _caught()
	elif hold <= 0.0: _lose("물고기가 달아났습니다")

## 낚싯대, 줄, 찌, 잡은 물고기를 자리에 맞춘다
const CAST := 0.8
const LIFT := [1.2, 2.3, 1.05, 0.38, 0.62, 0.64, 0.28, 1.15, 1.3, 1.1, 0.9, 1.0, 1.05]
func _gear() -> void:
	var on := mode in ["cast", "wait", "bite", "reel", "show"]; _rod.visible = on; _bob.visible = on and mode != "show"; _catch.visible = mode in ["show", "done"]
	for l in _line: l.visible = _bob.visible
	if mode == "done": _catch.position = Vector3(Village.CENTER.x, 1.7 + minf(_t * 1.5, 0.5), Village.CENTER.y)
	if not on: return
	var f := Vector3(sin(g.face), 0, cos(g.face)); var c := pose() - Actor.FISH; var base := g.hero.grip(c, g.cam_yaw) if g.hero.can_fish() else g.hero.position + Vector3.UP * 1.0 + f * 0.3; var lift: float = LIFT[c]; var side := Vector3(f.z, 0, -f.x) * ((-0.34 if c < 11 else -0.5) - 0.7 * maxf(0.0, cos(g.face - g.cam_yaw)))
	match mode:
		"wait": lift += sin(_t * 1.8) * 0.02
		"bite": lift += sin(_t * 30.0) * 0.07
		"reel": lift += sin(_t * 23.0) * 0.03
	var dir := (f * cos(lift) + Vector3.UP * sin(lift) + side).normalized(); _rod.position = base; _rod.basis = Basis.looking_at(-dir, Vector3.UP if absf(dir.y) < 0.98 else f); var tip := base + dir * 2.1; var at := _float_at
	match mode:
		"cast": var k := clampf((_t - 0.42) / (CAST - 0.42), 0.0, 1.0); at = tip.lerp(_float_at, k) + Vector3.UP * sin(k * PI) * 1.3
		"wait": at.y += sin(_t * 2.6) * 0.025 - (0.07 if fmod(_t, 1.7) < 0.12 else 0.0)
		"bite": at.y -= 0.13 + sin(_t * 26.0) * 0.06
		"reel": at += Vector3(sin(_t * 5.0) * 0.5, -0.08, cos(_t * 3.7) * 0.4) * (1.0 - hold * 0.5)
		"show": var k := clampf(_t / 0.55, 0.0, 1.0); _catch.position = _float_at.lerp(g.hero.grip(c, g.cam_yaw, 2) + Vector3.UP * 0.22 if g.hero.can_fish() else g.hero.position + Vector3.UP * 2.5, k) + Vector3.UP * sin(k * PI) * 1.2
	_bob.position = at; var was := tip; var sag := 0.0 if mode in ["bite", "reel"] else 0.35
	for i in _line.size():
		var k := (i + 1.0) / _line.size(); var q := tip.lerp(at + Vector3.UP * 0.3, k) - Vector3.UP * sin(k * PI) * sag; var v := q - was
		if v.length() > 0.001: _line[i].transform = Transform3D(Basis.looking_at(-v.normalized(), Vector3.UP if absf(v.normalized().y) < 0.98 else f) * Basis.from_scale(Vector3(1, 1, v.length())), was)
		was = q

## 주인공 그림 칸(-1이면 평소대로)
func pose() -> int: # 낚시는 이름_f 그림
	match mode:
		"cast": return Actor.FISH + (0 if _t < 0.12 else 1 if _t < 0.36 else 2 if _t < 0.44 else 3)
		"wait": return Actor.FISH + (3 if _t < 0.25 else 4 if fmod(_t, 3.4) < 1.7 else 5)
		"bite": return Actor.FISH + 6
		"reel": return Actor.FISH + 7 + int(_t * (9.0 if _held() else 5.0)) % 4
		"show": return Actor.FISH + 11 + int(_t * 2.6) % 2
		"cook": return 14
	return -1

# ── 화면 ─────────────────────────────────────
func icon(c: CanvasItem, id: String, at: Vector2, k: float, tint := Color.WHITE) -> void: c.draw_texture_rect_region(_tex, Rect2(at - Vector2(k, k), Vector2(26, 26) * k), Rect2(ITEMS[plain(id)][1] * 52, 0, 52, 52), tint)

func draw(h: Hud) -> void:
	var o := h._over; var c := h.size / 2
	if mode in ["wait", "bite", "cast"]:
		if mode == "bite" and not g.cam.is_position_behind(_float_at): h._mid(o, h._bold, g.cam.unproject_position(_float_at + Vector3.UP * 0.9) + Vector2(0, sin(_t * 30.0) * 5.0), "!", 96, Color("#ffd94a"))
		_hint(h, "지금 당기세요!  E · 클릭" if mode == "bite" else "찌가 잠기면 E · 클릭     X 그만두기")
	elif mode == "reel":
		var left: bool = g.cam.unproject_position(_float_at).x > c.x; var r := Rect2(c.x + (-340 if left else 190), c.y - 230, 64, 420); o.draw_style_box(h._panel, r.grow(18)); o.draw_rect(r, Color("#17415c")); var y := func(v: float) -> float: return r.end.y - v * r.size.y
		var on := spot >= zone and spot <= zone + ZONE
		o.draw_rect(Rect2(r.position.x + 4, y.call(zone + ZONE), 56, ZONE * r.size.y), Color("#8fe06a") if on else Color("#4f9a5a")); o.draw_rect(Rect2(r.position.x + 4, y.call(zone + ZONE), 56, 5), Color("#d8ffb0")); icon(o, fish, Vector2(r.position.x + 8, y.call(spot) - 24), 2.0)
		var p := Rect2(r.end.x + 30, r.position.y, 20, r.size.y); o.draw_rect(p.grow(4), INK); o.draw_rect(Rect2(p.position.x, p.end.y - p.size.y * hold, 20, p.size.y * hold), Color("#f0b040").lerp(Color("#7fe07a"), hold)); _hint(h, "E · 클릭을 누르고 있으면 칸이 올라갑니다. 물고기를 칸 안에 두세요")
	elif mode in ["show", "done"]: h._mid(o, h._bold, Vector2(c.x, c.y - 250), _result, 48, Color("#ffe9a8"))
	elif mode == "menu": _menu(h)
	elif mode == "cook":
		var r := Rect2(c.x - 300, c.y + 90, 600, 44); o.draw_style_box(h._panel, r.grow_individual(40, 76, 40, 30)); icon(o, dish, r.position + Vector2(0, -62), 2.0); h._txt(o, h._bold, r.position + Vector2(60, -26), ITEMS[dish][0], 24, GOLD)
		for i in 3: o.draw_circle(r.position + Vector2(520 + i * 34, -34), 11, INK); o.draw_circle(r.position + Vector2(520 + i * 34, -34), 8, Color("#ffcf4a") if i < good else Color("#8a4a3a") if i < round_ else Color("#4a3a32"))
		o.draw_rect(r, INK); o.draw_rect(r.grow(-4), Color("#5a3324")); o.draw_rect(Rect2(r.position.x + 4 + (mark - half) * 592, r.position.y + 4, half * 2 * 592, 36), Color("#f0a83c")); o.draw_rect(Rect2(r.position.x + 4 + (mark - half * 0.35) * 592, r.position.y + 4, half * 0.7 * 592, 36), Color("#ffe07a")); o.draw_rect(Rect2(r.position.x + needle * 592, r.position.y - 8, 8, 60), CREAM); _hint(h, "바늘이 노란 칸에 오면 E · 클릭 (%d/3)" % (round_ + 1))
	elif mode == "bag": _bag(h)
	elif mode in ["gear", "shop"]: g.gear.draw(h)

func _hint(h: Hud, s: String) -> void:
	var w := h._bold.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 60; var r := Rect2(h.size.x / 2 - w / 2, h.size.y - 250, w, 52); h._over.draw_style_box(h._panel, r); h._txt(h._over, h._bold, r.position + Vector2(30, 35), s, 24, CREAM)

func _menu(h: Hud) -> void:
	var o := h._over; var r := Rect2(h.size / 2 - Vector2(430, 340), Vector2(860, 620)); o.draw_style_box(h._panel, r); h._txt(o, h._bold, r.position + Vector2(44, 62), "모닥불 요리", 36, GOLD); _rows.clear(); var i := 0
	for id: String in RECIPES:
		var q := Rect2(r.position.x + 32, r.position.y + 90 + i * 76, 796, 70); _rows.append(q); var ok := can(id); o.draw_rect(q, Color(1, 0.85, 0.5, 0.2) if i == _pick else Color(0, 0, 0, 0.2))
		if i == _pick: o.draw_rect(q, BRASS, false, 2.0)
		icon(o, id, q.position + Vector2(10, 11), 2.0, Color.WHITE if ok else Color(0.5, 0.5, 0.5)); h._txt(o, h._bold, q.position + Vector2(72, 31), ITEMS[id][0], 24, CREAM if ok else Color("#a89880")); h._txt(o, h._small, q.position + Vector2(72, 58), RECIPES[id][4] + (" · %d분" % (RECIPES[id][3] / 60) if RECIPES[id][3] > 0 else ""), 20, Color("#c8f4a8") if ok else Color("#8c9a80")); var x := q.position.x + 470
		for k: String in RECIPES[id][0]: icon(o, k, Vector2(x, q.position.y + 11), 2.0, Color.WHITE if have(k) >= RECIPES[id][0][k] else Color(0.45, 0.45, 0.45)); h._txt(o, h._small, Vector2(x + 50, q.position.y + 44), "%d/%d" % [have(k), RECIPES[id][0][k]], 20, CREAM if have(k) >= RECIPES[id][0][k] else Color("#ff8a7a")); x += 108
		i += 1
	h._txt(o, h._small, r.position + Vector2(44, 590), "W · S 고르기     E 요리하기     X 닫기", 20, Color("#c9b898"))

func _bag(h: Hud) -> void:
	var o := h._over; var r := Rect2(h.size / 2 - Vector2(500, 330), Vector2(1000, 610)); o.draw_style_box(h._panel, r); h._txt(o, h._bold, r.position + Vector2(44, 62), "가방", 36, GOLD); _rows.clear(); var y := r.position.y + 96
	h._txt(o, h._bold, Vector2(r.position.x + 44, y + 20), "요리", 24, BRASS); var i := 0
	for id: String in dishes().slice(0, 9):
		var q := Rect2(r.position.x + 32, y + 36 + i * 46, 450, 44); _rows.append(q); o.draw_rect(q, Color(1, 0.85, 0.5, 0.2) if i == _pick else Color(0, 0, 0, 0.2)); icon(o, id, q.position + Vector2(8, 4), 1.5); h._txt(o, h._small, q.position + Vector2(54, 29), title(id), 20, CREAM); h._txt(o, h._small, q.position + Vector2(390, 29), "x%d" % have(id), 20, CREAM); i += 1
	if i == 0: h._txt(o, h._small, Vector2(r.position.x + 44, y + 66), "마을 모닥불에서 요리할 수 있습니다", 20, Color("#a89880"))
	h._txt(o, h._bold, Vector2(r.position.x + 530, y + 20), "재료와 물고기 기록", 24, BRASS); i = 0
	for id: String in ["minnow", "carp", "catfish", "gold", "mush", "meat", "carrot", "radish"]:
		var known: bool = not FISH.has(id) or dex.has(id); var p := Vector2(r.position.x + 530, y + 40 + i * 50); icon(o, id, p, 1.5, Color.WHITE if known else Color(0.05, 0.05, 0.08)); h._txt(o, h._small, p + Vector2(50, 26), ITEMS[id][0] if known else "???", 20, CREAM if have(id) else Color("#a89880")); h._txt(o, h._small, p + Vector2(220, 26), "x%d" % have(id), 20, CREAM if have(id) else Color("#a89880"))
		if FISH.has(id): h._txt(o, h._small, p + Vector2(290, 26), "최고 %dcm" % dex[id] if dex.has(id) else "", 20, Color("#a8dcf0"))
		i += 1
	h._txt(o, h._small, r.position + Vector2(44, 582), "W · S 고르기     E 먹기     C 장비     I 닫기", 20, Color("#c9b898"))
