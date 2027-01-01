"""지형 높이와 땅 종류를 미리 계산한다. 사용: python3 bake_world.py
height.bin: 321x321 float32(0.5m 간격, x -80..80, z -80..80), surface.png: R 흙, G 풀색, B 노란 꽃. purple.png: 보라 꽃"""
import json, pathlib
import numpy as np
from PIL import Image

ART = pathlib.Path(__file__).resolve().parent.parent / 'art'
HALF = 80; POND = (21.0, -11.0, 9.5)
PATHS = [[(-6, -1), (-20, -6), (-30, -5), (-38, -8)], [(-20, -6), (-26, 8), (-27, 26)], [(6, 2), (20, 8), (34, 6), (52, 14), (74, 12)], [(-1.5, -6), (-3, -22), (8, -36), (2, -52), (6, -72)], [(-1, 13), (4, 24), (-2, 40)], [(44, 8), (37, 2)], [(44, 8), (45, 0)], [(31, 6.5), (32, -5), (35.5, -14), (39.5, -24), (40, -37)], [(44, 8), (52, 3)], [(44, 8), (41, 17)], [(34, 6), (44, 8)], [(5.5, -2.5), (9.5, -6), (11.6, -8.4)]]
PATHS.append([(-27, 26), (-31, 36), (-39, 40), (-46, 36)]) # 속 빈 거목으로
lerp = lambda a, b, t: a + (b - a) * t
def smooth(a, b, v): t = np.clip((v - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def noise(x, y, seed=0):
    T = np.random.default_rng(77 + seed).random((256, 256)); xi, yi = np.floor(x).astype(int), np.floor(y).astype(int); u, v = x - xi, y - yi; u = u * u * (3 - 2 * u); v = v * v * (3 - 2 * v)
    g = lambda a, b: T[(xi + a) & 255, (yi + b) & 255]
    return lerp(lerp(g(0, 0), g(1, 0), u), lerp(g(0, 1), g(1, 1), u), v) * 2 - 1
def fbm(x, y, s=0): return noise(x, y, s) * .6 + noise(x * 2.1 + 7, y * 2.1 + 3, s) * .28 + noise(x * 4.3, y * 4.3, s) * .12
def pdist(x, z):
    b = np.full(x.shape, 1e9)
    for p in PATHS:
        for (ax, az), (bx, bz) in zip(p, p[1:]): dx, dz = bx - ax, bz - az; t = np.clip(((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz), 0, 1); b = np.minimum(b, np.hypot(x - ax - dx * t, z - az - dz * t))
    return b
def grid(n): a = np.linspace(-HALF, HALF, n); return np.meshgrid(a, a)
def height(x, z):
    r, d = np.hypot(x, z), np.hypot(x - POND[0], z - POND[1]); h = (fbm(x * .045, z * .045) + .25) * 4.2 * smooth(9, 40, r); pf = smooth(POND[2], POND[2] + 11, d)
    h = h * pf + smooth(58, 82, np.maximum(abs(x), abs(z))) * 9 + smooth(-16, -62, z) * 8 * pf
    vil = np.hypot(x - 44, z - 8); h = lerp(h, 0.55, smooth(21, 14, vil)) # 마을 터는 평평하게
    are = np.hypot(x - 2, z + 53); h = lerp(h, 8.2, smooth(15, 9, are)) # 보스가 사는 등성이 마당
    val = np.hypot(x - 40, z + 37); h = lerp(h, 3.6, smooth(17, 10, val)) # 옛 물길 골짜기
    h = lerp(h, 2.2, smooth(3.3, 2.4, np.hypot(x - 48.5, z + 37.5)))
    oak = np.hypot(x + 46, z - 36); h = lerp(h, 1.6, smooth(13, 7, oak)) # 속 빈 거목 빈터
    sh = d + noise(x * .35, z * .35, 3) * 1.1
    return lerp(h, -1.9, smooth(POND[2] + .8, POND[2] - 3.5, sh))
x, z = grid(321); height(x, z).astype('<f4').tofile(ART / 'height.bin')
x, z = grid(1024); r = np.hypot(x, z); d = np.hypot(x - POND[0], z - POND[1]) + noise(x * .35, z * .35, 3) * 1.1; n = noise(x * .55, z * .55, 1) * 1.3 + noise(x * 1.9, z * 1.9, 1) * .4
dirt = np.maximum.reduce([smooth(7.5 - z * .1, 7.0 - z * .1, r - n * 1.1), smooth(1.9 + n * .5, 1.3 + n * .5, pdist(x, z)), smooth(7 + n, 6.2 + n, np.hypot(x - 44, z - 8)), smooth(9 + n, 8 + n, np.hypot(x - 2, z + 53)) * .9, smooth(6.5 + n, 5.5 + n, np.hypot(x - 40, z + 37)), smooth(POND[2] + 2.1, POND[2] + 1.1, d + n * .5)])
near = smooth(32, 9, r); tone = np.clip(noise(x * .16, z * .16, 2) * .5 + .5, 0, 1)
yel = np.clip(smooth(.05 - near * .5, .5 - near * .45, fbm(x * .11, z * .11, 4)) * (.22 + .24 * near) + .13 * near, 0, 1); pur = np.clip(smooth(.3, .48, fbm(x * .17 + 60, z * .17, 5)) * (.3 + .2 * near), 0, 1)
Image.fromarray((np.stack([dirt, tone, yel], -1) * 255).astype(np.uint8)).save(ART / 'surface.png')
Image.fromarray((pur * 255).astype(np.uint8)).save(ART / 'purple.png')
