"""입체 인형을 낮은 해상도로 찍어 8방향 도트 캐릭터 그림을 만든다.
사용: python3 bake_sprites.py  → ../art/*.png
칸 배치: 가로 = 동작, 세로 = 방향(0 정면, 45도씩 회전)"""
import math, pathlib
from multiprocessing import Pool
import numpy as np
from PIL import Image

ART = pathlib.Path(__file__).resolve().parent.parent / 'art'
V = lambda *a: np.array(a, float)

def ramp(*hexes):
    return [tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) for h in hexes]
# 재질마다 어두운 색 → 밝은 색 네 단계
MAT = {
    'skin': ramp('a8603f', 'd98f63', 'f2b98a', 'ffdcb0'), 'hair': ramp('14142a', '23244a', '39406f', '5d6a9c'), 'streak': ramp('8d97b5', 'c3cbe0', 'e9eef8', 'ffffff'),
    'eye': ramp('1a1020', '1a1020', '2a1c38', '2a1c38'), 'glint': ramp('ffffff', 'ffffff', 'ffffff', 'ffffff'), 'blush': ramp('d9826a', 'e08e74', 'ee9c80', 'f0a488'),
    'leafA': ramp('0e3a2c', '1a5c3a', '2f8a48', '5cb85a'), 'leafB': ramp('0b2f2c', '144c38', '23703f', '3f9a50'), 'leafC': ramp('27501f', '43802e', '74b03e', 'b0d85a'),
    'red': ramp('5c1020', '96202c', 'd03a38', 'f2695000'[:6]), 'gold': ramp('7a4618', 'b97a26', 'e6b042', 'ffe48a'), 'leather': ramp('3b2018', '623626', '8f5536', 'b87a4c'),
    'pants': ramp('2c2230', '463644', '665060', '86707c'), 'wood': ramp('3e2016', '6e3c22', 'a0602f', 'cf9148'), 'steel': ramp('44506a', '7a8aa2', 'b4c2d0', 'f0f6fa'),
    'straw': ramp('7a5424', 'ad7f36', 'd8ae56', 'f6d98c'), 'robe': ramp('2c2244', '473868', '69568e', '9080b0'), 'beard': ramp('8a8494', 'b8b4bc', 'dedbd8', 'fbf8f0'),
    'cap': ramp('6a1222', 'a62430', 'da4438', 'f87c50'), 'spot': ramp('b89c84', 'e0cba8', 'fbeecb', 'ffffff'), 'stem': ramp('977258', 'c8a480', 'eed3a8', 'fff0cc'),
    'fur': ramp('2c1e20', '4a332e', '6c4c3c', '957052'), 'snout': ramp('7a4440', 'a8685a', 'cf9078', 'eab498'), 'rock': ramp('3c4450', '5d6874', '87929a', 'b6c0c0'), 'moss': ramp('2c4a24', '4a7430', '78a040', 'a8cc58'),
    'hairR': ramp('3c1810', '6e301c', 'a0502c', 'cc7c48'), 'hairB': ramp('181018', '2e2028', '4c3840', '705660'), 'teal': ramp('123c48', '1e6068', '3a8c88', '74bcac'), 'sun': ramp('8c5a1c', 'c88a2c', 'eeb848', 'ffe08a'),
    'linen': ramp('8c8478', 'c0b8a4', 'e8e0cc', 'fffaea'), 'wool': ramp('8c8890', 'bcb8bc', 'e4e0dc', 'ffffff'), 'face': ramp('2c2428', '443840', '605058', '807078'), 'shiba': ramp('8a4a20', 'c0702c', 'e69c4c', 'f8c880'),
    'mane': ramp('1c2a3c', '33475c', '566e84', '8ca4b4'), 'horn': ramp('6c5434', 'a08250', 'd0b47c', 'f4e4b4'), 'wind': ramp('38b8b0', '70e4d4', 'b0fff0', 'ffffff'),
    'drop': ramp('1c4c94', '3488cc', '6cc8f0', 'dcfaff'), 'frog': ramp('1a4a3c', '2f8048', '68b850', 'bcec78'), 'bat': ramp('241838', '443062', '6e4e92', 'a684c0'), 'web': ramp('3a1a3c', '6a2c50', '98486c', 'c87890'),
    'shell': ramp('24383c', '3e5c58', '668878', 'a0b89c'), 'skinT': ramp('2c4440', '4c6c5c', '7c9a78', 'b4c89c'), 'slab': ramp('44505c', '6a7a84', '98a8a8', 'ccd4c8'),
    'burr': ramp('3c1c20', '74382c', 'b06238', 'e6a058'), 'capP': ramp('2c1450', '5a2c94', '9a58d0', 'dca8fa'), 'stemP': ramp('5c4a78', '9080ac', 'c8b8dc', 'f4ecff'), 'wisp': ramp('b8301c', 'f4702c', 'ffb040', 'fff0a0'),
    'bark': ramp('2a1a24', '4c3030', '785040', 'a87c58'), 'barkL': ramp('5a3c30', '8c6444', 'c0945c', 'ecc88c'), 'maple': ramp('5c1438', 'a42c4c', 'e0584c', 'ffa060'), 'mapleB': ramp('7c2030', 'c84838', 'f49044', 'ffd070'),
    'foxR': ramp('6a2410', 'a84420', 'd8743a', 'f8ac68'), 'glow': ramp('e08a20', 'ffc040', 'ffe070', 'fff4b0'), 'tusk': ramp('a89878', 'd8caa4', 'f6ecd0', 'ffffff'),
}

# 장비로 색이 바뀌는 곳은 재질 이름 앞에 c:(옷), w:(무기)를 붙인다. 알파에 CODE + 밝기 단계(0~3) + 틈새면 4를 적어 게임에서 알아본다
CODE = {'c:': 232, 'w:': 240}
def solid(im): im = im.copy(); im[im[..., 3] > 127, 3] = 255; return im
def ell(c, r, m): return ('e', V(*c), V(*r), None, m)
def cap(a, b, ra, rb, m): return ('c', V(*a), V(*b), (ra, rb), m)
def rbox(c, h, r, m, rot=None): return ('b', V(*c), V(*h), (r, rot), m)
def roty(a): c, s = math.cos(a), math.sin(a); return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
def rotx(a): c, s = math.cos(a), math.sin(a); return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
def rotz(a): c, s = math.cos(a), math.sin(a); return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])

def dist(p, pr):
    k, a, b, o, _ = pr
    if k == 'e':
        q = (p - a) / b; l = np.linalg.norm(q, axis=1); g = np.linalg.norm(q / b, axis=1) + 1e-9
        return l * (l - 1) / g
    if k == 'c':
        ab = b - a; t = np.clip((p - a) @ ab / (ab @ ab + 1e-9), 0, 1)
        return np.linalg.norm(p - a - t[:, None] * ab, axis=1) - (o[0] + (o[1] - o[0]) * t)
    q = p - a
    if o[1] is not None: q = q @ o[1]
    q = np.abs(q) - b + o[0]
    return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(axis=1), 0) - o[0]

def field(p, prims):
    best = np.full(len(p), 1e9); idx = np.zeros(len(p), int)
    for i, pr in enumerate(prims):
        d = dist(p, pr); m = d < best; best[m] = d[m]; idx[m] = i
    return best, idx

