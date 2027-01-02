#!/usr/bin/env python3
"""그림 시트(tools/painted)를 잘라 게임용 캐릭터 시트로 묶는다.
turn: 서 있는 다섯 방향(회색 바탕), v0~v4: 방향마다 자세 열두 개(흰 바탕).
걷기는 선 그림에서 다리를 허벅지·정강이·신발로 떼어 관절로 움직인다. 실행: python3 tools/paint_hero.py"""
import math, sys
from multiprocessing import Pool
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd
ROOT = Path(__file__).resolve().parent; SRC = ROOT / 'painted'; ART = ROOT.parent / 'art'
N, TALL, FOOT, K = 528, 322, 512, 2720 / 2576  # 칸 크기, 키, 발이 닿는 높이, 눈금 그림에서 잰 좌표의 배율

def lum(c): return c[..., 0] * .3 + c[..., 1] * .59 + c[..., 2] * .11
def peel(im, bg, hole, tol, edge=2, soft=75, solid=None):
    """바탕을 지우고 가장자리는 먹선만 남게 벗긴다"""
    d = np.abs(im - bg).max(2); flat = d < tol; lab, n = nd.label(flat); sz = np.r_[0, nd.sum(flat, lab, range(1, n + 1))]
    keep = sz > hole; keep[np.unique(np.r_[lab[0], lab[-1], lab[:, 0], lab[:, -1]])] = True; keep[0] = False
    if solid is not None: keep[np.setdiff1d(np.unique(lab[solid]), np.unique(np.r_[lab[0], lab[-1]]))] = False # 머리카락은 바탕과 색이 비슷하다
    out = keep[lab]
    near = nd.binary_dilation(out, iterations=edge) & ~out; a = np.where(out, 0., 1.); a[near] = np.clip((d[near] - 4) / soft, 0, 1)
    k = np.maximum(a, .05)[..., None]; rgb = np.where(near[..., None], np.clip((im - bg * (1 - k)) / k, 0, 255), im)
    return np.dstack([rgb, a * 255]).astype(np.float32)
def load(n): return np.asarray(Image.open(SRC / n).convert('RGB')).astype(np.float32)
def pic(a): return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), 'RGBA')
def pre(a): a = a.copy(); a[..., :3] *= a[..., 3:] / 255; return a
def warp(src, M, size):
    """M: 결과 좌표 → 원본 좌표 (2x3), 알파를 곱한 그림"""
    return np.stack([nd.affine_transform(src[..., c], [[M[1][1], M[1][0]], [M[0][1], M[0][0]]], [M[1][2], M[0][2]], (size[1], size[0]), order=1) for c in range(4)], -1)
def over(dst, s): dst *= 1 - s[..., 3:] / 255; dst += s
def shrink(a, k, wide=1.0):
    h, w = a.shape[:2]; f = lambda c: np.asarray(Image.fromarray(a[..., c].astype(np.float32), 'F').resize((round(w * k * wide), round(h * k)), Image.LANCZOS)); return np.stack([f(c) for c in range(4)], -1)

def kinds(c, a):
    """옷, 망토, 나무 (0~1)"""
    r, g, b = c[..., 0], c[..., 1], c[..., 2]; mx = c.max(-1); mn = c.min(-1); sat = (mx - mn) / np.maximum(mx, 1); hue = (g - b) / np.maximum(r - b, 1)
    cloth = (sat > .55) & (hue > .56) & (r > 95) & (a > 90); cape = (sat > .5) & (hue < .28) & (r > 70) & (a > 90); wood = (sat > .4) & (hue > .2) & (hue < .62) & (r > 55) & (r < 175) & (a > 90) & ~cloth
    return cloth, cape, wood

