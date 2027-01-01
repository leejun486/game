"""고를 수 있는 여덟 명과 마을 사람의 촘촘한 8방향 그림(art/*.png), 초상화를 만든다. 모두 같은 몸에 머리, 옷, 무기만 다르다.
사용: python3 bake_hero.py [이름…]        이름을 주면 그것만 찍는다 (hero, hero_1, bori …)
      python3 bake_hero.py 미리보기.png    모두 몇 장씩만 찍어 모은다
칸: 0~1 서기, 2~7 걷기, 8~9 활쏘기, 10~13 구르기, 14~15 낚시와 요리, 16~17 지팡이 마법"""
import sys
from multiprocessing import Pool
from bake_sprites import ART, MAT, V, ramp, roty, rotx, solid, CODE
import bake_characters as C
import numpy as np, math
from PIL import Image

CELL, PX, FOOT = 144, 0.018, 10
M = {
    'skin': ramp('9c5540', 'd08a66', 'f0b890', 'ffdcb8'), 'hair': ramp('5c5478', '8c84ac', 'bcb6d4', 'ece8f6'), 'under': ramp('4c4468', '645c88', '7c749e', '948cb4'), 'hairL': ramp('564e74', '7c74a0', 'a49cc4', 'd0cae2'), 'cape': ramp('4c1018', '84202a', 'a4322c', 'c04a3a'),
    'tunic': ramp('6c3c14', 'a06218', 'c88a28', 'e6b04c'), 'hem': ramp('8c5c20', 'c8923c', 'ecc468', 'fff0b0'), 'linen': ramp('74685c', 'b0a48c', 'dcd2b8', 'fbf6e4'), 'rope': ramp('7c6a50', 'b8a47c', 'e4d6b0', 'fff8e0'),
    'pants': ramp('20141c', '38242a', '54383a', '745250'), 'boot': ramp('3c1c14', '6c3820', '9c5a30', 'c88a50'), 'sole': ramp('20121a', '34201e', '4c3028', '644034'), 'wood': ramp('3e2016', '6e3c22', 'a0602f', 'cf9148'),
    'gold': ramp('7a4618', 'b97a26', 'e6b042', 'ffe48a'), 'steel': ramp('44506a', '7a8aa2', 'b4c2d0', 'f0f6fa'), 'strap': ramp('341a14', '5a3020', '84502e', 'ac7848'),
}
FLAT = {'lash': '2a1c34', 'white': 'f8f4f4', 'iris': '5470b8', 'iris2': '90b4e8', 'glint': 'ffffff', 'blush': 'ee9c86', 'mouth': '9c5040', 'brow': '8078a0', 'stitch': 'f0dcb4', 'seam': '8c5418', 'bind': '8c6c4c'}

class Shape:
    """덩어리 모음. 알약 모양과 타원은 한꺼번에 계산하고, 옷처럼 특별한 것은 함수로 둔다"""
    def __init__(s): s.c = []; s.e = []; s.f = []
    def cap(s, a, b, ra, rb, m): s.c.append((*a, *b, ra, rb, m)); return s
    def ell(s, c, r, m): s.e.append((*c, *r, m)); return s
    def fn(s, f, m): s.f.append((f, m)); return s
    def chain(s, pts, rs, m):
        for i in range(len(pts) - 1): s.cap(pts[i], pts[i + 1], rs[i], rs[i + 1], m)
    def put(s, L, f=lambda p: p, k=1.0):
        for q in L:
            if q[0] == 'c': s.cap(f(q[1]), f(q[2]), q[3][0] * k, q[3][1] * k, q[4])
            elif q[0] == 'e': s.ell(f(q[1]), q[2] * k, q[4])
            else: s.fn((lambda a, b, r, R: lambda p: (lambda w: np.linalg.norm(np.maximum(w, 0), axis=1) + np.minimum(w.max(axis=1), 0) - r)(np.abs((p - a) @ R if R is not None else p - a) - b + r))(q[1], q[2], q[3][0], q[3][1]), q[4])
        return s
    def done(s):
        s.C = np.array([q[:8] for q in s.c], np.float32).reshape(-1, 8); s.E = np.array([q[:6] for q in s.e], np.float32).reshape(-1, 6); s.m = [q[8] for q in s.c] + [q[6] for q in s.e] + [q[1] for q in s.f]; return s
    def d(s, p):
        p = p.astype(np.float32); L = []
        if len(s.C):
            a = s.C[:, :3]; ab = s.C[:, 3:6] - a; q = p[:, None] - a; t = np.clip((q * ab).sum(2) / ((ab * ab).sum(1) + 1e-9), 0, 1)
            L.append(np.sqrt(((q - t[..., None] * ab) ** 2).sum(2)) - (s.C[:, 6] + (s.C[:, 7] - s.C[:, 6]) * t))
        if len(s.E): q = (p[:, None] - s.E[:, :3]) / s.E[:, 3:6]; l = np.sqrt((q * q).sum(2)); g = np.sqrt(((q / s.E[:, 3:6]) ** 2).sum(2)) + 1e-6; L.append(l * (l - 1) / g)
        for f, _ in s.f: L.append(f(p)[:, None])
        D = np.concatenate(L, 1); i = D.argmin(1); return D[np.arange(len(p)), i], i

