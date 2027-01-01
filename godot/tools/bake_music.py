"""배경음악을 합성한다(뜯는 현, 피리, 북). 사용: python3 bake_music.py  (ffmpeg 필요)"""
import pathlib, subprocess
import numpy as np
SR = 32000; OUT = pathlib.Path(__file__).resolve().parent.parent / 'music'; OUT.mkdir(exist_ok=True)
hz = lambda m: 440 * 2 ** ((m - 69) / 12)
def pluck(m, dur, bright=.5):
    n = int(SR * dur); p = SR / hz(m); N = int(p); R = np.random.default_rng(int(m * 7)); b = R.uniform(-1, 1, N); k = np.array([.25, .5, .25])
    for _ in range(int((1 - bright) * 6)): b = np.convolve(np.r_[b[-1], b, b[0]], k, 'valid')
    o = np.zeros(n); c = b.copy(); i = 0
    while i < n: L = min(N, n - i); o[i:i + L] = c[:L]; c = (c * .5 + np.roll(c, 1) * .5) * .9965; i += N
    return o * np.exp(-np.arange(n) / SR * 1.1) / (np.abs(o).max() + 1e-9)
def flute(m, dur):
    t = np.arange(int(SR * dur)) / SR; vib = np.sin(6.2832 * 4.8 * t) * .006 * np.clip(t * 2, 0, 1); ph = 6.2832 * hz(m) * np.cumsum(1 + vib) / SR
    br = np.random.default_rng(1).normal(0, 1, len(t)); br = np.convolve(br, np.ones(6) / 6, 'same'); e = np.clip(t / .12, 0, 1) * np.clip((dur - t) / .25, 0, 1)
    return (np.sin(ph) + .28 * np.sin(2 * ph) + .1 * np.sin(3 * ph) + br * .05) * e
def pad(ms, dur):
    t = np.arange(int(SR * dur)) / SR; e = np.clip(t / 1.2, 0, 1) * np.clip((dur - t) / 1.2, 0, 1); return sum(np.sin(6.2832 * hz(m) * t * (1 + d)) for m in ms for d in (-.0015, .0015)) / len(ms) * e
def drum(f, dur, grit): t = np.arange(int(SR * dur)) / SR; return np.sin(6.2832 * f * (t + .03 * (1 - np.exp(-t * 30)))) * np.exp(-t * 7) + np.random.default_rng(3).normal(0, 1, len(t)) * np.exp(-t * 40) * grit
class Mix:
    def __init__(s, sec): s.n = int(SR * sec); s.b = np.zeros((s.n, 2))
    def add(s, x, at, g, pan=0.): i = (int(at * SR) + np.arange(len(x))) % s.n; np.add.at(s.b, (i, 0), x * g * (1 - pan) ** .5); np.add.at(s.b, (i, 1), x * g * (1 + pan) ** .5)
    def save(s, name):
        w = np.zeros_like(s.b); R = np.random.default_rng(8) # 잔향: 끝이 처음으로 이어지도록 돌려 쌓는다
        for k in range(26): d = int(SR * R.uniform(.03, 1.4)); w += np.roll(s.b[:, ::-1 if k % 2 else 1], d, 0) * .16 * np.exp(-d / SR * 2.2)
        o = s.b + w; o = np.tanh(o / np.abs(o).max() * 1.5) * .6; raw = (o * 32767).astype('<i2').tobytes()
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 's16le', '-ar', str(SR), '-ac', '2', '-i', '-', '-c:a', 'libvorbis', '-q:a', '3', str(OUT / name)], input=raw, check=True)
def tune(name, bpm, bars, roots, scale, seed, dens, flute_on, oct_=0):
    R = np.random.default_rng(seed); q = 60 / bpm; M = Mix(bars * 4 * q); idx = 5; phrase = [[(s, int(R.integers(-2, 3))) for s in range(8) if s % 4 == 0 or R.random() < dens] for _ in range(4)]
    for b in range(bars):
        t0 = b * 4 * q; r = roots[b % len(roots)]; M.add(pad([r, r + 7, r + 12], 4 * q + 1.2), t0, .10)
        for i, o in enumerate((0, 7, 12, 7)): M.add(pluck(r + o, 2.4, .25), t0 + i * q, .2, -.3)
        for s, mv in phrase[(b % 4) if b % 8 < 6 else 3 - b % 2]:
            idx = int(np.clip(idx + mv, 1, 11)); 
            if b % 4 == 3 and s >= 4: idx = 5 if s == 4 else idx
            m = scale[idx % 5] + 12 * (idx // 5) + oct_; M.add(pluck(m, 2.2, .6), t0 + s * q / 2 + R.uniform(0, .012), .34, .25)
            if R.random() < .12: M.add(pluck(m + 12, 1.6, .7), t0 + s * q / 2 + q / 4, .13, .45)
        if flute_on and b % 8 >= 4 and b % 2 == 0: k = idx; M.add(flute(scale[k % 5] + 12 * (k // 5) + oct_, 2.6 * q), t0, .13, -.1); k = min(11, k + 1); M.add(flute(scale[k % 5] + 12 * (k // 5) + oct_, 3.6 * q), t0 + 3 * q, .12, -.1)
    M.save(name)
G = [55, 57, 59, 62, 64]; Am = [57, 60, 62, 64, 67]
tune('day.ogg', 84, 24, [43, 40, 45, 38, 43, 40, 36, 38], G, 11, .55, True)
tune('village.ogg', 104, 24, [43, 38, 40, 36, 43, 38, 45, 38], [x + 0 for x in G], 23, .8, True)
tune('night.ogg', 60, 16, [45, 41, 36, 40], Am, 5, .25, True)
# 보스: 북과 낮은 현의 반복
q = 60 / 138; M = Mix(16 * 4 * q); R = np.random.default_rng(2)
for b in range(16):
    t = b * 4 * q; r = [33, 33, 36, 31][b // 2 % 4]
    for s in (0, 3, 4, 6): M.add(drum(62, .6, .12), t + s * q / 2, .8 if s in (0, 4) else .5)
    for s in (2, 5, 7): M.add(drum(150, .25, .35), t + s * q / 2, .25, .3)
    for s in range(8): M.add(pluck(r + (0, 12, 7, 12, 0, 12, 10, 7)[s] + 12, .9, .5), t + s * q / 2, .36, -.25)
    M.add(pad([r + 12, r + 19, r + 24], 4 * q + 1), t, .12)
    if b % 4 > 1:
        for s in range(0, 8, 2): M.add(pluck(Am[int(R.integers(0, 5))] + 12, 1.2, .8), t + s * q / 2, .3, .3)
    if b % 8 >= 4 and b % 2 == 0: M.add(flute(Am[(b // 2) % 5] + 12, 3.5 * q), t, .16)
M.save('boss.ogg')