def render(prims, yaw, W, H, px, foot=5):
    """직교 시점으로 한 장을 찍고 색을 단계로 끊은 뒤 외곽선을 두른다"""
    R = roty(-yaw); tilt = rotx(0.2)
    xs = (np.arange(W) + 0.5 - W / 2) * px; ys = (H - foot - np.arange(H) - 0.5) * px
    X, Y = np.meshgrid(xs, ys); n = W * H
    o = np.stack([X.ravel(), Y.ravel(), np.full(n, 3.0)], 1); d = V(0, 0, -1)
    o = o @ tilt.T; d = tilt @ d; o[:, 1] += 0.0
    o = o @ R.T; d = R @ d
    t = np.zeros(n); alive = np.ones(n, bool); hit = np.zeros(n, bool); idx = np.zeros(n, int)
    for _ in range(56):
        a = np.nonzero(alive)[0]
        if not len(a): break
        ds, ix = field(o[a] + d * t[a, None], prims)
        h = ds < 0.006; hit[a[h]] = True; idx[a[h]] = ix[h]; alive[a[h]] = False
        t[a] += np.where(h, 0, ds * 0.85); alive[a[t[a] > 6]] = False
    img = np.zeros((n, 4), np.uint8); hs = np.nonzero(hit)[0]
    if len(hs):
        p = o[hs] + d * t[hs, None]; e = 0.012; N = np.zeros_like(p)
        for k in range(3):
            v = np.zeros(3); v[k] = e; N[:, k] = field(p + v, prims)[0] - field(p - v, prims)[0]
        N /= np.linalg.norm(N, axis=1)[:, None] + 1e-9
        L = R @ (tilt @ V(-0.5, 0.72, 0.5)); L /= np.linalg.norm(L)
        # 아래쪽과 틈새를 어둡게
        ao = np.clip(field(p + N * 0.09, prims)[0] / 0.09, 0, 1)
        lit = (N @ L) * 0.5 + 0.5; lit = lit * (0.55 + 0.45 * ao)
        for j, i in enumerate(hs):
            m = prims[idx[i]][4]; kind = CODE.get(m[:2], 0); m = m[2:] if kind else m
            if m == 'cloak':
                q = np.floor(p[j] * 11 + 50).astype(int); m = ('leafA', 'leafB', 'leafA', 'leafC', 'leafB')[(q[0] * 7 + q[1] * 13 + q[2] * 5) % 5]
            s = min(3, int(lit[j] * 4.35 - 0.35)); s = max(0, s)
            img[i, :3] = MAT[m][s]; img[i, 3] = kind + s if kind else 255
    img = img.reshape(H, W, 4); dep = np.where(hit, t, 9).reshape(H, W); mi = np.where(hit, idx, -1).reshape(H, W)
    out = img.copy(); A = img[..., 3] > 0
    for y in range(H):
        for x in range(W):
            nb = [(y + b, x + a) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)) if 0 <= y + b < H and 0 <= x + a < W]
            if not A[y, x]:
                src = [img[q] for q in nb if A[q]]
                if src: c = np.mean(src, axis=0)[:3] * 0.22; out[y, x] = (int(c[0]), int(c[1]), int(c[2] + 10), 255)
            elif any(A[q] and dep[y, x] - dep[q] > 0.13 for q in nb):
                out[y, x, :3] = (img[y, x, :3] * 0.55).astype(np.uint8); out[y, x, 3] = img[y, x, 3] + (4 if img[y, x, 3] < 255 else 0)
    return out

def human(pose, look):
    """pose: leg, arm, bob, lean, shoot, roll"""
    leg, arm, bob, lean, shoot = (pose.get(k, 0) for k in ('leg', 'arm', 'bob', 'lean', 'shoot')); P = []
    b = bob
    for s in (-1, 1):
        sw = leg * s; foot = (s * 0.115, 0.07 + max(0, sw) * 0.10, 0.03 + sw * 0.24)
        P += [cap((s * 0.10, 0.5 + b, 0), (foot[0], foot[1] + 0.1, foot[2] - 0.02), 0.10, 0.085, 'pants'), ell((foot[0], foot[1] + 0.03, foot[2] + 0.05), (0.095, 0.095, 0.15), 'leather'), cap((foot[0], foot[1] + 0.08, foot[2]), (foot[0], foot[1] + 0.16, foot[2] - 0.01), 0.1, 0.105, 'leather')]
    z = lean * 0.12
    T = []
    body = look['body']
    T += [cap((0, 0.98, z), (0, 0.52, 0), 0.13, 0.25, body), ell((0, 0.5, 0), (0.29, 0.07, 0.25), look.get('hem', body))]
    if look.get('cloak'):
        T += [cap((0, 0.99, z - 0.01), (0, 0.66, -0.03 - abs(lean) * 0.05), 0.17, 0.33, 'c:cloak')]
        for i in range(9):
            a = i / 9 * math.tau; T.append(ell((math.sin(a) * 0.3, 0.55 + (i % 3) * 0.02, math.cos(a) * 0.27 - 0.04 - abs(lean) * 0.06), (0.1, 0.1, 0.07), ('c:leafB', 'c:leafA', 'c:leafC')[i % 3]))
        T += [ell((0.02, 1.0, 0.15 + z), (0.06, 0.06, 0.05), 'gold'), ell((-0.16, 0.8, -0.28), (0.06, 0.06, 0.05), 'red'), ell((0.2, 0.68, 0.24), (0.05, 0.05, 0.05), 'red')]
    else:
        T += [cap((-0.2, 0.68, 0.04), (0.2, 0.68, 0.04), 0.07, 0.07, 'gold')]
    hy = 1.02
    T += [ell((0, hy + 0.0, z), (0.19, 0.075, 0.18), look.get('scarf', body))]
    if 'scarf' in look: T += [cap((-0.1, hy, z - 0.16), (-0.2, hy - 0.26, z - 0.26 - abs(lean) * 0.18), 0.06, 0.045, look['scarf'])]
    # 머리
    hz = z * 1.3; c = (0, 1.34, hz)
    T += [ell(c, (0.29, 0.27, 0.27), 'skin')]
    for s in (-1, 1):
        T += [ell((s * 0.115, 1.30, hz + 0.255), (0.036, 0.066, 0.03), 'eye'), ell((s * 0.115 - 0.012, 1.335, hz + 0.283), (0.016, 0.018, 0.012), 'glint'), ell((s * 0.19, 1.225, hz + 0.20), (0.035, 0.02, 0.03), 'blush')]
    hr = look['hair']; tuft = look.get('streak', hr)
    if look.get('bun'): T += [ell((0, 1.66, hz - 0.14), (0.15, 0.14, 0.15), hr), ell((0, 1.56, hz - 0.12), (0.12, 0.04, 0.12), 'red')]
    if look.get('tails'):
        for s in (-1, 1): T += [ell((s * 0.31, 1.42, hz - 0.08), (0.05, 0.05, 0.05), 'red'), cap((s * 0.34, 1.38, hz - 0.1), (s * 0.43, 1.08, hz - 0.1), 0.09, 0.03, hr)]
    if look.get('apron'): T += [cap((0, 0.82, 0.13), (0, 0.56, 0.16), 0.11, 0.15, 'linen')]
    if look.get('beard'): T += [ell((0, 1.16, hz + 0.18), (0.2, 0.12, 0.12), look['beard']), cap((0, 1.1, hz + 0.2), (0, 0.96, hz + 0.2), 0.11, 0.04, look['beard'])]
    if look.get('hat'):
        T += [cap((0, 1.43, hz), (0, 1.68, hz), 0.50, 0.03, 'straw'), ell((0, 1.42, hz), (0.53, 0.035, 0.53), 'straw'), ell((0, 1.5, hz), (0.2, 0.04, 0.2), 'red')] if False else []
        for i in range(6): r = 0.54 - i * 0.088; T.append(ell((0, 1.45 + i * 0.048, hz), (r, 0.04, r), 'straw'))
        T += [ell((0, 1.18, hz + 0.19), (0.17, 0.12, 0.1), 'beard'), cap((0, 1.14, hz + 0.22), (0, 0.9, hz + 0.24), 0.11, 0.03, 'beard'), ell((0, 1.38, hz - 0.1), (0.29, 0.2, 0.22), 'beard'), ell((-0.1, 1.385, hz + 0.25), (0.06, 0.022, 0.03), 'beard'), ell((0.1, 1.385, hz + 0.25), (0.06, 0.022, 0.03), 'beard')]
    else:
        T += [ell((0, 1.44, hz - 0.07), (0.325, 0.27, 0.29), hr), ell((0, 1.28, hz - 0.15), (0.3, 0.22, 0.19), hr)]
        # 삐친 머리카락
        for x, y, zz, dx, dy, dz, m in [(-0.2, 1.53, 0.2, -0.06, -0.15, 0.08, hr), (-0.07, 1.57, 0.22, -0.03, -0.14, 0.1, hr), (0.06, 1.58, 0.22, 0.05, -0.17, 0.1, tuft), (0.19, 1.53, 0.18, 0.06, -0.15, 0.08, hr), (-0.28, 1.42, 0.08, -0.05, -0.2, 0.05, hr), (0.28, 1.42, 0.08, 0.05, -0.2, 0.05, hr),
                                       (-0.15, 1.64, 0, -0.16, 0.1, 0, hr), (0.14, 1.66, -0.02, 0.15, 0.1, -0.03, hr), (0, 1.67, -0.08, -0.03, 0.14, -0.1, hr), (-0.26, 1.5, -0.15, -0.14, 0.04, -0.08, hr), (0.26, 1.5, -0.15, 0.14, 0.03, -0.08, hr), (-0.15, 1.2, -0.28, -0.07, -0.13, -0.08, hr), (0.15, 1.2, -0.28, 0.07, -0.13, -0.08, hr), (0, 1.22, -0.31, 0, -0.15, -0.07, hr), (0.05, 1.66, 0.08, 0.03, 0.08, 0.05, tuft)]:
            T.append(cap((x, y, hz + zz), (x + dx, y + dy, hz + zz + dz), 0.085, 0.02, m))
    # 팔과 활
    sl = look.get('sleeve', body)
    if pose.get('fish'): # 두 손으로 낚싯대나 국자를 쥔다
        u = (pose['fish'] - 1) * 0.16
        for s in (-1, 1): T += [cap((s * 0.2, 0.9, z), (s * 0.2, 0.78 + u, 0.2), 0.075, 0.068, sl), cap((s * 0.2, 0.78 + u, 0.2), (s * 0.07, 0.86 + u, 0.34), 0.066, 0.058, sl), ell((s * 0.06, 0.87 + u, 0.38), (0.062, 0.062, 0.062), 'skin')]
        hand = None
    elif shoot and look.get('hands'): # 활이 아닌 무기: 캐릭터마다 정해 둔 손 위치를 쓴다
        for i, h in enumerate(look['hands'][shoot]):
            s = 1 - i * 2; sh = V(s * 0.2, 0.9, z); h = V(*h); e = (sh + h) / 2 + V(s * 0.08, -0.05, 0)
            T += [cap(sh, e, 0.075, 0.068, sl), cap(e, h, 0.066, 0.058, sl), ell(h, (0.064, 0.064, 0.064), 'skin')]
        hand = None
    elif shoot:
        T += [cap((-0.2, 0.9, z), (-0.16, 0.93, 0.34), 0.075, 0.065, sl), ell((-0.16, 0.93, 0.42), (0.065, 0.065, 0.065), 'skin'), cap((0.2, 0.9, z), (0.27, 0.95, 0.12 - shoot * 0.1), 0.075, 0.06, sl), cap((0.27, 0.95, 0.12 - shoot * 0.1), (0.02, 0.95, 0.2 - shoot * 0.06), 0.06, 0.055, sl), ell((0, 0.95, 0.22 - shoot * 0.06), (0.06, 0.06, 0.06), 'skin')]
        hand = (-0.16, 0.93, 0.44); pull = 0.24 - shoot * 0.06
    else:
        for s in (-1, 1):
            sw = -arm * s; e = (s * 0.31, 0.74, z * 0.5 + sw * 0.1); h = (s * 0.3, 0.62, 0.05 + sw * 0.2)
            T += [cap((s * 0.19, 0.93, z), e, 0.075, 0.07, sl), cap(e, h, 0.065, 0.06, sl), ell((h[0], h[1] - 0.05, h[2] + 0.02), (0.062, 0.062, 0.062), 'skin')]
        hand = (-0.3, 0.58, 0.08 + arm * 0.2); pull = None
    if look.get('bow') and hand:
        hx, hyy, hzz = hand; up = 0.42 if shoot else 0.36; fw = 0.0 if shoot else -0.16
        pts = [(hx - 0.02, hyy + up * k, hzz + 0.05 - 0.17 * k * k + fw * k) for k in (-1, -0.66, -0.33, 0, 0.33, 0.66, 1)]
        for a, c2 in zip(pts, pts[1:]): T.append(cap(a, c2, 0.027, 0.027, 'w:wood'))
        T.append(cap(pts[2], pts[4], 0.036, 0.036, 'gold'))
        if pull is not None: T.append(cap((0, 0.95, pull), (hx, hyy + 0.02, hzz + 0.2), 0.016, 0.016, 'steel')); T.append(ell((hx - 0.0, hyy + 0.02, hzz + 0.2), (0.035, 0.035, 0.05), 'steel'))
        T += [cap((0.16, 0.62, -0.33), (-0.1, 1.04, -0.3), 0.085, 0.085, 'leather'), cap((-0.1, 1.05, -0.3), (-0.17, 1.17, -0.29), 0.05, 0.05, 'red'), cap((-0.05, 1.06, -0.33), (-0.1, 1.2, -0.33), 0.03, 0.03, 'streak')]
    if look.get('staff'): T += [cap((0.36, 0.02, 0.16), (0.34, 1.25, 0.1), 0.03, 0.035, 'wood'), ell((0.34, 1.3, 0.1), (0.07, 0.07, 0.07), 'gold')]
    if look.get('extra'): T += look['extra'](pose, z, hz)
    for k, a, bb, o, m in T:
        if k == 'c': P.append((k, a + V(0, b, 0), bb + V(0, b, 0), o, m))
        else: P.append((k, a + V(0, b, 0), bb, o, m))
    if 'roll' in pose: # 몸을 말아 구르기
        R = rotx(pose['roll']); piv = V(0, 0.62, 0); Q = []
        for k, a, bb, o, m in P:
            if k == 'c': Q.append((k, (R @ (a - piv)) * 0.8 + V(0, 0.68, 0), (R @ (bb - piv)) * 0.8 + V(0, 0.68, 0), (o[0] * 0.9, o[1] * 0.9), m))
            else: Q.append((k, (R @ (a - piv)) * 0.8 + V(0, 0.68, 0), np.full(3, bb.mean()) * 0.85 if bb.max() > 0.2 else bb, o, m))
        P = Q
    return P

