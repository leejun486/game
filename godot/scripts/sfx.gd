class_name Sfx
extends Node
## 녹음된 효과음(sound/)을 골라 재생하고, 비·바람·새·벌레·모닥불 소리를 섞는다.

var _bank := {}
var _pool: Array[AudioStreamPlayer] = []
var _last := {}
var _amb := {}
var want := {} # 배경 소리 이름 -> 크기(0~1)

func _ready() -> void:
	for i in 14: var p := AudioStreamPlayer.new(); add_child(p); _pool.append(p)
	for f in ResourceLoader.list_directory("res://sound"):
		if not f.ends_with(".ogg"): continue
		var s: AudioStreamOggVorbis = load("res://sound/" + f); var id := f.get_basename()
		if id.begins_with("loop_"):
			s.loop = true; var p := AudioStreamPlayer.new(); p.stream = s; p.volume_linear = 0.0; add_child(p); _amb[id.trim_prefix("loop_")] = p
		else:
			var key := id.substr(0, id.rfind("_")); _bank.get_or_add(key, []).append(s)

func has(id: String) -> bool: return _bank.has(id)

func play(id: String, vol := 1.0) -> void:
	var list: Array = _bank[id]; var i := randi() % list.size()
	if list.size() > 1 and i == int(_last.get(id, -1)): i = (i + 1) % list.size() # 같은 소리가 연달아 나지 않게
	_last[id] = i
	for p in _pool:
		if not p.playing: p.stream = list[i]; p.pitch_scale = randf_range(0.93, 1.07) if id not in ["quest", "level"] else 1.0; p.volume_linear = vol; p.play(); return

func step(dt: float) -> void:
	for id: String in _amb:
		var p: AudioStreamPlayer = _amb[id]; var w: float = want.get(id, 0.0); var v := move_toward(p.volume_linear, w, dt * 0.6); p.volume_linear = v
		if v > 0.001 and not p.playing: p.play()
		elif v <= 0.001 and p.playing: p.stop()
