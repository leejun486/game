class_name Place
extends Node3D
## 바깥 지도에서 멀리 떨어진 곳에 지은 지역(고대 수로, 천년 뿌리숲)이 함께 갖는 모양

var g: Game
var chests: Array = []
var start := Vector2.ZERO; var out := Vector2.ZERO; var door := Vector2.ZERO # 들어선 자리, 나가는 곳, 바깥의 문
var label := ""; var song := ""; var tilt := 0.56; var plan_rect := Rect2(); var plan_tex: ImageTexture

func inside() -> bool: return g.here() == self
func solid(_x: float, _z: float, _fly := false) -> bool: return false
func sight(_a: Vector3, _b: Vector3) -> bool: return true
func near() -> Dictionary: return {}
func use(_t: Dictionary) -> void: pass
func tick(_dt: float) -> void: pass
func sky(_env: Environment, _sun: DirectionalLight3D) -> void: pass
func sounds(_fire: float) -> Dictionary: return {}