def mushroom(pose):
    b, sq, l = pose.get('bob', 0), pose.get('sq', 1), pose.get('leg', 0); P = []; f = pose.get('lean', 0)
    for s in (-1, 1): P.append(ell((s * 0.13, 0.08 + max(0, l * s) * 0.08, 0.04 + l * s * 0.12), (0.1, 0.08, 0.14), 'leather'))
    y = lambda v: (v * sq) + b
    P += [cap((0, y(0.2), 0), (0, y(0.5), f * 0.1), 0.23, 0.19, 'stem')]
    for s in (-1, 1): P += [ell((s * 0.09, y(0.42), 0.2 + f * 0.1), (0.035, 0.062, 0.03), 'eye'), ell((s * 0.09 - 0.01, y(0.45), 0.226 + f * 0.1), (0.014, 0.016, 0.01), 'glint'), ell((s * 0.24, y(0.34), 0.06), (0.07, 0.06, 0.06), 'stem')]
    c = V(0, y(0.66), f * 0.16); P += [ell(c, (0.5, 0.17, 0.5), 'cap'), ell(c + V(0, 0.1 * sq, 0), (0.42, 0.25 * sq, 0.42), 'cap')]
    for a, h, r in [(0.3, 0.1, 0.09), (1.5, 0.16, 0.08), (2.6, 0.07, 0.1), (3.9, 0.15, 0.09), (5.2, 0.08, 0.08)]: P.append(ell(c + V(math.sin(a) * 0.38, h + 0.02, math.cos(a) * 0.38), (r, r * 0.8, r), 'spot'))
    P.append(ell(c + V(0.05, 0.32 * sq, 0.06), (0.12, 0.05, 0.12), 'spot'))
    return P

def boar(pose):
    b, l, f = pose.get('bob', 0), pose.get('leg', 0), pose.get('lean', 0); P = []
    for x in (-1, 1):
        for zz, ph in ((0.34, 1), (-0.38, -1)):
            s = l * x * ph; P += [cap((x * 0.2, 0.42 + b, zz), (x * 0.2, 0.12 + max(0, s) * 0.08, zz + s * 0.16), 0.11, 0.08, 'fur'), ell((x * 0.2, 0.07 + max(0, s) * 0.08, zz + s * 0.16 + 0.02), (0.085, 0.07, 0.1), 'hair')]
    z = f * 0.12; y = b - abs(f) * 0.05
    P += [ell((0, 0.66 + b, -0.1), (0.38, 0.36, 0.62), 'fur'), ell((0, 0.68 + y, 0.5 + z), (0.29, 0.29, 0.32), 'fur'), cap((0, 0.6 + y, 0.68 + z), (0, 0.55 + y, 0.9 + z), 0.16, 0.12, 'snout')]
    for s in (-1, 1): P += [ell((s * 0.05, 0.56 + y, 1.01 + z), (0.03, 0.035, 0.02), 'eye'), ell((s * 0.19, 0.78 + y, 0.71 + z), (0.045, 0.05, 0.045), 'glow'), cap((s * 0.14, 0.5 + y, 0.85 + z), (s * 0.23, 0.72 + y, 0.95 + z), 0.045, 0.015, 'tusk'), cap((s * 0.2, 0.9 + y, 0.45 + z), (s * 0.3, 1.06 + y, 0.4 + z), 0.08, 0.02, 'fur')]
    for x, yy, zz, r, m in [(0, 1.0, 0.16, 0.26, 'rock'), (-0.14, 1.02, -0.14, 0.25, 'rock'), (0.15, 1.0, -0.22, 0.24, 'rock'), (0, 0.98, -0.48, 0.2, 'rock')]: P += [rbox((x, yy + b, zz), (r, r * 0.75, r), 0.05, m, roty(x * 5 + zz * 3) @ rotz(x * 2)), ell((x, yy + b + r * 0.68, zz), (r * 0.72, 0.05, r * 0.7), 'moss')]
    P += [cap((0, 0.78 + b, -0.7), (0.06, 0.66 + b, -0.86), 0.035, 0.05, 'fur')]
    return P

