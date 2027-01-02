class_name Gear
extends RefCounted
## 장비: 무기, 갑옷, 장신구를 얻고 갈아입는다. 낀 장비에 따라 능력치와 캐릭터의 색이 바뀐다.

const SLOTS := ["w", "a", "c"]
const SLOT_NAMES := {"w": "무기", "a": "갑옷", "c": "장신구"}
const ARMS := ["숲 지팡이", "검", "지팡이", "창", "쌍검", "꽃바구니", "망치", "방울검"] # 캐릭터별 무기 이름
# 이름, 능력, 설명, 값(0이면 팔지 않음), 얻는 곳. 첫 글자가 칸, 숫자가 그림 칸이자 색
const ITEMS := {
	"w0": ["손때 묻은 %s", {}, "길을 떠날 때부터 쓰던 것", 0, ""],
	"w1": ["무쇠 %s", {"atk": 0.12}, "공격력 12%", 60, "대장간"],
	"w2": ["불씨 %s", {"atk": 0.14, "burn": 1.0}, "공격력 14%, 맞은 적이 3초 동안 불탐", 0, "돌등 멧돼지"],
	"w3": ["서리 %s", {"atk": 0.14, "slow": 1.0}, "공격력 14%, 맞은 적이 느려짐 (보스 제외)", 0, "버섯돌이"],
	"w4": ["바람뿔 %s", {"atk": 0.3, "crit": 0.1}, "공격력 30%, 치명타 10%", 0, "바람뿔"],
	"w5": ["수정 %s", {"atk": 0.4, "crit": 0.05, "mpr": 1.0}, "공격력 40%, 치명타 5%, 기력이 조금 빨리 회복", 0, "고대 수로의 돌거북"],
	"w6": ["새싹 %s", {"atk": 0.5, "crit": 0.08, "regen": 1.5}, "공격력 50%, 치명타 8%, 체력이 조금씩 회복", 0, "천년 뿌리숲의 천년고목"],
	"a0": ["여행자 옷", {}, "길을 떠날 때부터 입던 것", 0, ""],
	"a1": ["가죽 옷", {"hp": 25.0}, "최대 체력 25", 50, "대장간"],
	"a2": ["이끼 외투", {"hp": 30.0, "regen": 1.5}, "최대 체력 30, 체력이 조금씩 회복", 0, "버섯돌이"],
	"a3": ["돌비늘 갑옷", {"hp": 50.0, "def": 0.15, "spd": -0.05}, "최대 체력 50, 받는 피해 15% 감소, 조금 느려짐", 0, "돌등 멧돼지"],
	"a4": ["바람결 옷", {"hp": 35.0, "spd": 0.1}, "최대 체력 35, 이동 속도 10%", 240, "대장간"],
	"a5": ["수로지기 갑옷", {"hp": 70.0, "def": 0.2}, "최대 체력 70, 받는 피해 20% 감소", 0, "고대 수로의 이끼 석상"],
	"a6": ["단풍잎 외투", {"hp": 65.0, "def": 0.12, "spd": 0.08}, "최대 체력 65, 받는 피해 12% 감소, 이동 속도 8%", 0, "천년 뿌리숲의 그루터기 정령"],
	"c0": ["마을의 등불", {"hp": 40.0, "regen": 1.0, "gold": 0.25, "spd": 0.05}, "최대 체력 40, 체력이 조금씩 회복, 금화 25%, 이동 속도 5%", 0, "마을 잔치"],
	"c1": ["바람풀 목걸이", {"mp": 20.0, "mpr": 2.0}, "최대 기력 20, 기력이 빨리 회복", 0, "달래의 부탁"],
	"c2": ["양털 부적", {"hp": 20.0, "gold": 0.25}, "최대 체력 20, 금화를 25% 더 얻음", 0, "소리의 부탁"],
	"c3": ["푸른 눈 반지", {"crit": 0.08}, "치명타 8%", 120, "달래의 가게"],
	"c4": ["산양뿔 조각", {"cd": 0.15}, "기술 대기 시간 15% 감소", 0, "언덕지기 마루"],
	"c5": ["물의 심장", {"hp": 30.0, "mp": 30.0, "regen": 1.0, "mpr": 2.0}, "최대 체력 30, 기력 30, 둘 다 조금씩 회복", 0, "고대 수로의 상자"],
	"c6": ["황금 도토리", {"atk": 0.1, "cd": 0.1, "hp": 20.0}, "공격력 10%, 기술 대기 시간 10% 감소, 최대 체력 20", 0, "천년 뿌리숲의 상자"],
}
const DROPS := {"mushroom": ["w3", "a2"], "boar": ["w2", "a3"], "golem": ["a5"], "stump": ["a6"]}
# 어두운 색부터 네 단계. tools/bake_characters.py의 WEAPON, ARMOR와 같다
const RAMPS := {
	"w1": ["#3c4250", "#6a7484", "#a0acb8", "#dfe8ee"], "w2": ["#7a1c10", "#c8401c", "#f88a30", "#ffe080"], "w3": ["#1c4478", "#3c84c4", "#84ccf4", "#e4faff"], "w4": ["#14645c", "#2cae9c", "#7cecd4", "#f0fff8"], "w5": ["#3a1c70", "#7c48cc", "#bc98f8", "#f8ecff"], "w6": ["#445010", "#8cac20", "#d0ec50", "#fcffc8"],
	"a1": ["#46281a", "#7a4828", "#ac7440", "#d8a868"], "a2": ["#1c3c24", "#34683a", "#5c9a48", "#9cd068"], "a3": ["#3a3e4c", "#626a7a", "#949eaa", "#d0d8dc"], "a4": ["#1c5470", "#3494ac", "#78d0d8", "#dcfcf8"], "a5": ["#1c2450", "#384c98", "#6c8cdc", "#d0e0ff"], "a6": ["#4c1034", "#962c54", "#dc6484", "#ffc4d0"],
}
var g: Game
var own: Array = ["w0", "a0"]; var on := {"w": "w0", "a": "a0", "c": ""}; var miss := {}; var unseen := false
var slot := 0; var pick := 0; var seller := ""
var _tex: Texture2D = load("res://art/gear.png"); var _doll: ColorRect; var _rows: Array[Rect2] = []; var _tabs: Array[Rect2] = []; var _burn := 0.0