def cone(y0, y1, r0, r1, sx, sz, wave=0, n=8, amp=0.0, thick=0.018, pw=1.0, back=0.0, phase=0.0):
    """위 y0에서 아래 y1로 벌어지는 천. 아래로 갈수록 주름이 깊어진다"""
    def f(p):
        t = np.clip((y0 - p[:, 1]) / (y0 - y1), 0, 1); x = p[:, 0] / sx; z = (p[:, 2] + back * t * t) / sz; a = np.arctan2(x, z); r = np.hypot(x, z)
        R = r0 + (r1 - r0) * t ** pw + amp * t * np.cos(a * n + phase) + wave * t * np.cos(a * 3 + 1); dy = np.maximum(p[:, 1] - y0, y1 + 0.012 * np.cos(a * n + phase) - p[:, 1]); dr = np.abs(r - R + thick) - thick
        return (np.hypot(np.maximum(dr, 0), np.maximum(dy, 0)) + np.minimum(np.maximum(dr, dy), 0)) * 0.62
    return f
def wing(y0, y1, fl):
    """등 뒤로 길게 늘어지는 망토"""
    def f(p):
        t = np.clip((y0 - p[:, 1]) / (y0 - y1), 0, 1); w = 0.19 + 0.17 * t; z = -0.135 - 0.20 * np.minimum(1, t * 1.7) ** 0.8 - fl * 3.2 * t * t + 0.022 * t * np.cos(p[:, 0] * 30) + 0.55 * p[:, 0] ** 2
        q = np.stack([np.abs(p[:, 0]) - w, np.maximum(p[:, 1] - y0, y1 - p[:, 1]), np.abs(p[:, 2] - z) - 0.016], 1); return (np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(axis=1), 0)) * 0.6
    return f
def ring(y, r, t, sx=1.0, sz=1.0, tilt=0.0):
    return lambda p: np.hypot(np.hypot(p[:, 0] / sx, p[:, 2] / sz) - r, p[:, 1] - y - tilt * p[:, 0]) * 0.9 - t

HC = V(0, 1.545, -0.01) # 머리 가운데
def lock(S, az, e0, e1, r=0.225, w=0.06, twist=0.0, tip=0.05, m='hair', n=7):
    """정수리 쪽 e0에서 아래쪽 e1로 비스듬히 흐르는 머리 가닥. 끝은 가늘어지며 흐르던 쪽 바깥으로 삐친다"""
    P = []; Rr = []; sg = 1 if twist >= 0 else -1
    for i in range(n):
        t = i / (n - 1); e = e0 + (e1 - e0) * t; a = az + twist * t ** 1.3; q = r * (1 + 0.05 * math.sin(math.pi * t))
        P.append(HC + V(math.sin(a) * math.cos(e) * q, math.sin(e) * q * 0.97, math.cos(a) * math.cos(e) * q)); Rr.append(w * (0.55 + 0.5 * math.sin(math.pi * min(1, 0.15 + t * 0.8)) - 0.30 * max(0, t - 0.6)))
    out = V(math.sin(a), 0, math.cos(a)); side = V(math.cos(a), 0, -math.sin(a)) * sg
    P += [P[-1] + (out * 0.55 + side * 0.45 + V(0, -0.45, 0)) * tip, P[-1] + (out * 1.25 + side * 1.0 + V(0, -0.35, 0)) * tip]; Rr += [Rr[-1] * 0.62, 0.003]; S.chain(P, Rr, m)