def slime(pose):
    """물방울이: 머리에 연잎을 얹은 물방울"""
    b, q, f = pose.get('bob', 0), pose.get('sq', 1), pose.get('lean', 0); w = 1 / math.sqrt(q); y = lambda v: v * q + b; P = []
    P += [ell((0, y(0.34), 0), (0.42 * w, 0.34 * q, 0.40 * w), 'drop'), ell((0, y(0.16), 0), (0.46 * w, 0.17 * q, 0.44 * w), 'drop'), cap((0, y(0.55), f * 0.05), (0.03, y(0.86), f * 0.16), 0.2 * w, 0.05, 'drop')]
    for s in (-1, 1): P += [ell((s * 0.14, y(0.40), 0.35 * w + f * 0.04), (0.045, 0.08, 0.04), 'eye'), ell((s * 0.14 - 0.015, y(0.44), 0.385 * w + f * 0.04), (0.018, 0.02, 0.012), 'glint'), ell((s * 0.24, y(0.29), 0.31 * w + f * 0.04), (0.05, 0.03, 0.03), 'blush')]
    for a, h, r in ((2.4, 0.42, 0.06), (4.0, 0.3, 0.08), (3.2, 0.55, 0.05)): P.append(ell((math.sin(a) * 0.36 * w, y(h), math.cos(a) * 0.36 * w), (r, r, r), 'glint'))
    P += [ell((0.03, y(0.84), f * 0.16), (0.27, 0.035, 0.25), 'leafC'), cap((0.03, y(0.86), f * 0.16), (0.1, y(1.0), f * 0.16 - 0.05), 0.03, 0.02, 'leafB')]
    return P

def frog(pose):
    """물총 개구리: 턱을 부풀렸다가 물방울을 뱉는다"""
    b, pf, l, op = pose.get('bob', 0), pose.get('puff', 0), pose.get('leg', 0), pose.get('open', 0); P = []
    P += [ell((0, 0.36 + b, -0.06), (0.36, 0.29, 0.38), 'frog'), ell((0, 0.28 + b, 0.08), (0.31, 0.22, 0.3), 'straw'), ell((0, 0.54 + b, 0.12), (0.33, 0.19, 0.27), 'frog'), ell((0, 0.33 + b, 0.24), (0.15 + 0.14 * pf, 0.1 + 0.13 * pf, 0.1 + 0.14 * pf), 'straw')]
    for s in (-1, 1):
        P += [ell((s * 0.19, 0.74 + b, 0.14), (0.12, 0.125, 0.12), 'frog'), ell((s * 0.2, 0.76 + b, 0.23), (0.075, 0.08, 0.05), 'sun'), ell((s * 0.2, 0.76 + b, 0.27), (0.045, 0.035, 0.025), 'eye')]
        P += [ell((s * 0.36, 0.25 + b * 0.5, -0.18 - l * 0.1), (0.14, 0.2, 0.23), 'frog'), ell((s * 0.42, 0.06, 0.02 - l * 0.22), (0.1, 0.05, 0.18), 'leafC'), cap((s * 0.25, 0.3 + b, 0.16), (s * 0.29, 0.06, 0.28 + l * 0.08), 0.07, 0.06, 'frog'), ell((s * 0.3, 0.05, 0.33 + l * 0.08), (0.09, 0.045, 0.1), 'leafC')]
    P += [ell((0, 0.51 + b, 0.365), (0.17 - 0.07 * op, 0.016 + 0.075 * op, 0.035), 'eye')]
    for x, z, r in ((0.12, -0.2, 0.08), (-0.14, -0.1, 0.07), (0.0, -0.33, 0.07)): P.append(ell((x, 0.6 + b - abs(z) * 0.25, z), (r, 0.05, r), 'wind'))
    return P

def bat(pose):
    f, b = pose.get('flap', 0), pose.get('bob', 0); n = pose.get('lean', 0); c = 0.55 + b; P = [ell((0, c, 0), (0.22, 0.23, 0.2), 'bat'), ell((0, c - 0.05, 0.1), (0.14, 0.14, 0.13), 'web')]
    for s in (-1, 1):
        P += [cap((s * 0.1, c + 0.16, 0), (s * 0.18, c + 0.42, -0.02), 0.085, 0.02, 'bat'), ell((s * 0.085, c + 0.06, 0.185), (0.05, 0.055, 0.03), 'glow'), ell((s * 0.08, c + 0.05, 0.215), (0.02, 0.03, 0.015), 'eye'), cap((s * 0.045, c - 0.07, 0.21), (s * 0.045, c - 0.14, 0.22), 0.02, 0.006, 'glint'), cap((s * 0.07, c - 0.2, 0), (s * 0.08, c - 0.3, 0.03), 0.03, 0.02, 'bat')]
        e = (s * 0.5, c + 0.1 + f * 0.26, -0.02 + n * 0.1); t = (s * 0.86, c - 0.04 + f * 0.42, -0.08 + n * 0.16)
        P += [cap((s * 0.16, c + 0.06, 0), e, 0.045, 0.035, 'bat'), cap(e, t, 0.035, 0.015, 'bat')]
        a = math.atan2(e[1] - c, abs(e[0])) * s
        for k, h in ((0.3, 0.2), (0.48, 0.19), (0.66, 0.14)): P.append(('b', V(s * k, c - h * 0.7 + (k * 0.5) * f * 0.95 + 0.06, -0.04), V(0.1, h, 0.012), (0.01, rotz(a)), 'web'))
    return P

def golem(pose):
    """이끼 석상: 가슴에 물빛 수정이 박힌 돌 인형. up은 팔을 든 정도, slam은 내리친 자세"""
    b, l, up, sl = pose.get('bob', 0), pose.get('leg', 0), pose.get('up', 0), pose.get('slam', 0); P = []; y = b - sl * 0.22; z = sl * 0.18
    for s in (-1, 1): k = l * s; P += [rbox((s * 0.27, 0.27 + max(0, k) * 0.1, k * 0.16), (0.17, 0.25, 0.19), 0.05, 'rock'), rbox((s * 0.28, 0.09 + max(0, k) * 0.1, k * 0.16 + 0.05), (0.2, 0.09, 0.25), 0.04, 'slab')]
    T = rotx(sl * 0.35)
    P += [ell((0, 0.72 + y, z * 0.5), (0.34, 0.24, 0.27), 'rock'), rbox((0, 1.14 + y, z), (0.47, 0.33, 0.33), 0.2, 'rock', T), rbox((-0.2, 1.34 + y, z + 0.1), (0.2, 0.13, 0.2), 0.06, 'slab', rotz(0.3)), rbox((0.24, 1.0 + y, z + 0.14), (0.17, 0.12, 0.2), 0.06, 'slab', rotz(-0.25)), ell((0.03, 1.14 + y, z + 0.33), (0.11, 0.15, 0.07), 'wind')]
    h = V(0, 1.6 + y, z * 1.6 + 0.1); P += [ell(h, (0.27, 0.25, 0.26), 'rock'), rbox(h + V(0, 0.09, 0.19), (0.24, 0.05, 0.1), 0.04, 'slab'), ell(h + V(0.03, 0.2, -0.03), (0.28, 0.11, 0.26), 'moss'), cap(h + V(0.08, 0.28, 0), h + V(0.14, 0.46, 0.02), 0.03, 0.02, 'leafB'), ell(h + V(0.2, 0.48, 0.02), (0.1, 0.04, 0.07), 'leafC'), ell(h + V(0.06, 0.5, 0.02), (0.08, 0.04, 0.06), 'leafC')]
    for x, yy, r in ((-0.34, 1.44, 0.16), (0.1, 1.45, 0.2), (0.36, 1.3, 0.13), (-0.1, 0.9, 0.13)): P.append(ell((x, yy + y, z + (0.05 if yy > 1 else 0.27)), (r, 0.07, r * 1.1 if yy > 1 else 0.06), 'moss'))
    for s in (-1, 1):
        sh = V(s * 0.6, 1.34 + y, z); el = sh + V(s * 0.14, -0.34 + up * 0.5 - sl * 0.08, 0.08 + sl * 0.22); ha = el + V(-s * 0.03, -0.36 + up * 0.72 - sl * 0.12, 0.08 + sl * 0.2 - l * s * 0.12)
        P += [ell(h + V(s * 0.1, 0.0, 0.235), (0.05, 0.035, 0.03), 'wind'), ell(sh, (0.23, 0.21, 0.24), 'rock'), ell(sh + V(0, 0.14, 0), (0.2, 0.09, 0.21), 'moss'), cap(sh, el, 0.14, 0.13, 'rock'), cap(el, ha, 0.14, 0.17, 'slab'), rbox(ha, (0.2, 0.21, 0.21), 0.1, 'rock'), ell(ha + V(s * 0.1, 0.1, 0.05), (0.11, 0.05, 0.13), 'moss')]
    return P