func _init(game: Game) -> void: g = game

# ── 능력 ─────────────────────────────────────
func stat(k: String) -> float:
	var v := 0.0
	for s: String in SLOTS:
		if on[s] != "": v += float(ITEMS[on[s]][1].get(k, 0.0))
	return v
func title(id: String) -> String: return ITEMS[id][0] % ARMS[g.who] if id[0] == "w" else ITEMS[id][0]
func list(s: String) -> Array:
	var out := own.filter(func(id: String) -> bool: return id[0] == s); out.sort(); return out

func equip(id: String) -> void:
	var s := id[0]
	if s == "c" and on.c == id: on.c = "" # 장신구는 다시 고르면 뺀다
	else: on[s] = id
	g.hp = minf(g.hp, g.max_hp()); g.mp = minf(g.mp, g.max_mp()); look(); g.sfx.play("pick"); g.fx.burst(g.hero.position + Vector3.UP * 0.8, 18, "#ffe9b0", {"glow": 1.8, "up": 2.5}); g.save()

func gain(id: String, tell := true) -> void:
	if id in own: return
	own.append(id); unseen = true
	if tell: g.hud.toast("새 장비: %s (C 키)" % title(id)); g.sfx.play("level"); g.fx.burst(g.hero.position + Vector3.UP, 30, "#ffe08a", {"glow": 2.0, "up": 4.0})