def hair(S, style='short', hat=False):
    if style == 'hood':
        S.ell(HC + V(0, 0.018, -0.050), (0.250, 0.245, 0.232), 'hoodm').cap(HC + V(0, 0.12, -0.16), HC + V(0, 0.06, -0.34), 0.13, 0.02, 'hoodm')
        for a, e, tw in ((-0.5, 0.22, 0.3), (-0.05, 0.26, 0.3), (0.4, 0.22, 0.25)): lock(S, a, 1.0, e, 0.205, 0.045, tw, 0.03)
        return
    R = np.random.default_rng(5); S.ell(HC + V(0, 0.018, -0.035), (0.208, 0.203, 0.200), 'under'); U = R.uniform
    for i in range(10): # 목덜미와 옆
        a = math.pi * (0.40 + 1.16 * i / 9); lock(S, a, 0.2, -0.80 - 0.10 * math.cos(a - math.pi) + U(-0.08, 0.08), 0.198, 0.046, (1 if i % 3 else -1) * U(0.15, 0.35), U(0.035, 0.06), 'hairL')
    for i in range(9): # 정수리에서 길게 쓸려 내려오는 가닥
        a = math.pi * (0.46 + 0.92 * i / 8) + U(-.08, .08); lock(S, a - 0.25, 1.05, -0.40 + U(-0.20, 0.16), 0.214, 0.052, U(0.45, 0.85) * (1 if i % 4 else -1), U(0.045, 0.085))
    for i in range(7):
        a = i / 7 * math.tau + 0.2; lock(S, a, 1.40, 0.18 + U(-.2, .16) + 0.25 * max(0, math.cos(a + 0.8)), 0.226, 0.050, U(0.6, 1.1), U(0.03, 0.07))
    for a, e, tw, w in ((-1.34, -0.50, 0.00, .046), (-0.92, 0.04, 0.12, .048), (-0.52, 0.07, 0.30, .052), (-0.08, 0.15, 0.34, .048), (0.34, 0.12, 0.30, .050), (0.80, 0.06, 0.14, .048), (1.34, -0.50, 0.04, .046)): lock(S, a, 0.72 if hat else 1.15, e, 0.216 if hat else 0.220, w, tw, 0.030) # 앞머리
    b = HC + V(0, 0, 0)
    if style == 'long':
        for i in range(6): x = (i - 2.5) / 2.5; S.chain([b + V(x * 0.19, -0.02, -0.15 + abs(x) * 0.07), b + V(x * 0.25, -0.28, -0.235 + abs(x) * 0.07), b + V(x * 0.24, -0.50, -0.26 + abs(x) * 0.06), b + V(x * 0.20 + 0.03, -0.72 + abs(x) * 0.06 + 0.04 * (i % 2), -0.25)], [0.075, 0.082, 0.070, 0.008], 'hair')
        for q in (-1, 1): S.chain([b + V(q * 0.20, 0.0, 0.06), b + V(q * 0.235, -0.22, 0.12), b + V(q * 0.215, -0.42, 0.17), b + V(q * 0.20, -0.56, 0.17)], [0.045, 0.045, 0.036, 0.004], 'hair')
    if style == 'pony': S.ell(b + V(0, 0.15, -0.23), (0.06, 0.06, 0.05), 'tie'); S.chain([b + V(0, 0.16, -0.27), b + V(0, 0.05, -0.38), b + V(0.02, -0.20, -0.42), b + V(0.05, -0.45, -0.37), b + V(0.10, -0.62, -0.34)], [0.075, 0.095, 0.085, 0.055, 0.004], 'hair'); S.chain([b + V(0, 0.10, -0.34), b + V(-0.05, -0.18, -0.40), b + V(-0.09, -0.42, -0.35)], [0.06, 0.055, 0.004], 'hairL')
    if style == 'bun': S.ell(b + V(0, 0.255, -0.10), (0.115, 0.105, 0.11), 'hair').ell(b + V(0, 0.185, -0.09), (0.095, 0.03, 0.095), 'tie')
    if style == 'tails':
        for q in (-1, 1): S.ell(b + V(q * 0.235, 0.05, -0.05), (0.04, 0.04, 0.04), 'tie'); S.chain([b + V(q * 0.26, 0.04, -0.06), b + V(q * 0.345, -0.05, -0.05), b + V(q * 0.345, -0.20, -0.03), b + V(q * 0.30, -0.32, -0.01)], [0.055, 0.068, 0.05, 0.004], 'hair')
    if hat: return
    for a, l in ((-1.3, 1.0), (2.2, 0.8), (0.9, 0.7)): # 정수리에서 삐친 가닥
        d = V(math.sin(a), 0, math.cos(a)); q = HC + V(0, 0.195, -0.03); S.chain([q, q + (d * 0.05 + V(0, 0.050, 0)) * l, q + (d * 0.115 + V(0, 0.060, 0)) * l, q + (d * 0.18 + V(0, 0.035, 0)) * l], [0.045, 0.036, 0.022, 0.003], 'hair')

def dnn(a, k): return (a - k) / np.linalg.norm(a - k)
def limb(S, a, b, out, ra, rm, rb, m):
    a, b = V(*a), V(*b); e = (a + b) / 2 + V(*out); S.cap(a, e, ra, rm, m).cap(e, b, rm, rb, m); return e

def staff(S, h, d):
    """머리가 둥글게 말린 나무 지팡이. h를 쥐고 d 쪽이 위"""
    h, d = V(*h), V(*d) / np.linalg.norm(d); x = np.cross(d, V(0, 0, 1) if abs(d[2]) < 0.8 else V(0, 1, 0)); x /= np.linalg.norm(x); k = 0.62; top = h + d * k
    S.cap(h - d * 0.72, h, 0.018, 0.022, 'w:wood').cap(h, top, 0.022, 0.028, 'w:wood'); c = top + x * 0.105; P = [c + (-x * math.cos(a) + d * math.sin(a)) * (0.105 - 0.010 * i) for i, a in enumerate(np.arange(9) * 0.55)]
    S.chain(P, [0.03 - 0.0016 * i for i in range(9)], 'w:wood'); S.cap(h + d * 0.10, h + d * 0.16, 0.030, 0.030, 'strap').cap(top - d * 0.08, top - d * 0.03, 0.034, 0.034, 'rope')