def turtle(pose):
    """물길의 주인 돌거북: 등에 무너진 수로를 이고 산다. in은 껍데기에 숨은 정도, rear는 앞발을 든 정도"""
    b, l, hid, re, sl = (pose.get(k, 0) for k in ('bob', 'leg', 'in', 'rear', 'slam')); P = []; c = 0.86 + b - hid * 0.34 - sl * 0.12; R = rotx(-re * 0.32); O = V(0, 0.5, -0.9)
    q = lambda x, y, z: R @ (V(x, y, z) - O) + O
    P += [ell(q(0, c, -0.05), (0.98, 0.64, 1.14), 'shell'), ell(q(0, c - 0.16, -0.05), (1.08, 0.22, 1.24), 'slab'), ell(q(0, c - 0.34, 0), (0.86, 0.26, 1.0), 'straw')]
    for i in range(12): a = i / 12 * math.tau; P.append(rbox(q(math.sin(a) * 1.02, c - 0.08, math.cos(a) * 1.16 - 0.05), (0.18, 0.13, 0.12), 0.05, 'rock', R @ roty(a)))
    for a, h, r in ((0.5, 0.42, 0.25), (1.7, 0.4, 0.27), (2.8, 0.42, 0.25), (3.9, 0.4, 0.27), (5.2, 0.42, 0.26)): P.append(rbox(q(math.sin(a) * 0.62, c + h, math.cos(a) * 0.74 - 0.05), (r, 0.09, r), 0.05, 'slab', R @ roty(a) @ rotx(0.55)))
    for x, z, h in ((-0.42, 0.1, 0.5), (0.45, -0.1, 0.26), (-0.3, -0.62, 0.3)): P += [cap(q(x, c + 0.4, z), q(x, c + 0.55 + h, z), 0.11, 0.1, 'slab'), rbox(q(x, c + 0.58 + h, z), (0.16, 0.05, 0.16), 0.03, 'rock', R)] # 부러진 기둥
    P += [cap(q(0.12, c + 0.5, -0.3), q(0.2, c + 1.0, -0.36), 0.08, 0.05, 'wood'), ell(q(0.2, c + 1.22, -0.36), (0.42, 0.27, 0.4), 'leafA'), ell(q(0.02, c + 1.36, -0.3), (0.26, 0.2, 0.26), 'leafC'), ell(q(0.45, c + 1.1, -0.3), (0.22, 0.17, 0.24), 'leafB')] # 등에서 자란 나무
    P += [ell(q(0.05, c + 0.58, 0.1), (0.5, 0.09, 0.5), 'moss'), ell(q(-0.35, c + 0.5, -0.5), (0.35, 0.1, 0.35), 'moss'), ell(q(0.1, c + 0.66, -0.15), (0.17, 0.1, 0.16), 'wind'), ell(q(0.55, c + 0.36, 0.35), (0.2, 0.09, 0.25), 'moss')]
    if hid < 0.5:
        h = V(0, 0.92 + b + re * 0.55 - sl * 0.4, 1.5 + sl * 0.12 - re * 0.1)
        P += [cap(q(0, 0.72 + b, 0.85), h - V(0, 0.06, 0.1), 0.3, 0.25, 'skinT'), ell(h, (0.33, 0.29, 0.36), 'skinT'), ell(h + V(0, -0.1, 0.22), (0.24, 0.15, 0.22), 'straw'), ell(h + V(0, 0.2, -0.05), (0.27, 0.1, 0.25), 'moss'), rbox(h + V(0, 0.04, 0.41), (0.09, 0.06, 0.06), 0.03, 'slab')]
        for s in (-1, 1): P += [ell(h + V(s * 0.25, 0.08, 0.17), (0.07, 0.075, 0.09), 'wind'), ell(h + V(s * 0.285, 0.08, 0.2), (0.03, 0.045, 0.04), 'eye'), cap(h + V(s * 0.17, -0.18, 0.2), h + V(s * 0.16, -0.5, 0.16), 0.07, 0.02, 'moss')]
        for s in (-1, 1):
            for zz, ph in ((0.72, 1), (-0.8, -1)):
                k = l * s * ph; u = re * 0.75 if zz > 0 else 0; P += [cap(q(s * 0.72, 0.6 + b, zz), (s * 0.92, 0.2 + max(0, k) * 0.15 + u, zz + k * 0.2 + 0.04), 0.27, 0.23, 'skinT'), ell((s * 0.94, 0.12 + max(0, k) * 0.15 + u, zz + k * 0.2 + 0.1), (0.25, 0.12, 0.28), 'slab')]
        P.append(cap(q(0, 0.5 + b, -1.1), (0, 0.3 + b, -1.45), 0.14, 0.03, 'skinT'))
    return P
def burr(pose):
    """밤송이: 가시를 세운 고슴도치. curl이면 공처럼 말린다"""
    b, l, c, sp = pose.get('bob', 0), pose.get('leg', 0), pose.get('curl', 0), pose.get('spin', 0); y0 = 0.38 + b; P = [ell((0, y0, -0.04), (0.33, 0.31, 0.36), 'burr')]; R = rotx(sp)
    for i in range(64):
        y = 1 - 2 * (i + .5) / 64; a = i * 2.39996; h = math.sqrt(1 - y * y); n = R @ V(math.cos(a) * h, y, math.sin(a) * h)
        if not c and (n[2] > 0.45 or n[1] < -0.45): continue
        q = V(0, y0, -0.04) + n * V(0.3, 0.28, 0.33); P.append(cap(q, q + n * 0.2 + (V(0, 0.02, -0.05) if not c else 0), 0.05, 0.008, 'bark' if i % 3 else 'barkL'))
    if not c:
        P += [ell((0, y0 - 0.05, 0.24), (0.22, 0.2, 0.17), 'linen'), cap((0, y0 - 0.08, 0.36), (0, y0 - 0.05, 0.5), 0.08, 0.035, 'linen'), ell((0, y0 - 0.04, 0.53), (0.04, 0.035, 0.035), 'eye')]
        for s in (-1, 1): P += [ell((s * 0.1, y0 + 0.02, 0.385), (0.035, 0.05, 0.03), 'eye'), ell((s * 0.1 - 0.01, y0 + 0.04, 0.41), (0.012, 0.014, 0.01), 'glint'), ell((s * 0.17, y0 + 0.14, 0.22), (0.07, 0.08, 0.04), 'burr'), ell((s * 0.16, 0.06, 0.2 + l * s * 0.1), (0.075, 0.06, 0.1), 'burr'), ell((s * 0.17, 0.06, -0.16 - l * s * 0.1), (0.075, 0.06, 0.1), 'burr')]
    return P

def spore(pose):
    """포자갓: 갓을 부풀렸다가 포자를 뿜는 보랏빛 버섯"""
    b, q, f = pose.get('bob', 0), pose.get('sq', 1), pose.get('puff', 0); l = pose.get('leg', 0); w = 1 + f * 0.16; P = []
    for s in (-1, 1): P.append(ell((s * 0.14, 0.07 + max(0, l * s) * 0.07, 0.03 + l * s * 0.1), (0.12, 0.08, 0.14), 'stemP'))
    P += [cap((0, 0.2 + b, 0), (0, 0.55 * q + b, 0), 0.24, 0.17, 'stemP')]; c = V(0, 0.74 * q + b, 0)
    P += [ell(c, (0.52 * w, 0.14, 0.52 * w), 'capP'), ell(c + V(0, 0.13 * q, 0), (0.43 * w, 0.27 * q * (1 + f * 0.25), 0.43 * w), 'capP'), cap(c + V(0, 0.3 * q, 0), c + V(0.07, 0.52 * q, -0.03), 0.16, 0.05, 'capP')]
    for s in (-1, 1): P += [ell((s * 0.085, 0.4 * q + b, 0.2), (0.04, 0.03 if not f else 0.012, 0.03), 'glow'), cap((s * 0.13, 0.48 * q + b, 0.19), (s * 0.04, 0.445 * q + b, 0.215), 0.018, 0.018, 'eye')]
    for i in range(7): a = i * 0.9 + 0.3; P.append(ell(c + V(math.sin(a) * 0.4 * w, 0.1 + 0.05 * (i % 2), math.cos(a) * 0.4 * w), (0.075, 0.07, 0.075), 'wind'))
    for i in range(9): a = i * math.tau / 9; P.append(cap(c + V(math.sin(a) * 0.46 * w, -0.06, math.cos(a) * 0.46 * w), c + V(math.sin(a) * 0.47 * w, -0.17 - 0.05 * (i % 2), math.cos(a) * 0.47 * w), 0.04, 0.02, 'capP'))
    return P

def wisp(pose):
    """등불 도깨비: 잎으로 엮은 등 안에 든 불꽃"""
    b, t, f = pose.get('bob', 0), pose.get('sway', 0), pose.get('flare', 0); y = 0.55 + b; k = 1 + f * 0.25; P = [ell((0, y, 0), (0.25 * k, 0.26 * k, 0.24 * k), 'wisp'), cap((0, y + 0.12, 0), (t * 0.14, y + 0.52 * k, -0.05), 0.19 * k, 0.03, 'wisp'), cap((0.12, y + 0.1, 0), (0.2 + t * 0.1, y + 0.36 * k, 0), 0.1, 0.02, 'wisp'), cap((-0.12, y + 0.1, 0), (-0.22 + t * 0.1, y + 0.32 * k, 0), 0.1, 0.02, 'wisp')]
    for s in (-1, 1): P += [ell((s * 0.09, y + 0.03, 0.225 * k), (0.036, 0.06, 0.03), 'eye'), ell((s * 0.15, y - 0.05, 0.2 * k), (0.035, 0.02, 0.02), 'maple')]
    P += [ell((0, y - 0.07, 0.235 * k), (0.04 + 0.03 * f, 0.018 + 0.04 * f, 0.02), 'eye')]
    for i in range(6): a = i * math.tau / 6 + 0.5; P.append(cap((math.sin(a) * 0.07, y - 0.36, math.cos(a) * 0.07), (math.sin(a) * 0.3, y - 0.1 - 0.03 * (i % 2), math.cos(a) * 0.3), 0.09, 0.03, 'leafC' if i % 2 else 'leafB'))
    P += [cap((0, y - 0.38, 0), (t * -0.1, y - 0.56, -0.04), 0.035, 0.015, 'leafB')]
    return P