## 아직 없는 장비만 떨어진다. 안 나올수록 확률이 오른다
func drop(kind: String) -> void:
	var sure: String = {"ram": "w4", "turtle": "w5", "treant": "w6"}.get(kind, "")
	if sure != "": gain(sure); g.save(); return
	var left: Array = DROPS.get(kind, []).filter(func(id: String) -> bool: return not id in own)
	if left.is_empty(): return
	if randf() < 0.06 + 0.04 * float(miss.get(kind, 0)): miss[kind] = 0; gain(left[randi() % left.size()]); g.save()
	else: miss[kind] = int(miss.get(kind, 0)) + 1

## 이미 마친 일의 보상을 빠짐없이 챙긴다 (장비가 생기기 전의 기록도)
func catch_up(tell := false) -> void:
	var open: Array = g.deep.chests if g.deep else g._chests # 기록은 수로가 만들어지기 전에 읽는다
	for q: Array in [["c0", g.side.party.s == 3], ["c1", g.side.herb.s == 3], ["c2", g.side.sheep.s == 3], ["w4", g.step >= 7], ["c4", g.step >= 8], ["w5", g.step >= 12], ["c5", 1 in open], ["w6", g.step >= 17], ["c6", 4 in open]]:
		if q[1]: gain(q[0], tell)

func data() -> Dictionary: return {"own": own, "on": on, "miss": miss, "unseen": unseen}
func restore(d: Dictionary) -> void:
	own = ["w0", "a0"]; on = {"w": "w0", "a": "a0", "c": ""}; miss = {}; unseen = bool(d.get("unseen", false))
	for id: Variant in d.get("own", []):
		if id is String and ITEMS.has(id) and not id in own: own.append(id)
	for s: String in SLOTS:
		var id: String = str(d.get("on", {}).get(s, on[s]))
		if id in own and id[0] == s: on[s] = id
	for k: String in d.get("miss", {}): miss[k] = int(d.miss[k])
	catch_up()

# ── 겉모습 ───────────────────────────────────
func _dye(m: ShaderMaterial) -> void:
	for s: String in ["w", "a"]:
		var r: Array = RAMPS.get(on[s], []); m.set_shader_parameter(s + "_on", not r.is_empty())
		if r: m.set_shader_parameter(s + "_ramp", PackedColorArray(r.map(func(h: String) -> Color: return Color(h))))

func look() -> void:
	var m := g.hero.material_override as ShaderMaterial; _dye(m); m.set_shader_parameter("w_glow", {"w2": 0.9, "w3": 0.5, "w4": 0.6, "w5": 0.8, "w6": 0.7}.get(on.w, 0.0))
	if _doll: var d := _doll.material as ShaderMaterial; _dye(d); d.set_shader_parameter("atlas", m.get_shader_parameter("atlas")); d.set_shader_parameter("dye", m.get_shader_parameter("dye"))

## 맞은 적에게 붙는 효과
func touch(e: Dictionary) -> void:
	if stat("burn") > 0.0: e.burn = 3.0
	if stat("slow") > 0.0 and e.boss == null: e.slow = 2.5; g.fx.burst(e.a.position + Vector3.UP * 0.6, 6, "#bfeaff", {"glow": 1.6, "up": 1.2})

func tick(dt: float) -> void:
	if g.started and g.dead <= 0.0: g.hp = minf(g.max_hp(), g.hp + stat("regen") * dt); g.mp = minf(g.max_mp(), g.mp + stat("mpr") * dt)
	_burn += dt; var beat := _burn > 0.5
	if beat: _burn = 0.0
	for e in g.mobs:
		if e.dead > 0.0: e.burn = 0.0; e.slow = 0.0; continue
		e.slow = maxf(0.0, e.slow - dt)
		if e.burn > 0.0:
			e.burn -= dt
			if randf() < dt * 20.0: g.fx.burst(e.a.position + Vector3(randf_range(-0.4, 0.4), randf_range(0.2, 1.0), randf_range(-0.2, 0.4)), 1, "#ff9a35", {"spd": 0.3, "up": 1.4, "g": -0.8, "size": 0.13, "glow": 2.2, "life": 0.45})
			if beat: g.damage(e, 0.12, false)
		elif e.slow > 0.0 and randf() < dt * 8.0: g.fx.burst(e.a.position + Vector3(randf_range(-0.4, 0.4), randf_range(0.2, 1.0), 0.2), 1, "#c8f0ff", {"spd": 0.2, "up": 0.2, "g": 0.5, "size": 0.09, "glow": 1.6, "life": 0.5})

