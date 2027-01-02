class_name Actor
extends MeshInstance3D
## 늘 카메라 쪽을 보고 서는 그림 캐릭터. 보는 방향에 맞는 그림을 8방향 중에서 고른다.

var facing := 0.0
const ACT := 100 # 이 번호부터는 공격 동작 그림(이름_a): 0~7 첫째, 8~15 둘째, 16~23 셋째, 24 숨 고르기, 25 힘 모으기, 26 마법 모으기, 27 이어 쓰기, 28 맞음, 29 쓰러짐
const EMO := 1000 # 몸짓 그림(이름_e): 1000 + 줄 * 10 + 칸
var _act: Texture2D; var _emo := false; var _cells: Vector2; var _h := 0.0; var _px := 0.0

func setup(sheet: String, cell: Vector2i, px: float) -> Actor:
	_h = cell.y; _px = px; var tex: Texture2D = load("res://art/%s.webp" % sheet); var q := QuadMesh.new(); q.size = Vector2(cell) * px; q.center_offset = Vector3(0, _base(), 0); mesh = q
	_cells = Vector2(roundf(tex.get_width() * cell.y / (tex.get_height() / 8.0 * cell.x)), 8) # 그림은 cell보다 몇 배 촘촘하다
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/sprite.gdshader"); m.set_shader_parameter("atlas", tex); m.set_shader_parameter("cells", _cells); if ResourceLoader.exists("res://art/%s_m.webp" % sheet): m.set_shader_parameter("dye", load("res://art/%s_m.webp" % sheet))
	_act = null; if ResourceLoader.exists("res://art/%s_a.webp" % sheet): _act = load("res://art/%s_a.webp" % sheet); m.set_shader_parameter("act", _act); m.set_shader_parameter("act_dye", load("res://art/%s_a_m.webp" % sheet))
	material_override = m; _emo = false
	layers = 2 # 바닥 표시(Decal)에 물들지 않도록 층을 나눈다
	return self

## 그림 아래쪽 여백(촘촘한 그림은 10칸, 나머지는 5칸)만큼 내려 발을 땅에 붙인다
func _base() -> float: return (_h * 0.5 - (10.0 if _px < 0.025 else 5.0)) * _px + 0.05
func acts() -> bool: return _act != null
## 몸짓 그림은 커서 주인공만 읽는다
func learn(sheet: String) -> void:
	var p := "res://art/%s_e.webp" % sheet; _emo = ResourceLoader.exists(p); if not _emo: return
	var m: ShaderMaterial = material_override; m.set_shader_parameter("emo", load(p)); m.set_shader_parameter("emo_dye", load(p.replace("_e.", "_e_m.")))
func can_emote() -> bool: return _emo
func columns() -> int: return int(_cells.x)

## 뛰어오를 때 그림만 위로 띄운다
func lift(y: float) -> void: var q := mesh as QuadMesh; q.center_offset.y = _base() + y

func show_frame(col: int, cam_yaw: float) -> void:
	rotation.y = cam_yaw
	if col >= EMO: set_instance_shader_parameter("frame", Vector2(200 + (col - EMO) % 10, (col - EMO) / 10)); return
	set_instance_shader_parameter("frame", Vector2(col, posmod(roundi((facing - cam_yaw) / (PI / 4)), 8)))

func tint(c: Color, k: float) -> void: set_instance_shader_parameter("tint", Color(c.r, c.g, c.b, k))
func flash(v: float) -> void: set_instance_shader_parameter("flash", v)