def stump(pose):
    """그루터기 정령: 두 팔을 땅에 꽂아 뿌리를 솟게 한다"""
    b, l, up, dn = (pose.get(k, 0) for k in ('bob', 'leg', 'up', 'down')); y = b - dn * 0.14; P = []
    for s in (-1, 1): P += [cap((s * 0.17, 0.4 + y, 0), (s * 0.22, 0.1 + max(0, l * s) * 0.1, l * s * 0.14), 0.13, 0.12, 'bark'), ell((s * 0.24, 0.07 + max(0, l * s) * 0.1, l * s * 0.14 + 0.06), (0.16, 0.07, 0.19), 'bark')]
    P += [cap((0, 0.42 + y, 0), (0, 1.0 + y, 0), 0.38, 0.35, 'bark'), ell((0, 1.3 + y, 0), (0.33, 0.035, 0.33), 'barkL'), ell((0, 1.325 + y, 0), (0.19, 0.03, 0.19), 'straw'), ell((0, 1.34 + y, 0), (0.08, 0.03, 0.08), 'barkL')]
    for i in range(8): a = i * math.tau / 8 + 0.2; P.append(cap((math.sin(a) * 0.37, 0.36 + y, math.cos(a) * 0.37), (math.sin(a) * 0.35, 1.18 + 0.12 * (i % 3 == 0) + y, math.cos(a) * 0.35), 0.06, 0.05, 'bark'))
    for s in (-1, 1): P += [ell((s * 0.15, 0.93 + y, 0.37), (0.085, 0.1, 0.05), 'eye'), ell((s * 0.15, 0.92 + y, 0.405), (0.045, 0.05, 0.03), 'glow')]
    P += [ell((0, 0.68 + y, 0.39), (0.14, 0.05 + 0.04 * up, 0.04), 'eye'), ell((-0.2, 1.3 + y, -0.08), (0.2, 0.07, 0.17), 'moss'), cap((0.18, 1.3 + y, 0.05), (0.26, 1.62 + y, 0.05), 0.035, 0.025, 'leafB'), ell((0.38, 1.66 + y, 0.05), (0.13, 0.05, 0.08), 'leafC'), ell((0.17, 1.7 + y, 0.05), (0.11, 0.05, 0.07), 'leafC'), ell((-0.36, 0.72 + y, 0.16), (0.1, 0.05, 0.1), 'cap'), ell((-0.37, 0.56 + y, 0.13), (0.08, 0.04, 0.08), 'cap')]
    for s in (-1, 1):
        a = V(s * 0.36, 0.86 + y, 0.05); e = a + V(s * 0.24, -0.1 + up * 0.42 - dn * 0.12, 0.08 + dn * 0.12); h = e + V(s * 0.03, -0.26 + up * 0.62 - dn * 0.16, 0.1 + dn * 0.05)
        P += [cap(a, e, 0.09, 0.08, 'bark'), cap(e, h, 0.08, 0.07, 'bark')] + [cap(h, h + V(s * 0.06 + k * 0.08, -0.16 + up * 0.3, 0.06), 0.04, 0.015, 'barkL') for k in (-1, 0, 1)]
    return P

def treant(pose):
    """뿌리의 주인 천년고목: sink만큼 땅으로 파고들고 up만큼 가지 팔을 든다"""
    b, t, up, dn, sk = (pose.get(k, 0) for k in ('bob', 'sway', 'up', 'down', 'sink')); P = []; y = b - sk * 2.5; x = t * 0.07
    for i in range(9):
        a = i * math.tau / 9 + 0.35; r = 1.12 + 0.18 * (i % 2); w = math.sin(t * 2 + i) * 0.07
        P += [cap((math.sin(a) * 0.45, 0.62 + y, math.cos(a) * 0.4), (math.sin(a + w) * 0.9, 0.17 + y * 0.6, math.cos(a + w) * 0.85), 0.24, 0.16, 'bark'), cap((math.sin(a + w) * 0.9, 0.17 + y * 0.6, math.cos(a + w) * 0.85), (math.sin(a + w * 2) * r * 1.15, 0.03 + y * 0.6, math.cos(a + w * 2) * r), 0.16, 0.05, 'bark')]
    P += [cap((0, 0.45 + y, 0), (x, 1.5 + y, 0), 0.62, 0.5, 'bark'), cap((x, 1.5 + y, 0), (x * 1.6, 2.2 + y, -0.05), 0.52, 0.42, 'bark')]
    for i in range(10): a = i * math.tau / 10; P.append(cap((math.sin(a) * 0.62, 0.5 + y, math.cos(a) * 0.6), (math.sin(a + 0.2) * 0.47 + x, 1.9 + 0.2 * (i % 2) + y, math.cos(a + 0.2) * 0.45), 0.09, 0.07, 'bark' if i % 3 else 'barkL'))
    for s in (-1, 1): P += [ell((s * 0.24 + x, 1.66 + y, 0.47), (0.15, 0.12, 0.08), 'eye'), ell((s * 0.23 + x, 1.65 + y, 0.535), (0.08, 0.065, 0.04), 'glow'), cap((s * 0.42 + x, 1.9 + y, 0.45), (s * 0.1 + x, 1.78 + y, 0.56), 0.085, 0.06, 'barkL')]
    P += [cap((x, 1.6 + y, 0.5), (x, 1.36 + y, 0.68), 0.09, 0.11, 'barkL'), ell((x, 1.12 + y, 0.56), (0.24, 0.07 + 0.08 * up, 0.08), 'eye')]
    for k in range(7): P.append(cap(((k - 3) * 0.11 + x, 1.06 + y - abs(k - 3) * -0.03, 0.56), ((k - 3) * 0.12 + x, 0.62 + y + abs(k - 3) * 0.1, 0.63), 0.08, 0.02, 'moss'))
    for s in (-1, 1):
        a = V(s * 0.45 + x, 1.75 + y, 0); e = a + V(s * 0.62, 0.02 + up * 0.55 - dn * 0.3, 0.18 + dn * 0.2); h = e + V(s * (0.28 - dn * 0.2), -0.45 + up * 1.15 - dn * 0.35, 0.2 + dn * 0.25)
        P += [cap(a, e, 0.2, 0.16, 'bark'), cap(e, h, 0.16, 0.14, 'bark'), ell(e + V(0, 0.14, 0), (0.26, 0.14, 0.24), 'mapleB'), ell(a + V(s * 0.1, 0.2, 0), (0.25, 0.12, 0.25), 'moss')] + [cap(h, h + V(s * 0.05 + k * 0.15, -0.26 + up * 0.5, 0.1 + abs(k) * -0.04), 0.075, 0.02, 'barkL') for k in (-1, 0, 1)]
    for cx, cy, cz, r, m in [(0, 2.85, -0.1, 0.72, 'maple'), (-0.68, 2.6, 0, 0.52, 'maple'), (0.7, 2.62, -0.05, 0.54, 'mapleB'), (0.25, 3.2, -0.05, 0.5, 'mapleB'), (-0.35, 3.1, 0.05, 0.48, 'maple'), (0.1, 2.62, 0.42, 0.42, 'mapleB'), (-0.35, 2.5, -0.5, 0.5, 'maple'), (0.42, 2.55, -0.5, 0.48, 'maple')]: P.append(ell((cx + x * 2, cy + y + t * 0.02, cz), (r, r * 0.72, r * 0.9), m))
    for cx, cy, cz in [(-0.5, 2.5, 0.48), (0.55, 2.45, 0.45), (0.02, 2.95, 0.6)]: P.append(ell((cx + x * 2, cy + y, cz), (0.09, 0.11, 0.09), 'glow'))
    return P