# ── 가게 ─────────────────────────────────────
func goods() -> Array: return ["forge", "w1", "a1", "a4"] if seller == "smith" else ["potion", "c3"]
func forge_cost() -> int: return 40 + g.bow * 45
func cost(id: String) -> int: return forge_cost() if id == "forge" else 15 if id == "potion" else ITEMS[id][3]
func sold(id: String) -> bool: return g.bow >= 5 if id == "forge" else id in own
func buy(id: String) -> void:
	if sold(id): g.hud.toast("더 벼릴 데가 없습니다" if id == "forge" else "이미 가지고 있습니다"); return
	if g.gold < cost(id): g.hud.toast("금화가 부족합니다"); return
	g.gold -= cost(id); g.sfx.play("coin")
	match id:
		"forge": g.bow += 1; g.sfx.play("pot"); g.sfx.play("level"); g.hud.toast("무기가 %d단계가 되었습니다" % g.bow); g.fx.burst(g.hero.position + Vector3.UP, 26, "#ffc860", {"glow": 2.2, "up": 4.0})
		"potion": g.potions += 1; g.hud.toast("물약을 샀습니다 (1번 키로 마시기)")
		_: gain(id)
	g.save()

# ── 화면 조작 ─────────────────────────────────
func open(who := "") -> void: seller = who; g.craft.mode = "shop" if who else "gear"; pick = 0 if who else maxi(0, list(SLOTS[slot]).find(on[SLOTS[slot]])); _rows.clear(); _tabs.clear(); g.sfx.play("talk"); unseen = unseen and who != ""; look()
func _shown() -> Array: return goods() if g.craft.mode == "shop" else list(SLOTS[slot])
func move(by: int) -> void:
	var n := _shown().size()
	if n: pick = posmod(pick + by, n); g.sfx.play("talk")
func side(by: int) -> void:
	if g.craft.mode == "gear": slot = posmod(slot + by, 3); pick = maxi(0, list(SLOTS[slot]).find(on[SLOTS[slot]])); _rows.clear(); g.sfx.play("talk")
func press() -> void:
	var l := _shown()
	if l.is_empty(): return
	var id: String = l[mini(pick, l.size() - 1)]
	if g.craft.mode == "shop": buy(id)
	elif on[id[0]] != id or id[0] == "c": equip(id)
func click(at: Vector2) -> void:
	for i in _tabs.size():
		if _tabs[i].has_point(at): side(i - slot); return
	for i in _rows.size():
		if _rows[i].has_point(at):
			if pick == i: press()
			else: pick = i; g.sfx.play("talk")
			return

# ── 그리기 ───────────────────────────────────
func icon(c: CanvasItem, id: String, at: Vector2, k: float, tint := Color.WHITE) -> void: c.draw_texture_rect_region(_tex, Rect2(at - Vector2(k, k), Vector2(34, 34) * k), Rect2(int(id.substr(1)) * 68, (g.who if id[0] == "w" else 8 if id[0] == "a" else 9) * 68, 68, 68), tint)

## 화면을 닫으면 미리 보기도 감춘다
func step() -> void:
	if _doll: _doll.visible = g.craft.mode == "gear" and g.talk_lines.is_empty() and not g.help_open

func _sheet() -> Array: # 이름, 값, 적는 법
	return [["공격력", g.power(), "%.0f"], ["최대 체력", g.max_hp(), "%.0f"], ["최대 기력", g.max_mp(), "%.0f"], ["치명타", g.crit() * 100.0, "%.0f%%"], ["이동 속도", g.pace() * 100.0, "%.0f%%"], ["피해 감소", stat("def") * 100.0, "%.0f%%"]]

