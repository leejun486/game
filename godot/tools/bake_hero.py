"""고를 수 있는 여덟 명, 마을 사람, 몬스터를 손그림처럼 매끈한 8방향 그림(art/*.webp)으로 찍는다. 계산은 paint.c가 맡는다.
사용: python3 bake_hero.py [이름…]   이름을 주면 그것만 찍는다 (hero, hero_1, bori, slime …). numpy, scipy, pillow, gcc가 필요하다
칸: 0~1 서기, 2~7 걷기, 8~9 활쏘기, 10~13 구르기, 14~15 낚시와 요리, 16~17 지팡이 마법
이름_a: 공격 동작 열여섯 칸. 0~4 첫째, 5~9 둘째, 10~14 셋째, 15 숨 고르기"""
import sys, os, ctypes, subprocess, tempfile
from pathlib import Path
from multiprocessing import Pool
from scipy.ndimage import gaussian_filter, map_coordinates
from bake_sprites import ART, MAT, V, ramp, roty, rotx
import bake_characters as C
import numpy as np, math
from PIL import Image

HERE = Path(__file__).resolve().parent
CELL, PX, FOOT, SS = 432, 0.006, 30, 2
M = {
    'skin': ramp('9c5540', 'd08a66', 'f0b890', 'ffdcb8'), 'hair': ramp('544a78', '8479a8', 'b4acd0', 'dcd8ec'), 'under': ramp('463e62', '5c5480', '726a98', '8a82ae'), 'hairL': ramp('564e74', '7c74a0', 'a49cc4', 'd0cae2'), 'cape': ramp('340a12', '66181c', '922a24', 'b4402f'),
    'tunic': ramp('4c280e', '874e10', 'b8781c', 'd89c34'), 'hem': ramp('7c4e18', 'b88434', 'dcb45c', 'f4dc98'), 'linen': ramp('5c5048', '978a78', 'ccc2a8', 'f0ead6'), 'rope': ramp('6a5840', 'a8946e', 'dccca4', 'f8efd4'),
    'pants': ramp('20141c', '38242a', '54383a', '745250'), 'boot': ramp('301410', '5e2c1a', '8e4e28', 'c08048'), 'sole': ramp('20121a', '34201e', '4c3028', '644034'), 'wood': ramp('2c1812', '553020', '84502e', 'b47c44'),
    'gold': ramp('7a4618', 'b97a26', 'e6b042', 'ffe48a'), 'steel': ramp('44506a', '7a8aa2', 'b4c2d0', 'f0f6fa'), 'strap': ramp('341a14', '5a3020', '84502e', 'ac7848'),
}
FLAT = {'lash': '2a1c34', 'white': 'f8f4f4', 'iris': '5470b8', 'iris2': '90b4e8', 'glint': 'ffffff', 'blush': 'ee9c86', 'mouth': '9c5040', 'brow': '8078a0', 'stitch': 'f0dcb4', 'seam': '8c5418', 'bind': '8c6c4c'}

class Shape:
    """도형 목록. new(k)부터 다음 new()까지는 한 묶음으로 부드럽게 이어 붙인다"""
    G = 0
    def __init__(s, up): s.P = []; s.m = []; s.up = up; s.k = 0
    def new(s, k=0): Shape.G += 1; s.k = k; return s
    def add(s, t, c, r, v, m):
        if not s.k: Shape.G += 1
        s.P.append([t, Shape.G, s.k, s.up, *c, r, *v] + [0] * (18 - len(v))); s.m.append(m); return s
    def cap(s, a, b, ra, rb, m): a, b = V(*a), V(*b); return s.add(0, (a + b) / 2, np.linalg.norm(a - b) / 2 + max(ra, rb), (*a, *b, ra, rb), m)
    def flat(s, a, b, ra, rb, n, f, m): a, b = V(*a), V(*b); return s.add(7, (a + b) / 2, np.linalg.norm(a - b) / 2 + max(ra, rb), (*a, *b, ra, rb, *n, f), m)
    def ell(s, c, r, m): return s.add(1, c, max(r), (*c, *r), m)
    def fn(s, f, m): return s.add(*f, m)
    def chain(s, pts, rs, m, k=0.02):
        own = not s.k
        if own: s.new(k)
        for i in range(len(pts) - 1): s.cap(pts[i], pts[i + 1], rs[i], rs[i + 1], m)
        if own: s.new()
        return s
    def put(s, L, f=lambda p: p, k=1.0):
        for q in L:
            if q[0] == 'c': s.cap(f(q[1]), f(q[2]), q[3][0] * k, q[3][1] * k, q[4])
            elif q[0] == 'e': s.ell(f(q[1]), q[2] * k, q[4])
            else: R = q[3][1] if q[3][1] is not None else np.eye(3); s.add(5, q[1], float(np.linalg.norm(q[2])), (*q[1], *q[2], q[3][0], *np.asarray(R).ravel()), q[4])
        return s

def cone(y0, y1, r0, r1, sx, sz, n=8, amp=0.0, thick=0.014, pw=1.0, back=0.0, phase=0.0, kind=2):
    """위 y0에서 아래 y1로 벌어지는 천. 아래로 갈수록 주름이 깊어진다"""
    return kind, (0, (y0 + y1) / 2, 0), math.hypot((y0 - y1) / 2, r1 + amp * 2 + back), (y0, y1, r0, r1, sx, sz, n, amp, thick, pw, back, phase)
def wing(y0, y1, fl): return 3, (0, (y0 + y1) / 2, -0.25), 0.62, (y0, y1, fl) # 등 뒤로 길게 늘어지는 망토
def ring(y, r, t, sx=1.0, sz=1.0, tilt=0.0, tw=0): return 4, (0, y, 0), r + t + 0.03, (y, r, t, sx, sz, tilt, tw)

HC = V(0, 1.545, -0.01) # 머리 가운데
def lock(S, az, e0, e1, r=0.225, w=0.06, twist=0.0, tip=0.05, m='hair', n=9, f=2.0):
    """정수리 쪽 e0에서 아래쪽 e1로 비스듬히 흐르는 납작한 머리 가닥. 끝은 뾰족하게 모이며 흐르던 쪽 바깥으로 삐친다"""
    P = []; Nn = []; sg = 1 if twist >= 0 else -1
    for i in range(n):
        t = i / (n - 1); e = e0 + (e1 - e0) * t; a = az + twist * t ** 1.4; q = r * (1 + 0.07 * math.sin(math.pi * t)); u = V(math.sin(a) * math.cos(e), math.sin(e) * 0.97, math.cos(a) * math.cos(e)); P.append(HC + u * q); Nn.append(u)
    out = V(math.sin(a), 0, math.cos(a)); side = V(math.cos(a), 0, -math.sin(a)) * sg
    for k in (0.5, 1.0): P.append(P[n - 1] + (out * (0.10 + 0.35 * k) + side * 0.75 * k + V(0, -0.85 + 0.25 * k, 0)) * tip * k); Nn.append(Nn[n - 1])
    ribbon(S, P, Nn, w, m, f)
def ribbon(S, P, Nn, w, m, f=2.3, root=0.35):
    """납작하고 끝이 뾰족한 가닥 하나"""
    S.new(0.012); N = len(P); q = np.arange(N) / (N - 1); W = w * np.minimum(1, root + (1 - root) * np.sin(np.minimum(1, q / 0.42) * math.pi / 2)) * np.clip((1 - q) / 0.62, 0.015, 1) ** 0.85
    for i in range(N - 1): S.flat(P[i], P[i + 1], W[i], W[i + 1], Nn[i] / np.linalg.norm(Nn[i]), f, m)
    S.new()

