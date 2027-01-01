"""천년 뿌리숲의 모양을 미리 계산한다. 사용: python3 bake_grove.py
grove.bin: 201x233 float32 세 겹(0.5m 간격, x 410..510, z -66..50). 길에서 벗어난 거리(음수면 걸을 수 있음), 높이, 흙길"""
import pathlib
import numpy as np
ART = pathlib.Path(__file__).resolve().parent.parent / 'art'
GLADES = [(454, 29, 7), (460, 9, 9.5), (435, 17, 6), (431, 5, 3.5), (489, -3, 6.5), (492, 15, 4), (458, -9, 5), (436, -15, 6.5), (474, -14, 3.6), (460, -33, 13.5)]
PATHS = [[(458, 26), (465, 20), (462, 13)], [(452, 10), (444, 13), (437, 17)], [(433, 12), (431, 6)], [(468, 8), (478, 10), (485, 5), (489, 0)], [(480, 10), (491, 15)], [(460, 1), (459, -7)], [(454, -9), (446, -6), (438, -12)], [(462, -10), (473, -14)], [(459, -12), (460, -21)]]
def noise(x, y, seed):
    T = np.random.default_rng(seed).random((256, 256)); xi, yi = np.floor(x).astype(int), np.floor(y).astype(int); u, v = x - xi, y - yi; u = u * u * (3 - 2 * u); v = v * v * (3 - 2 * v); g = lambda a, b: T[(xi + a) & 255, (yi + b) & 255]
    return (g(0, 0) * (1 - u) + g(1, 0) * u) * (1 - v) + (g(0, 1) * (1 - u) + g(1, 1) * u) * v
def smooth(a, b, v): t = np.clip((v - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
x, z = np.meshgrid(np.linspace(410, 510, 201), np.linspace(-66, 50, 233)); road = np.full(x.shape, 1e9)
for p in PATHS:
    for (ax, az), (bx, bz) in zip(p, p[1:]): dx, dz = bx - ax, bz - az; t = np.clip(((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz), 0, 1); road = np.minimum(road, np.hypot(x - ax - dx * t, z - az - dz * t))
d = np.minimum(np.min([np.hypot(x - a, z - b) - r for a, b, r in GLADES], 0), road - 2.4) + (noise(x * .45, z * .45, 5) - .5) * 1.1
h = smooth(0.1, 3.6, d) * 1.7 + smooth(2.5, 14, d) * 2.2 + smooth(.5, 3, d) * (noise(x * .3, z * .3, 9) - .4) * 1.5
n = noise(x * .8, z * .8, 3) * 1.4 - .7; dirt = np.maximum.reduce([smooth(1.7 + n, .9 + n, road), smooth(4.4 + n, 3.4 + n, np.hypot(x - 460, z - 9)), smooth(8.5 + n, 7.0 + n, np.hypot(x - 460, z + 33)) * .9, smooth(3.4 + n, 2.4 + n, np.hypot(x - 451, z - 26))])
np.stack([d, h, dirt]).astype('<f4').tofile(ART / 'grove.bin')
