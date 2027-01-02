class_name Actor
extends MeshInstance3D
## 늘 카메라 쪽을 보고 서는 그림 캐릭터. 보는 방향에 맞는 그림을 8방향 중에서 고른다.

var facing := 0.0
const ACT := 100 # 이 번호부터는 공격 동작 그림(이름_a): 0~7 첫째, 8~15 둘째, 16~23 셋째, 24 숨 고르기, 25 힘 모으기, 26 마법 모으기, 27 이어 쓰기, 28 맞음, 29 쓰러짐
const EMO := 1000 # 몸짓 그림(이름_e): 1000 + 줄 * 10 + 칸
const FISH := 2000 # 낚시와 딴청 그림(이름_f): 0~3 던지기, 4·5 기다리기, 6 입질, 7~10 감기, 11·12 들어 올리기, 13 눈 감기, 14·15 두리번
var _act: Texture2D; var _emo := false; var _hold: Array = []; var _row := 0
var _beat := randf() * TAU; var _pant := 0.0; var _wink := randf_range(1.0, 4.0); var _rest := 0.0; var _step := 0.0; var _cells: Vector2; var _h := 0.0; var _px := 0.0

func setup(sheet: String, cell: Vector2i, px: float) -> Actor:
	_h = cell.y; _px = px; var tex: Texture2D = load("res://art/%s.webp" % sheet); var q := QuadMesh.new(); q.size = Vector2(cell) * px; q.center_offset = Vector3(0, _base(), 0); mesh = q
	_cells = Vector2(roundf(tex.get_width() * cell.y / (tex.get_height() / 8.0 * cell.x)), 8) # 그림은 cell보다 몇 배 촘촘하다
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/sprite.gdshader"); m.set_shader_parameter("atlas", tex); m.set_shader_parameter("cells", _cells); if ResourceLoader.exists("res://art/%s_m.webp" % sheet): m.set_shader_parameter("dye", load("res://art/%s_m.webp" % sheet))
	_act = null; if ResourceLoader.exists("res://art/%s_a.webp" % sheet): _act = load("res://art/%s_a.webp" % sheet); m.set_shader_parameter("act", _act); m.set_shader_parameter("act_dye", load("res://art/%s_a_m.webp" % sheet))
	if columns() == 8: var k: float = {"sori": 258, "smith": 338}.get(sheet, 314) / 384.0; m.set_shader_parameter("joint", Vector2(0.988 - k * 0.36, 0.988 - k * 0.62))
	material_override = m; _emo = false; _hold = []
	layers = 2 # 바닥 표시(Decal)에 물들지 않도록 층을 나눈다
	return self

## 그림 아래쪽 여백(촘촘한 그림은 10칸, 나머지는 5칸)만큼 내려 발을 땅에 붙인다
func _base() -> float: return (_h * 0.5 - (10.0 if _px < 0.025 else 5.0)) * _px + 0.05
func acts() -> bool: return _act != null
## 몸짓 그림은 커서 주인공만 읽는다
func learn(sheet: String) -> void:
	var p := "res://art/%s_e.webp" % sheet; _emo = ResourceLoader.exists(p); if not _emo: return
	var m: ShaderMaterial = material_override; m.set_shader_parameter("emo", load(p)); m.set_shader_parameter("emo_dye", load(p.replace("_e.", "_e_m.")))
	p = "res://art/%s_f.webp" % sheet; if not ResourceLoader.exists(p): return
	m.set_shader_parameter("fish", load(p)); m.set_shader_parameter("fish_dye", load(p.replace("_f.", "_f_m."))); _hold = (load(p.replace(".webp", ".json")) as JSON).data
func can_fish() -> bool: return not _hold.is_empty()
## 낚시 그림에서 대 끝(which 0)이나 들어 올린 손(which 2)이 있는 자리
func grip(col: int, cam_yaw: float, which := 0) -> Vector3:
	var h: Array = _hold[_dir(cam_yaw)][col]; var s := _px * _h / 528.0; var b := Basis(Vector3.UP, cam_yaw); return position + b.x * h[which] * s + Vector3.UP * (_base() - _h * _px * 0.5 + h[which + 1] * s) + b.z * 0.04 * signf(cos(facing - cam_yaw) + 0.1)
func _dir(cam_yaw: float) -> int: return posmod(roundi((facing - cam_yaw) / (PI / 4)), 8)

## 숨쉬기. 달리고 나면 한동안 가쁘게 쉰다. amount는 몸을 움직이는 동안 0
func breathe(dt: float, amount := 1.0, nod := 0.0, run := false) -> void:
	_pant = minf(1.0, _pant + dt * 0.25) if run else maxf(0.0, _pant - dt * 0.16)
	_beat += dt * lerpf(1.85, 4.6, _pant); var b := pow(0.5 - 0.5 * cos(_beat), 0.85)
	set_instance_shader_parameter("life", Vector4(b * (1.0 + _pant * 0.5), sin(_beat * 0.5 + 0.8) * 0.5, nod, amount))
## 가만히 서 있을 때의 칸: 느린 몸짓 사이에 눈을 깜박이고 가끔 둘레를 둘러본다
func idle(dt: float, still: bool) -> int:
	const LOOP := [0, 24, 25, 26, 1, 27, 28, 29]
	if not still: _rest = 0.0; _step = 0.0; _wink = randf_range(1.5, 3.5); return LOOP[0]
	_rest += dt; _wink -= dt; var look := fmod(_rest, 9.0)
	if can_fish() and _rest > 9.0 and look < 2.6: _step = 4.0; return FISH + (14 if look < 1.2 else 15 if look < 2.4 else 13)
	if _wink < 0.13 and can_fish() and int(_step) % 8 == 0:
		if _wink < 0.0: _wink = randf_range(2.2, 4.6)
		return FISH + 13
	_step += dt * 2.6; if _wink < 0.13 and int(_step) % 8 != 0: _wink = 0.13
	return LOOP[int(_step) % 8]
func can_emote() -> bool: return _emo
func columns() -> int: return int(_cells.x)

## 뛰어오를 때 그림만 위로 띄운다
func lift(y: float) -> void: var q := mesh as QuadMesh; q.center_offset.y = _base() + y

func show_frame(col: int, cam_yaw: float) -> void:
	rotation.y = cam_yaw
	if col >= EMO and col < FISH: set_instance_shader_parameter("frame", Vector2(200 + (col - EMO) % 10, (col - EMO) / 10)); return
	_row = _dir(cam_yaw); set_instance_shader_parameter("frame", Vector2(300 + col - FISH if col >= FISH else col, _row))

func tint(c: Color, k: float) -> void: set_instance_shader_parameter("tint", Color(c.r, c.g, c.b, k))
func flash(v: float) -> void: set_instance_shader_parameter("flash", v)
