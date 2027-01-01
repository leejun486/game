class_name Sfx
extends Node
## 짧은 효과음을 직접 합성한다.

var _bank := {}
var _pool: Array[AudioStreamPlayer] = []

func _ready() -> void:
	for i in 10: var p := AudioStreamPlayer.new(); p.volume_db = -8.0; add_child(p); _pool.append(p)
	_bank = {"shoot": _tone([[620.0, 180.0, 0.16]], 0.35), "hit": _tone([[210.0, 70.0, 0.13]], 0.6), "hurt": _tone([[150.0, 55.0, 0.24]], 0.5), "boom": _tone([[110.0, 28.0, 0.6]], 0.9), "roll": _tone([[320.0, 110.0, 0.18]], 0.3),
		"quest": _chord([440.0, 587.3, 740.0]), "level": _chord([523.3, 659.3, 784.0, 1046.5]), "read": _chord([659.3, 880.0]), "splash": _tone([[420.0, 130.0, 0.28]], 1.3), "bite": _tone([[700.0, 900.0, 0.07], [900.0, 1200.0, 0.1]], 0.1), "talk": _tone([[520.0, 480.0, 0.05]], 0.0)}

func play(id: String) -> void:
	for p in _pool:
		if not p.playing: p.stream = _bank[id]; p.pitch_scale = randf_range(0.95, 1.05); p.play(); return

func _wav(s: PackedFloat32Array) -> AudioStreamWAV:
	var b := PackedByteArray(); b.resize(s.size() * 2)
	for i in s.size(): b.encode_s16(i * 2, int(clampf(s[i], -1.0, 1.0) * 26000.0))
	var w := AudioStreamWAV.new(); w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = 22050; w.data = b; return w

func _tone(parts: Array, grit: float) -> AudioStreamWAV:
	var s := PackedFloat32Array()
	for q: Array in parts:
		var n := int(q[2] * 22050); var ph := 0.0; var lp := 0.0
		for i in n: var t := float(i) / n; ph += TAU * q[0] * pow(q[1] / q[0], t) / 22050.0; lp = lerpf(lp, randf_range(-1, 1), 0.35); s.append((sin(ph) * 0.6 + lp * grit) * pow(1.0 - t, 2.2))
	return _wav(s)

func _chord(notes: Array) -> AudioStreamWAV:
	var s := PackedFloat32Array(); s.resize(int((notes.size() * 0.1 + 0.9) * 22050))
	for k in notes.size():
		for i in int(0.85 * 22050): var t := i / 22050.0; s[int(k * 2205) + i] += (sin(TAU * notes[k] * t) + 0.35 * sin(TAU * notes[k] * 2.0 * t) * exp(-t * 6.0)) * exp(-t * 5.0) * 0.28
	return _wav(s)