def build(pose, K):
    g = pose.get; leg, arm, b, lean, shoot, cast, fish = (g(k, 0) for k in ('leg', 'arm', 'bob', 'lean', 'shoot', 'cast', 'fish')); y1, r1 = K.get('skirt', (0.645, 0.305)); cp = K.get('cape', 'short'); arms = K.get('arms'); tuck = 'roll' in pose; lo, up = Shape(), Shape()
    # 다리
    for s in (-1, 1):
        sw = leg * s; lift = max(0, math.cos(g('ph', 0) + (0 if s > 0 else math.pi))) * 0.13 if 'ph' in pose else 0
        an = V(s * 0.125, 0.128 + lift, sw * 0.25 + s * 0.02) if not tuck else V(s * 0.1, 0.52, 0.16); hip = V(s * 0.088, 0.74 + b, 0); kn = (an + hip) / 2 + (V(s * 0.012, -0.02, 0.035 + lift * 0.75) if not tuck else V(s * 0.05, 0.08, 0.22))
        if shoot or cast: an = V(s * 0.15, 0.128, -s * 0.11); kn = (an + hip) / 2 + V(s * 0.02, -0.02, 0.04)
        k2 = kn + (hip - kn) * 0.22; lo.cap(hip, k2, 0.100, 0.106, 'pants').cap(k2, kn + (hip - kn) * 0.10, 0.106, 0.090, 'pants'); w0 = kn; lo.cap(w0, an, 0.074, 0.064, 'wrap').cap(an - dnn(an, kn) * 0.045, an - dnn(an, kn) * 0.03, 0.080, 0.080, 'strap')
        dn = an - kn; dn /= np.linalg.norm(dn); fw = V(0, 0, 1) - dn * dn[2]; fw /= np.linalg.norm(fw); q = an + dn * 0.055
        sd = V(s * 0.016, 0, 0); lo.cap(an - dn * 0.005, q, 0.080, 0.078, 'boot').cap(q, q + fw * 0.085 + sd, 0.074, 0.078, 'boot')
        for o in (-0.026, 0.026): lo.cap(q - fw * 0.03 + dn * 0.036 + V(o, 0, 0), q + fw * 0.10 + dn * 0.038 + V(o, 0, 0) + sd, 0.046, 0.050, 'sole')
    # 몸통
    fl = abs(lean) * 0.07
    up.cap((0, 1.17, 0), (0, 0.95, 0), 0.135, 0.15, 'c:tunic').fn(cone(0.95, y1, 0.15, r1, 1.0, 0.86, n=11, amp=0.017, pw=0.72, back=fl, phase=g('ph', 0) * 0.5), 'skirt').ell((0, 0.78, 0), (0.185, 0.12, 0.16), 'pants')
    if K.get('belt', 'rope') == 'rope':
        up.fn(ring(0.962, 0.160, 0.0215, 1, 0.95, 0.05), 'twist').fn(ring(0.918, 0.168, 0.0215, 1, 0.95, -0.06), 'twist')
        up.ell((0.07, 0.94, 0.165), (0.036, 0.034, 0.03), 'rope').cap((0.07, 0.93, 0.18), (0.085 + lean * 0.02, 0.77, 0.225), 0.018, 0.016, 'rope').cap((0.06, 0.93, 0.18), (0.035, 0.80, 0.222), 0.018, 0.015, 'rope').ell((0.085, 0.76, 0.228), (0.022, 0.03, 0.02), 'rope')
    else: up.fn(ring(0.94, 0.158, 0.030, 1, 0.95), 'strap').ell((0, 0.94, 0.172), (0.040, 0.036, 0.022), 'gold')
    if K.get('pouch', True):
        up.ell((0.185, 0.87, 0.06), (0.055, 0.065, 0.065), 'strap').ell((0.215, 0.885, 0.07), (0.03, 0.025, 0.045), 'strap')
    if cp == 'short':
        # 망토와 두건
        up.fn(cone(1.325, 1.030, 0.085, 0.350, 1.0, 0.72, n=7, amp=0.018, pw=0.62, back=fl * 1.5, thick=0.02, phase=0.6), 'cape')
        up.ell((0, 1.315, 0.0), (0.165, 0.058, 0.15), 'cape').ell((0, 1.30, -0.115), (0.155, 0.072, 0.085), 'cape'); up.chain([(-0.14, 1.285, -0.10), (-0.07, 1.19, -0.195), (0, 1.155, -0.215), (0.07, 1.19, -0.195), (0.14, 1.285, -0.10)], [0.036, 0.040, 0.042, 0.040, 0.036], 'cape')
        up.ell((0, 1.262, 0.150), (0.034, 0.034, 0.022), 'gold')
    else: # 짧은 망토가 없으면 어깨와 깃
        up.ell((0, 1.185, 0), (0.215, 0.085, 0.135), 'c:tunic').cap((0, 1.16, 0.01), (0, 1.05, 0.01), 0.155, 0.15, 'c:tunic')
        if K.get('scarf'):
            up.fn(ring(1.305, 0.095, 0.045), 'scarf').fn(ring(1.262, 0.115, 0.038, 1, 1, 0.1), 'scarf'); up.chain([(0.09, 1.27, -0.10), (0.15, 1.12, -0.20 - fl), (0.17, 0.95, -0.24 - fl * 3)], [0.040, 0.042, 0.030], 'scarf')
        else: up.fn(ring(1.270, 0.085, 0.024), 'hem')
    if cp == 'long': up.fn(wing(1.27, 0.36, fl), 'cape'); up.ell((0.14, 1.235, 0.085), (0.03, 0.03, 0.02), 'gold').ell((-0.14, 1.235, 0.085), (0.03, 0.03, 0.02), 'gold')
    if 'body' in K: K['body'](up, pose)
    # 팔
    def sleeve(s, h, out):
        sh = V(s * 0.19, 1.165, 0); h = V(*h); e = limb(up, sh, h, out, 0.072, K.get('puff', 0.088), 0.062, K.get('sleeve', 'linen')); u = (h - e) / np.linalg.norm(h - e); up.cap(h - u * 0.075, h - u * 0.02, 0.053, 0.048, 'strap').ell(h + u * 0.022, (0.046, 0.046, 0.046), 'skin'); return h + u * 0.022
    if fish:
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
    up.cap((0, 1.25, 0), (0, 1.38, 0), 0.062, 0.062, 'skin').ell(HC + V(0, 0.0, 0.0), (0.208, 0.205, 0.205), 'face').ell(HC + V(0, -0.095, 0.045), (0.145, 0.105, 0.145), 'face')
    for s in (-1, 1) if K.get('hair') != 'hood' else (): up.ell(HC + V(s * 0.208, -0.045, 0.005), (0.026, 0.045, 0.034), 'skin')
    up.ell(HC + V(0, -0.062, 0.205), (0.014, 0.014, 0.016), 'skin'); hair(up, K.get('hair', 'short'), 'hat' in K)
    if 'beard' in K:
        L = K['beard']; up.ell(HC + V(0, -0.165, 0.085), (0.150, 0.070, 0.115), 'beard') # 턱을 감싸고 아래로 모이는 수염, 콧수염
        for x in (-0.085, 0, 0.085): up.chain([HC + V(x, -0.16, 0.13 - abs(x) * 0.4), HC + V(x * 0.9, -0.25 - L * 0.3, 0.155 - abs(x) * 0.3), HC + V(x * 0.35, -0.27 - L + abs(x), 0.16)], [0.058, 0.055, 0.006], 'beard')
        for q in (-1, 1): up.cap(HC + V(q * 0.015, -0.098, 0.205), HC + V(q * 0.095, -0.135, 0.170), 0.022, 0.008, 'beard').cap(HC + V(q * 0.19, -0.02, 0.03), HC + V(q * 0.14, -0.16, 0.07), 0.038, 0.055, 'beard')
    if 'hat' in K: up.put(K['hat'], lambda p: HC + (V(*p) - V(0, 1.34, 0)) * 0.76, 0.76)
    return lo.done(), up.done()