def dog(pose):
    b, l = pose.get('bob', 0), pose.get('leg', 0); P = []; w = pose.get('wag', 0)
    for x in (-1, 1):
        for z, ph in ((0.2, 1), (-0.22, -1)): s = l * x * ph; P += [cap((x * 0.1, 0.28 + b, z), (x * 0.1, 0.07 + max(0, s) * 0.06, z + s * 0.1), 0.065, 0.05, 'shiba'), ell((x * 0.1, 0.05 + max(0, s) * 0.06, z + s * 0.1 + 0.02), (0.055, 0.045, 0.07), 'linen')]
    P += [ell((0, 0.38 + b, 0), (0.18, 0.17, 0.33), 'shiba'), ell((0, 0.33 + b, 0.12), (0.14, 0.13, 0.2), 'linen'), ell((0, 0.62 + b, 0.3), (0.21, 0.19, 0.19), 'shiba'), ell((0, 0.56 + b, 0.44), (0.1, 0.08, 0.11), 'linen'), ell((0, 0.6 + b, 0.55), (0.035, 0.028, 0.025), 'eye'), cap((-0.13, 0.49 + b, 0.27), (0.13, 0.49 + b, 0.27), 0.06, 0.06, 'red')]
    for s in (-1, 1): P += [cap((s * 0.13, 0.74 + b, 0.26), (s * 0.17, 0.9 + b, 0.24), 0.07, 0.02, 'shiba'), ell((s * 0.09, 0.66 + b, 0.46), (0.028, 0.035, 0.02), 'eye')]
    P += [cap((0, 0.48 + b, -0.3), (w * 0.12, 0.68 + b, -0.34), 0.07, 0.07, 'shiba'), ell((w * 0.14, 0.72 + b, -0.26), (0.07, 0.07, 0.07), 'linen')]
    return P
def sheep(pose):
    b, l, g = pose.get('bob', 0), pose.get('leg', 0), pose.get('graze', 0); P = []
    for x in (-1, 1):
        for z, ph in ((0.22, 1), (-0.25, -1)): s = l * x * ph; P.append(cap((x * 0.14, 0.35 + b, z), (x * 0.14, 0.06 + max(0, s) * 0.06, z + s * 0.1), 0.055, 0.05, 'face'))
    for i in range(26):
        y = 1 - 2 * (i + .5) / 26; a = i * 2.4; h = math.sqrt(1 - y * y); P.append(ell((math.cos(a) * h * 0.25, 0.56 + b + y * 0.19, math.sin(a) * h * 0.38 - 0.02), (0.13, 0.13, 0.13), 'wool'))
    hy, hz = 0.72 - g * 0.42, 0.5 + g * 0.06
    P += [ell((0, 0.56 + b, 0), (0.24, 0.2, 0.36), 'wool'), ell((0, hy + b, hz), (0.13, 0.16, 0.15), 'face'), ell((0, hy + 0.14 + b, hz - 0.05), (0.14, 0.09, 0.13), 'wool')]
    for s in (-1, 1): P += [cap((s * 0.1, hy + 0.05 + b, hz - 0.03), (s * 0.24, hy + b, hz - 0.05), 0.045, 0.03, 'face'), ell((s * 0.075, hy + 0.03 + b, hz + 0.115), (0.025, 0.03, 0.02), 'glint')]
    return P
def ram(pose):
    """등성이의 주인 바람뿔: 바위 등과 큰 소용돌이 뿔을 가진 산양"""
    b, l, f = pose.get('bob', 0), pose.get('leg', 0), pose.get('lean', 0); rear = pose.get('rear', 0); P = []
    for x in (-1, 1):
        for z, ph in ((0.55, 1), (-0.6, -1)):
            s = l * x * ph; up = rear if z > 0 else 0; P += [cap((x * 0.3, 0.85 + b + up * 0.5, z), (x * 0.3, 0.2 + max(0, s) * 0.14 + up * 0.8, z + s * 0.28 + up * 0.25), 0.17, 0.11, 'mane'), ell((x * 0.3, 0.11 + max(0, s) * 0.14 + up * 0.8, z + s * 0.28 + 0.03 + up * 0.3), (0.13, 0.11, 0.15), 'hairB')]
    R = np.random.default_rng(3)
    for i in range(46):
        y = 1 - 2 * (i + .5) / 46; a = i * 2.4; h = math.sqrt(1 - y * y); zz = math.sin(a) * h * 0.86 - 0.05; P.append(ell((math.cos(a) * h * 0.46, 1.12 + b + y * 0.4 + rear * max(0, zz) * 0.6, zz), np.array((0.2, 0.22, 0.2)) * R.uniform(0.8, 1.2), 'mane'))
    P.append(ell((0, 1.1 + b + rear * 0.15, 0), (0.45, 0.42, 0.85), 'mane'))
    for x, y, z, r in [(0, 1.55, 0.25, 0.3), (-0.2, 1.52, -0.15, 0.28), (0.2, 1.5, -0.3, 0.3), (0, 1.45, -0.65, 0.24)]: P += [rbox((x, y + b + rear * max(0, z) * 0.6, z), (r, r * 0.6, r), 0.06, 'rock', roty(x * 4 + z * 3)), ell((x, y + b + r * 0.58 + rear * max(0, z) * 0.6, z), (r * 0.7, 0.06, r * 0.65), 'moss')]
    hy, hz = 1.42 + b + f * -0.28 + rear * 0.65, 1.02 + abs(f) * 0.12 - rear * 0.1
    P += [cap((0, 1.2 + b + rear * 0.3, 0.6), (0, hy, hz - 0.1), 0.34, 0.26, 'mane'), ell((0, hy, hz), (0.25, 0.27, 0.27), 'face'), cap((0, hy - 0.06, hz + 0.1), (0, hy - 0.2, hz + 0.36), 0.18, 0.12, 'face'), cap((0, hy - 0.28, hz + 0.25), (0, hy - 0.58, hz + 0.2), 0.11, 0.02, 'wool')]
    for s in (-1, 1):
        P += [ell((s * 0.17, hy + 0.04, hz + 0.19), (0.055, 0.045, 0.05), 'wind')]
        prev = None
        for i in range(15): # 소용돌이 뿔
            a = 1.9 + i * 0.4; r = 0.40 - i * 0.014; q = (s * (0.24 + i * 0.024), hy + 0.08 + math.sin(a) * r, hz - 0.18 + math.cos(a) * r * -1)
            if prev: P.append(cap(prev, q, 0.15 - i * 0.008, 0.143 - i * 0.008, 'horn' if i % 3 else 'snout' if False else 'horn'))
            prev = q
        P.append(ell(prev, (0.07, 0.07, 0.07), 'wind'))
    return P

