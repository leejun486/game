class_name Music
extends Node
## 장소, 시간, 계절에 맞춰 곡을 부드럽게 바꾼다.

var _players := {}
var _now := ""

func _ready() -> void:
	for id: String in ["spring", "summer", "autumn", "winter", "village", "night", "boss", "deep", "grove"]:
		var p := AudioStreamPlayer.new(); var s: AudioStreamOggVorbis = load("res://music/%s.ogg" % id); s.loop = true; p.stream = s; p.volume_db = -60.0; add_child(p); _players[id] = p

func want(id: String) -> void:
	if id == _now: return
	_now = id
	if not _players[id].playing: _players[id].play()

func _process(dt: float) -> void:
	for id: String in _players:
		var p: AudioStreamPlayer = _players[id]; p.volume_db = move_toward(p.volume_db, -8.0 if id == _now else -60.0, dt * 18.0)
		if p.playing and p.volume_db <= -59.0 and id != _now: p.stop()