def hair(S, style='short', hat=False, back=0.0):
    if style == 'hood':
        S.ell(HC + V(0, 0.018, -0.050), (0.250, 0.245, 0.232), 'hoodm').cap(HC + V(0, 0.12, -0.16), HC + V(0, 0.06, -0.34), 0.13, 0.02, 'hoodm')
        for a, e, tw in ((-0.5, 0.22, 0.3), (-0.05, 0.26, 0.3), (0.4, 0.22, 0.25)): lock(S, a, 1.0, e, 0.205, 0.045, tw, 0.03)
        return
    R = np.random.default_rng(11); U = R.uniform; S.ell(HC + V(0, 0.015, -0.032), (0.210, 0.204, 0.202), 'under')
    for i in range(12): # 목덜미와 옆: 그늘 속의 짧은 가닥
        a = math.pi * (0.42 + 1.16 * i / 11); lock(S, a, -0.05, -0.80 - 0.12 * math.cos(a - math.pi) + U(-0.08, 0.08), 0.198, U(0.050, 0.066), (1 if i % 3 else -1) * U(0.10, 0.35), U(0.07, 0.12), 'hairL')
    for i in range(7): # 옆과 뒤를 덮는 넓은 가닥
        a = math.pi * (0.47 + 0.92 * i / 6) + U(-.08, .08); lock(S, a - 0.35, 0.95, (-0.52, -0.22, -0.46, -0.10, -0.50, -0.26, -0.44)[i], 0.216 + 0.007 * (i % 2), U(0.070, 0.088), U(0.55, 0.95) * (1 if i != 4 else -1), U(0.09, 0.14))
    for i in range(6): # 정수리에서 소용돌이치며 내려오는 큰 가닥
        a = i / 6 * math.tau + 0.35; lock(S, a, 1.38, (0.42, -0.10, -0.34, 0.00, -0.38, 0.30)[i] + 0.10 * max(0, math.cos(a + 0.6)), 0.230 + 0.008 * (i % 2), U(0.080, 0.098), (0.5, 0.45, 0.8, 0.9, 0.7, 0.5)[i], U(0.08, 0.13))
    for i in range(7): # 옆으로 삐친 짧은 가닥
        a = math.pi * (0.42 + 1.16 * i / 6); lock(S, a, 0.35 - 0.1 * (i % 2), -0.25 + 0.22 * (i % 3), 0.232, 0.040, 0.45 * (1 if i < 3 else -1), 0.13)
    for i in range(4): a = math.pi * (0.6 + 0.8 * i / 3) + U(-.15, .15); lock(S, a, 0.55 + U(-.2, .3), U(-0.45, -0.10), 0.238, U(0.024, 0.034), U(0.4, 0.9) * (-1 if i % 2 else 1), U(0.06, 0.10)) # 위에 얹힌 가는 가닥
    for i, (a, e, tw, w) in enumerate(((-1.46, -0.62, 0.00, .050), (-1.16, 0.00, 0.02, .056), (-0.72, 0.14, 0.24, .062), (-0.20, 0.20, 0.30, .062), (0.26, 0.17, 0.26, .060), (0.72, 0.13, 0.20, .056), (1.14, 0.00, 0.06, .050), (1.46, -0.62, 0.02, .050), (-0.42, 0.10, 0.12, .028), (0.56, 0.16, -0.16, .026))): lock(S, a, 0.72 if hat else 1.20, e, (0.218 if w > .04 else 0.232) + 0.008 * (i % 2), w, tw, 0.032) # 앞머리
    b = HC + V(0, 0, 0)
    if style == 'long':
        S.ell(b + V(0, -0.16, -0.115), (0.185, 0.30, 0.115), 'under')
        for i in range(12):
            x = ((i * 5) % 12 - 5.5) / 5.5; j = U(-1, 1); ribbon(S, [b + V(x * 0.18, 0.06, -0.17 + abs(x) * 0.08), b + V(x * 0.245, -0.16, -0.235 - back * 0.7 + abs(x) * 0.10), b + V(x * 0.25 + 0.01 * j, -0.38, -0.255 - back + abs(x) * 0.09), b + V(x * 0.23 + 0.02 * j, -0.58, -0.262 - back + abs(x) * 0.07 - 0.008 * (i % 3)), b + V(x * 0.20 + 0.05 * j, -0.74 + abs(x) * 0.05 + 0.05 * j, -0.25 - back)], [V(x * 0.9, 0.1, -1)] * 5, U(0.050, 0.075), 'hair' if i % 3 else 'hairL', 1.9, 0.8)
    if style == 'long0':
        for i in range(6): x = (i - 2.5) / 2.5; S.chain([b + V(x * 0.19, -0.02, -0.15 + abs(x) * 0.07), b + V(x * 0.25, -0.28, -0.235 + abs(x) * 0.07), b + V(x * 0.24, -0.50, -0.26 + abs(x) * 0.06), b + V(x * 0.20 + 0.03, -0.72 + abs(x) * 0.06 + 0.04 * (i % 2), -0.25)], [0.075, 0.082, 0.070, 0.008], 'hair')
        for q in (-1, 1): S.chain([b + V(q * 0.20, 0.0, 0.06), b + V(q * 0.235, -0.22, 0.12), b + V(q * 0.215, -0.42, 0.17), b + V(q * 0.20, -0.56, 0.17)], [0.045, 0.045, 0.036, 0.004], 'hair')
    if style == 'pony': S.ell(b + V(0, 0.15, -0.23), (0.06, 0.06, 0.05), 'tie'); S.chain([b + V(0, 0.16, -0.27), b + V(0, 0.05, -0.38), b + V(0.02, -0.20, -0.42), b + V(0.05, -0.45, -0.37), b + V(0.10, -0.62, -0.34)], [0.075, 0.095, 0.085, 0.055, 0.004], 'hair'); S.chain([b + V(0, 0.10, -0.34), b + V(-0.05, -0.18, -0.40), b + V(-0.09, -0.42, -0.35)], [0.06, 0.055, 0.004], 'hairL')
    if style == 'bun': S.ell(b + V(0, 0.255, -0.10), (0.115, 0.105, 0.11), 'hair').ell(b + V(0, 0.185, -0.09), (0.095, 0.03, 0.095), 'tie')
    if style == 'tails':
        for q in (-1, 1): S.ell(b + V(q * 0.235, 0.05, -0.05), (0.04, 0.04, 0.04), 'tie'); S.chain([b + V(q * 0.26, 0.04, -0.06), b + V(q * 0.345, -0.05, -0.05), b + V(q * 0.345, -0.20, -0.03), b + V(q * 0.30, -0.32, -0.01)], [0.055, 0.068, 0.05, 0.004], 'hair')
    if style == 'pony':
        for i in range(5): x = (i - 2) / 2; ribbon(S, [b + V(x * 0.02, 0.17, -0.25), b + V(x * 0.07, 0.07, -0.42), b + V(x * 0.095, -0.18, -0.475 + abs(x) * 0.03), b + V(x * 0.08 + 0.02, -0.42, -0.43), b + V(x * 0.06 + 0.07, -0.66 + 0.05 * abs(x), -0.37)], [V(x * 0.7, 0.2, -1)] * 5, 0.046, 'hair' if i % 2 == 0 else 'hairL', 1.8, 0.6)
    if hat: return
    for a, l in ((-1.3, 1.0), (-2.6, 0.7), (2.2, 0.8), (0.9, 0.6)): # 정수리에서 삐친 가닥
        d = V(math.sin(a), 0, math.cos(a)); q = HC + V(0, 0.195, -0.03); ribbon(S, [q, q + (d * 0.05 + V(0, 0.050, 0)) * l, q + (d * 0.115 + V(0, 0.066, 0)) * l, q + (d * 0.18 + V(0, 0.040, 0)) * l], [V(d[2], 0.8, -d[0])] * 4, 0.040, 'hair', 1.8, 0.8)

def dnn(a, k): return (a - k) / np.linalg.norm(a - k)
def limb(S, a, b, out, ra, rm, rb, m):
    a, b = V(*a), V(*b); e = (a + b) / 2 + V(*out); S.new(0.035).cap(a, e, ra, rm, m).cap(e, b, rm, rb, m); [S.cap(a + (e - a) * t - V(0.02, 0, 0), e + (b - e) * t + V(0.02, -0.03, 0.01), rm * 0.50, rm * 0.50, m) for t in (0.35, 0.80)]; S.new(); return e

def staff(S, h, d):
    """머리가 둥글게 말린 나무 지팡이. h를 쥐고 d 쪽이 위"""
    h, d = V(*h), V(*d) / np.linalg.norm(d); x = np.cross(d, V(0, 0, 1) if abs(d[2]) < 0.8 else V(0, 1, 0)); x /= -np.linalg.norm(x); k = 0.62; top = h + d * k
    S.cap(h - d * 0.72, h, 0.018, 0.022, 'w:wood').cap(h, top, 0.022, 0.028, 'w:wood'); c = top + x * 0.105; P = [c + (-x * math.cos(a) + d * math.sin(a)) * (0.105 - 0.010 * i) for i, a in enumerate(np.arange(9) * 0.55)]
    S.chain(P, [0.03 - 0.0016 * i for i in range(9)], 'w:wood'); S.cap(h + d * 0.10, h + d * 0.16, 0.030, 0.030, 'strap').cap(top - d * 0.08, top - d * 0.03, 0.034, 0.034, 'rope')