def scene(pose, K):
    lo, up = build(pose, K); S = K.get('size', 1.0); WX = K.get('wide', 1.0); b, lean = pose.get('bob', 0), pose.get('lean', 0); n = len(lo.m); sh = lean * 0.14; ro = pose.get('roll'); R = rotx(ro) if ro is not None else None; piv = V(0, 0.95, 0)
    def loc(p):
        p = p / V(S * WX, S, S * (1 + (WX - 1) * 0.6))
        if R is not None: p = (p - V(0, 0.52, 0)) @ R / 0.80 + piv
        q = p.copy(); q[:, 1] -= b; q[:, 2] -= np.maximum(0, q[:, 1] - 0.85) * sh; return p, q
    def d(p):
        p, q = loc(p); d1, i1 = lo.d(p); d2, i2 = up.d(q); k = d2 < d1; return np.where(k, d2, d1) * (0.8 if R is not None else 1) * S, np.where(k, i2 + n, i1)
    return d, lambda p: loc(p)[1], lo.m + up.m

def paint(m, p, K):
    """자리마다 재질을 정한다: 얼굴, 바느질, 밧줄 꼬임, 각반 끈. (재질, 밝기 보정)"""
    x, y, z = p; a = math.atan2(x, z)
    if m == 'face':
        fx, fy = abs(x) - 0.082, y - HC[1] + 0.045; sx = math.copysign(1, x)
        if z > 0.05:
            cv = fx * fx * 9; 
            if abs(fx) < 0.042 and 0.046 < fy + cv < 0.060: return 'lash', 0
            if abs(fx) < 0.038 and -0.052 <= fy <= 0.047 - cv:
                if fy < -0.036 and abs(fx) > 0.024: return 'skin', 0.04
                if abs(fx) < 0.027: return ('glint' if 0.008 < fy < 0.034 and fx * sx < -0.002 else 'lash' if fy > 0.016 else 'iris' if fy > -0.022 else 'iris2'), 0
                return 'white', 0
            if abs(fx - 0.002) < 0.034 and 0.088 < fy + cv * 2 < 0.101: return 'brow', 0
            if abs(fx - 0.030) < 0.028 and abs(fy + 0.066) < 0.012: return 'blush', 0
            if abs(x) < 0.020 and abs(y - HC[1] + 0.138) < 0.0085: return 'mouth', 0
        return 'skin', 0.04
    if m == 'cape':
        r = math.hypot(x, z / 0.72)
        if K.get('cape', 'short') == 'short' and y < 1.2 and 1.063 < y < 1.082 and math.sin(a * 30) > -0.1 and r > 0.24: return 'stitch', 0
        return 'cape', 0
    if m == 'skirt':
        if y < K.get('skirt', (0.645, 0))[0] + 0.027: return 'hem', 0
        return 'c:tunic', 0.10 * math.cos(a * 11)
    if m == 'twist': return 'rope', 0.20 * math.sin(a * 26 + y * 120)
    if m == 'wrap':
        u = (y * 15 + abs(((a / math.pi) * 2) % 2 - 1) * 0.9) % 1
        return ('bind' if u < 0.20 else 'linen'), -0.02
    return m, 0