func draw(h: Hud) -> void:
	if g.craft.mode == "shop": _shop(h); return
	var o := h._over; var r := Rect2(h.size / 2 - Vector2(600, 390), Vector2(1200, 744)); o.draw_style_box(h._panel, r); h._txt(o, h._bold, r.position + Vector2(44, 62), "장비", 36, Craft.GOLD)
	# 왼쪽: 캐릭터와 낀 장비
	var box := Rect2(r.position + Vector2(40, 90), Vector2(260, 330)); o.draw_rect(box, Color("#b98850")); o.draw_rect(box.grow(-4), Color("#5f8052"))
	if _doll == null: _doll = ColorRect.new(); _doll.mouse_filter = Control.MOUSE_FILTER_IGNORE; var m := ShaderMaterial.new(); m.shader = load("res://shaders/doll.gdshader"); _doll.material = m; o.add_child(_doll); look()
	var n: float = g.kit().cell; var k := 4.0 * Heroes.px(g.who) / 0.036; _doll.size = Vector2(n, n) * k; _doll.position = Vector2(box.get_center().x - n * k / 2, box.end.y - 30 - n * k + 20.0); (_doll.material as ShaderMaterial).set_shader_parameter("frame", Vector2(int(h._t * 1.6) % 2 if fmod(h._t, 4.0) < 2.6 else 9 if fmod(h._t, 0.4) < 0.2 else 8, int(h._t * 1.2) % 8 if fmod(h._t, 4.0) < 2.6 else 1))
	_rows.clear(); _tabs.clear()
	for i in 3:
		var s: String = SLOTS[i]; var q := Rect2(r.position + Vector2(320, 90 + i * 112), Vector2(104, 104)); _tabs.append(q); o.draw_rect(q, Craft.BRASS if i == slot else Color("#4a382c")); o.draw_rect(q.grow(-4), Color("#6a5236") if i == slot else Color("#2a1e18"))
		if on[s] != "": icon(o, on[s], q.position + Vector2(20, 8), 2.0)
		h._mid(o, h._small, q.position + Vector2(52, 94), SLOT_NAMES[s], 20, Craft.CREAM)
	# 아래: 능력치와 바꿨을 때의 차이
	var l := list(SLOTS[slot]); var now := _sheet(); var then := now; var sel: String = l[mini(pick, l.size() - 1)] if l else ""
	if sel != "":
		var keep: String = on[sel[0]]; on[sel[0]] = "" if sel[0] == "c" and keep == sel else sel; then = _sheet(); on[sel[0]] = keep
	for i in now.size():
		var p := r.position + Vector2(44 + i % 2 * 204, 466 + i / 2 * 64); h._txt(o, h._small, p, now[i][0], 20, Color("#c9b898")); h._txt(o, h._bold, p + Vector2(0, 30), now[i][2] % now[i][1], 24, Craft.CREAM); var d: float = roundf(then[i][1]) - roundf(now[i][1])
		if d != 0.0: h._txt(o, h._bold, p + Vector2(84, 30), "▶ " + now[i][2] % then[i][1], 24, Color("#9dff9a") if d > 0.0 else Color("#ff8a7a"))
	# 오른쪽: 가진 장비
	var x := r.position.x + 452; h._txt(o, h._bold, Vector2(x, r.position.y + 62), "%s%s" % [SLOT_NAMES[SLOTS[slot]], " · 벼림 %d단계" % g.bow if slot == 0 and g.bow > 0 else ""], 24, Craft.BRASS)
	for i in l.size(): _row(h, Rect2(x, r.position.y + 90 + i * 86, 708, 80), l[i], i, "착용 중" if on[l[i][0]] == l[i] else "")
	if l.is_empty(): h._txt(o, h._small, Vector2(x, r.position.y + 124), "아직 장신구가 없습니다. 마을 사람들의 부탁을 들어주세요.", 20, Color("#a89880"))
	var hint := ITEMS.keys().filter(func(id: String) -> bool: return id[0] == SLOTS[slot] and not id in own).map(func(id: String) -> String: return ITEMS[id][4]); var places := []
	for p: String in hint:
		if not p in places: places.append(p)
	if places:
		var tip := "더 얻을 수 있는 곳: " + ", ".join(places)
		while places.size() > 1 and h._small.get_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x > 700.0: places.pop_back(); tip = "더 얻을 수 있는 곳: %s 등" % ", ".join(places)
		h._txt(o, h._small, Vector2(x, r.position.y + 620), tip, 20, Color("#a8dcf0"))
	h._txt(o, h._small, r.position + Vector2(44, 718), "A · D 종류     W · S 고르기     E 입기     C 닫기", 20, Color("#c9b898"))