# ── 선 그림과 걷기 ─────────────────────────────
VIEW = [(0, 510, 277), (520, 1030, 0), (1040, 1450, 0), (1540, 2010, 0), (2060, 2576, 2277)]
# 다리를 가르는 선(자른 그림 좌표, y는 850부터)과 [엉덩이, 무릎, 발목] x
SPLIT = [[(277, 0), (277, 520)], [(783, 0), (783, 60), (758, 200), (758, 520)], None, [(1728, 0), (1727, 60), (1712, 190), (1727, 330), (1727, 520)], [(2277, 0), (2277, 520)]]
LEGS = [[(222, 218, 216), (328, 334, 336)], [(725, 703, 683), (826, 815, 808)], [(1205, 1180, 1165)], [(1680, 1660, 1638), (1778, 1776, 1772)], [(2222, 2212, 2206), (2332, 2342, 2346)]]
STAFF = [(40, 138), (548, 645), (1332, 1430), (1872, 1968), (2440, 2536)]
HEADS = [(165, 385), (665, 880), (1095, 1320), (1635, 1840), (2170, 2380)]
NECK, HEAD, WIDE, PAD = 430, 1.14, 1.06, 260 # 목 높이, 머리와 몸통을 공격 그림의 비율에 맞추는 배율, 다리가 뻗을 여백
HIP, KNEE, ANK, GATHER, CUFF = 790, 1010, 1228, 1064, 1196
class Body: pass
def bodies():
    im = load('haeon_turn.webp'); H, W = im.shape[:2]; yy, xx = np.mgrid[0:H, 0:W]
    bg = np.median(np.concatenate([im[:60], im[-60:]]), 0); head = (yy < 430) & np.isin(np.arange(W)[None] // 1, np.concatenate([np.arange(int(a * K), int(b * K)) for a, b in HEADS])); cut = peel(im, bg, 1500, 9, solid=head); out = []
    for v, (x0, x1, _) in enumerate(VIEW):
        a0, a1 = int(x0 * K), int(x1 * K); x0 = a0 - PAD; w = a1 - a0 + PAD * 2; h = H; c = np.zeros((H, w, 4), np.float32); c[:, PAD:-PAD] = cut[:, a0:a1]; yr = np.broadcast_to(np.arange(H)[:, None], (H, w)); X = (np.arange(w)[None] + x0) / K; X = np.broadcast_to(X, (H, w)); Y = (yr - 850) / K
        staff = (X >= STAFF[v][0]) & (X <= STAFF[v][1]) & (c[..., 3] > 0); cloth, _, _ = kinds(c[..., :3], c[..., 3]); cloth &= (yr > 700) & (yr < 925) & ~staff
        bot = np.where(cloth.any(0), H - 1 - np.argmax(cloth[::-1], 0), 0); xs = np.nonzero(bot)[0]; hem = np.interp(np.arange(w), xs, bot[xs]); hem = nd.maximum_filter1d(hem, 9) + 5
        low = (yr > hem[None]) & ~staff & (c[..., 3] > 0) & (yr > 885)
        skin = (X > LEGS[v][-1][0] + 62) | (X < LEGS[v][0][0] - 75) if v != 2 else X < 0; low &= ~(skin & (Y < 60)) # 늘어뜨린 손은 윗몸 몫
        b = Body(); b.up = c.copy(); b.up[low] = 0; b.legs = []; b.x0 = x0; b.h, b.w = h, w
        for i, L in enumerate(LEGS[v]):
            if v == 2:
                p = Image.new('L', (w, h)); ImageDraw.Draw(p).polygon([(x * K - x0, y * K + 850) for x, y in [(1060, 0), (1262, 0), (1250, 60), (1228, 205), (1212, 215), (1194, 335), (1206, 340), (1205, 378), (1243, 393), (1268, 410), (1287, 432), (1290, 520), (1060, 520)]], fill=255); m = low & (np.asarray(p) > 0)
            else:
                s = np.interp(Y, [q[1] for q in SPLIT[v]], [q[0] for q in SPLIT[v]]); m = low & ((X < s) if i == 0 else (X >= s))
            g = c * m[..., None]
            def part(a, z, grow):
                q = g * ((yr >= a) & (yr < z))[..., None]
                if grow: # 가려질 윗부분을 같은 무늬로 늘린다
                    t = a + 4
                    for y in range(a - grow, t): q[y] = g[t + (t - y) % 10]
                return pre(q)
            top = int(hem[int(np.clip(L[0] * K - x0, 0, w - 1))]) + 8
            b.legs.append(dict(j=[(L[0] * K - x0, HIP), (L[1] * K - x0, KNEE), (L[2] * K - x0, ANK)], thigh=part(top, GATHER, top - HIP + 20), shin=part(GATHER + 2, CUFF, 60), boot=part(CUFF, H, 0)))
        if v == 2: b.legs = [dict(b.legs[0], j=[(x + 14, y) for x, y in b.legs[0]['j']], dx=14), b.legs[0]]
        b.up = pre(b.up); b.full = pre(c); big = lambda a: grow(a, HEADS[v], x0, staff); b.up, b.full = big(b.up), big(b.full); c = b.full; tor = cloth; b.cx = np.nonzero(tor)[1].mean(); ys = np.nonzero(((c[..., 3] > 128) & ~staff).any(1))[0]; b.top, b.sole = ys[0], ys[-1]; out.append(b)
    return out

def grow(a, hd, x0, staff):
    """머리만 목을 기준으로 키운다 (지팡이는 그대로)"""
    st = a * staff[..., None]; q = a - st; cx = (hd[0] + hd[1]) / 2 * K - x0; top = q.copy(); top[NECK:] = 0; top[:, :max(0, int(cx - 150 * K))] = 0; top[:, int(cx + 150 * K):] = 0; q = q - top; top[NECK:NECK + 7] = a[NECK:NECK + 7] * (1 - staff[NECK:NECK + 7, :, None]); i = 1 / HEAD
    o = st.copy(); over(o, q); over(o, warp(top, [[i, 0, cx * (1 - i)], [0, i, (NECK + 4) * (1 - i)]], (a.shape[1], a.shape[0]))); return o
def seg(a0, a1, b0, b1, stretch=True):
    """a0→a1 선분을 b0→b1 로 옮기는 변환의 역 (결과 → 원본)"""
    a0, a1, b0, b1 = map(np.array, (a0, a1, b0, b1)); u = a1 - a0; v = b1 - b0; lu, lv = np.hypot(*u), max(np.hypot(*v), 1); u = u / lu; v = v / lv; k = lu / lv if stretch else 1.0
    U = np.array([[u[0], -u[1]], [u[1], u[0]]]); V = np.array([[v[0], v[1]], [-v[1], v[0]]]); A = U @ np.diag([k, 1.0]) @ V; o = a0 - A @ b0; return [[A[0, 0], A[0, 1], o[0]], [A[1, 0], A[1, 1], o[1]]]
def spin(p, q, a): c, s = math.cos(a), math.sin(a); A = np.array([[c, s], [-s, c]]); o = np.array(p) - A @ np.array(q); return [[c, s, o[0]], [-s, c, o[1]]]

def step(b, v, ph):
    """걷는 한 장면. ph 한 바퀴에 두 걸음"""
    yaw = v * math.pi / 4; fx, fy = math.sin(yaw), math.cos(yaw) * 0.36; flat = abs(math.cos(yaw)); size = (b.w, b.h); can = np.zeros((b.h, b.w, 4), np.float32); pose = []
    for i, L in enumerate(b.legs):
        p = (ph + i * .5) % 1; th = math.radians(25) * math.cos(p * math.tau) + math.radians(3); sw = max(0, math.sin((p - .5) * math.tau)) ** 1.0; kn = math.radians(7 + 9 * max(0, math.sin(p * math.tau)) + (52 - 18 * flat) * sw * (1.25 - p * .5))
        d = lambda t: np.array([math.sin(t) * fx, math.cos(t) + math.sin(t) * fy]); h, k, a = [np.array(q, float) for q in L['j']]; r0 = (k - h) - np.array([0, k[1] - h[1]]); r1 = (a - k) - np.array([0, a[1] - k[1]])
        K1 = h + d(th) * (KNEE - HIP) + r0; A1 = K1 + d(th - kn) * (ANK - KNEE) + r1; pose.append([L, h, K1, A1, (th - kn * .9) * abs(fx) * .8, math.sin(th) * math.cos(yaw), i])
    low = max(q[3][1] + 45 * abs(math.sin(q[4])) for q in pose); dy = ANK - low; dy = dy * .8 - 4
    order = sorted(pose, key=lambda q: q[5]) if flat > .9 else pose if fx > 0 and v == 2 else sorted(pose, key=lambda q: -q[6]) if v == 1 else pose
    for L, h, K1, A1, rot, _, i in order:
        o = np.array([0, dy]); j = L['j']; off = np.array([L.get('dx', 0), 0]); lay = np.zeros_like(can)
        over(lay, warp(L['shin'], seg(np.array(j[1]) - off, np.array(j[2]) - off, K1 + o, A1 + o), size)); over(lay, warp(L['boot'], spin(np.array(j[2]) - off, A1 + o, -rot), size)); over(lay, warp(L['thigh'], seg(np.array(j[0]) - off, np.array(j[1]) - off, h + o, K1 + o), size))
        if v == 2 and i == 0: lay[..., :3] *= .74
        over(can, lay)
    sway = math.radians(2.6) * abs(fx) + math.radians(1.1) * math.cos(ph * math.tau) * flat; over(can, warp(b.up, spin((b.cx, HIP), (b.cx, HIP + dy), -sway), size)); return can

def place(a, k, cx, sole, dx=0, dy=0, wide=1.0, crisp=0.0):
    """줄여서 칸 안에 놓는다 (알파를 푼 그림)"""
    s = shrink(a, k, wide); k2 = k * wide; o = np.zeros((N, N, 4), np.float32); x = round(N / 2 - cx * k2 + dx); y = round(FOOT - sole * k + dy); h, w = s.shape[:2]
    X0, Y0, X1, Y1 = max(0, x), max(0, y), min(N, x + w), min(N, y + h); o[Y0:Y1, X0:X1] = s[Y0 - y:Y1 - y, X0 - x:X1 - x]; o = free(o)
    if crisp: L = lum(o); d = (L - nd.gaussian_filter(L, 1.6)) * crisp; o[..., :3] += d[..., None] * (o[..., 3:] > 250)
    return np.clip(o, 0, 255)
def free(o): o = np.clip(o, 0, 255); al = o[..., 3:]; o[..., :3] = np.where(al > 1, o[..., :3] / np.maximum(al, 1) * 255, 0); return np.clip(o, 0, 255)

# ── 자세 그림 ─────────────────────────────
HIGH = [430, 434, 400, 420, 410]
ROD = [[(1185, 480, 1300, 640), (1160, 560, 1300, 640)], [(2455, 510, 2576, 680)], [], [], []]
def poses(v, want):
    im = load(f'haeon_v{v}.webp'); H, W = im.shape[:2]; cut = peel(im, np.array([254., 254, 254]), 60, 16, 4, 165); fg = cut[..., 3] > 0; lab, n = nd.label(nd.binary_dilation(fg, iterations=1)); idx = range(1, n + 1); size = nd.sum(fg, lab, idx); cen = nd.center_of_mass(fg, lab, idx); who = np.full(n + 1, -1)
    for i, (s, c) in enumerate(zip(size, cen)):
        if s > 130: who[i + 1] = min(2, int(c[0] / H * 3)) * 4 + min(3, int(c[1] / W * 4))
    cell = who[lab]; out = []
    for k in range(12):
        m = (cell == k) & fg; ys, xs = np.nonzero(m); y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1; a = cut[y0:y1, x0:x1] * m[y0:y1, x0:x1, None]
        if k == 11: a = no_rod(a, v)
        cloth, cape, _ = kinds(a[..., :3], a[..., 3])
        for q, t in ((cloth, want[0]), (cape, want[1])): # 방향마다 조금씩 다른 옷 색을 맞춘다
            if q.sum() > 50: a[q, :3] *= np.clip(t / a[q, :3].mean(0), .6, 1.5)
        a = np.clip(a, 0, 255); t = cloth | cape; body = a[..., 3] > 200; L = lum(a); m0, s0 = L[body].mean(), L[body].std(); m1, s1 = TONE # 서 있는 그림과 밝기, 짙기를 맞춘다
        L2 = np.clip((L - m0) * min(s1 / s0, 1.5) + m1, 2, 250); a[..., :3] = np.clip(a[..., :3] * (L2 / np.maximum(L, 4))[..., None], 0, 255); G = lum(a)[..., None]; a[..., :3] = np.clip(G + (a[..., :3] - G) * 1.08, 0, 255); out.append((pre(a), np.nonzero(t)[1].mean(), y1 - y0, TALL / HIGH[v]))
    return out
def no_rod(a, v):
    """낚싯대와 줄은 게임이 따로 그리므로 지운다: 몸에서 먼 가는 선"""
    solid = nd.binary_opening(a[..., 3] > 90, iterations=10); lab, n = nd.label(solid); big = lab == 1 + int(np.argmax(nd.sum(solid, lab, range(1, n + 1)))); return a * nd.binary_dilation(big, iterations=12)[..., None]

def turn(a, deg):
    """구르기: 공처럼 말린 그림을 돌린다"""
    o, cx, sole, k = a; s = Image.merge('RGBA', [Image.fromarray(np.clip(o[..., c], 0, 255).astype(np.uint8)) for c in range(4)]).rotate(-deg, Image.BICUBIC, expand=True); q = np.asarray(s).astype(np.float32); ys = np.nonzero((q[..., 3] > 90).any(1))[0]; return q, q.shape[1] / 2, ys[-1] + 1, k
def lean(a, deg):
    o, cx, sole, k = a; p = 90; o = np.pad(o, ((p, 0), (p, p), (0, 0))); size = (o.shape[1], o.shape[0]); c = (cx + p, sole + p); return warp(o, spin(c, c, math.radians(-deg)), size), cx + p, sole + p, k

def view(v):
    """한 방향의 그림 모두"""
    B = bodies()
    f = B[0].full; c = f[..., :3]; cl, cp, _ = kinds(c, f[..., 3]); f1 = f[..., 3] > 200; global TONE; TONE = (lum(c)[f1].mean(), lum(c)[f1].std()); want = (c[cl].mean(0), c[cp].mean(0))
    b = B[v]; k = TALL / (b.sole - b.top); P = poses(v, want); g = 1 if v in (1, 2, 3) else 0; put = lambda a, dx=0, dy=0: place(a[0], a[3], a[1], a[2], dx, dy, 1.0, .7); F = {}; A = {}
    F[0] = place(b.full, k, b.cx, b.sole, 0, 0, WIDE); low = free_legs(b); F[1] = place(low, k, b.cx, b.sole, 0, 0, WIDE)
    for i in range(12): F[2 + i // 2 if i % 2 == 0 else 18 + i // 2] = place(step(b, v, i / 12), k, b.cx, b.sole, 0, 0, WIDE)
    if v == 1: P2 = poses(2, want)
    ball = P2[10] if v == 1 else P[10]; rest = F[0]; F[8], F[9] = put(P[4]), put(P[5]); far = -88 if v == 2 else -22 * g
    for i in range(4): F[10 + i] = put(turn(ball, i * 90 if g else i * 180), 0, [-8, -26, -18, 0][i])
    F[14], F[15], F[16], F[17] = put(P[11]), put(lean(P[11], -4 * g)), put(P[8]), put(P[9], far)
    shot = [put(P[4], -2 * g), put(lean(P[5], -2 * g), -5 * g), put(P[6], 3 * g), put(lean(P[6], 3 * g), 5 * g), put(P[6])]; low = [put(P[7], -5 * g), put(lean(P[7], -3 * g), -9 * g), put(P[7], 2 * g), put(lean(P[7], 2 * g), 4 * g), put(P[6])]
    for i in range(5): A[i] = shot[i]; A[10 + i] = low[i]
    A[5], A[6], A[7], A[8], A[9] = put(P[8]), put(lean(P[8], -4 * g)), put(P[9], far - 8 * g), put(P[9], far), put(lean(P[9], -2 * g), far - 6 * g); A[15] = rest
    return F, A
def sheet():
    base = np.zeros((8 * N, 24 * N, 4), np.uint8); act = np.zeros((8 * N, 16 * N, 4), np.uint8)
    with Pool(4) as p: done = p.map(view, [2, 1, 3, 0, 4], 1)
    for v, (F, A) in zip([2, 1, 3, 0, 4], done):
        for S, D in ((base, F), (act, A)):
            for col, im in D.items():
                q = im.astype(np.uint8); S[v * N:v * N + N, col * N:col * N + N] = q
                if v in (1, 2, 3): r = 8 - v; S[r * N:r * N + N, col * N:col * N + N] = q[:, ::-1]
    return base, act
def free_legs(b):
    """숨쉬기: 윗몸만 아주 조금 내려앉는다"""
    can = b.full.copy(); q = warp(b.up, [[1, 0, 0], [0, 1.006, -.006 * 900 - 5]], (b.w, b.h)); over(can, q); m = (b.up[..., 3] > 0) & (q[..., 3] < 1); can[m & (np.arange(b.h)[:, None] < 500)] = 0; return can

def portrait(b):
    """화면 왼쪽 위 얼굴"""
    cx = (HEADS[0][0] + HEADS[0][1]) / 2 * K - b.x0; w = 384; k = .93; x = int(cx - w / k / 2); y = 120; a = (b.full * (np.arange(b.w) > cx - 140 * K)[None, :, None])[y:y + int(352 / k) + 1, x:x + int(w / k) + 1]; return pic(free(shrink(a, k))).crop((0, 0, 384, 352))

def dye(a):
    """R 옷, G 지팡이와 활, B 명암"""
    c = a[..., :3].astype(np.float32); al = a[..., 3]; cloth, _, wood = kinds(c, al); y = np.arange(a.shape[0])[:, None] % N; wood &= (y < FOOT - 62) & ~nd.binary_dilation(nd.binary_opening(al > 90, iterations=7), iterations=4); L = lum(c); o = np.zeros(a.shape[:2] + (3,), np.uint8)
    wood = nd.binary_closing(wood, iterations=2) & (al > 90)
    lab, n = nd.label(wood, np.ones((3, 3))); sz = np.r_[0, nd.sum(wood, lab, range(1, n + 1))]; wood = (sz > 90)[lab]
    o[..., 0] = cloth * 255; o[..., 1] = (wood & ~cloth) * 255; o[..., 2] = np.where(al > 30, np.clip(L * np.where(wood, 2.1, 1.35), 0, 255), 0); return Image.fromarray(o).resize((a.shape[1] // 2, a.shape[0] // 2), Image.BOX)

if __name__ == '__main__':
    portrait(bodies()[0]).save((Path(sys.argv[1]) if len(sys.argv) > 1 else ART) / 'portrait.png')
    base, act = sheet(); out = Path(sys.argv[1]) if len(sys.argv) > 1 else ART
    for n, a in (('hero', base), ('hero_a', act)): Image.fromarray(a, 'RGBA').save(out / f'{n}.webp', quality=93, alpha_quality=100, method=4, exact=True); dye(a).save(out / f'{n}_m.webp', quality=92, method=4)
    Image.fromarray(base[:, :10 * N], 'RGBA').resize((5 * N, 4 * N), Image.LANCZOS).save(out / 'hero_s.webp', quality=92, alpha_quality=100, method=4, exact=True)