BORI = dict(body='teal', hem='teal', hair='hairR', bun=True, apron=True, sleeve='linen')
SMITH = dict(body='leather', hem='leather', hair='hairB', beard='hairB', scarf='red', sleeve='skin', apron=False)
SORI = dict(body='sun', hem='red', hair='hairB', tails=True, sleeve='sun')
DALRAE = dict(body='red', hem='gold', hair='hairR', scarf='sun', sleeve='linen', bun=True)
HERO = dict(streak='streak', body='leather', hem='red', cloak=True, scarf='red', hair='hair', sleeve='c:leafB', bow=True)
# 등지기, 나루지기, 편지꾼: 모자와 들고 다니는 물건
def brim(hz, m, y=1.5, r=0.44, n=5): return [ell((0, y + i * 0.055, hz - 0.02), (r - i * 0.075, 0.045, r - i * 0.075), m) for i in range(n)]
def lantern(pose, z, hz): return [cap((-0.34, 0.5, 0.12), (-0.36, 1.16, 0.3), 0.026, 0.026, 'wood'), cap((-0.36, 1.16, 0.3), (-0.36, 1.1, 0.46), 0.022, 0.022, 'wood'), ell((-0.36, 1.03, 0.46), (0.09, 0.03, 0.09), 'leather'), ell((-0.36, 0.92, 0.46), (0.085, 0.1, 0.085), 'glow'), ell((-0.36, 0.81, 0.46), (0.08, 0.03, 0.08), 'leather'), ell((0, 1.52, hz - 0.06), (0.33, 0.17, 0.32), 'leafB'), cap((0.05, 1.64, hz - 0.1), (0.24, 1.72, hz - 0.28), 0.12, 0.05, 'leafB'), ell((0, 1.43, hz - 0.03), (0.345, 0.055, 0.33), 'leafC')]
def angler(pose, z, hz): return brim(hz, 'straw', 1.47, 0.5, 6) + [cap((-0.34, 0.03, 0.16), (-0.36, 1.1, 0.12), 0.028, 0.022, 'wood'), cap((-0.36, 1.1, 0.12), (-0.33, 1.75, 0.06), 0.022, 0.014, 'wood'), ell((-0.33, 0.44, 0.17), (0.055, 0.055, 0.055), 'steel'), ell((0.33, 0.5, 0.0), (0.13, 0.12, 0.13), 'straw'), ell((0.33, 0.6, 0.0), (0.145, 0.035, 0.145), 'wood')]
def postie(pose, z, hz): return [ell((0, 1.55, hz - 0.05), (0.33, 0.15, 0.32), 'drop'), ell((0, 1.46, hz - 0.03), (0.34, 0.05, 0.33), 'leather'), ell((0, 1.45, hz + 0.25), (0.2, 0.03, 0.14), 'leather'), ell((0, 1.56, hz + 0.25), (0.06, 0.06, 0.04), 'gold'), cap((0.18, 0.96, 0.13), (-0.26, 0.56, 0.16), 0.035, 0.035, 'wood'), cap((0.18, 0.96, -0.13), (-0.26, 0.56, -0.16), 0.035, 0.035, 'wood'), ('b', V(-0.33, 0.5, 0.02), V(0.09, 0.14, 0.19), (0.04, None), 'leather'), ('b', V(-0.4, 0.57, 0.02), V(0.05, 0.07, 0.2), (0.03, None), 'wood'), ('b', V(-0.33, 0.68, 0.04), V(0.03, 0.09, 0.12), (0.01, None), 'linen')]
HARU = dict(body='leafC', hem='leather', hair='foxR', scarf='sun', sleeve='linen', extra=lantern)
MULSAE = dict(body='teal', hem='drop', hair='beard', scarf='drop', sleeve='teal', extra=angler)
DODAM = dict(body='drop', hem='leather', hair='hair', scarf='red', sleeve='drop', extra=postie)
ELDER = dict(body='robe', hem='gold', hair='beard', hat=True, staff=True, sleeve='robe')
W6 = [dict(leg=math.sin(i / 6 * math.tau), arm=math.sin(i / 6 * math.tau), bob=abs(math.cos(i / 6 * math.tau)) * 0.045, lean=0.7) for i in range(6)]
JOBS = {
    # 이름: (모형, 동작 목록, 너비, 높이, 도트 하나의 크기)
    'hero': (lambda p: human(p, HERO), [dict(), dict(bob=-0.03)] + W6 + [dict(shoot=1), dict(shoot=2.4)] + [dict(roll=a) for a in (0.6, 2.2, 3.8, 5.4)] + [dict(fish=1), dict(fish=2, bob=-0.02)], 64, 64, 0.035),
    'elder': (lambda p: human(p, ELDER), [dict(), dict(bob=-0.03)], 64, 64, 0.035),
    'bori': (lambda p: human(p, BORI), [dict(), dict(bob=-0.03)], 64, 64, 0.035),
    'smith': (lambda p: human(p, SMITH), [dict(), dict(bob=-0.03)], 64, 64, 0.035),
    'dalrae': (lambda p: human(p, DALRAE), [dict(), dict(bob=-0.03)], 64, 64, 0.035),
    'sori': (lambda p: human(p, SORI), [dict(), dict(bob=-0.03)] + W6, 64, 64, 0.035),
    'haru': (lambda p: human(p, HARU), [dict(), dict(bob=-0.03)], 64, 64, 0.035),
    'mulsae': (lambda p: human(p, MULSAE), [dict(), dict(bob=-0.03)], 64, 64, 0.035),
    'dodam': (lambda p: human(p, DODAM), [dict(), dict(bob=-0.03)], 64, 64, 0.035),
    'dog': (dog, [dict(wag=-1), dict(wag=1, bob=-0.01)] + [dict(leg=math.sin(i / 4 * math.tau + .4), bob=abs(math.cos(i / 4 * math.tau)) * 0.05, wag=(-1) ** i) for i in range(4)], 48, 48, 0.028),
    'sheep': (sheep, [dict(), dict(graze=1)] + [dict(leg=math.sin(i / 4 * math.tau + .4), bob=abs(math.cos(i / 4 * math.tau)) * 0.03) for i in range(4)], 48, 48, 0.03),
    'ram': (ram, [dict(), dict(bob=-0.03)] + [dict(leg=math.sin(i / 4 * math.tau + .4), bob=abs(math.cos(i / 4 * math.tau)) * 0.07) for i in range(4)] + [dict(lean=1.3, bob=-0.1), dict(lean=1.6, leg=1), dict(rear=1), dict(lean=.8, bob=-0.16)], 112, 96, 0.033),
    'mushroom': (mushroom, [dict(), dict(sq=0.94)] + [dict(leg=math.sin(i / 4 * math.tau), bob=abs(math.sin(i / 4 * math.tau)) * 0.1) for i in range(4)] + [dict(sq=0.72), dict(sq=1.12, lean=1.5, bob=0.06)], 48, 48, 0.033),
    'slime': (slime, [dict(), dict(sq=0.9)] + [dict(sq=q, bob=h) for q, h in ((0.78, 0), (1.14, 0.1), (1.06, 0.2), (0.9, 0.05))] + [dict(sq=0.62), dict(sq=1.2, lean=1.4, bob=0.08)], 48, 48, 0.033),
    'frog': (frog, [dict(), dict(puff=0.35, bob=-0.01)] + [dict(leg=q, bob=h) for q, h in ((0, 0), (0.7, 0.1), (1, 0.16), (0.4, 0.06))] + [dict(puff=1, bob=0.02), dict(open=1, bob=-0.03)], 48, 48, 0.033),
    'bat': (bat, [dict(flap=f, bob=h) for f, h in ((0.9, 0), (-0.7, 0.06), (1, 0), (0.1, 0.03), (-1, 0.07), (0.1, 0.03))] + [dict(flap=1.3, bob=0.1), dict(flap=-0.5, lean=2)], 64, 48, 0.033),
    'golem': (golem, [dict(), dict(bob=-0.02)] + [dict(leg=math.sin(i / 4 * math.tau + .4), bob=abs(math.cos(i / 4 * math.tau)) * 0.04) for i in range(4)] + [dict(up=1, bob=0.03), dict(slam=1)], 80, 80, 0.036),
    'turtle': (turtle, [dict(), dict(bob=-0.03)] + [dict(leg=math.sin(i / 4 * math.tau + .4), bob=abs(math.cos(i / 4 * math.tau)) * 0.05) for i in range(4)] + [dict([('in', 1)]), dict([('in', 1), ('bob', 0.06)]), dict(rear=1), dict(slam=1)], 112, 96, 0.036),
    'burr': (burr, [dict(), dict(bob=-0.02)] + [dict(leg=math.sin(i / 4 * math.tau + .4), bob=abs(math.cos(i / 4 * math.tau)) * 0.05) for i in range(4)] + [dict(curl=1, spin=0), dict(curl=1, spin=0.25, bob=0.05)], 48, 48, 0.033),
    'spore': (spore, [dict(), dict(sq=0.95)] + [dict(leg=math.sin(i / 4 * math.tau), bob=abs(math.sin(i / 4 * math.tau)) * 0.07) for i in range(4)] + [dict(puff=1, sq=1.06), dict(sq=0.76)], 48, 48, 0.033),
    'wisp': (wisp, [dict(sway=-1), dict(sway=1, bob=0.03)] + [dict(sway=q, bob=h) for q, h in ((-1, 0), (0, 0.03), (1, 0.05), (0, 0.02))] + [dict(flare=1, bob=0.06), dict(flare=0.5, sway=-1)], 48, 48, 0.03),
    'stump': (stump, [dict(), dict(bob=-0.02)] + [dict(leg=math.sin(i / 4 * math.tau + .4), bob=abs(math.cos(i / 4 * math.tau)) * 0.04) for i in range(4)] + [dict(up=1), dict(down=1)], 64, 64, 0.034),
    'treant': (treant, [dict(), dict(bob=-0.03)] + [dict(sway=q) for q in (-1, 0, 1, 0)] + [dict(sink=0.25, up=0.6), dict(sink=0.62, up=1), dict(up=1), dict(down=1)], 112, 112, 0.036),
    'boar': (boar, [dict(), dict(bob=-0.025)] + [dict(leg=math.sin(i / 4 * math.tau + 0.4), bob=abs(math.cos(i / 4 * math.tau)) * 0.05) for i in range(4)] + [dict(lean=-1.6, bob=-0.06), dict(lean=2, bob=0.04)], 72, 64, 0.033),
}
def one(a):
    n, d, f = a; fn, poses, w, h, px = JOBS[n]; return n, d, f, render(fn(poses[f]), d * math.pi / 4, w, h, px)
if __name__ == '__main__':
    import sys
    if sys.argv[1:]: JOBS = {n: JOBS[n] for n in sys.argv[1:]} # 이름을 주면 그것만 찍는다
    sheets = {n: np.zeros((8 * j[3], len(j[1]) * j[2], 4), np.uint8) for n, j in JOBS.items()}
    with Pool() as pool:
        for n, d, f, im in pool.imap_unordered(one, [(n, d, f) for n, j in JOBS.items() for d in range(8) for f in range(len(j[1]))], 4):
            h, w = im.shape[:2]; sheets[n][d * h:(d + 1) * h, f * w:(f + 1) * w] = im
    for n, s in sheets.items(): Image.fromarray(s).save(ART / f'{n}.png'); print(n, s.shape)
    if sys.argv[1:]: sys.exit()
    # 초상화는 주인공 얼굴을 크게 찍는다
    im = render(human(dict(), HERO), 0.35, 96, 150, 0.0125, 0); Image.fromarray(solid(im[8:96])).save(ART / 'portrait.png')