def render(pose, yaw, W=CELL, H=CELL, px=PX, foot=FOOT, tiltA=0.25, K={}):
    D, loc, mats = scene(pose, K); Ry = roty(-yaw); T = rotx(tiltA); n = W * H
    X, Y = np.meshgrid((np.arange(W) + .5 - W / 2) * px, (H - foot - np.arange(H) - .5) * px); o = np.stack([X.ravel(), Y.ravel(), np.full(n, 2.2)], 1) @ T.T @ Ry.T; d = Ry @ (T @ V(0, 0, -1))
    t = np.zeros(n); idx = np.full(n, -1); al = np.arange(n); c = V(0, 0.95, 0); w = o - c; tt = -(w @ d); al = al[np.linalg.norm(w + tt[:, None] * d, axis=1) < 1.25]; t[al] = np.maximum(0, tt[al] - 1.25)
    for _ in range(90):
        if not len(al): break
        ds, ix = D(o[al] + d * t[al, None]); h = ds < 0.0025; idx[al[h]] = ix[h]; t[al] += np.where(h, 0, ds * 0.9); al = al[~h & (t[al] < 4.6)]
    hs = np.nonzero(idx >= 0)[0]; p = o[hs] + d * t[hs, None]; e = 0.006; N = np.stack([D(p + v)[0] - D(p - v)[0] for v in np.eye(3) * e], 1); N /= np.linalg.norm(N, axis=1)[:, None] + 1e-9
    L = Ry @ (T @ V(-0.48, 0.74, 0.47)); ao = np.clip(D(p + N * 0.05)[0] / 0.05, 0, 1) * 0.5 + np.clip(D(p + N * 0.14)[0] / 0.14, 0, 1) * 0.5; lit = ((N @ L) * 0.5 + 0.5) * (0.5 + 0.5 * ao); q = loc(p)
    PAL = {**MAT, **M, **K.get('pal', {})}; FL = {**FLAT, **K.get('flat', {})}; img = np.zeros((n, 4), np.uint8); hairy = np.zeros(n, bool)
    for j, i in enumerate(hs):
        m, k = paint(mats[idx[i]], q[j], K); hairy[i] = m in ('hair', 'hairL', 'under', 'beard'); v = lit[j] + k
        if m == 'hair': v -= 0.10 - 0.5 * min(0.14, max(-0.2, q[j][1] - HC[1])) # 아래로 갈수록 보랏빛 그늘
        if m in FL: h = FL[m]; f = 0.72 + 0.28 * min(1, lit[j] * 1.5); img[i] = [int(int(h[u:u + 2], 16) * f) for u in (0, 2, 4)] + [255]; continue
        kind = CODE.get(m[:2], 0); r = PAL[m[2:] if kind else m]; u = min(3.0, max(0.0, v * 4.5 - 1.1))
        if kind: s = int(u + 0.5); img[i] = (*r[s], kind + s)
        else: u = round(u * 2) / 2; s = min(2, int(u)); img[i] = [int(r[s][k] + (r[s + 1][k] - r[s][k]) * (u - s)) for k in range(3)] + [255]
    img = img.reshape(H, W, 4); A = img[..., 3] > 0; dep = np.where(idx >= 0, t, 9).reshape(H, W); out = img.copy(); hairy = hairy.reshape(H, W)
    for y in range(H):
        for x in range(W):
            nb = [(y + b, x + a) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)) if 0 <= y + b < H and 0 <= x + a < W]
            if not A[y, x]:
                s = [img[q][:3] for q in nb if A[q]]
                if s: c = np.mean(s, axis=0) * 0.26; out[y, x] = (int(c[0]), int(c[1]), int(c[2] + 8), 255)
            else:
                g = 0; k = img[y, x, 3] < 255
                for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)): # 비탈이 아니라 정말 끊긴 곳에만 선을 긋는다
                    u, v, u2, v2 = y + b, x + a, y - b, x - a
                    if 0 <= u < H and 0 <= v < W and A[u, v]: f = dep[y, x] - dep[u, v]; back = dep[u2, v2] - dep[y, x] if 0 <= u2 < H and 0 <= v2 < W and A[u2, v2] else 0; g = max(g, f - max(0, back))
                if g > 0.075: out[y, x, :3] = img[y, x, :3] * 0.5; out[y, x, 3] = img[y, x, 3] + (4 if k else 0)
                elif g > (0.016 if hairy[y, x] else 0.030) * (px / PX) and not k: out[y, x, :3] = img[y, x, :3] * 0.76
    return out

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
def apron(up, pose): up.fn(lambda p: np.maximum(cone(0.95, 0.60, 0.165, 0.318, 1.0, 0.86, n=11, amp=0.017, pw=0.72)(p), np.maximum(np.abs(p[:, 0]) - 0.17, -p[:, 2])), 'linen'); up.cap((0, 1.16, 0.075), (0, 1.0, 0.085), 0.095, 0.095, 'linen')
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
    'hero_6': dict(hat=HELM, beard=0.14, cape=None, belt='belt', wide=1.20, sleeve='skin', body=furs, pal={**hairs(*FOX), 'tunic': MAT['leather'], 'hem': MAT['fur']}, flat={'iris': '7c5030', 'iris2': 'c8945c', 'brow': 'b85a20'},
        arms=hold(SMASH, lambda r, l: C.hammer(r, (0.03, 1, 0.02), 0.88, 0.62), lambda a, r, l: C.hammer(r, (0, -0.42, 1) if a else (0, 0.12, 1), 0.3, 0.66))),
    'hero_7': dict(hat=C.ears('foxy'), cape=None, scarf=True, pouch=False, skirt=(0.60, 0.32), body=tail, pal={**hairs(*FOX), 'tunic': MAT['red'], 'hem': MAT['linen'], 'scarf': MAT['linen']}, flat={'iris': 'c88420', 'iris2': 'f8d060', 'brow': 'b85a20'},
        arms=hold(CUT, lambda r, l: C.sword(r, (0.03, 0.62, 0.78), 0.8) + [C.ell(l + V(0, -0.08, 0.04), (0.05, 0.05, 0.05), 'gold')], lambda a, r, l: C.sword(r, (-0.15, 0.12, 1) if a else (-1, -0.1, 0.45), 0.84))),
    # 마을 사람
    'elder': dict(hat=straw(), beard=0.34, cape=None, skirt=(0.26, 0.33), pouch=False, sleeve='tunic', pal={**hairs('8a8494', 'b8b4bc', 'dedbd8', 'fbf8f0'), 'tunic': MAT['robe'], 'hem': MAT['gold']}, flat={'brow': 'dedbd8'}),
    'bori': dict(hair='bun', cape=None, plain=True, pouch=False, skirt=(0.34, 0.33), body=apron, pal={**hairs('3c1810', '6e301c', 'a0502c', 'cc7c48'), 'tunic': MAT['teal'], 'hem': MAT['teal'], 'tie': MAT['red']}, flat={'iris': '5c7c48', 'iris2': 'a4c47c', 'brow': '6e301c'}),
    'smith': dict(beard=0.10, cape=None, plain=True, belt='belt', wide=1.16, sleeve='skin', body=apron, pal={**hairs('181018', '2e2028', '4c3840', '705660'), 'tunic': MAT['fur'], 'hem': MAT['leather'], 'linen': MAT['leather']}, flat={'brow': '2e2028', 'iris': '5c4030', 'iris2': '9c7450'}),
    'dalrae': dict(hair='long', plain=True, skirt=(0.34, 0.33), pal={**hairs('3c1810', '6e301c', 'a0502c', 'cc7c48'), 'tunic': MAT['red'], 'hem': MAT['gold'], 'cape': MAT['sun']}, flat={'iris': '8c5430', 'iris2': 'd09860', 'brow': '6e301c', 'stitch': 'd03a38'}),
    'sori': dict(hair='tails', cape=None, plain=True, size=0.76, pouch=False, skirt=(0.52, 0.33), pal={**hairs('181018', '2e2028', '4c3840', '705660'), 'tunic': MAT['sun'], 'hem': MAT['red'], 'tie': MAT['red']}, flat={'iris': '7c5030', 'iris2': 'c8945c', 'brow': '2e2028'}),
    'haru': dict(plain=True, hat=[q for q in C.B.lantern({}, 0, 0) if q[1][1] > 1.3], body=lambda u, p: u.put([(k, a + V(0.04, 0.34, 0), b + V(0.04, 0.34, 0) if k == 'c' else b, o, m) for k, a, b, o, m in C.B.lantern(p, 0, 0) if a[1] < 1.3]), pal={**hairs('6a2410', 'a84420', 'd8743a', 'f8ac68'), 'tunic': MAT['leafC'], 'hem': MAT['leather'], 'cape': MAT['sun']}, flat={'iris': '4c8a5c', 'iris2': '8cc890', 'brow': 'a84420', 'stitch': '7a4618'}),
    'mulsae': dict(hat=straw(0.56), plain=True, belt='belt', body=lambda u, p: u.cap((-0.335, 0.05, 0.14), (-0.33, 1.25, 0.13), 0.022, 0.018, 'wood').cap((-0.33, 1.25, 0.13), (-0.28, 2.15, 0.08), 0.018, 0.008, 'wood').ell((-0.315, 0.80, 0.17), (0.04, 0.04, 0.04), 'steel'), beard=0.06, pal={**hairs('8a8494', 'b8b4bc', 'dedbd8', 'fbf8f0'), 'tunic': MAT['teal'], 'hem': MAT['drop'], 'cape': ramp('1c3c64', '2c6494', '5098c0', '94d0e4')}, flat={'brow': 'b8b4bc'}),
    'dodam': dict(hat=cap_hat(), cape=None, scarf=True, plain=True, belt='belt', pouch=False, body=sash, pal={**hairs('14142a', '23244a', '39406f', '5d6a9c'), 'tunic': ramp('1c3c74', '3068a8', '5498d0', '9cd0f0'), 'hem': MAT['leather'], 'scarf': MAT['red']}, flat={'brow': '23244a'}),
}
BIG = 176 # 긴 무기를 든 캐릭터의 칸
def cell(n): return BIG if n.startswith('hero_') else CELL
def moves(n): return POSES if n == 'hero' else POSES[:16] if n.startswith('hero') else POSES[:8] if n == 'sori' else POSES[:2]
def one(a): n, d, f = a; return a, render(POSES[f], d * math.pi / 4, cell(n), cell(n), K=LOOKS[n])
def face(n='hero'): return n, solid(render(dict(face=1), 0.42, 96, 88, 0.0082, -146, 0.12, K={**LOOKS[n], **({'arms': lambda k, r, l: (r, l, [])} if 'arms' in LOOKS[n] else {})}))
if __name__ == '__main__':
    A = sys.argv[1:]; names = [a for a in A if not a.endswith('.png')] or list(LOOKS)
    if A and A[0].endswith('.png'):
        L = [(n, d, f) for n in names if n != 'hero' for d, f in ((0, 0), (1, 0), (4, 0), *(((3, 3), (1, 9), (1, 8)) if n.startswith('hero') else ()))]; heroes = [n for n in names if n.startswith('hero_')]
        with Pool() as p: R = dict(p.imap_unordered(one, L, 1)); F = dict(p.map(face, heroes, 1))
        im = Image.new('RGB', (1980, 1400), (86, 120, 66)); x = y = 0
        for a in L:
            q = Image.fromarray(solid(R[a])); c = q.width; w = 140 if c == BIG else 110; q = q.crop(((c - w) // 2, 0, (c + w) // 2, c)).resize((w * 3 // 2, c * 3 // 2), 0)
            if x + q.width > 1980: x = 0; y += 264
            im.paste(q, (x, y), q); x += q.width
        im.save(A[0]); G = Image.new('RGB', (96 * 7 * 2, 176), (200, 180, 140)); [G.paste(Image.fromarray(F[n]).resize((192, 176), 0), (i * 192, 0), Image.fromarray(F[n]).resize((192, 176), 0)) for i, n in enumerate(heroes)]; G.save(A[0].replace('.png', '_face.png')); sys.exit()
    out = {n: np.zeros((8 * cell(n), len(moves(n)) * cell(n), 4), np.uint8) for n in names}
    with Pool() as p:
        for (n, d, f), im in p.imap_unordered(one, [(n, d, f) for n in names for d in range(8) for f in range(len(moves(n)))], 2): c = cell(n); out[n][d * c:(d + 1) * c, f * c:(f + 1) * c] = im
        for n, im in p.map(face, [n for n in names if n.startswith('hero')], 1): Image.fromarray(im).save(ART / f'portrait{n[4:]}.png')
    for n, im in out.items(): Image.fromarray(im).save(ART / f'{n}.png'); print(n, im.shape)