func _row(h: Hud, q: Rect2, id: String, i: int, tag: String) -> void:
	var o := h._over; _rows.append(q); o.draw_rect(q, Color(1, 0.85, 0.5, 0.2) if i == pick else Color(0, 0, 0, 0.2)); var real := ITEMS.has(id)
	if i == pick: o.draw_rect(q, Craft.BRASS, false, 2.0)
	if real: icon(o, id, q.position + Vector2(10, 9), 2.0)
	elif id == "forge": icon(o, on.w, q.position + Vector2(10, 9), 2.0)
	else: o.draw_texture_rect(h._tex.ic_potion, Rect2(q.position + Vector2(10, 9), Vector2(64, 64)), false)
	var name: String = title(id) if real else "무기 벼리기 (%d단계 ▶ %d단계)" % [g.bow, g.bow + 1] if id == "forge" and g.bow < 5 else "무기 벼리기 (끝까지 벼림)" if id == "forge" else "물약 (지금 %d병)" % g.potions
	h._txt(o, h._bold, q.position + Vector2(92, 35), name, 24, Craft.CREAM); h._txt(o, h._small, q.position + Vector2(92, 65), ITEMS[id][2] if real else "어떤 무기를 들어도 위력이 15% 오름" if id == "forge" else "체력 50% 회복", 20, Color("#c8f4a8")); var poor := tag.is_valid_int() and int(tag) > g.gold
	var tw := h._small.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x; h._txt(o, h._small, Vector2(q.end.x - tw - 18, q.position.y + 35), tag, 20, Color("#ff8a7a") if poor else Color("#ffd98a"))
	if tag.is_valid_int(): o.draw_texture(h._tex.ic_gold, Vector2(q.end.x - tw - 44, q.position.y + 18))

func _shop(h: Hud) -> void:
	var o := h._over; var l := goods(); var r := Rect2(h.size / 2 - Vector2(440, 330), Vector2(880, 250 + l.size() * 90)); o.draw_style_box(h._panel, r); h._txt(o, h._bold, r.position + Vector2(44, 62), "쇠돌의 대장간" if seller == "smith" else "달래의 가게", 36, Craft.GOLD); o.draw_texture(h._tex.ic_gold, r.position + Vector2(730, 38)); h._txt(o, h._bold, r.position + Vector2(758, 57), str(g.gold), 24, Craft.CREAM)
	h._txt(o, h._small, r.position + Vector2(44, 104), "\"좋은 쇠는 거짓말을 안 하지. 천천히 골라 보게.\"" if seller == "smith" else "\"어서 오세요, 손님! 오늘도 물건이 좋아요.\"", 20, Color("#e8dcc4")); _rows.clear(); _tabs.clear()
	for i in l.size(): _row(h, Rect2(r.position.x + 36, r.position.y + 130 + i * 90, 808, 82), l[i], i, ("보유 중" if l[i] != "forge" else "완료") if sold(l[i]) else str(cost(l[i])))
	h._txt(o, h._small, Vector2(r.position.x + 44, r.end.y - 34), "W · S 고르기     E 사기     X 닫기", 20, Color("#c9b898"))