def build(pose, K):
    if 'raw' in K: lo, up = Shape(0), Shape(1); beast(lo, K['raw']); return lo, up
    g = pose.get; leg, arm, b, lean, shoot, cast, fish = (g(k, 0) for k in ('leg', 'arm', 'bob', 'lean', 'shoot', 'cast', 'fish')); y1, r1 = K.get('skirt', (0.645, 0.305)); cp = K.get('cape', 'short'); arms = K.get('arms'); tuck = 'roll' in pose; lo, up = Shape(0), Shape(1)
    # 다리
    for s in (-1, 1):
        sw = leg * s; lift = max(0, math.cos(g('ph', 0) + (0 if s > 0 else math.pi))) * 0.13 if 'ph' in pose else 0
        an = V(s * 0.140, 0.128 + lift, sw * 0.25 + s * 0.04) if not tuck else V(s * 0.1, 0.52, 0.16); hip = V(s * 0.088, 0.74 + b, 0); kn = (an + hip) / 2 + (V(s * 0.012, -0.02, 0.035 + lift * 0.75) if not tuck else V(s * 0.05, 0.08, 0.22))
        if shoot or cast: an = V(s * 0.15, 0.128, -s * 0.11); kn = (an + hip) / 2 + V(s * 0.02, -0.02, 0.04)
        if 'feet' in pose: x, z = pose['feet'][(s + 1) // 2]; rb = y1 < 0.5; z *= 0.25 if rb else 1; an = V(x, 0.128, z); kn = (an + hip) / 2 + V(s * 0.03, 0, -0.03 if rb else 0.05 - b * 0.9 + max(0, z) * 0.15)
        k2 = kn + (hip - kn) * 0.22; lo.new(0.03).cap(hip, k2, 0.100, 0.110, 'pants').cap(k2, kn + (hip - kn) * 0.10, 0.110, 0.086, 'pants').new(); w0 = kn; lo.cap(w0, an, 0.074, 0.064, 'wrap').cap(an - dnn(an, kn) * 0.045, an - dnn(an, kn) * 0.03, 0.080, 0.080, 'strap')
        dn = an - kn; dn /= np.linalg.norm(dn); fw = V(0, 0, 1) - dn * dn[2]; fw /= np.linalg.norm(fw); q = an + dn * 0.055
        sd = V(s * 0.016, 0, 0); lo.new(0.05).cap(an - dn * 0.005, q, 0.080, 0.078, 'boot').cap(q, q + fw * 0.085 + sd, 0.074, 0.080, 'boot').new(0.02)
        lo.add(5, q + fw * 0.035 + dn * 0.062 + sd * 0.5, 0.18, (*(q + fw * 0.035 + dn * 0.062 + sd * 0.5), 0.066, 0.022, 0.128, 0.020, *np.stack([np.cross(-dn, fw), -dn, fw], 1).ravel()), 'sole')
        lo.new()
    # 몸통
    fl = abs(lean) * 0.07
    up.cap((0, 1.17, 0), (0, 0.95, 0), 0.135, 0.15, 'c:tunic').fn(cone(0.95, y1, 0.15, r1, 1.0, 0.86, n=11, amp=0.014, pw=0.72, back=fl, phase=g('ph', 0) * 0.5), 'skirt').ell((0, 0.78, 0), (0.185, 0.12, 0.16), 'pants')
    if K.get('belt', 'rope') == 'rope':
        up.fn(ring(0.966, 0.160, 0.024, 1, 0.95, 0.05, 26), 'twist').fn(ring(0.918, 0.170, 0.024, 1, 0.95, -0.06, 27), 'twist')
        up.ell((0.07, 0.94, 0.165), (0.036, 0.034, 0.03), 'rope').cap((0.07, 0.93, 0.18), (0.085 + lean * 0.02, 0.77, 0.225), 0.018, 0.016, 'rope').cap((0.06, 0.93, 0.18), (0.035, 0.80, 0.222), 0.018, 0.015, 'rope').ell((0.085, 0.76, 0.228), (0.022, 0.03, 0.02), 'rope')
    else: up.fn(ring(0.94, 0.158, 0.030, 1, 0.95), 'strap').ell((0, 0.94, 0.172), (0.040, 0.036, 0.022), 'gold')
    if K.get('pouch', True):
        up.ell((0.185, 0.87, 0.06), (0.055, 0.065, 0.065), 'strap').ell((0.215, 0.885, 0.07), (0.03, 0.025, 0.045), 'strap')
    if cp == 'short':
        # 망토와 두건
        up.new(0.022).fn(cone(1.325, 1.030, 0.085, 0.375, 1.0, 0.74, n=7, amp=0.022, pw=0.40, back=fl * 1.5, thick=0.012, phase=0.6), 'cape')
        up.ell((0, 1.315, 0.0), (0.165, 0.058, 0.15), 'cape').ell((0, 1.285, -0.135), (0.170, 0.080, 0.095), 'cape'); up.chain([(-0.14, 1.285, -0.10), (-0.08, 1.20, -0.225), (0, 1.165, -0.250), (0.08, 1.20, -0.225), (0.14, 1.285, -0.10)], [0.034, 0.040, 0.046, 0.040, 0.034], 'cape')
        up.chain([(-0.17, 1.255, -0.09), (-0.105, 1.130, -0.262), (0, 1.072, -0.290), (0.105, 1.130, -0.262), (0.17, 1.255, -0.09)], [0.018, 0.034, 0.042, 0.034, 0.018], 'cape') # 두건 아래로 겹겹이 처지는 주름
        for q in (-1, 1): up.chain([(q * 0.15, 1.27, 0.02), (q * 0.235, 1.16, -0.02), (q * 0.300, 1.06, -0.05)], [0.016, 0.022, 0.014], 'cape').chain([(q * 0.11, 1.26, 0.09), (q * 0.19, 1.15, 0.13), (q * 0.235, 1.06, 0.165)], [0.014, 0.020, 0.012], 'cape')
        up.new()
        up.ell((0, 1.235, 0.190), (0.034, 0.034, 0.024), 'gold')
    else: # 짧은 망토가 없으면 어깨와 깃
        up.ell((0, 1.185, 0), (0.215, 0.085, 0.135), 'c:tunic').cap((0, 1.16, 0.01), (0, 1.05, 0.01), 0.155, 0.15, 'c:tunic')
        if K.get('scarf'):
            up.fn(ring(1.305, 0.095, 0.045), 'scarf').fn(ring(1.262, 0.115, 0.038, 1, 1, 0.1), 'scarf'); up.chain([(0.09, 1.27, -0.10), (0.15, 1.12, -0.20 - fl), (0.17, 0.95, -0.24 - fl * 3)], [0.040, 0.042, 0.030], 'scarf')
        else: up.fn(ring(1.270, 0.085, 0.024), 'hem')
    if cp == 'long': up.fn(wing(1.27, 0.36, fl), 'cape'); up.ell((0.14, 1.235, 0.085), (0.03, 0.03, 0.02), 'gold').ell((-0.14, 1.235, 0.085), (0.03, 0.03, 0.02), 'gold')
    if 'body' in K: K['body'](up, pose)
    # 팔
    act = pose.get('act'); ct, st = math.cos(g('tw', 0)), math.sin(g('tw', 0)); up.up = 3 if act else 1
    def sleeve(s, h, out):
        sh = V(s * 0.19 * ct, 1.165, -s * 0.19 * st); h = V(*h); e = limb(up, sh, h, out, 0.072, K.get('puff', 0.088), 0.062, K.get('sleeve', 'linen')); u = (h - e) / np.linalg.norm(h - e); up.cap(h - u * 0.020, h + u * 0.012, 0.058, 0.056, 'strap').new(0.02).ell(h + u * 0.050, (0.050, 0.050, 0.050), 'skin').ell(h + u * 0.075 + V(0, 0, 0.012), (0.042, 0.038, 0.044), 'skin').new(); return h + u * 0.055
    if act:
        R, L, d, d2, W = act; sleeve(1, R, (0.05, -0.05, -0.04)); sleeve(-1, L, (-0.05, -0.05, -0.04)); W(up, V(*R), V(*L), V(*d), V(*d2))
    elif fish:
        u = (fish - 1) * 0.12
        for s in (-1, 1): sleeve(s, (s * 0.06, 1.0 + u, 0.30 + s * 0.03), (s * 0.07, -0.06, 0))
    elif arms and not tuck: # 저마다의 무기
        R, L, W = arms(shoot, V(0.325, 0.95, 0.13 - arm * 0.07), V(-0.305, 0.90, 0.05 + arm * 0.19)); sleeve(1, R, (0.055, -0.04, -0.03)); sleeve(-1, L, (-0.055, -0.03, -0.03)); up.put(W, k=0.86)
    elif shoot:
        sleeve(-1, (-0.29, 1.14, 0.38), (-0.04, -0.03, 0)); pull = 0.20 - shoot * 0.075; sleeve(1, (-0.06, 1.16, pull), (0.16, 0.0, -0.04)); hx, hy, hz = -0.30, 1.15, 0.42
        pts = [(hx, hy + 0.46 * k, hz + 0.05 - 0.17 * k * k) for k in np.linspace(-1, 1, 9)]; up.chain(pts, [0.012, 0.017, 0.021, 0.024, 0.026, 0.024, 0.021, 0.017, 0.012], 'w:wood'); up.cap(pts[3], pts[5], 0.030, 0.030, 'strap')
        nock = V(-0.10, 1.16, pull + 0.03) if shoot > 2 else V(hx, hy, hz - 0.12); up.cap(pts[0], nock, 0.007, 0.007, 'rope').cap(pts[-1], nock, 0.007, 0.007, 'rope')
        if shoot > 2: up.cap(nock, (hx + 0.01, hy + 0.03, hz + 0.20), 0.010, 0.010, 'wood').ell((hx + 0.01, hy + 0.03, hz + 0.23), (0.022, 0.022, 0.05), 'steel')
    elif cast:
        if cast > 1: h = sleeve(-1, (-0.33, 1.18, 0.30), (-0.05, -0.04, 0)); staff(up, h, (-0.16, 0.80, 0.55)); sleeve(1, (0.27, 1.06, 0.24), (0.06, -0.05, 0))
        else: h = sleeve(-1, (-0.27, 1.34, 0.14), (-0.10, -0.04, 0)); staff(up, h, (-0.10, 0.98, -0.05)); sleeve(1, (0.24, 1.02, 0.26), (0.07, -0.05, 0))
    elif tuck:
        for s in (-1, 1): sleeve(s, (s * 0.10, 0.82, 0.30), (s * 0.10, 0, 0))
    else:
        sleeve(1, (0.30, 0.90 - abs(arm) * 0.01, 0.05 - arm * 0.19), (0.05, 0.0, -0.035)); h = sleeve(-1, (-0.365, 0.95, 0.03 + arm * 0.07), (-0.055, -0.045, -0.04)); pose.get('face') or K.get('plain') or staff(up, h, (-0.03, 1, 0.02 + lean * 0.10))
    # 머리
    up.up = 2 if act else 1
    up.cap((0, 1.25, 0), (0, 1.38, 0), 0.062, 0.062, 'skin').new(0.03).ell(HC + V(0, 0.0, 0.0), (0.208, 0.205, 0.205), 'face').ell(HC + V(0, -0.095, 0.045), (0.145, 0.105, 0.145), 'face').ell(HC + V(0, -0.066, 0.196), (0.016, 0.016, 0.022), 'face').new()
    for s in (-1, 1) if K.get('hair') != 'hood' else (): up.ell(HC + V(s * 0.208, -0.045, 0.005), (0.026, 0.045, 0.034), 'skin')
    hair(up, K.get('hair', 'short'), 'hat' in K, 0.07 if cp == 'short' else 0)
    if 'beard' in K:
        L = K['beard']; up.ell(HC + V(0, -0.165, 0.085), (0.150, 0.070, 0.115), 'beard') # 턱을 감싸고 아래로 모이는 수염, 콧수염
        for x in (-0.085, 0, 0.085): up.chain([HC + V(x, -0.16, 0.13 - abs(x) * 0.4), HC + V(x * 0.9, -0.25 - L * 0.3, 0.155 - abs(x) * 0.3), HC + V(x * 0.35, -0.27 - L + abs(x), 0.16)], [0.058, 0.055, 0.006], 'beard')
        for q in (-1, 1): up.cap(HC + V(q * 0.015, -0.098, 0.205), HC + V(q * 0.095, -0.135, 0.170), 0.022, 0.008, 'beard').cap(HC + V(q * 0.19, -0.02, 0.03), HC + V(q * 0.14, -0.16, 0.07), 0.038, 0.055, 'beard')
    if 'hat' in K: up.put(K['hat'], lambda p: HC + (V(*p) - V(0, 1.34, 0)) * K.get('hatk', 0.78), K.get('hatk', 0.78))
    return lo, up

# ── 그리기 ───────────────────────────────────
def lib():
    so = Path(tempfile.gettempdir()) / f'paint_{int((HERE / "paint.c").stat().st_mtime)}.so'
    if not so.exists(): t = so.with_suffix(f'.{os.getpid()}'); subprocess.run(['gcc', '-O3', '-march=native', '-ffast-math', '-shared', '-fPIC', '-o', t, HERE / 'paint.c', '-lm'], check=True); os.replace(t, so)
    return ctypes.CDLL(str(so))
def rgb(h): return np.array([int(h[u:u + 2], 16) for u in (0, 2, 4)], np.float32) / 255
def sm(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
NOISE = gaussian_filter(np.random.default_rng(3).standard_normal((512, 512)).astype(np.float32), 2.2, mode='wrap'); NOISE /= NOISE.std()
def noise(u, v): return map_coordinates(NOISE, [np.asarray(u) % 512, np.asarray(v) % 512], order=1, mode='wrap')
HAIR = ('hair', 'hairL', 'under', 'beard')
def face_paint(c, x, y, FL, front):
    """얼굴: 눈, 눈썹, 볼, 입을 매끈하게 그려 넣는다"""
    def on(col, a): a = (np.clip(a, 0, 1) * front)[:, None]; c[:] = c * (1 - a) + rgb(col) * a
    dk = lambda h, k: ''.join('%02x' % int(int(h[u:u + 2], 16) * k) for u in (0, 2, 4)); e = 0.0022; X = np.abs(x) - 0.084; Y = y + 0.048; s = np.sign(x)
    on(FL['blush'], 0.45 * np.exp(-((X - 0.030) / 0.030) ** 2 - ((Y + 0.068) / 0.017) ** 2))
    wob = 0.050 - 9.5 * (X + 0.004) ** 2; lid = Y - wob # 위 눈꺼풀 곡선
    W = np.hypot(X / 0.041, (Y + 0.002) / 0.052) - 1; white = sm(e / 0.045, -e / 0.045, W) * sm(e, -e, lid); on('f6f0ee', white); on('b8a8bc', white * sm(0.022, 0.0, -lid) * 0.8)
    r = np.hypot((X + 0.003) / 0.030, (Y + 0.003) / 0.046); ir = sm(1.05, 0.95, r) * white; on(dk(FL['iris'], 0.45), ir); ir2 = sm(0.90, 0.80, r) * white; on(FL['iris'], ir2); on(FL['iris2'], ir2 * sm(0.005, -0.034, Y)); on(dk(FL['iris'], 0.30), white * sm(0.50, 0.40, r)); on(dk(FL['iris'], 0.35), ir * sm(0.024, 0.006, -lid) * 0.75)
    for a, b, q in ((-0.011, 0.018, 0.0095), (0.011, -0.022, 0.0050)): on('ffffff', sm(1.15, 0.85, np.hypot((X * s - a) / q, (Y - b) / (q * 1.25))) * white)
    th = 0.0075 + 0.0045 * sm(-0.03, 0.045, X); ln = sm(th + e, th - e, np.abs(lid - 0.002)) * sm(0.055, 0.046, X) * sm(-0.047, -0.039, X); on(FL['lash'], ln); on(FL['lash'], sm(0.0050, 0.0015, np.abs(Y - 0.020 - (X - 0.040) * 0.75)) * sm(0.034, 0.040, X) * sm(0.062, 0.052, X)) # 속눈썹 꼬리
    on('8c4c40', 0.75 * sm(0.0042, 0.001, np.abs(Y + 0.053 - 7 * X * X)) * sm(0.030, 0.018, np.abs(X))); on('a86450', 0.45 * sm(0.0036, 0.001, np.abs(lid - 0.018)) * sm(0.036, 0.022, np.abs(X)))
    bw = 0.0068 * sm(0.048, -0.01, X) + 0.001; on(FL['brow'], sm(bw + e, bw - e, np.abs(Y - 0.093 + 4.2 * (X - 0.008) ** 2)) * sm(0.050, 0.042, np.abs(X - 0.003)))
    on('84382e', sm(0.0046, 0.0016, np.abs(y + 0.140 - 5 * x * x)) * sm(0.032, 0.020, np.abs(x))); on('c87862', 0.5 * sm(0.006, 0.002, np.abs(y + 0.152)) * sm(0.018, 0.008, np.abs(x)))
    on('b06a50', 0.55 * np.exp(-((x - 0.006) / 0.010) ** 2 - ((y + 0.085) / 0.0055) ** 2)); on('fff0dc', 0.5 * np.exp(-((x + 0.003) / 0.006) ** 2 - ((y + 0.060) / 0.007) ** 2))

def render(pose, yaw, W=CELL, H=CELL, px=PX, foot=FOOT, tiltA=0.25, K={}):
    """(그림 RGBA, 물들일 곳 RGB: 옷, 무기, 명암). 두 배로 그려 줄인다"""
    Shape.G = 0; lo, up = build(pose, K); P = np.array(lo.P + up.P, np.float32); mats = lo.m + up.m; W2, H2 = W * SS, H * SS; n = W2 * H2; p2 = px / SS; WX = K.get('wide', 1.0); ro = pose.get('roll'); lean = pose.get('lean', 0)
    Rm = (roty(-yaw) @ rotx(tiltA)).astype(np.float32); Lw = (Rm @ (V(-0.50, 0.72, 0.48) / np.linalg.norm(V(-0.50, 0.72, 0.48)))).astype(np.float32); X = np.array([K.get('size', 1.0), WX, 1 + (WX - 1) * 0.6, pose.get('bob', 0), lean * 0.14, ro is not None, -(ro or 0), pose.get('tw', 0), pose.get('hd', 0)], np.float32)
    ID = np.zeros(n, np.int32); Z, A, SH = (np.zeros(n, np.float32) for _ in range(3)); Q, N = (np.zeros((n, 3), np.float32) for _ in range(2)); f = ctypes.c_float; ptr = lambda a: np.ascontiguousarray(a).ctypes.data_as(ctypes.c_void_p); P = np.ascontiguousarray(P); Rm = np.ascontiguousarray(Rm); Lw = np.ascontiguousarray(Lw)
    lib().render(ptr(P), len(P), W2, H2, f(p2), f(foot * SS), ptr(Rm), ptr(Lw), ptr(X), ptr(ID), ptr(Z), ptr(Q), ptr(N), ptr(A), ptr(SH))
    hit = ID >= 0; hs = np.nonzero(hit)[0]; ids = ID[hs]; q = Q[hs]; nr = N[hs]; names = np.array(mats)[ids]; grp = P[ids, 1].astype(int); x, y, z = q.T; az = np.arctan2(x, z); v = P[ids, 8:]
    im2 = lambda a, fill=0.0: (lambda o: (o.__setitem__(hs, a), o.reshape(H2, W2))[1])(np.full(n, fill, np.float32))
    # 빛: 부드러운 반그늘, 틈새 어둠, 튀어나온 곳은 밝고 파인 곳은 어둡게
    L = V(-0.50, 0.72, 0.48); L = L / np.linalg.norm(L); nl = nr @ L; lit = 0.5 + 0.5 * nl; sh = 0.45 + 0.55 * SH[hs]; w = gaussian_filter(im2(np.ones(len(hs))), 2.5 * SS) + 1e-4
    cur = np.zeros(len(hs))
    for sg in (1.3, 3.0): g = [gaussian_filter(im2(nr[:, i]), sg * SS) for i in (0, 1)]; cur += (np.gradient(g[0], axis=1) - np.gradient(g[1], axis=0)).ravel()[hs] * sg * SS
    val = lit ** 1.25 * 1.10 * (0.34 + 0.66 * sh) * (0.34 + 0.66 * A[hs]) + np.clip(cur * 0.24, -0.24, 0.16) * np.where(np.isin(names, HAIR) & ('raw' not in K), 0.45, np.where(names == 'cape', 1.9, 1.0)) - 0.07 * (1 - sm(0.1, 1.0, y)) + 0.02
    PAL = {**M, **MAT} if 'raw' in K else {**MAT, **M, **K.get('pal', {})}; FL = {**FLAT, **K.get('flat', {})}; hy = y - HC[1]; col = np.zeros((len(hs), 3), np.float32); ramp_t = np.zeros(len(hs), np.float32); dye = np.zeros((len(hs), 2), np.float32); line = np.zeros(len(hs), np.float32); over = []
    brush = noise(x * 260 + z * 190, y * 70 + grp * 31) # 붓결
    for m in np.unique(names):
        k = np.nonzero(names == m)[0]; t = val[k].copy(); base = m; X1, Y1, Z1, a1 = x[k], y[k], z[k], az[k]; vk = v[k]
        if 'raw' in K: pass
        elif m == 'face': base = 'skin'; t = 0.40 + t * 0.62
        elif m == 'skin': t = 0.30 + t * 0.70
        elif m in HAIR:
            t = t * 1.05 + 0.02 + 0.55 * np.clip(hy[k], -0.22, 0.12); kind = P[ids[k], 0] == 7
            if kind.any(): # 가닥을 따라 흐르는 결과 가장자리
                g = np.nonzero(kind)[0]; b = vk[g]; d = b[:, 3:6] - b[:, :3]; l = (d * d).sum(1) + 1e-9; o = q[k][g] - b[:, :3]; s = np.clip((o * d).sum(1) / l, 0, 1); c = np.cross(d, b[:, 8:11]); c /= np.linalg.norm(c, axis=1)[:, None] + 1e-9; u = (o * c).sum(1) / (b[:, 6] + (b[:, 7] - b[:, 6]) * s + 1e-4); G = grp[k][g]; wide = b[:, 6] > 0.022
                t[g] += -0.20 * sm(0.50, 1.0, np.abs(u)) + 0.10 * np.exp(-((u + 0.25) / 0.35) ** 2)
                for j in range(2): c0 = ((G * 0.37 + j * 0.61) % 1) * 1.5 - 0.75; line[k[g]] = np.maximum(line[k[g]], wide * 0.30 * sm(0.085, 0.02, np.abs(u - c0)) * (0.5 + 0.5 * np.sin(G * 2.1 + j)))
            if m == 'hairL': base = 'hair'; t -= 0.20
        elif m == 'cape':
            e = Y1 - vk[:, 1] * 0 - 1.030; r = np.hypot(X1, Z1 / 0.72)
            if K.get('cape', 'short') == 'short': c = np.cos(a1 * 7 + 0.6 + 0.9 * np.sin(a1 * 3)); e = Y1 - 1.030 - 0.012 * c; over += [(k, 'stitch', 0.95 * sm(0.0062, 0.0032, np.abs(e - 0.024)) * sm(-0.25, 0.0, np.sin(a1 * 46)) * (r > 0.24)), (k, None, 0.35 * sm(0.0045, 0.001, np.abs(e - 0.038)) * (r > 0.24))]
            else: e = Y1 - 0.36; over += [(k, 'stitch', 0.9 * sm(0.007, 0.004, np.abs(e - 0.035)))]
            t = t * 0.95 + 0.02
        elif m == 'skirt':
            base = 'c:tunic'; yb = vk[:, 1]; c = np.cos(a1 * 11 + vk[:, 11] + 0.9 * np.sin(a1 * 3)); e = Y1 - yb - 0.012 * c; t += 0.07 * c * sm(0.95, yb.min(), Y1); over += [(k, 'HEM', sm(0.016, 0.011, e)), (k, None, 0.40 * sm(0.0045, 0.001, np.abs(e - 0.020))), (k, None, 0.30 * sm(0.0045, 0.001, np.abs(X1 - 0.02)) * (Z1 < 0))]
        elif m == 'c:tunic': over += [(k, None, 0.35 * sm(0.004, 0.001, np.abs(X1)) * (np.abs(Y1 - 1.05) < 0.12))]
        elif m == 'twist': base = 'rope'; t = t * 1.05 + 0.08
        elif m == 'wrap': # 엇갈려 감은 붕대
            base = 'linen'; t = t * 0.95 + 0.02; b = vk; d = b[:, 3:6] - b[:, :3]; l = np.linalg.norm(d, axis=1); s = ((q[k] - b[:, :3]) * d).sum(1) / l; o = q[k] - b[:, :3] - d / l[:, None] * s[:, None]; ph = np.arctan2(o[:, 0], o[:, 2]) / math.tau
            e1, e2 = (np.abs((w0 + 0.5) % 1 - 0.5) for w0 in (s * 11 + ph * 2, s * 11 - ph * 2 + 0.5)); a1_, a2_ = sm(0.11, 0.05, e1), sm(0.11, 0.05, e2); ov = sm(-0.1, 0.1, np.sin(ph * math.tau * 2 + 0.8)); t += 0.10 * np.minimum(e1, e2) - 0.16 * np.exp(-((np.minimum(e1, e2) - 0.13) / 0.05) ** 2); over += [(k, 'bind', 0.9 * np.maximum(a1_ * ov, a2_ * (1 - ov * 0.75)))]
        kind = {'c:': 1, 'w:': 2}.get(base[:2], 0); name = base[2:] if kind else base
        if name in ('tunic', 'cape', 'linen', 'pants', 'scarf', 'hem', 'hoodm') or kind == 1: t += 0.030 * brush[k] + 0.048 * noise(X1 * 75 + Z1 * 55, Y1 * 20 + 7) + 0.022 * noise(X1 * 900 + Z1 * 700, Y1 * 900) # 천의 얼룩과 결
        elif name in ('wood', 'leather', 'strap', 'boot'): t += 0.05 * noise(X1 * 420 + Z1 * 300, Y1 * 34) + 0.25 * np.clip(nr[k] @ (V(-0.3, 0.55, 0.8) / 1.016), 0, 1) ** 14
        elif name in ('steel', 'gold', 'silver', 'wind', 'glow'): t += 0.55 * np.clip(nr[k] @ (V(-0.3, 0.55, 0.8) / 1.016), 0, 1) ** 18
        else: t += 0.012 * brush[k]
        if name == K.get('sleeve', 'linen') and m == name and name != 'skin' or m == 'pants' and 'raw' not in K: t += 0.085 * np.sin(X1 * 62 + Z1 * 48 + Y1 * 26 + 2.2 * noise(X1 * 30, Y1 * 30 + Z1 * 20)) # 접힌 자리
        r = np.array(PAL[name], np.float32) / 255; u = np.clip(t * 3.6 - 0.50, 0, 3); fl = np.minimum(np.floor(u), 2); fr = u - fl; fr = 0.35 * fr + 0.65 * sm(0.22, 0.78, fr); fl = fl.astype(int); col[k] = r[fl] * (1 - fr)[:, None] + r[fl + 1] * fr[:, None]; ramp_t[k] = (fl + fr) / 3
        if kind: dye[k, kind - 1] = 1
        if m == 'face' and 'raw' not in K: c = col[k]; face_paint(c, X1, hy[k], FL, sm(0.02, 0.07, Z1)); col[k] = c
    for k, name, a in over:
        if name is None: line[k] = np.maximum(line[k], a); continue
        if name == 'HEM': r = np.array(PAL['hem'], np.float32) / 255; c = r[1] + (r[3] - r[1]) * np.clip(val[k] * 1.2, 0, 1)[:, None]
        else: c = rgb(FL[name]) * (0.55 + 0.6 * np.clip(val[k], 0, 1))[:, None]
        col[k] = col[k] * (1 - a[:, None]) + c * a[:, None]; dye[k] *= (1 - a)[:, None]
    # 먹선: 앞뒤가 끊긴 곳은 굵게, 재질이 바뀌는 곳은 가늘게
    Zm = Z.reshape(H2, W2); Gm = np.where(hit, P[np.maximum(ID, 0), 1], -1).reshape(H2, W2); code = {m: i for i, m in enumerate(dict.fromkeys(mats))}; Mm = np.full(n, -1); Mm[hs] = [code[a] for a in names]; Mm = Mm.reshape(H2, W2); hm = np.isin(Mm, [code[a] for a in HAIR if a in code]); ink = np.zeros((H2, W2), np.float32)
    for r, k in ((1, 1.0), (2, 0.8)):
        for dy, dx in ((r, 0), (-r, 0), (0, r), (0, -r)):
            g = np.roll(Zm, (dy, dx), (0, 1)); dz = Zm - g; other = np.roll(Gm, (dy, dx), (0, 1)) != Gm; om = np.roll(Mm, (dy, dx), (0, 1)) != Mm; s1 = np.where(hm & np.roll(hm, (dy, dx), (0, 1)), 0.016, 0.045)
            ink = np.maximum(ink, k * np.where(other | (dz > 0.05), np.clip((dz - 0.006) / s1, 0, 1) * 0.85 + 0.35 * (om & (dz > -0.002)), 0))
    ink = np.where(hit.reshape(H2, W2), ink, 0); ink = np.clip(gaussian_filter(ink, 0.60 * SS) * 1.7, 0, 1).ravel()[hs]; ink = 1 - (1 - np.clip(ink, 0, 0.92)) * (1 - np.clip(line, 0, 0.9))
    col = np.clip(col, 0, 1); dark = col * np.array([0.30, 0.22, 0.27], np.float32) + np.array([0.020, 0.008, 0.016], np.float32); col = col * (1 - ink[:, None]) + dark * ink[:, None]; bb = np.clip(0.25 + 0.75 * ramp_t, 0, 1) * (1 - ink * 0.85)
    C = np.zeros((n, 3), np.float32) + np.array([0.085, 0.045, 0.060], np.float32); C[hs] = col; al = hit.reshape(H2, W2).astype(np.float32); edge = np.clip(gaussian_filter(al, 0.85 * SS) * 5.0, 0, 1) # 바깥 테두리
    al = np.maximum(al, edge); D = np.zeros((n, 3), np.float32); D[hs, :2] = dye; D[hs, 2] = bb; down = lambda a: a.reshape(H, SS, W, SS, -1).mean((1, 3)); a = down(al); C = down(C.reshape(H2, W2, 3) * al[..., None]) / np.maximum(a, 1e-4); E = down(D)
    C = np.where(a > 0.004, C, np.array([0.085, 0.045, 0.060])); return (np.dstack([C, a]) * 255 + 0.5).astype(np.uint8), (np.clip(E, 0, 1) * 255 + 0.5).astype(np.uint8)

WALK = [dict(leg=math.sin(a), arm=math.sin(a), ph=a, bob=abs(math.cos(a)) * 0.03 - 0.012, lean=0.6) for a in (i / 6 * math.tau for i in range(6))]
POSES = [dict(), dict(bob=-0.014)] + WALK + [dict(shoot=1), dict(shoot=2.4)] + [dict(roll=a) for a in (0.6, 2.2, 3.8, 5.4)] + [dict(fish=1), dict(fish=2, bob=-0.012), dict(cast=1), dict(cast=2, lean=0.4)]

# ── 저마다의 머리, 옷, 무기 ─────────────────────
def hairs(*h): a = ramp(*h); return {'hair': a, 'hairL': [tuple(int(c * 0.84) for c in q) for q in a], 'under': [tuple(int(c * 0.66) for c in q) for q in a], 'beard': a}
def up_(t, y=0.26): return {k: [(x, yy + y, z) for x, yy, z in v] for k, v in t.items()}
CUT, CAST_, JAB, TWO, SMASH = (up_(t) for t in (C.CUT, C.CAST_, C.JAB, C.TWO, C.SMASH))
JAB = {2.4: [(0.15, 1.12, 0.16), (0.05, 1.13, 0.48)], 1: [(0.26, 1.06, -0.08), (0.12, 1.10, 0.30)]}; TWO[1] = [(0.44, 1.02, 0.18), (-0.44, 1.02, 0.18)]
def hold(T, idle, act): return lambda k, r, l: (r, l, idle(r, l)) if not k else (*T[k], act(k > 2, *map(lambda q: V(*q), T[k])))
def plates(up, pose):
    for s in (-1, 1): up.ell((s * 0.225, 1.19, 0), (0.115, 0.085, 0.115), 'c:tunic').ell((s * 0.245, 1.145, 0), (0.105, 0.03, 0.105), 'gold')
    up.cap((0, 1.14, 0.125), (0, 1.00, 0.13), 0.055, 0.035, 'navy')
def furs(up, pose):
    for i in range(14): a = i / 14 * math.tau; up.ell((math.sin(a) * 0.235, 1.215 + 0.02 * (i % 2), math.cos(a) * 0.155), (0.072, 0.062, 0.068), 'fur')
def tail(up, pose): up.chain([(0, 0.88, -0.18), (0.10, 0.80, -0.38), (0.24, 0.92, -0.54), (0.27, 1.14, -0.60)], [0.05, 0.10, 0.125, 0.085], 'foxy'); up.cap((0.27, 1.14, -0.60), (0.25, 1.31, -0.60), 0.082, 0.008, 'linen')
def apron(up, pose): up.fn(cone(0.95, 0.60, 0.165, 0.318, 1.0, 0.86, n=11, amp=0.014, pw=0.72, kind=6), 'linen'); up.cap((0, 1.16, 0.075), (0, 1.0, 0.085), 0.095, 0.095, 'linen')
def sash(up, pose): up.cap((0.17, 1.24, 0.06), (-0.14, 0.93, 0.15), 0.022, 0.022, 'strap').cap((0.17, 1.24, -0.05), (-0.16, 0.93, -0.12), 0.022, 0.022, 'strap'); up.put([C.rbox((-0.235, 0.80, 0.02), (0.07, 0.11, 0.13), 0.03, 'leather'), C.ell((-0.305, 0.80, 0.02), (0.02, 0.03, 0.03), 'gold')])
def cap_hat(): return [C.ell((0, 1.60, -0.03), (0.345, 0.15, 0.34), 'drop'), C.ell((0, 1.51, -0.02), (0.355, 0.05, 0.35), 'leather'), C.ell((0, 1.495, 0.27), (0.22, 0.028, 0.15), 'leather'), C.ell((0, 1.60, 0.30), (0.055, 0.055, 0.03), 'gold')]
def crate(x, y, z): # 손잡이 달린 꽃바구니
    L = [C.ell((x, y, z), (0.16, 0.10, 0.14), 'w:straw'), C.ell((x, y + 0.055, z), (0.175, 0.025, 0.155), 'leather')] + [C.ell((x + math.sin(a) * 0.08, y + 0.10, z + math.cos(a) * 0.07), (0.055, 0.05, 0.055), ('rose', 'leafC', 'sun', 'leafC', 'rose')[i]) for i, a in enumerate(np.arange(5) * math.tau / 5)]
    P = [(x + math.cos(a) * 0.15, y + 0.05 + math.sin(a) * 0.17, z) for a in np.linspace(0, math.pi, 7)]; return L + [C.cap(a, b, 0.015, 0.015, 'leather') for a, b in zip(P, P[1:])]
def straw(r=0.60): return [C.ell((0, 1.50 + i * 0.045, -0.02), (r - i * 0.078, 0.036, r - i * 0.078), 'straw') for i in range(7)] + [C.ell((0, 1.565, -0.02), (r - 0.13, 0.03, r - 0.13), 'red')]
HELM = [C.ell((0, 1.50, -0.03), (0.345, 0.225, 0.335), 'steel'), C.ell((0, 1.47, -0.03), (0.365, 0.05, 0.355), 'gold')] + C.HELM[2:]
FLOWER = [C.ell((math.sin(a) * 0.325, 1.56, math.cos(a) * 0.31 - 0.03), (0.062, 0.055, 0.062), ('rose', 'leafC', 'sun')[i % 3]) for i, a in enumerate(np.arange(14) * math.tau / 14)]
SILVER, FOX = ('6c7494', 'a0a8c4', 'd0d6e8', 'ffffff'), ('7c3414', 'b85a20', 'e88a3c', 'f8b870')
LOOKS = {
    'hero': {},
    'hero_1': dict(cape='long', belt='belt', pouch=False, sleeve='c:tunic', puff=0.074, scarf=True, skirt=(0.68, 0.27), body=plates, pal={**hairs('3c1810', '6e301c', 'a0502c', 'cc7c48'), 'tunic': MAT['steel'], 'hem': MAT['navy'], 'scarf': MAT['red'], 'pants': MAT['navy'], 'linen': MAT['steel']}, flat={'iris': '4c8a5c', 'iris2': '8cc890', 'brow': '6e301c'},
        arms=hold(CUT, lambda r, l: C.sword(r, (0.03, 0.62, 0.78)) + C.shield(l + V(-0.09, 0.06, 0.05)), lambda a, r, l: C.sword(r, (-0.15, 0.12, 1) if a else (-1, -0.1, 0.45)) + C.shield(l + V(-0.10, 0.04, 0.05)))),
    'hero_2': dict(hair='long', hat=C.WITCH, belt='belt', pouch=False, sleeve='c:tunic', skirt=(0.24, 0.345), pal={**hairs(*SILVER), 'tunic': MAT['violet'], 'hem': MAT['gold'], 'cape': ramp('201438', '38245c', '54387c', '7858a0')}, flat={'iris': '8c50b8', 'iris2': 'c898ec', 'stitch': 'e6b042'},
        arms=hold(CAST_, lambda r, l: C.staff(r, (0.04, 1, 0.03), 0.9, 0.62), lambda a, r, l: C.staff(r, (0, 0.72, 0.7) if a else (0, 0.95, 0.3), 0.6, 0.62))),
    'hero_3': dict(hair='pony', cape=None, scarf=True, pal={**hairs('181420', '2e2834', '4c4454', '746a80'), 'tunic': MAT['jade'], 'hem': MAT['linen'], 'scarf': MAT['sun'], 'tie': MAT['red']}, flat={'iris': '3c9078', 'iris2': '88d8b8', 'brow': '2e2834'},
        arms=hold(JAB, lambda r, l: C.spear(r, (0.03, 1, 0.02), 0.92, 0.98), lambda a, r, l: C.spear(r, l - r + V(0, 0.01, 0), 0.8 if a else 0.6, 0.72 if a else 0.8))),
    'hero_4': dict(hair='hood', cape='long', belt='belt', scarf=True, sleeve='c:tunic', puff=0.070, pal={**hairs('4c5068', '767c98', 'a4aac0', 'd4d8e6'), 'tunic': MAT['night'], 'hem': MAT['leather'], 'scarf': MAT['red'], 'cape': ramp('12121c', '20222e', '343848', '50566a'), 'hoodm': MAT['night'], 'linen': MAT['night']}, flat={'iris': 'c04838', 'iris2': 'f09060', 'brow': '343644'},
        arms=hold(TWO, lambda r, l: C.dagger(r, (0.05, 0.35, 0.95)) + C.dagger(l, (-0.05, 0.35, 0.95)), lambda a, r, l: C.dagger(r, (-0.35, 0.1, 1) if a else (0.8, 0.1, 0.6)) + C.dagger(l, (0.35, 0, 1) if a else (-0.8, 0.1, 0.6)))),
    'hero_5': dict(hair='long', hat=FLOWER, pouch=False, skirt=(0.24, 0.345), pal={**hairs('8c5c20', 'c4923c', 'eccb6c', 'fff0b0'), 'tunic': MAT['linen'], 'hem': MAT['jade'], 'cape': ramp('12443a', '1e6a54', '38967a', '70c8a4')}, flat={'iris': '4c9a50', 'iris2': 'a0dc88', 'brow': 'c4923c'},
        arms=hold(CAST_, lambda r, l: crate(r[0] + 0.02, 0.80, r[2] + 0.04), lambda a, r, l: crate(0.30, 0.80, 0.02) + [C.ell(r + V(0, 0.08, 0.08), (0.07, 0.06, 0.07), 'leafC'), C.ell(l + V(0, 0.08, 0.08), (0.07, 0.06, 0.07), 'rose')])),
    'hero_6': dict(hatk=0.87, hat=HELM, beard=0.14, cape=None, belt='belt', wide=1.20, sleeve='skin', body=furs, pal={**hairs(*FOX), 'tunic': MAT['leather'], 'hem': MAT['fur']}, flat={'iris': '7c5030', 'iris2': 'c8945c', 'brow': 'b85a20'},
        arms=hold(SMASH, lambda r, l: C.hammer(r, (0.03, 1, 0.02), 0.88, 0.62), lambda a, r, l: C.hammer(r, (0, -0.42, 1) if a else (0, 0.12, 1), 0.3, 0.66))),
    'hero_7': dict(hat=C.ears('foxy'), cape=None, scarf=True, pouch=False, skirt=(0.60, 0.32), body=tail, pal={**hairs(*FOX), 'tunic': MAT['red'], 'hem': MAT['linen'], 'scarf': MAT['linen']}, flat={'iris': 'c88420', 'iris2': 'f8d060', 'brow': 'b85a20'},
        arms=hold(CUT, lambda r, l: C.sword(r, (0.03, 0.62, 0.78), 0.8) + [C.ell(l + V(0, -0.08, 0.04), (0.05, 0.05, 0.05), 'gold')], lambda a, r, l: C.sword(r, (-0.15, 0.12, 1) if a else (-1, -0.1, 0.45), 0.84))),
    # 마을 사람
    'elder': dict(hat=straw(), beard=0.34, cape=None, skirt=(0.26, 0.33), pouch=False, sleeve='tunic', pal={**hairs('8a8494', 'b8b4bc', 'dedbd8', 'fbf8f0'), 'tunic': MAT['robe'], 'hem': MAT['gold']}, flat={'brow': 'dedbd8'}),
    'bori': dict(hair='bun', cape=None, plain=True, pouch=False, skirt=(0.34, 0.33), body=apron, pal={**hairs('3c1810', '6e301c', 'a0502c', 'cc7c48'), 'tunic': MAT['teal'], 'hem': MAT['teal'], 'tie': MAT['red']}, flat={'iris': '5c7c48', 'iris2': 'a4c47c', 'brow': '6e301c'}),
    'smith': dict(beard=0.10, cape=None, plain=True, belt='belt', wide=1.16, sleeve='skin', body=apron, pal={**hairs('181018', '2e2028', '4c3840', '705660'), 'tunic': MAT['fur'], 'hem': MAT['leather'], 'linen': MAT['leather']}, flat={'brow': '2e2028', 'iris': '5c4030', 'iris2': '9c7450'}),
    'dalrae': dict(hair='long', plain=True, skirt=(0.34, 0.33), pal={**hairs('3c1810', '6e301c', 'a0502c', 'cc7c48'), 'tunic': MAT['red'], 'hem': MAT['gold'], 'cape': MAT['sun']}, flat={'iris': '8c5430', 'iris2': 'd09860', 'brow': '6e301c', 'stitch': 'd03a38'}),
    'sori': dict(hair='tails', cape=None, plain=True, size=0.76, pouch=False, skirt=(0.52, 0.33), pal={**hairs('181018', '2e2028', '4c3840', '705660'), 'tunic': MAT['sun'], 'hem': MAT['red'], 'tie': MAT['red']}, flat={'iris': '7c5030', 'iris2': 'c8945c', 'brow': '2e2028'}),
    'haru': dict(hatk=0.99, plain=True, hat=[q for q in C.B.lantern({}, 0, 0) if q[1][1] > 1.3], body=lambda u, p: u.put([(k, a + V(0.04, 0.34, 0), b + V(0.04, 0.34, 0) if k == 'c' else b, o, m) for k, a, b, o, m in C.B.lantern(p, 0, 0) if a[1] < 1.3]), pal={**hairs('6a2410', 'a84420', 'd8743a', 'f8ac68'), 'tunic': MAT['leafC'], 'hem': MAT['leather'], 'cape': MAT['sun']}, flat={'iris': '4c8a5c', 'iris2': '8cc890', 'brow': 'a84420', 'stitch': '7a4618'}),
    'mulsae': dict(hat=straw(0.56), plain=True, belt='belt', body=lambda u, p: u.cap((-0.335, 0.05, 0.14), (-0.33, 1.25, 0.13), 0.022, 0.018, 'wood').cap((-0.33, 1.25, 0.13), (-0.28, 2.15, 0.08), 0.018, 0.008, 'wood').ell((-0.315, 0.80, 0.17), (0.04, 0.04, 0.04), 'steel'), beard=0.06, pal={**hairs('8a8494', 'b8b4bc', 'dedbd8', 'fbf8f0'), 'tunic': MAT['teal'], 'hem': MAT['drop'], 'cape': ramp('1c3c64', '2c6494', '5098c0', '94d0e4')}, flat={'brow': 'b8b4bc'}),
    'dodam': dict(hat=cap_hat(), cape=None, scarf=True, plain=True, belt='belt', pouch=False, body=sash, pal={**hairs('14142a', '23244a', '39406f', '5d6a9c'), 'tunic': ramp('1c3c74', '3068a8', '5498d0', '9cd0f0'), 'hem': MAT['leather'], 'scarf': MAT['red']}, flat={'brow': '23244a'}),
}
# ── 몬스터와 동물: 모형은 bake_sprites.py의 것을 그대로 가져와 다섯 배 촘촘하게 그린다
import bake_sprites as B
BEASTS = {n: j for n, j in B.JOBS.items() if n in ('dog', 'sheep', 'ram', 'mushroom', 'slime', 'frog', 'bat', 'golem', 'turtle', 'burr', 'spore', 'wisp', 'stump', 'treant', 'boar')}
def beast(S, L):
    """같은 재질끼리 부드럽게 이어 붙인다"""
    by = {}
    for q in L: by.setdefault(q[4], []).append(q)
    for m, l in by.items(): S.new(0.030 if len(l) > 1 else 0).put(l)
    S.new()

# ── 공격 동작: 준비, 젖히기, 휘두르기, 맞히기, 마무리 다섯 장씩 세 번 이어 친다 ────
def ang(a, el=0): a, el = math.radians(a), math.radians(el); return V(math.sin(a) * math.cos(el), math.sin(el), math.cos(a) * math.cos(el))
def at(a, r, h): a = math.radians(a); return V(math.sin(a) * r, h, max(-0.16, math.cos(a) * r))
def ft(a, b): return ((-0.13, a), (0.13, b)) # 왼발, 오른발의 앞뒤
# 무기 방향과 손 위치: (방향, 높낮이, 손 방향, 손 거리, 손 높이, 허리, 기울기, 낮추기, 발)
CUTS = [(120, 35, 88, 0.36, 1.12, 35, -0.3, 0, ft(0.10, -0.12)), (165, 42, 104, 0.38, 1.20, 58, -0.6, -0.03, ft(0.12, -0.16)), (55, 8, 42, 0.46, 1.08, 6, 1.2, -0.05, ft(0.30, -0.24)), (-50, -8, -12, 0.48, 1.00, -36, 1.7, -0.08, ft(0.36, -0.30)), (-125, -12, -42, 0.42, 0.96, -56, 1.3, -0.07, ft(0.35, -0.28)),
        (-135, -10, -50, 0.40, 1.00, -58, 0.5, -0.05, ft(0.18, -0.10)), (-62, -6, -22, 0.46, 1.00, -28, 1.1, -0.05, ft(-0.14, 0.18)), (30, 8, 22, 0.48, 1.06, 12, 1.6, -0.07, ft(-0.28, 0.34)), (105, 24, 62, 0.46, 1.16, 42, 1.0, -0.05, ft(-0.27, 0.35)), (145, 34, 82, 0.42, 1.18, 54, 0.6, -0.04, ft(-0.24, 0.32))]
OVER = [((0.27, 1.34, 0.12), (0.15, 0.90, -0.35), 18, -0.3, 0, ft(0.10, -0.12)), ((0.29, 1.47, -0.02), (0.05, 0.45, -0.90), 26, -0.9, 0.05, ft(0.08, -0.16)), ((0.16, 1.30, 0.40), (0, 0.75, 0.66), 4, 0.9, -0.02, ft(0.30, -0.24)), ((0.07, 0.95, 0.45), (0, -0.16, 0.98), -14, 2.3, -0.14, ft(0.42, -0.34)), ((0.06, 0.90, 0.43), (0, -0.30, 0.95), -16, 2.0, -0.15, ft(0.42, -0.34))]
rad = math.radians
def pose_(R, L, d, d2, W, tw, lean, bob, feet): return dict(act=(R, L, d, d2, W), tw=rad(tw), hd=rad(tw) * 0.22, lean=lean, bob=bob, feet=feet)
def mir(v): return V(-v[0], v[1], v[2])
def cuts(W, left='free', k=1.0):
    """left: free 반대팔로 균형, two 같은 자루를 함께 쥠, dual 두 자루"""
    out = []; grip = lambda R, d: R - d * 0.22 if left == 'two' else R + d * 0.30
    for n, (a, el, ha, r, h, tw, le, bo, fe) in enumerate(CUTS):
        d = ang(a, el); R = at(ha, r, h); d2 = d
        if left == 'dual':
            if n < 5: L, d2 = mir(R) + V(0, 0.05, -0.02), mir(d); tw *= 0.25
            else: L, d2 = at(ha - 60, 0.36, h - 0.08), ang(a - 25, el)
        elif left == 'free': L = V(-0.34 + 0.10 * math.cos(rad(tw)), 0.98, 0.10 + 0.22 * math.sin(rad(tw)))
        else: L = grip(R, d)
        out.append(pose_(R, L, d, d2, W, tw * k, le, bo, fe))
    for R, d, tw, le, bo, fe in OVER:
        R, d = V(*R), V(*d); d /= np.linalg.norm(d); d2 = d; L = mir(R) if left == 'dual' else V(-0.30, 1.05 + bo, 0.24) if left == 'free' else grip(R, d)
        if left == 'dual': d2 = mir(d); tw = 0
        out.append(pose_(R, L, d, d2, W, tw, le, bo, fe))
    return out + [pose_(V(0.29, 0.99, 0.20), grip(V(0.29, 0.99, 0.20), ang(25, 50)) if left in ('two', 'pole') else V(-0.29, 0.98, 0.18), ang(25, 50), ang(-25, 50), W, 10, 0.5, -0.02, ft(0.14, -0.12))]
def stabs(W):
    S = cuts(W, 'pole', 1.0); T = [((0.29, 1.02, -0.14), 48, -0.3, -0.02, ft(0.10, -0.14)), ((0.29, 1.03, -0.27), 62, -0.8, -0.04, ft(0.12, -0.20)), ((0.22, 1.05, 0.10), 8, 1.3, -0.06, ft(0.34, -0.26)), ((0.13, 1.05, 0.32), -24, 2.0, -0.11, ft(0.44, -0.38)), ((0.18, 1.04, 0.18), -8, 1.4, -0.08, ft(0.42, -0.34))]
    for n, (R, tw, le, bo, fe) in enumerate(T): d = V(-0.06, 0.03, 1.0); S[n] = pose_(V(*R), V(*R) + d * 0.32, d, d, W, tw, le, bo, fe)
    return S
def wands(W, flip=False):
    """지팡이: 머리 위로 들었다가 앞으로 겨눈다"""
    S = cuts(W, 'free', 0.7); T = [((0.27, 1.25, 0.10), (0.05, 0.95, -0.10), 20, 0, 0), ((0.30, 1.40, -0.02), (0.08, 0.90, -0.42), 32, -0.6, 0.02), ((0.17, 1.27, 0.36), (0, 0.85, 0.52), 4, 0.8, -0.03), ((0.10, 1.13, 0.47), (0, 0.42, 0.90), -18, 1.6, -0.07), ((0.11, 1.11, 0.45), (0, 0.48, 0.87), -16, 1.3, -0.06)]
    for n, (R, d, tw, le, bo) in enumerate(T): S[n] = pose_(V(*R), V(-0.27, 1.06, 0.30 - 0.05 * n), V(*d), V(*d), W, tw, le, bo, ft(0.08 + 0.06 * n, -0.10 - 0.05 * n))
    U = [((0.13, 1.18, 0.34), (0, 1, 0.05), 0, 0, 0), ((0.20, 1.44, 0.22), (0.02, 1, -0.10), 0, -0.7, 0.05), ((0.12, 1.34, 0.38), (0, 0.90, 0.45), 0, 0.6, -0.02), ((0.07, 1.14, 0.47), (0, 0.50, 0.86), -8, 1.9, -0.10), ((0.07, 1.12, 0.46), (0, 0.55, 0.83), -8, 1.7, -0.10)]
    for n, (R, d, tw, le, bo) in enumerate(U): S[10 + n] = pose_(V(*R), V(*R) - V(*d) * 0.16 + V(-0.10, 0, 0), V(*d), V(*d), W, tw, le, bo, ft(0.10 + 0.07 * n, -0.10 - 0.05 * n))
    if flip: S = [{**p, 'act': (mir(p['act'][1]), mir(p['act'][0]), mir(p['act'][2]), mir(p['act'][3]), W), 'tw': -p['tw'], 'hd': -p['hd'], 'feet': tuple((-x, z) for x, z in reversed(p['feet']))} for p in S]
    return S
def tosses(W):
    Z = V(0, 0, 1); hip = (-0.30, 0.98, 0.14)
    A = [((0.32, 1.20, -0.08), hip, 1, 25, -0.2, 0), ((0.33, 1.38, -0.14), (-0.20, 1.12, 0.34), 1, 46, -0.7, 0.01), ((0.20, 1.40, 0.32), (-0.26, 1.05, 0.26), 1, 4, 0.9, -0.03), ((0.03, 1.13, 0.48), hip, 0, -30, 1.6, -0.07), ((-0.10, 0.98, 0.42), hip, 0, -42, 1.3, -0.06),
         ((-0.16, 1.00, 0.34), hip, 1, -44, 0.2, -0.02), ((-0.18, 1.12, 0.33), hip, 1, -50, 0, -0.03), ((0.12, 1.16, 0.46), hip, 1, -4, 1.0, -0.04), ((0.40, 1.20, 0.28), hip, 0, 34, 1.1, -0.05), ((0.44, 1.24, 0.12), hip, 0, 44, 0.8, -0.04),
         ((0.18, 1.04, 0.34), (-0.18, 1.04, 0.34), 1, 0, 0.2, -0.05), ((0.25, 1.42, 0.16), (-0.25, 1.42, 0.16), 1, 0, -0.8, 0.05), ((0.18, 1.36, 0.38), (-0.18, 1.36, 0.38), 1, 0, 0.8, 0), ((0.28, 1.12, 0.44), (-0.28, 1.12, 0.44), 0, 0, 1.7, -0.08), ((0.38, 1.06, 0.34), (-0.38, 1.06, 0.34), 0, 0, 1.4, -0.07), ((0.30, 1.0, 0.18), hip, 0, 6, 0.3, 0)]
    return [pose_(V(*R), V(*L), Z * f, Z, W, tw, le * 0.4, bo * 0.4, # 긴 치마라서 몸을 덜 숙인다
         ft(0.08 + 0.05 * (n % 5), -0.10 - 0.04 * (n % 5)) if n % 10 < 5 else ft(-0.10 - 0.04 * (n % 5), 0.08 + 0.05 * (n % 5))) for n, (R, L, f, tw, le, bo) in enumerate(A)]
def longbow(up, R, L, d, d2):
    """d: 활을 겨눈 방향. d2[0]: 시위를 쥐었나, d2[1]: 화살이 있나"""
    u = V(0, 1, 0) - d * d[1]; u /= np.linalg.norm(u); P = [L + u * 0.50 * k + d * (0.05 - 0.19 * k * k) for k in np.linspace(-1, 1, 9)]; up.chain(P, [0.012, 0.017, 0.021, 0.025, 0.028, 0.025, 0.021, 0.017, 0.012], 'w:wood'); up.cap(P[3], P[5], 0.032, 0.032, 'strap')
    nock = R + d * 0.05 if d2[0] else (P[0] + P[-1]) / 2; up.cap(P[0], nock, 0.007, 0.007, 'rope').cap(P[-1], nock, 0.007, 0.007, 'rope')
    if d2[1]: up.cap(nock, L + d * 0.24, 0.011, 0.011, 'wood').ell(L + d * 0.26, (0.024, 0.024, 0.045), 'steel').cap(nock + d * 0.02, nock + d * 0.10, 0.026, 0.018, 'red')
def bows():
    out = []
    for lo in (0, 1):
        d = V(0, 0.10 * lo + 0.02, 1); d /= np.linalg.norm(d); y = 1.18 - 0.02 * lo; f = ft(0.17 + 0.14 * lo, -0.18 - 0.12 * lo); b = -0.17 * lo
        out += [pose_(V(0.02, y, 0.24), V(-0.08, y, 0.43), d, V(1, 1, 0), longbow, 48, 0, b, f), pose_(V(0.14, y + 0.03, -0.05), V(-0.07, y + 0.02, 0.47), d, V(1, 1, 0), longbow, 64, -0.4, b - 0.01, f), pose_(V(0.27, y + 0.06, -0.20), V(-0.07, y + 0.02, 0.48), d, V(0, 0, 0), longbow, 72, 0.3, b - 0.02, f),
                pose_(V(0.32, y + 0.02, -0.18), V(-0.09, y, 0.47), d + V(0, -0.25, 0), V(0, 0, 0), longbow, 66, 0.5, b - 0.02, f), pose_(V(0.30, 1.0, 0.02), V(-0.20, 1.05, 0.40), ang(-10, -35), V(0, 0, 0), longbow, 36, 0.3, b * 0.6, ft(0.12, -0.12))]
    return out
def W_(f): return lambda up, R, L, d, d2: up.put(f(R, L, d, d2), k=0.86)
petal = lambda p, m: C.ell(p + V(0, 0.07, 0.07), (0.07, 0.06, 0.07), m)
ACTS = {
    'hero': (lambda b, w: b[:5] + w[:5] + b[5:] + [b[4]])(bows(), wands(lambda up, R, L, d, d2: staff(up, L, d), True)),
    'hero_1': cuts(W_(lambda R, L, d, e: C.sword(R, d) + C.shield(L + V(-0.09, 0.05, 0.05)))), 'hero_2': [{**p, 'lean': p['lean'] * 0.4, 'bob': p['bob'] * 0.4} for p in wands(W_(lambda R, L, d, e: C.staff(R, d, 0.6, 0.62)))], # 긴 옷이라서 몸을 덜 숙인다
    'hero_3': stabs(W_(lambda R, L, d, e: C.spear(R, d, 0.66, 0.74))), 'hero_4': cuts(W_(lambda R, L, d, e: C.dagger(R, d) + C.dagger(L, e)), 'dual'),
    'hero_5': tosses(W_(lambda R, L, d, e: crate(-0.33, 0.78, -0.02) + ([petal(R, 'rose')] + ([petal(L, 'leafC')] if L[1] > 1.01 else []) if d[2] > 0 else []))),
    'hero_6': cuts(W_(lambda R, L, d, e: C.hammer(R, d, 0.36, 0.62)), 'two', 1.15), 'hero_7': cuts(W_(lambda R, L, d, e: C.sword(R, d, 0.84) + [C.ell(L + V(0, -0.08, 0.04), (0.05, 0.05, 0.05), 'gold')])),
}

BIG, ZOOM = 528, 5 # 긴 무기를 든 캐릭터의 칸, 몬스터를 키우는 배수
def size(n): return (BEASTS[n][2] * ZOOM, BEASTS[n][3] * ZOOM) if n in BEASTS else (BIG,) * 2 if n.startswith('hero')  and n not in ('hero', 'hero_a') else (CELL,) * 2
def moves(n): return ACTS[n[:-2]] if n.endswith('_a') else BEASTS[n][1] if n in BEASTS else POSES if n == 'hero' else POSES[:16] if n.startswith('hero') else POSES[:8] if n == 'sori' else POSES[:2]
def one(a):
    n, d, f = a; w, h = size(n)
    if n.endswith('_a'): return a, render(ACTS[n[:-2]][f], d * math.pi / 4, w, h, K=LOOKS[n[:-2]])
    if n in BEASTS: return a, render({}, d * math.pi / 4, w, h, BEASTS[n][4] / ZOOM, 5 * ZOOM, 0.2, {'raw': BEASTS[n][0](BEASTS[n][1][f])})
    return a, render(POSES[f], d * math.pi / 4, w, h, K=LOOKS[n])
def face(n='hero'): return n, render(dict(face=1), 0.42, 384, 352, 0.00205, -584, 0.12, K={**LOOKS[n], **({'arms': lambda k, r, l: (r, l, [])} if 'arms' in LOOKS[n] else {})})[0]
def sheet(n):
    """한 명 몫을 모두 찍어 art/이름.webp로. 주인공은 물들일 곳(_m)과 선택 화면용 작은 그림(_s)도 만든다"""
    w, h = size(n); M = moves(n); out = np.zeros((8 * h, len(M) * w, 4), np.uint8); hero = n.startswith('hero'); dye = np.zeros((4 * h, len(M) * w // 2, 3), np.uint8)
    for (_, d, f), (im, m) in POOL.imap_unordered(one, [(n, d, f) for d in range(8) for f in range(len(M))], 1):
        out[d * h:(d + 1) * h, f * w:(f + 1) * w] = im
        if hero: dye[d * h // 2:(d + 1) * h // 2, f * w // 2:(f + 1) * w // 2] = np.array(Image.fromarray(m).resize((w // 2, h // 2), 4))
    im = Image.fromarray(out); im.save(ART / f'{n}.webp', quality=92, alpha_quality=100, method=4, exact=True)
    if n.endswith('_a'): Image.fromarray(dye).save(ART / f'{n}_m.webp', quality=92, method=4)
    elif hero: Image.fromarray(dye).save(ART / f'{n}_m.webp', quality=92, method=4); im.crop((0, 0, 10 * w, 8 * h)).resize((5 * w, 4 * h), 3).save(ART / f'{n}_s.webp', quality=92, alpha_quality=100, method=4, exact=True)
    print(n, out.shape, flush=True)
if __name__ == '__main__':
    names = sys.argv[1:] or [*LOOKS, *BEASTS, *(k + '_a' for k in ACTS)]; lib()
    with Pool() as POOL:
        for n, im in POOL.map(face, [n for n in names if n.startswith('hero') and not n.endswith('_a')], 1): Image.fromarray(im).save(ART / f'portrait{n[4:]}.png')
        for n in names: sheet(n)
