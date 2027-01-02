#!/usr/bin/env python3
"""그린 그림을 머리, 몸통, 팔, 다리, 무기로 나누고 3D 뼈대 동작(KayKit, CC0)으로 움직여 여덟 방향 그림을 만든다.
좌표는 그림 가로 2000 눈금. 채널: RGB, 알파, 옷(물들일 곳), 무기.  실행: python3 tools/paint_rig.py 이름[,이름] [나갈 폴더] [only]"""
import math, sys
from pathlib import Path
import numpy as np
from numba import njit
from PIL import Image, ImageDraw
from scipy import ndimage as nd
ROOT = Path(__file__).resolve().parent; sys.path.insert(0, str(ROOT))
N, FOOT, SS, OUT = 592, 573, 2, 528 # 592칸에 그리고 528칸으로 줄여 담는다
MO = dict(np.load(ROOT / 'motion' / 'motion.npz')); MO.update(np.load(ROOT / 'motion' / 'motion_ual.npz')); BONE = {b: i for i, b in enumerate(MO['bones'])}
lum = lambda c: c[..., 0] * .3 + c[..., 1] * .59 + c[..., 2] * .11

@njit(cache=True)
def raster(dst, src, P, UV, T):
    """삼각형 그물로 그림을 옮긴다 (색은 알파가 곱해진 값)"""
    H, W, C = dst.shape; h, w, _ = src.shape
    for t in range(T.shape[0]):
        a, b, c = T[t]; x0, y0 = P[a]; x1, y1 = P[b]; x2, y2 = P[c]; d = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
        if abs(d) < 1e-6: continue
        for y in range(max(0, int(np.floor(min(y0, y1, y2)))), min(H - 1, int(np.ceil(max(y0, y1, y2)))) + 1):
            for x in range(max(0, int(np.floor(min(x0, x1, x2)))), min(W - 1, int(np.ceil(max(x0, x1, x2)))) + 1):
                l1 = ((x - x0) * (y2 - y0) - (x2 - x0) * (y - y0)) / d; l2 = ((x1 - x0) * (y - y0) - (x - x0) * (y1 - y0)) / d; l0 = 1 - l1 - l2
                if l0 < -1e-3 or l1 < -1e-3 or l2 < -1e-3: continue
                u = l0 * UV[a, 0] + l1 * UV[b, 0] + l2 * UV[c, 0]; v = l0 * UV[a, 1] + l1 * UV[b, 1] + l2 * UV[c, 1]; i = int(np.floor(u)); j = int(np.floor(v))
                if i < 0 or j < 0 or i >= w - 1 or j >= h - 1: continue
                fu = u - i; fv = v - j; al = (src[j, i, 3] * (1 - fu) + src[j, i + 1, 3] * fu) * (1 - fv) + (src[j + 1, i, 3] * (1 - fu) + src[j + 1, i + 1, 3] * fu) * fv
                if al <= dst[y, x, 3]: continue
                for k in range(C): dst[y, x, k] = (src[j, i, k] * (1 - fu) + src[j, i + 1, k] * fu) * (1 - fv) + (src[j + 1, i, k] * (1 - fu) + src[j + 1, i + 1, k] * fu) * fv

class Part:
    """그림 조각과 그 안의 뼈대 선. bones: [(시작, 끝)], 원본 좌표"""
    def __init__(s, a, bones, step=7, soft=26):
        ys, xs = np.nonzero(a[..., 3] > 4); s.o = np.array([xs.min() - 2, ys.min() - 2]); q = a[max(s.o[1], 0):ys.max() + 3, max(s.o[0], 0):xs.max() + 3].astype(np.float32).copy(); s.o = np.maximum(s.o, 0); k = q[..., 3:4] / 255; q[..., :3] *= k; q[..., 4:] *= k; s.img = q
        h, w = q.shape[:2]; gx, gy = np.arange(0, w + step, step, dtype=np.float64), np.arange(0, h + step, step, dtype=np.float64); X, Y = np.meshgrid(np.minimum(gx, w - 1), np.minimum(gy, h - 1)); s.uv = np.stack([X.ravel(), Y.ravel()], 1); n = len(gx); T = []
        al = nd.maximum_filter(q[..., 3], step + 2)
        for j in range(len(gy) - 1):
            for i in range(n - 1):
                if al[min(int(gy[j]) + step // 2, h - 1), min(int(gx[i]) + step // 2, w - 1)] > 4: e = j * n + i; T += [(e, e + 1, e + n), (e + 1, e + n + 1, e + n)]
        s.tri = np.array(T, np.int64); s.bones = [(np.array(p, float), np.array(q, float)) for p, q in bones]; V = s.uv + s.o; s.v = V; W = np.ones((len(V), len(bones)))
        for i in range(len(bones) - 1): # 관절을 가르는 반평면으로 부드럽게 나눈다
            a0, b0 = s.bones[i]; b1, c1 = s.bones[i + 1]; d = (b0 - a0) / np.linalg.norm(b0 - a0) + (c1 - b1) / np.linalg.norm(c1 - b1); d /= np.linalg.norm(d); t = np.clip(((V - b0) @ d) / soft * .5 + .5, 0, 1); t = t * t * (3 - 2 * t)
            for k in range(i + 1): W[:, k] *= 1 - t
            for k in range(i + 1, len(bones)): W[:, k] *= t
        s.W = W / np.maximum(W.sum(1, keepdims=True), 1e-6)
    def draw(s, can, dst, wide, ends, flip=False):
        """dst: 옮겨 갈 뼈 [(A, B)], wide: 굵기 배율, ends: 끝 너머의 길이 배율"""
        P = np.zeros_like(s.v)
        wides = wide if isinstance(wide, tuple) else (wide,) * len(s.bones)
        for (a, b), (A, B), w, wide in zip(s.bones, dst, s.W.T, wides):
            u = b - a; L = np.linalg.norm(u); u /= L; n = np.array([-u[1], u[0]]); U = np.asarray(B, float) - A; M = np.linalg.norm(U); U = U / M if M > 1e-3 else np.array([0., 1.]); m = np.array([-U[1], U[0]]) * (-1 if flip else 1); d = s.v - a; t = d @ u; r = d @ n
            al = np.where(t < 0, t * ends, np.where(t > L, M + (t - L) * ends, t / L * M)); P += w[:, None] * (np.asarray(A, float) + al[:, None] * U + (r * wide)[:, None] * m)
        raster(can, s.img, P, s.uv, s.tri)
def blank(): return np.zeros((N * SS, N * SS, 6), np.float32)
SHADE = np.array([38, 22, 34], np.float32)
def lay(can, o, drop=(5, 9), dark=.34, form=.30):
    """층 하나를 올린다: 아래층에 그림자를 드리우고, 조각의 오른쪽 아래를 어둡게 해 부피를 준다"""
    al = o[..., 3] / 255; ys = np.nonzero(al.any(1))[0]
    if not len(ys): return
    xs = np.nonzero(al.any(0))[0]; m = 40; s = np.s_[max(0, ys[0] - m):ys[-1] + m, max(0, xs[0] - m):xs[-1] + m]; al = al[s]; o = o[s]; c = can[s]
    if dark: sh = nd.shift(nd.gaussian_filter(al, 5), (drop[1], drop[0]), order=1) * dark; c[..., :3] = c[..., :3] * (1 - sh[..., None]) + SHADE * .25 * (c[..., 3:4] / 255) * sh[..., None]
    if form: inn = np.clip(al - nd.shift(nd.gaussian_filter(al, 11), (-13, -12), order=1), 0, 1) * form; lit = np.clip(al - nd.shift(nd.gaussian_filter(al, 8), (10, 9), order=1), 0, 1) * .10; col = o[..., :3] * (1 - inn[..., None]) + SHADE * .3 * (al * inn)[..., None]; col += (255 * al[..., None] - col) * lit[..., None] * np.array([1, .9, .7]); o = np.dstack([col, o[..., 3:]])
    c *= 1 - al[..., None]; c += o
def finish(can):
    """짙은 갈색 테두리를 두르고 색을 눌러 준다"""
    al = can[..., 3] / 255; ring = np.clip(nd.gaussian_filter(nd.maximum_filter(al, footprint=np.hypot(*np.mgrid[-5:6, -5:6]) <= 4.8), .8), 0, 1); o = can.copy(); k = np.maximum(al, 1e-3)[..., None]; c = np.where(al[..., None] > .01, o[..., :3] / k, 0) / 255
    c = np.clip(c, 0, 1); L = lum(c); w = np.maximum(nd.gaussian_filter(al, 9), 1e-3); soft = nd.gaussian_filter(L * al, 9) / w; w2 = np.maximum(nd.gaussian_filter(al, 2), 1e-3); fine = nd.gaussian_filter(L * al, 2) / w2
    G = np.clip(soft + (fine - soft) * 1.75 + (L - fine) * 1.5, .01, 1); G = .55 * G + .45 * G * G * (3 - 2 * G); G = G ** 1.16 * .93; c = c * (G / np.maximum(L, .02))[..., None]; L = lum(c)[..., None]; c = L + (c - L) * 1.1 # 덩어리 명암을 키운다
    sat = c.max(-1) - c.min(-1); cool = (np.clip(1 - sat / .16, 0, 1) * np.clip((L[..., 0] - .2) * 4, 0, 1))[..., None]; c = c * (1 + cool * (np.array([.88, .90, 1.14]) - 1)); c = np.clip(c, 0, 1); ys = np.arange(len(al))[:, None, None] / SS; c *= 1 - .2 * np.clip((ys - 421) / 140, 0, 1)
    o[..., :3] = c * 255 * al[..., None] + np.array([30, 16, 20]) * np.clip(ring - al, 0, 1)[..., None]; o[..., 3] = np.maximum(al, ring) * 255
    o = np.stack([np.asarray(Image.fromarray(o[..., c]).resize((OUT, OUT), Image.LANCZOS)) for c in range(6)], -1); a = o[..., 3:4]; f = np.where(a > 1, 255 / np.maximum(a, 1), 0); o[..., :3] *= f; o[..., 4:] *= f; o[o[..., 3] < 2] = 0; return np.clip(o, 0, 255)

# ---- 그림에서 조각 떼기
def cutout(name):
    im = np.asarray(Image.open(ROOT / 'painted' / f'{name}_turn.webp').convert('RGB').resize((2000, 1125), Image.LANCZOS)).astype(np.float32); return im
def poly(p, soft=0):
    m = Image.new('L', (2000, 1125)); ImageDraw.Draw(m).polygon([tuple(q) for q in p], fill=255); return np.asarray(m) > 0
def flat(im, good, want, belt=(506, 20), hem=9999, fit=None):
    """가려진 곳을 좌우에서 가까운 그림으로 채우고 옆으로 부드럽게 편다 (허리띠와 밑단이 이어진다)"""
    if not want.any() or not good.any(): return im
    i = nd.distance_transform_edt(~good, sampling=(3.5, 1), return_distances=False, return_indices=True); o = im.copy(); o[want] = im[i[0][want], i[1][want]]; k = (good | want).astype(np.float32); w = np.maximum(nd.gaussian_filter(k, (2.2, 9)), 1e-3); q = np.stack([nd.gaussian_filter(o[..., c] * k, (2.2, 9)) / w for c in range(3)], -1); o[want] = q[want]
    k = (good & fit if fit is not None and (good & fit).sum() > 800 else good).astype(np.float32); w = np.maximum(nd.gaussian_filter(k, (16, 26)), 1e-5); wide = np.stack([nd.gaussian_filter(im[..., c] * k, (16, 26)) / w for c in range(3)], -1); y = np.arange(len(im)); t = np.clip((np.abs(y - belt[0]) - belt[1]) / 8, 0, 1) * np.clip((hem - 16 - y) / 6, 0, 1) * np.clip((y - 352) / 10, 0, 1); near_ = np.clip(nd.distance_transform_edt(want) / 7, 0, 1); t = (t[:, None] * near_ * (nd.gaussian_filter(k, (16, 26)) > 1e-4))[..., None]; o[want] = (o * (1 - t) + wide * t)[want]; return o
def folds(im, m, y0, y1, n, amt, seed=0):
    """허리에서 밑단으로 퍼지는 옷 주름을 붓으로 그은 듯 넣는다"""
    Y, X = np.mgrid[:m.shape[0], :m.shape[1]].astype(np.float32); a = np.where(m, X, 1e9).min(1); b = np.where(m, X, -1e9).max(1); ok = b > a; a = np.where(ok, a, 0); b = np.where(ok, b, 1); a, b = nd.gaussian_filter1d(a, 5), nd.gaussian_filter1d(b, 5); u = (X - a[:, None]) / np.maximum(b - a, 1)[:, None]; r = np.random.default_rng(seed); t = np.clip((Y - y0) / (y1 - y0), 0, 1); d = np.zeros_like(u); l = np.zeros_like(u)
    for k in range(n):
        c = (k + .5 + r.uniform(-.22, .22)) / n; w = r.uniform(.016, .034) * (.35 + t); st = r.uniform(0, .45); e = np.clip((t - st) / .25, 0, 1) * r.uniform(.65, 1); x = u - c - (t - .5) * r.uniform(-.03, .03); d = np.maximum(d, np.clip(1.5 - np.abs(x) / w, 0, 1) * e); l = np.maximum(l, np.clip(1.4 - np.abs(x + w * 2.1) / w, 0, 1) * e)
    q = (m & (Y > y0)).astype(np.float32); d = nd.gaussian_filter(d, 1.2) * q * amt; l = nd.gaussian_filter(l, 1.6) * q * amt * .32; o = im * (1 - d[..., None] * np.array([.75, .95, .9])); return o + (255 - o) * l[..., None] * np.array([1, .85, .55])
def rope(im, m, y, h, sag, rows=2):
    """꼬아 만든 굵은 밧줄 허리띠"""
    Y, X = np.mgrid[:m.shape[0], :m.shape[1]].astype(np.float32); xs = np.nonzero(m[int(y)])[0]; c, hw = (xs[0] + xs[-1]) / 2, (xs[-1] - xs[0]) / 2; o = im.copy(); base = y + sag * (1 - ((X - c) / max(hw, 1)) ** 2)
    for i in range(rows):
        v = (Y - base - (i - (rows - 1) / 2) * h * 1.02) / (h / 2); on = (np.abs(v) < 1) & m; ph = ((X + v * h * .42) / (h * .82)) % 1; lit = np.clip(np.sin(ph * np.pi), 0, 1) ** .6 * (1 - .38 * v * v) * (1 - .22 * np.clip(v, 0, 1)); q = np.array([72, 50, 40]) + (np.array([236, 220, 186]) - np.array([72, 50, 40])) * lit[..., None]; o[on] = q[on]; ln = (np.abs(np.abs(v) - 1) < .16) & m; o[ln] = (58, 38, 32)
    return o
def near(im, good, want):
    i = nd.distance_transform_edt(~good, return_distances=False, return_indices=True); o = im.copy(); o[want] = im[i[0][want], i[1][want]]; return o
def matte(im, m, every, halo_=False):
    """조각에 묻어 온 밝고 평평한 배경을 걷어내고 가장자리를 매끈하게 다듬는다"""
    lo = np.median(im[:60], (0, 1)); b = (np.abs(im - lo).max(-1) < 15) & m; b = nd.binary_opening(b, np.ones((2, 2))); lab, n = nd.label(b)
    if n:
        out = nd.binary_dilation(~m, iterations=2); hit = np.zeros(n + 1, bool); hit[np.unique(lab[out & b])] = True; size = np.r_[0, nd.sum(b, lab, range(1, n + 1))]; hit |= every & (size > 14); hit[0] = False; g = hit[lab]; halo = nd.binary_dilation(g, iterations=4) & (np.abs(im - lo).max(-1) < 95) & (im.min(-1) > 105) if halo_ else g; m = m & ~nd.binary_dilation(g | halo, iterations=1)
    if halo_: # 외곽선을 만날 때까지 바깥의 흐린 테를 벗긴다
        pale = (np.abs(im - lo).max(-1) < 105) & (im.min(-1) > 95) & (im.max(-1) - im.min(-1) < 48)
        for _ in range(6): m = m & ~(pale & nd.binary_dilation(~m))
    return (nd.gaussian_filter(m.astype(np.float32), 1.0) > .5) & nd.binary_dilation(m)
def piece(im, m, cloth=None, wpn=False, edge=3, hard=False, inner=None):
    if not wpn: m = largest(matte(im, m, hard if inner is None else inner, hard))
    if edge: core = nd.binary_erosion(m, iterations=edge); rim = nd.binary_dilation(m, iterations=2) & ~core; lo = np.median(im[:60], (0, 1)); pale = rim & (np.abs(im - lo).max(-1) < (100 if hard else 46)); im = near(im, core & ~pale, pale) if core.any() else im
    al = np.clip(nd.gaussian_filter(m.astype(np.float32), .7) * 1.0, 0, 1) * 255; al[~nd.binary_dilation(m)] = 0; o = np.dstack([im, al, np.zeros(m.shape), np.zeros(m.shape)]).astype(np.float32); o[..., 4] = (cloth & m) * 255 if cloth is not None else 0; o[..., 5] = m * 255 if wpn else 0; return o
def steel(src, a, b, w, tip):
    """a에서 b까지 너비 w의 칼날. 윗면은 밝고 아랫면은 어둡다"""
    a, b = np.array(a, float), np.array(b, float); u = (b - a) / np.linalg.norm(b - a); n = np.array([-u[1], u[0]]); e = b - u * tip; out = poly([a + n * (w + 2), e + n * (w + 2), b + u * 3, e - n * (w + 2), a - n * (w + 2)]); src = src.copy(); src[out] = (44, 42, 56); src[poly([a - n * (w - 1), e - n * (w - 1), b - u * 2, a])] = (222, 229, 238); src[poly([a + n * (w - 1), e + n * (w - 1), b - u * 2, a])] = (146, 156, 176); src[poly([a - n * 1.6, e - n * 1, e + n * 1, a + n * 1.6])] = (246, 249, 252); return src, out
def largest(m): lab, n = nd.label(m); return lab == 1 + np.argmax(nd.sum(m, lab, range(1, n + 1)))

# ---- 뼈대
def frames(clip, n, loop, span=(0, 1)):
    a = MO[clip]; L = len(a); return [a[min(int(round((span[0] + (span[1] - span[0]) * i / (n if loop else max(n - 1, 1))) * (L - 1))), L - 1)] for i in range(n)]
def unit(v): return v / max(np.linalg.norm(v), 1e-6)
def solve(f, R, hug=1):
    """KayKit 관절 방향에 우리 체형의 길이를 입힌다. 눈금은 결과 그림 화소, 위가 +y"""
    p = lambda b: f[BONE[b], 0]; ax = lambda b, i: f[BONE[b], 1 + i]; J = {}; hip0 = .39; hs = R['leg'] / .39
    J['hips'] = np.array([p('hips')[0], p('hips')[1] - hip0, p('hips')[2]]) * hs * .8 + (0, R['leg'], 0); up = unit(p('head') - p('hips')); J['neck'] = J['hips'] + up * R['torso']; J['up'] = up
    cx = ax('chest', 0); J['yaw'] = math.atan2(-cx[2], cx[0]); hx = ax('head', 0); J['hyaw'] = math.atan2(-hx[2], hx[0]); J['hup'] = ax('head', 1); px = ax('hips', 0); J['pyaw'] = math.atan2(-px[2], px[0])
    for s, sg in (('r', -1), ('l', 1)):
        sh = J['neck'] - up * R['drop'] + cx * sg * R['shoulder']; ua = unit(p(f'lowerarm.{s}') - p(f'upperarm.{s}')); fa = unit(p(f'wrist.{s}') - p(f'lowerarm.{s}')); low = hug * np.clip(-ua[1] * 1.6, 0, 1) # 내린 팔은 몸에 붙인다
        ua = unit(ua - cx * (ua @ cx) * .8 * low); fa = unit(fa - cx * (fa @ cx) * .78 * low); el = sh + ua * R['arm'][0]; wr = el + fa * R['arm'][1]; J['arm' + s] = [sh, el, wr]; J['slot' + s] = ax(f'handslot.{s}', 1).copy(); J['hand' + s] = unit(p(f'handslot.{s}') - p(f'wrist.{s}'))
        h = J['hips'] + px * sg * R['hipw']; k = h + unit(p(f'lowerleg.{s}') - p(f'upperleg.{s}')) * R['legs'][0]; a = k + unit(p(f'foot.{s}') - p(f'lowerleg.{s}')) * R['legs'][1]; J['leg' + s] = [h, k, a]; t = unit(p(f'toes.{s}') - p(f'foot.{s}')); J['toe' + s] = t
    return J
def ground(J, R, air=0):
    low = min(J['leg' + s][2][1] - R['sole'] - max(0, -J['toe' + s][1] - .62) * 26 for s in 'rl'); d = np.array([0, -low + air, 0]); J['hips'] = J['hips'] + d; J['neck'] = J['neck'] + d
    for k in ('armr', 'arml', 'legr', 'legl'): J[k] = [q + d for q in J[k]]
TILT = .30 # 내려다보는 만큼 앞뒤 거리가 위아래로 보인다
class Cam:
    def __init__(s, yaw): s.c, s.s = math.cos(yaw), math.sin(yaw)
    def z(s, p): return -p[0] * s.s + p[2] * s.c
    def leg(s, q): # 뒤로 접혀 짧아 보이는 다리도 발이 보이게 길이를 남긴다
        o = [s(p) for p in q]
        for i, least in ((1, .5), (2, .42), (3, .8)):
            u = o[i] - o[i - 1]; L = np.linalg.norm(q[i] - q[i - 1]) * SS * least; l = np.linalg.norm(u)
            if l < L: u = (u + np.array([0, .6 * (L - l)])); u = u / max(np.linalg.norm(u), 1e-3) * L; e = o[i - 1] + u - o[i]; o[i:] = [p + e for p in o[i:]]
        return [(o[0], o[1]), (o[1], o[2]), (o[2], o[3])]
    def d(s, p): return np.array([(p[0] * s.c + p[2] * s.s), -p[1] + s.z(p) * TILT]) * SS
    def __call__(s, p): return s.d(p) + np.array([N / 2, FOOT - 8]) * SS
def pick(yaw):
    i = int(round(yaw / (math.pi / 4))) % 8; return (i, False) if i <= 4 else (8 - i, True)

def rotz(v, a): return np.array([v[0] * math.cos(a) - v[1] * math.sin(a), v[0] * math.sin(a) + v[1] * math.cos(a)])
def blinked(H, v):
    import copy
    D = H.setdefault('shut', {})
    if v not in D: D[v] = copy.copy(H['heads'][v]); D[v].img = shut(D[v].img, H['eyes'][v], D[v].o)
    return D[v]
def cuff(L, a, b):
    """망토 밑에서 잘려 네모난 소매 윗단을 둥근 어깨로 다듬고 먹선을 넣는다"""
    full = L; ys = np.nonzero((L[..., 3] > 4).any(1))[0]; xs = np.nonzero((L[..., 3] > 4).any(0))[0]; d = b - a; l = np.linalg.norm(d)
    if l < 8 or not len(ys): return full
    y0, x0 = ys[0], xs[0]; L = full[y0:ys[-1] + 1, x0:xs[-1] + 1]; a = a - (x0, y0); b = b - (x0, y0); ys, xs = np.nonzero(L[..., 3] > 100)
    u = d / l; P = np.stack([xs, ys], 1) - a; t = P @ u; w = P @ np.array([-u[1], u[0]]); t0 = np.percentile(t, .4); m = (t > t0 + 4) & (t < t0 + 34); m = m if m.sum() > 30 else t < t0 + 50; lo, hi = np.percentile(w[m], [1, 99]); r = max((hi - lo) / 2, 6); c = a + u * (t0 + r) + np.array([-u[1], u[0]]) * (lo + hi) / 2
    Y, X = np.mgrid[:L.shape[0], :L.shape[1]]; q = np.stack([X, Y], -1) - c; far = np.hypot(q[..., 0], q[..., 1]); up = q @ u < 0; k = np.where(up, np.clip(r - far + .5, 0, 1), 1)[..., None]; L = L * k; ink = np.where(up, np.clip(far - r + 5.5, 0, 1), 0)[..., None] * L[..., 3:4] / 255; L[..., :3] = L[..., :3] * (1 - ink) + np.array([40, 24, 26]) * ink; full[y0:y0 + L.shape[0], x0:x0 + L.shape[1]] = L; return full
# 눈 자리: 이름 → 보는 쪽마다 (x, y, 반너비, 반높이)
EYES = {'haeon': [[(184, 252, 12, 9), (240, 252, 12, 9)], [(611, 252, 13, 9), (656, 252, 8, 9)], [(979, 252, 8, 9)]], 'raon': [[(235.7, 243, 12, 7), (277, 243, 12, 7)], [(662, 243, 12, 7), (697, 243, 8, 7)], [(1038, 242, 8, 7)]], 'mir': [[(234, 265, 12, 9), (278, 265, 12, 9)], [(658, 265, 12, 9), (695, 265, 9, 9)], [(1036.6, 262, 8, 8)]], 'bawi': [[(239, 270, 8, 4), (275.6, 270, 8, 4)], [(666, 269.6, 8, 4), (697, 270, 5, 4)], [(1039, 269.6, 6, 4)]], 'danbi': [[(235, 266, 13, 9), (280, 266, 13, 9)], [(657.5, 265, 12, 9), (696, 265, 8, 9)], [(1038, 263, 7, 8)]]}
EYES['hanui'] = EYES['geuru'] = EYES['yeoul'] = [[(235, 265, 12, 8), (278, 265, 12, 8)], [(659, 265, 12, 8), (695, 265, 9, 8)], [(1037, 262, 8, 8)]]
def shut(q, eyes, o=(0, 0), ink=(52, 30, 30)):
    """눈 자리를 둘레 살빛으로 덮고 감은 눈의 속눈썹을 그린다. q는 알파를 곱한 그림"""
    q = q.copy(); Y, X = np.mgrid[:q.shape[0], :q.shape[1]].astype(float)
    for x, y, w, h in eyes:
        x, y = x - o[0], y - o[1]; d = np.hypot((X - x) / (w + 2.5), (Y - y) / (h + 2.5)); s = q[int(y + h + 4):int(y + h + 8), int(x - w * .5):int(x + w * .5) + 1, :3].reshape(-1, 3); skin = s[np.argsort(s.sum(1))[len(s) // 2:]].mean(0); k = np.clip((1.06 - d) * 9, 0, 1)[..., None]; q[..., :3] = q[..., :3] * (1 - k) + skin * k
        u = (X - x) / w; c = y + h * .38 + (1 - u * u) * h * .34; th = 1.15 + .9 * np.clip(1 - u * u, 0, 1); k = (np.clip(th - np.abs(Y - c) + .5, 0, 1) * (np.abs(u) < 1))[..., None]; q[..., :3] = q[..., :3] * (1 - k) + np.array(ink, float) * k
    return q
def compose(H, J, v, o):
    """한 장면을 한 방향에서 그린다. o: pole(무기를 세워 든다), weapon, sway"""
    R = H['R']; psi = v * math.pi / 4; cam = Cam(psi); can = blank(); items = []; w = H['wide'] * SS; kh = H['head'] * SS
    tv, tf = pick(psi + J['yaw']); pv, pf = pick(psi + J['pyaw']); mid = (J['neck'] * .55 + J['hips'] * .45); cz = cam.z(mid); add = lambda key, fn, **k: items.append((key, len(items), fn, k))
    nk, hp = cam(J['neck']), cam(J['hips']); thigh = (J['legr'][1] - J['legr'][0] + J['legl'][1] - J['legl'][0]) / 2; sk = unit(np.array([thigh[0] * .55, -abs(thigh[1]) - 12, thigh[2] * .55]) + o.get('sway', 0)); hem = hp + cam.d(sk) * R['skirt'] * 1.0
    def sheet(part, dst, wd, ends, flip): L = blank(); part.draw(L, dst, wd, ends, flip); return L
    T = H['torso'][tv]; tors = lambda p: sheet(p, [(nk, hp), (hp, hem)], w, w * .8, tf)
    if 'cape' in H and o.get('cape', True) and H['cape'][tv] is not None:
        back = unit(np.array([-math.sin(J['yaw']), 0, -math.cos(J['yaw'])])); fl = o.get('flow', .15); e1 = J['neck'] - (0, R['cape'] * .5, 0) + back * (6 + fl * R['cape'] * .35); e2 = e1 - (0, R['cape'] * .5 * (1 - fl * .4), 0) + back * fl * R['cape'] * .6; add(0 if tv <= 2 else 5.5, lambda: sheet(H['cape'][tv], [(nk, cam(e1)), (cam(e1), cam(e2))], w, w * .8, tf))
    legs = []
    for s in 'rl':
        h, k, a = J['leg' + s]; f = np.array([math.sin(J['pyaw']), 0, math.cos(J['pyaw'])]); t = J['toe' + s]; d = math.atan2(t @ f, -t[1]) - math.pi / 4; dn = f * math.sin(d) - np.array([0, math.cos(d), 0]); L = H['legs'][pv]; part = L['rl'.index(s) if not pf else 1 - 'rl'.index(s)]
        legs.append((cam.z((k + a) / 2), s, lambda p=part, q=(h, k, a, a + dn * R['sole']): sheet(p, cam.leg(q), tuple(w * H.get('legw', 1) * g for g in (1.04, 1.1, 1.24)), w * .9, pf)))
    for i, (z, s, fn) in enumerate(sorted(legs, key=lambda q: q[0])): add(1 + i * .1, fn, dim=.80 if i == 0 and v in (1, 2, 3) else 1)
    hz = cam.z(J['neck']); chin = J['neck'][1] + 6
    for s, sg in (('r', -1), ('l', 1)):
        sh, el, wr = J['arm' + s]; W = H['weapon'].get(s) if o.get('weapon', True) else None; hd = J['hand' + s]; slot = J['slot' + s]
        if o.get('pole') and W and W.get('pole'): # 지팡이와 창은 땅을 짚듯 세워 든다
            f = np.array([math.sin(J['yaw']), 0, math.cos(J['yaw'])]); sd = np.array([math.cos(J['yaw']), 0, -math.sin(J['yaw'])]) * sg; a, b = [(.34, .7), (.62, .1), (.06, .9), (.4, .7), (.38, .5)][v]; el = sh + unit(sd * (.25 + a * .4) - np.array([0, .9, 0]) + f * (b - .5) * .25) * R['arm'][0]; wr = el + unit(sd * a + f * b + np.array([0, .12, 0])) * R['arm'][1]; hd = unit(wr - el); slot = unit(np.array([0, 1, 0]) + f * o.get('tip', .05) + sd * .05)
        if o.get('low') and W and not W.get('pole') and not W.get('hang') and not W.get('shield'): slot = unit(slot * (1 - o['low']) - np.array([0, o['low'] * 1.1, 0]) + np.array([math.cos(J['yaw']), 0, -math.sin(J['yaw'])]) * sg * .18)
        hz = cam.z((el + wr) / 2) - cz; raised = el[1] > sh[1] - R['arm'][0] * .12 or wr[1] > sh[1] + 8; front = hz > (-3 if v in (0, 1) else 4); key = (6.5 if raised else 4) if front else 2; key = 8 if o.get('top') == s or front and wr[1] > chin and cam.z(wr) > cam.z(J['neck']) + 4 else key
        palm = wr + hd * R['palm']; fist = W is not None and 'fist' in H and not W.get('open') or o.get('rod') is not None; bare = W is None and (o.get('bare') or o.get('rod') is not None) # 팔 그림에 손이 없는 사람은 빈손일 때 주먹을 따로 그린다
        def arm(sh=sh, el=el, wr=wr, palm=palm, s=s, fist=fist): return sheet(H['arm'][s][1 if fist else 0], [(cam(sh), cam(el)), (cam(el), cam(wr)), (cam(wr), cam(palm))], tuple(w * H.get('armw', 1) * g for g in (1.06, 1.1, 1.2)), w * .9, (s != H.get('native', 'l')) != (v >= 3))
        add(key, arm if o.get('rod') is None or len(T) < 2 or not T[1] else lambda arm=arm, sh=sh, el=el: cuff(arm(), cam(sh), cam(el)))
        if s == 'r' and o.get('rod') is not None: rk = key; A_, B_ = o['rod']; add((min(rk, 2.5) if tv >= 3 else max(rk, 4)) + .005, lambda A_=A_, B_=B_: sheet(ROD, [(cam(A_), cam(B_))], .5 * SS, .5 * SS, tv >= 3 or tf))
        if bare: add(key + .02, lambda palm=palm, wr=wr: sheet(H['fist'], [(cam(wr), cam(wr) + unit(cam.d(palm - wr) + 1e-3) * H['fist_len'] * w * 1.02)], w * 1.08, w * 1.08, cam.d(palm - wr)[0] < 0), drop=False)
        if W and W.get('hang'): # 바구니는 손에 늘 늘어져 있다
            add(key - .01 if not front else max(key, 4) + .01, lambda W=W, palm=palm: sheet(W['part'], [(cam(palm), cam(palm + unit(np.array([0, -1., 0]) + o.get('sway', 0) * .6) * W['len']))], W['k'] * SS, W['k'] * SS, False))
        elif W and W.get('shield'):
            face = tv == 0 or tf; c0 = (wr * .75 + el * .25); up3 = unit(np.array([0, 1., 0]) * .9 - unit(wr - el) * .25); hh = W['len'] / 2; add(key + .02 if face and key >= 4 else 4.02 if face else min(key, 2) - .5, lambda W=W, c0=c0, up3=up3, hh=hh, face=face: sheet(W['part'][0 if face else 1], [(cam(c0 - up3 * hh), cam(c0 + up3 * hh))], W['k'] * SS * (1.35 if tf and tv in (1, 2, 3) else 1), W['k'] * SS, tf))
        elif W:
            Lw = W['len']; gr = np.clip((palm[1] - o.get('tipy', 0)) / Lw, .2, .8) if o.get('pole') and W.get('pole') else W['grip']; A, B = palm - slot * Lw * gr, palm + slot * Lw * (1 - gr); mz = cam.z((A + B) / 2) - cz; kw = key if front else 2; kw = 2.2 if front and mz < -14 and not o.get('pole') else kw; kw = 8 if kw >= 4 and B[1] > chin and cam.z(B) > cam.z(J['neck']) else kw
            add(kw + .01, lambda W=W, A=A, B=B: sheet(W['part'], [(cam(A), cam(B))], W['k'] * SS, W['k'] * SS, W.get('flip', lambda v: False)(v)))
            if fist: add(max(key, kw) + .02 if kw >= 4 or not front else key + .02, lambda palm=palm, wr=wr, s=s: sheet(H['fist'], [(cam(wr), cam(wr) + unit(cam.d(palm - wr) + 1e-3) * H['fist_len'] * w * 1.02)], w * 1.08, w * 1.08, cam.d(palm - wr)[0] < 0), drop=False)
    add(3, lambda: tors(T[0]))
    if 'tail' in H:
        f = np.array([math.sin(J['pyaw']), 0, math.cos(J['pyaw'])]); sd = np.array([f[2], 0, -f[0]]); q0 = J['hips'] - f * 8 - (0, 2, 0); wg = o.get('wag', 0); q1 = q0 - f * 38 + sd * (26 + wg * 12) - (0, 20, 0); q2 = q1 - f * 34 + sd * (30 + wg * 26) - (0, 22 - abs(wg) * 8, 0); add(3.5 if tv >= 3 else .5, lambda: sheet(H['tail'], [(cam(q0), cam(q1)), (cam(q1), cam(q2))], w * 1.25, w, cam.d(q2 - q0)[0] > 0))
    if len(T) > 1 and T[1]: add(5, lambda: tors(T[1]))
    def head():
        hv, hf = pick(psi + J['yaw'] * .35 + J['hyaw'] * .65); u = J['hup']; d = cam.d(u * np.array([1, 1, 1])) / SS; d = unit(np.array([d[0] * .75, min(d[1], -.55)])); p = H['heads'][hv]; p = blinked(H, hv) if o.get('blink') and hv < 3 else p; l = np.linalg.norm(p.bones[0][1] - p.bones[0][0]) * kh; A = nk + np.array([0, R.get('headdy', 0) * SS]); return sheet(p, [(A, A + d * l)], kh, kh, hf)
    add(7, head)
    for key, _, fn, k in sorted(items, key=lambda q: (q[0], q[1])):
        L = fn()
        if k.get('dim', 1) != 1: L[..., :3] *= k['dim']
        lay(can, L, dark=.42 if k.get('drop', True) else 0)
    return finish(can)

# ---- 해온
def skinny(c): return (c[..., 0] > 190) & (c[..., 0] > c[..., 2] + 38) & (c[..., 1] > c[..., 2]) & (c[..., 1] > 120) & (c[..., 1] < 215)
def haeon():
    im = cutout('haeon'); bg = np.median(im[:60], (0, 1)); r, g, b = im[..., 0], im[..., 1], im[..., 2]; mx, mn = im.max(-1), im.min(-1); Y, X = np.mgrid[:1125, :2000]; diff = np.abs(im - bg).max(2)
    red = (r > g * 1.75) & (r > b * 1.5) & (r > 70); H = dict(wide=.50, head=.545, R=dict(leg=150, torso=106, skirt=26, drop=17, shoulder=35, hipw=23, legs=(65, 54), sole=32, arm=(55, 43), palm=14, headdy=2), legw=1.0, armw=.98)
    tunic = [[(148, 430), (146, 470), (155, 500), (145, 530), (113, 640), (130, 650), (150, 656), (215, 665), (302, 652), (300, 610), (288, 555), (278, 520), (275, 480), (278, 430)], [(545, 430), (548, 470), (557, 500), (553, 520), (506, 640), (527, 651), (548, 656), (610, 665), (698, 648), (692, 600), (680, 520), (677, 480), (682, 430)], [(893, 430), (893, 475), (905, 500), (900, 520), (853, 644), (880, 656), (930, 662), (1018, 658), (1014, 600), (1012, 520), (1005, 470), (1011, 430)], [(1285, 455), (1288, 490), (1295, 500), (1290, 520), (1242, 642), (1290, 661), (1350, 667), (1420, 655), (1428, 652), (1440, 643), (1425, 590), (1408, 520), (1400, 500), (1397, 455)], [(1700, 455), (1708, 490), (1708, 512), (1666, 641), (1710, 660), (1768, 667), (1830, 656), (1874, 642), (1836, 540), (1828, 500), (1835, 455)]]
    boxes = [(85, 340), (485, 712), (838, 1016), (1222, 1460), (1630, 1905)]; armhole = [None, None, [(905, 436), (970, 428), (980, 450), (1022, 450), (1030, 500), (1015, 522), (975, 528), (945, 526), (922, 492)], None, None]
    cx = [213, 622, 940, 1338, 1768]; neck = [(213, 322), (612, 322), (925, 322), (1335, 322), (1768, 322)]; cloth = (r > 120) & (r > b * 1.9) & (g > b * 1.35); H['torso'] = []; H['heads'] = []
    for v in range(5):
        x0, x1 = boxes[v]; cape = largest(nd.binary_closing(red & (X > x0) & (X < x1) & (Y > 312) & (Y < 480), iterations=7)); lab, n = nd.label(~cape & (X > x0) & (X < x1) & (Y > 330) & (Y < 480)); cape = nd.binary_dilation(nd.binary_opening(cape, iterations=2), iterations=3) & (diff > 14)
        if v < 2: cape |= poly([(175, 322), (213, 355), (252, 322), (245, 315), (180, 315)] if v == 0 else [(566, 318), (630, 350), (637, 325), (620, 322)]) & (Y > 320)
        if v < 2: cape |= poly([(190, 340), (236, 340), (226, 420), (213, 432), (200, 420)] if v == 0 else [(604, 340), (650, 340), (652, 415), (638, 432), (622, 415)]) & ~cloth
        else: cape |= poly([[(893, 316), (898, 308), (945, 312), (985, 335), (975, 350)], [(1300, 330), (1302, 314), (1372, 316), (1375, 328), (1340, 335)], [(1730, 332), (1732, 314), (1800, 314), (1800, 330), (1768, 336)]][v - 2])
        tu = poly(tunic[v]); src = im; full = tu | cape
        if armhole[v]:
            hole = poly(armhole[v]) & tu & ~cape; good = tu & ~nd.binary_dilation(poly(armhole[v]), iterations=5) & cloth & (Y > 440); src = near(im, good, hole); belt = im[493:511, 905:929]; w = belt.shape[1]
            for x in range(926, 1008): m = hole[493:511, x]; src[493:511, x][m] = belt[:, (x - 905) % w][m]
        tu2 = tu | poly([[(165, 345), (262, 345), (262, 440), (165, 440)], [(570, 345), (668, 345), (668, 440), (570, 440)]][v] if v < 2 else [(0, 0), (1, 0), (1, 1)]) | nd.binary_dilation(nd.binary_erosion(cape & (Y > 360), iterations=10), iterations=1) & (Y < 480); base = near(src, tu & ~cape & (diff > 10) & cloth, tu2 & (cape | ~tu)); c = cx[v]; bones = [((neck[v][0], 322), (c, 585)), ((c, 585), (c, 660))]
        ochre = (base[..., 0] > 120) & (base[..., 0] > base[..., 2] * 1.7) & (base[..., 1] > base[..., 2] * 1.25); base = np.where(ochre[..., None], base * np.array([.90, .80, .95]), base); base = folds(base, tu2 & ochre, 520, 655, 7, .5, seed=v); base = rope(base, tu2, 501, 11, 4)
        H['torso'].append((Part(piece(base, tu2, cloth), bones, soft=50), Part(piece(im, cape), bones, soft=50)))
        hx = [(105, 320), (500, 705), (835, 1036), (1240, 1442), (1665, 1865)][v]; box = (X > hx[0]) & (X < hx[1]) & (Y < 345); hair = np.hypot((X - (hx[0] + hx[1]) / 2) / 82, (Y - 232) / 84) < 1
        m = box & ((diff > 20) | hair) & (Y < 313) | box & skinny(im) & (Y < 340) & (abs(X - neck[v][0]) < 42); m = largest(nd.binary_fill_holes(m & ~red)); m &= ~(red & (Y > 300)); H['heads'].append(Part(piece(im, m), [((neck[v][0], 320), (neck[v][0], 150))]))
    LP = [[[(128, 655), (210, 655), (207, 745), (206, 785), (200, 870), (200, 965), (160, 987), (105, 985), (105, 950), (135, 880)], [(216, 655), (292, 655), (296, 770), (292, 880), (318, 960), (314, 987), (232, 985), (230, 870), (228, 785), (222, 745)]],
          [[(528, 655), (606, 655), (585, 745), (580, 785), (560, 870), (572, 975), (560, 987), (500, 985), (498, 875), (505, 800), (510, 750)], [(606, 655), (680, 655), (672, 770), (660, 870), (662, 905), (712, 945), (712, 978), (596, 972), (596, 870), (598, 750)]],
          [[(888, 655), (985, 655), (968, 720), (952, 772), (938, 790), (929, 872), (936, 885), (934, 908), (952, 928), (1000, 952), (1000, 985), (870, 985), (872, 880), (874, 760)]] * 2,
          [[(1262, 655), (1341, 655), (1322, 745), (1318, 790), (1298, 870), (1300, 905), (1338, 945), (1336, 978), (1240, 980), (1240, 875), (1248, 760)], [(1341, 655), (1424, 655), (1414, 780), (1402, 870), (1408, 905), (1458, 950), (1458, 985), (1345, 987), (1344, 875), (1338, 760)]],
          [[(1684, 655), (1767, 655), (1754, 745), (1752, 785), (1740, 870), (1745, 985), (1676, 987), (1676, 875), (1682, 760)], [(1768, 655), (1852, 655), (1852, 785), (1846, 870), (1856, 985), (1792, 987), (1790, 870), (1782, 760)]]]
    LX = [[(168, 167, 168), (256, 260, 262)], [(565, 545, 530), (642, 635, 628)], [(930, 912, 902)] * 2, [(1300, 1283, 1272), (1382, 1375, 1374)], [(1722, 1716, 1712), (1812, 1817, 1820)]]; H['legs'] = []
    for v in range(5):
        two = []
        for q, (x0, x1, x2) in zip(LP[v], LX[v]):
            m = poly(q) & (diff > 16) | nd.binary_erosion(poly(q), iterations=7); m = largest(nd.binary_fill_holes(m)); m &= ~(cloth & (Y < 690)); src = im.copy(); row = im[682:690].mean(0); mr = nd.binary_erosion(m[686], iterations=3); idx = np.nonzero(mr)[0]; src[590:684, idx[0]:idx[-1] + 1] = row[idx[0]:idx[-1] + 1]; m = m & (Y > 682) | (Y > 595) & (Y <= 684) & (X >= idx[0]) & (X <= idx[-1]); dy = -12 if v in (1, 3) and q is LP[v][1 if v == 1 else 0] else 0
            two.append(Part(piece(src, m, hard=True), [((x0, 610), (x1, 768)), ((x1, 768), (x2, 896 + dy)), ((x2, 896 + dy), (x2, 984 + dy))], soft=22))
        H['legs'].append(two)
    # 팔은 가장 잘 보이는 정면 왼팔 한 벌을 쓴다
    ap = poly([(278, 436), (322, 430), (336, 480), (352, 530), (345, 556), (342, 590), (342, 640), (322, 656), (298, 655), (298, 640), (303, 600), (300, 582), (290, 560), (279, 525)]); m = ap & (diff > 12) & ~red; m = largest(nd.binary_fill_holes(nd.binary_opening(m | nd.binary_erosion(ap, iterations=5) & (Y < 585), iterations=1))) & ~cloth; src = im.copy(); w0 = im[452:458, 280:328].mean(0)
    for y in range(372, 454): t = (454 - y) / 82; xs = np.arange(280, 328); src[y, 280:328] = w0
    m |= (Y >= 392) & (Y < 456) & (X > 280) & (X < 327) | (np.hypot((X - 303.5) / 23.5, (Y - 392) / 30) < 1); J3 = [((303, 384), (316, 505)), ((316, 505), (322, 588)), ((322, 588), (322, 625))]; cut = m & (Y < 592); H['arm'] = {s: (Part(piece(src, m), J3, soft=34), Part(piece(src, cut), J3, soft=34)) for s in 'rl'}
    fm = poly([(1037, 436), (1046, 432), (1062, 431), (1080, 431), (1086, 440), (1085, 472), (1076, 482), (1056, 485), (1042, 478), (1036, 460)]); fs = near(im, fm & skinny(im), fm & ~skinny(im) & (mx > 95)); H['fist'] = Part(piece(fs, fm), [((1038, 458), (1066, 458))]); H['fist_len'] = 28
    pm = poly([(30, 210), (112, 210), (112, 330), (98, 400), (96, 985), (70, 985), (64, 480), (64, 330), (32, 330)]) & (diff > 22); src = im.copy(); band = (Y > 412) & (Y < 480); pm[412:480] = False; row = im[484:492, 60:100].mean(0)
    for y in range(408, 486): src[y, 60:100] = im[484 + (y % 60), 60:100]; pm[y, 60:100] = (np.arange(60, 100) > 68) & (np.arange(60, 100) < 90); src[y, 86:91] = im[600, 86:91]
    pm = nd.binary_closing(largest(pm), iterations=1); H['weapon'] = {'r': dict(part=Part(piece(src, pm, wpn=True), [((84, 984), (78, 212))]), len=300, grip=.66, k=.40, pole=True, flip=lambda v: v >= 2)}; return H

# ---- 같은 자세로 그린 일곱 사람
import paint_turn as PT
BODY = [[(190, 355), (200, 300), (315, 300), (325, 355), (322, 450), (326, 490), (318, 520), (335, 560), (349, 636), (258, 648), (163, 636), (178, 560), (195, 520), (187, 490), (192, 450)], [(600, 350), (608, 300), (712, 300), (728, 355), (724, 450), (728, 490), (722, 515), (735, 560), (746, 636), (660, 646), (572, 632), (585, 560), (608, 515), (600, 480), (600, 440)], [(946, 345), (956, 318), (965, 300), (1045, 305), (1056, 345), (1070, 400), (1072, 455), (1066, 490), (1060, 515), (1070, 560), (1074, 633), (1000, 639), (932, 629), (938, 560), (950, 515), (944, 480), (938, 420), (940, 370)], [(1285, 350), (1295, 300), (1412, 300), (1418, 345), (1400, 400), (1400, 450), (1412, 490), (1418, 515), (1430, 560), (1444, 629), (1360, 645), (1277, 632), (1285, 560), (1295, 515), (1290, 480), (1290, 450)], [(1680, 345), (1685, 300), (1810, 300), (1818, 345), (1818, 450), (1813, 490), (1810, 515), (1828, 560), (1840, 633), (1748, 649), (1653, 633), (1668, 560), (1683, 515), (1680, 480), (1676, 440)]]
ROBE = [[(190, 435), (325, 435), (325, 510), (345, 600), (385, 720), (415, 825), (380, 860), (335, 880), (310, 852), (258, 852), (210, 852), (180, 880), (140, 850), (102, 825), (130, 740), (170, 600), (190, 510)], [(603, 435), (735, 435), (728, 510), (745, 600), (775, 720), (797, 828), (755, 862), (740, 850), (690, 842), (625, 845), (612, 878), (550, 855), (495, 825), (525, 740), (570, 600), (600, 510)], [(930, 435), (1062, 435), (1062, 510), (1075, 600), (1090, 760), (1088, 862), (1045, 840), (1038, 880), (960, 876), (853, 825), (880, 730), (925, 600), (940, 510)], [(1290, 435), (1410, 435), (1415, 500), (1440, 600), (1470, 740), (1488, 842), (1430, 870), (1340, 878), (1270, 862), (1207, 830), (1230, 740), (1265, 600), (1290, 510)], [(1680, 435), (1815, 435), (1818, 510), (1840, 600), (1870, 700), (1903, 830), (1840, 868), (1748, 880), (1670, 875), (1594, 830), (1620, 740), (1660, 600), (1682, 510)]]
MANTLE = [[(205, 318), (258, 335), (310, 318), (340, 350), (384, 430), (378, 442), (290, 466), (278, 380), (258, 375), (238, 380), (235, 468), (133, 444), (130, 430), (165, 355)], [(600, 318), (660, 340), (715, 318), (740, 355), (766, 430), (759, 444), (717, 468), (700, 390), (680, 375), (655, 385), (648, 466), (531, 440), (538, 425), (565, 360)], [(945, 318), (1020, 312), (1045, 345), (1065, 400), (1074, 458), (1050, 464), (913, 454), (916, 430), (935, 350)], [(1300, 322), (1400, 322), (1430, 350), (1468, 430), (1462, 444), (1355, 478), (1241, 444), (1241, 430), (1280, 350)], [(1690, 322), (1810, 322), (1835, 350), (1874, 430), (1868, 444), (1748, 479), (1620, 444), (1620, 430), (1665, 345)]]
ARM = [(318, 352), (345, 346), (372, 398), (380, 430), (372, 447), (385, 500), (408, 575), (402, 588), (417, 620), (417, 657), (398, 657), (376, 636), (376, 602), (360, 592), (345, 530), (330, 480), (324, 455)]
AJ = [((338, 378), (364, 492)), ((364, 492), (386, 590)), ((386, 590), (398, 630))]
DEF = {
 'raon': dict(body=[[(178, 330), (225, 288), (290, 288), (337, 330), (325, 400), (325, 480), (328, 510), (345, 560), (347, 626), (258, 632), (163, 626), (180, 540), (190, 505), (185, 480), (180, 400)], [(570, 330), (620, 285), (690, 288), (745, 330), (745, 400), (735, 480), (740, 510), (750, 560), (745, 626), (650, 632), (578, 624), (590, 540), (600, 500), (600, 400), (590, 370)], [(946, 340), (965, 285), (1030, 295), (1072, 400), (1062, 490), (1065, 520), (1060, 626), (1000, 630), (950, 622), (948, 500), (942, 400)], [(1275, 320), (1320, 288), (1395, 288), (1425, 320), (1395, 400), (1400, 500), (1420, 520), (1440, 626), (1300, 626), (1290, 500)], [(1670, 320), (1710, 288), (1785, 288), (1825, 320), (1835, 400), (1830, 500), (1845, 626), (1650, 626), (1665, 500)]],
    hole={0: [[(345, 440), (460, 440), (460, 700), (345, 700)]], 2: [[(925, 335), (1024, 335), (1022, 430), (998, 470), (988, 540), (1004, 645), (925, 645)]]}, native='r', arm=[(194, 332), (170, 328), (140, 356), (124, 385), (126, 425), (120, 470), (103, 480), (101, 545), (98, 606), (138, 610), (145, 560), (152, 520), (160, 485), (177, 440), (182, 400), (198, 365)], aj=[((163, 372), (138, 482)), ((138, 482), (122, 594)), ((122, 594), (122, 630))], top=(165, 368, 30), glove=(.50, .36, .30), fit=lambda c: (c.max(-1) - c.min(-1) < 30) & (c.max(-1) > 105),
    cape={4: [(1672, 302), (1825, 302), (1842, 340), (1845, 450), (1876, 727), (1840, 738), (1750, 764), (1680, 743), (1624, 737), (1640, 600), (1660, 450), (1658, 345)], 3: [(1275, 310), (1410, 310), (1395, 360), (1390, 450), (1402, 600), (1413, 740), (1360, 742), (1290, 754), (1213, 727), (1240, 560), (1265, 420)], 2: [(912, 335), (945, 322), (935, 450), (935, 560), (950, 640), (960, 737), (915, 742), (916, 802), (873, 742), (858, 740), (895, 560), (903, 400)]}, sword=1, trouser=lambda c: c[..., 2] > c[..., 0] + 22, soot=(60, 80, 110)),
 'mir': dict(body=ROBE, over=MANTLE, hem=850, robe=92, fit=PT.purple, hole={0: [[(300, 515), (360, 515), (360, 600), (300, 600)]], 2: [[(912, 448), (1002, 448), (1006, 610), (1002, 652), (952, 652), (912, 614)]]}, arm=[(330, 436), (372, 436), (385, 480), (405, 540), (422, 575), (407, 592), (417, 620), (417, 657), (398, 657), (376, 636), (376, 606), (352, 610), (356, 590), (356, 540), (338, 500), (328, 460)], sleeve=(334, 366, 452), top=(352, 385, 23), cut=612, soot=(66, 55, 50), staff=[(128, 982), (74, 285)], hand=(474, 532), fill=[(83, 470), (95, 470), (102, 536), (88, 536)], len=292, k=.42, head=.68),
 'hanui': dict(body=BODY, fit=PT.green, hole={2: [[(922, 345), (1020, 345), (1018, 455), (1003, 470), (1001, 650), (922, 650)]]}, staff=[(127, 975), (58, 137)], hand=(474, 532), fill=[(81, 470), (93, 470), (99, 536), (86, 536)], len=330, k=.40, soot=(44, 48, 58)),
 'geuru': dict(body=BODY, fit=lambda c: (c[..., 2] > c[..., 0] + 8) & (c.max(-1) < 125), hole={2: [[(912, 375), (1002, 375), (1003, 450), (995, 590), (1010, 650), (922, 650)]]}, cut=592, dagger=1, hy=13, soot=(38, 38, 42), trouser=lambda c: (c.max(-1) < 78),
    cape={4: [(1690, 345), (1810, 345), (1840, 358), (1847, 480), (1884, 760), (1860, 796), (1837, 758), (1748, 782), (1660, 758), (1638, 796), (1606, 762), (1638, 560), (1653, 358)], 3: [(1300, 340), (1410, 345), (1395, 420), (1390, 640), (1396, 768), (1340, 762), (1245, 742), (1227, 778), (1195, 747), (1240, 560), (1268, 358)], 2: [(922, 340), (950, 350), (920, 420), (935, 560), (945, 640), (950, 747), (935, 747), (914, 752), (917, 824), (878, 768), (861, 762), (893, 600), (910, 420)]}),
 'danbi': dict(body=[[(x, y if y < 700 else 700 + (y - 700) * .84 + 4) for x, y in q] for q in ROBE], over=MANTLE, mcol=PT.green, hem=832, robe=86, fit=lambda c: (c[..., 0] > 205) & (c[..., 2] > 170) & (c[..., 0] > c[..., 2] + 6), hole={0: [[(30, 600), (190, 600), (190, 778), (30, 778)]], 1: [[(450, 600), (616, 600), (616, 780), (450, 780)]], 2: [[(930, 460), (1000, 460), (1003, 640), (930, 640)], [(885, 610), (1062, 610), (1062, 785), (885, 785)]], 3: [[(1400, 600), (1562, 600), (1562, 780), (1400, 780)]], 4: [[(1855, 590), (1970, 590), (1970, 775), (1855, 775)]]}, arm=[(338, 470), (376, 455), (385, 500), (405, 540), (407, 568), (403, 590), (417, 620), (417, 657), (398, 657), (376, 636), (376, 602), (358, 592), (360, 560), (342, 520), (332, 490)], sleeve=(336, 378, 480), top=(357, 400, 21), basket=1, soot=(226, 178, 150), head=.72),
 'bawi': dict(body=[[(175, 330), (225, 312), (290, 312), (345, 330), (345, 420), (340, 500), (348, 560), (370, 692), (300, 707), (258, 702), (143, 687), (170, 570), (172, 500), (172, 420)], [(590, 330), (620, 312), (700, 312), (740, 330), (750, 420), (748, 500), (755, 560), (769, 687), (700, 702), (630, 707), (551, 692), (575, 570), (585, 500), (590, 420)], [(915, 330), (985, 315), (1060, 380), (1077, 420), (1082, 500), (1080, 560), (1084, 697), (1000, 704), (916, 684), (930, 560), (935, 500), (918, 420)], [(1280, 330), (1300, 315), (1400, 315), (1405, 330), (1400, 420), (1410, 500), (1425, 560), (1459, 682), (1380, 704), (1340, 704), (1248, 687), (1278, 570), (1282, 500), (1255, 420)], [(1660, 335), (1690, 315), (1810, 315), (1840, 335), (1840, 420), (1830, 500), (1838, 560), (1860, 682), (1810, 700), (1750, 704), (1638, 687), (1668, 570), (1670, 500), (1655, 420)]],
    over=[[(120, 372), (125, 338), (165, 316), (200, 306), (225, 330), (258, 375), (295, 330), (320, 306), (360, 316), (396, 348), (388, 378), (345, 382), (330, 402), (310, 412), (293, 390), (258, 385), (226, 388), (205, 412), (185, 392), (165, 378)], [(518, 372), (530, 338), (570, 316), (610, 310), (640, 345), (690, 380), (715, 330), (735, 310), (768, 342), (772, 378), (752, 388), (746, 412), (725, 407), (690, 392), (658, 384), (652, 412), (625, 407), (600, 392), (565, 376)], [(894, 402), (896, 338), (925, 314), (985, 316), (1020, 350), (1045, 365), (1075, 395), (1062, 412), (1035, 407), (1000, 387), (960, 372), (920, 392)], [(1226, 382), (1231, 342), (1290, 316), (1410, 314), (1453, 342), (1466, 372), (1440, 384), (1400, 378), (1370, 402), (1305, 428), (1280, 407), (1250, 388)], [(1616, 382), (1624, 336), (1690, 314), (1810, 314), (1868, 336), (1884, 378), (1840, 384), (1790, 412), (1748, 425), (1705, 412), (1660, 388)]],
    fit=PT.brown, hem=692, skirt=42, hole={2: [[(912, 362), (1002, 362), (1012, 400), (1000, 500), (1014, 590), (1014, 664), (945, 664), (920, 560), (912, 450)]]}, arm=[(342, 362), (380, 356), (397, 400), (402, 450), (422, 500), (424, 540), (420, 590), (424, 640), (395, 662), (363, 640), (366, 600), (375, 570), (365, 520), (347, 460), (340, 420)], aj=[((366, 390), (387, 492)), ((387, 492), (396, 590)), ((396, 590), (393, 635))], top=(364, 385, 24), cut=598, hammer=1, soot=(52, 50, 50), trouser=lambda c: (c.max(-1) < 92), wide=.47, head=.70, legw=1.0),
 'yeoul': dict(body=BODY, fit=lambda c: (c[..., 0] > c[..., 1] * 2.2) & (c[..., 0] > 120), hole={2: [[(918, 345), (1020, 345), (1018, 455), (1003, 470), (1001, 655), (918, 655)]], 4: [[(1655, 535), (1775, 535), (1775, 700), (1655, 700)]], 3: [[(1270, 535), (1348, 535), (1345, 700), (1270, 700)]]}, legs='hanui', sword=1, bell=1, tail=1, soot=(44, 48, 58))}
def chibi(name):
    D = DEF[name]; S = PT.SPEC[name]; im = cutout(name); bg = np.median(im[:60], (0, 1)); im[1000:, 1879:] = bg; Y, X = np.mgrid[:1125, :2000]; diff = np.abs(im - bg).max(2); solid = diff > 12; cloth = S['cloth'](im); fit = D['fit'](im) & solid; body = nd.binary_fill_holes(solid)
    poles = np.zeros(im.shape[:2], bool)
    for q in S['pole']: poles |= poly(q) if q else False
    for q in S.get('weapon', ()): poles |= poly(q) & (im.max(-1) - im.min(-1) < 40) & (Y > 560) if name != 'raon' else False
    if name == 'raon': poles |= poly([(1415, 565), (1500, 590), (1595, 820), (1560, 820), (1415, 660)])
    H = dict(wide=D.get('wide', .46), head=D.get('head', .74), legw=D.get('legw', 1.0), native=D.get('native', 'l'), R=dict(leg=149, torso=104, skirt=D.get('robe', D.get('skirt', 30)), drop=18, shoulder=35, hipw=20, legs=(63, 56), sole=31, arm=(54, 44), palm=14, headdy=D.get('hy', 5), cape=150), torso=[], heads=[], legs=[], weapon={}); hem = D.get('hem', 640)
    views = S.get('view', PT.VIEW)
    for v in range(5):
        x0, x1 = views[v]; c = PT.CX[v]; inv = (X > x0 - 6) & (X < x1 + 6); hr = S.get('hair', lambda q: np.zeros(q.shape[:2], bool))(im) & (Y < 480) & inv
        hair = nd.binary_dilation(nd.binary_opening((hr | skinny(im) & (Y < 336) & (abs(X - c) < 62)) & solid, iterations=1), iterations=3) & ~poles & solid; h = largest(hair | (Y < S['neck']) & solid & ~poles & inv) ; fh = nd.binary_fill_holes(h) & ~h; fl, fn = nd.label(fh); fs = np.r_[0, nd.sum(fh, fl, range(1, fn + 1))]; face = (abs(X - c - (0, 20, 30, 0, 0)[v]) < 52) & (Y > 170) & (Y < S['neck'] + 8); h |= fh & ((fs[fl] < 120) | face | (name == 'mir') & (Y > 300)) if name != 'danbi' else fh & face; collar = (Y > S['neck'] - 14) & ~hair & ~(Y < S['neck'] - 14)
        h &= ~(collar & (fit | (im.max(-1) - im.min(-1) < 26) & (name == 'raon'))); h &= ~((Y > S['neck'] + 4) & nd.binary_dilation(nd.binary_opening(fit, iterations=2), iterations=3)) if name in ('hanui', 'yeoul') else True; h = largest(nd.binary_opening(h, iterations=1))
        if name == 'geuru': ny = S['neck']; row = np.nonzero(h[int(ny) - 40])[0]; mc, mw = (row[0] + row[-1]) / 2, (row[-1] - row[0]) / 2 + 2; h &= (Y < ny - 40) | (np.abs(X - mc) < mw * np.sqrt(np.clip(1 - (np.clip(Y - ny + 40, 0, None) / 62) ** 2, 0, 1)))
        H['heads'].append(Part(piece(im, h, edge=2, hard=True, inner=name in ('hanui', 'yeoul', 'danbi')), [((c, S['neck'] + 8), (c, 150))]))
        bad = poles | nd.binary_dilation(h & (Y > S['neck'] - 4), iterations=3)
        for q in D['hole'].get(v, ()): bad = bad | poly(q)
        bd = poly(D['body'][v]) & (Y > S['neck'] - 12); bd &= body | bad; gapm = poly([[(232, 325), (288, 325), (288, 475), (232, 475)], [(642, 325), (718, 325), (718, 475), (642, 475)]][v]) & body & (Y > S['neck'] - 6) if 'over' in D and v < 2 and name != 'bawi' else None; bd = bd | gapm if gapm is not None else bd; base = flat(im, nd.binary_erosion(bd & solid & ~nd.binary_dilation(bad, iterations=4) & (fit | (Y > 792) | (Y < 540) if name == 'danbi' else True), iterations=3), bd & (bad | ~solid), (522, 15) if name == 'mir' else (545, 30) if name == 'bawi' else (506, 20), 806 if name == 'danbi' else hem - 2, fit)
        if name == 'mir': tr = nd.binary_opening(bd & (Y > 660) & (im.max(-1) < 105) & (im[..., 2] < im[..., 0] + 4), iterations=3); tr = nd.binary_dilation(tr, iterations=9) & bd & (Y > 655) & ~nd.binary_dilation(PT.gold(im), iterations=2) & (im[..., 2] < im[..., 0] + 14); base[tr] = (50, 39, 72)
        bones = [((c, 318), (c, 588)), ((c, 588), (c, hem))]; lay2 = None
        if 'over' in D:
            ov = poly(D['over'][v]); gl, gn = nd.label(nd.binary_closing(D.get('mcol', D['fit'])(im) & (Y < 495) & (Y > 300) & inv & (abs(X - c) < 145), iterations=6)); gs = np.r_[0, nd.sum(gl > 0, gl, range(1, gn + 1))]; ov = nd.binary_dilation((gs > 1500)[gl], iterations=3) & ~(hair & (Y < 330)) | ov & (Y < 360) if 'mcol' in D else ov; ov &= body & ~(Y < S['neck'] - 4) | ov & bad; 
            if name == 'danbi': ov = nd.binary_fill_holes(nd.binary_closing(ov, nd.generate_binary_structure(2, 2), iterations=9)) & (Y > S['neck'] - 4) & (ov | (abs(X - c) < 118)); ov = largest(nd.binary_opening(ov, iterations=4))
            hh = bad & ov | (nd.binary_dilation(nd.binary_opening(ov & ~PT.green(im), iterations=2), iterations=4) & ov & ((Y < 425) & (v > 1)) if name == 'danbi' else bad & ov); lay2 = Part(piece(near(im, nd.binary_erosion(ov & ~nd.binary_dilation(hh, iterations=2) & (D.get('mcol', D['fit'])(im)), iterations=1), hh) if hh.any() else im, ov, cloth), bones, soft=50)
            in2 = nd.binary_erosion(ov, iterations=8) & (Y < 460); m2 = bd | in2; base = near(base, nd.binary_erosion(bd & fit & (Y > 470), iterations=2), m2 & (ov | ~bd)); bd = m2
        F = {'danbi': (540, 830, 7, .30), 'hanui': (522, 640, 6, .42), 'yeoul': (522, 640, 6, .42), 'mir': (560, 850, 6, .34)}.get(name)
        if F: base = folds(base, bd & (D['fit'](base) | (base.min(-1) > 150)), *F, seed=v + len(name))
        H['torso'].append((Part(piece(base, bd, cloth), bones, soft=50), lay2))
    # 다리
    L0 = cutout(D['legs']) if 'legs' in D else im; SL = PT.SPEC[D['legs']] if 'legs' in D else S; lb = np.median(L0[:60], (0, 1)); ls = np.abs(L0 - lb).max(2) > 12; pl = np.zeros_like(ls)
    for q in SL['pole']: pl |= poly(q) if q else False
    if 'dagger' in D: pl |= poly([(985, 560), (1120, 600), (1120, 715), (985, 690)]) | poly([(560, 590), (668, 640), (668, 712), (560, 690)])
    for v in range(5):
        two = []
        for L, g in zip(SL.get('legs', PT.LEGS)[v], PT.GATHER[v]):
            p = poly(L['p']) & (Y > 600); yo = L['y']; top = (884 if name == 'mir' else 862) if 'robe' in D else 790 if name == 'raon' and v >= 3 else 662 if name != 'bawi' else 712; bp = nd.binary_dilation(pl, iterations=3) & (Y > 850); p = p & (X > 549 if v == 1 and L['x'][0] < 650 else True) if v == 1 else p & ~bp; m = nd.binary_fill_holes(p & (ls | pl) & (Y > top)) & ~((PT.purple(L0) | PT.gold(L0)) & (Y < 905) if name == 'mir' else ls & False); m = largest(nd.binary_opening(m, iterations=2)); far2 = nd.binary_dilation(pl, iterations=3); src = L0
            if name == 'bawi' and v < 2: far2 |= poly([(165, 610), (285, 610), (285, 775), (165, 775)]) | poly([(600, 610), (725, 610), (725, 775), (600, 775)])
            if 'robe' not in D: up = D['trouser'](L0) if 'trouser' in D else L0.max(-1) < 100; good = m & ~far2 & ls; gu = nd.binary_erosion(good & up & (Y < 815), iterations=2); gd = nd.binary_erosion(good & (Y >= 822), iterations=2); src = near(src, gu if gu.any() else good, m & far2 & (Y < 818)); src = near(src, gd, m & far2 & (Y >= 818))
            xs = [x for x in L['x']]; t2 = top + 8; wd = 26 if 'robe' in D else (31 if name != 'bawi' else 36); src = src.copy(); ex = (Y > 612) & (Y <= t2); cxl = np.interp(Y, [588 + yo, 742 + yo, 890 + yo], xs); ex &= abs(X - cxl) < wd; col = np.array(D['soot'], float); edge = np.clip((abs(X - cxl) - wd + 12) / 12, 0, 1)[..., None]; fillc = col * (1 - .35 * edge); src = np.where(ex[..., None] & ~(m & (Y > top))[..., None], fillc, src); m = m & (Y > top) | ex
            two.append(Part(piece(src, m, hard=True), [((xs[0], 604 + yo), (xs[1], 752 + yo)), ((xs[1], 752 + yo), (xs[2], 902 + yo)), ((xs[2], 902 + yo), (xs[2], 1002 + yo))], soft=24))
        H['legs'].append(two * 2 if len(two) == 1 else two)
    # 팔과 손
    ap = poly(D.get('arm', ARM)); m = largest(nd.binary_fill_holes(nd.binary_opening(ap & solid | nd.binary_erosion(ap, iterations=5) & (Y < 585), iterations=1))); src = im
    if 'sleeve' in D: a, b, y1 = D['sleeve']; src = im.copy(); row = im[y1:y1 + 6, a + 4:b - 4].mean(0); src[D['top'][1] - 30:y1 + 4, a + 4:b - 4] = row; m |= (X > a + 3) & (X < b - 5) & (Y > D['top'][1]) & (Y < y1 + 4)
    tx, ty, tr = D.get('top', (345, 377, 20)); cap = np.hypot(X - tx, (Y - ty) / 1.15) < tr; cg = nd.binary_erosion(m, iterations=4) & (Y < 440) & ((im.max(-1) > 50) if name != 'geuru' else True) & (D['fit'](im) if name in ('hanui', 'yeoul') else True); src = near(src, cg, cap & ~nd.binary_erosion(m, iterations=3)) if 'sleeve' not in D else src; m |= cap
    if name in ('hanui', 'yeoul'): src = src.copy(); q = cap & ~nd.binary_erosion(m & ~cap | ap & solid, iterations=5); src[q] = np.median(im[cg], 0) * .92
    aj = D.get('aj', AJ); ct = D.get('cut', 590); tog = name == 'raon' or name == 'geuru'
    H['arm'] = {s: (Part(piece(src, m & ((Y < ct) if tog else True), cloth), aj, soft=32), Part(piece(src, m & (Y < ct), cloth), aj, soft=32)) for s in 'rl'}
    if name == 'bawi': fm = poly([(363, 594), (424, 594), (424, 650), (395, 664), (363, 645)]) & solid; H['fist'], H['fist_len'] = Part(piece(im, fm), [((394, 596), (393, 640))]), 40
    else:
        hi = cutout('hanui'); hb = np.median(hi[:60], (0, 1)); fm = poly([(66, 486), (74, 476), (92, 472), (108, 484), (112, 505), (108, 526), (94, 532), (74, 528), (67, 510)]) & (np.abs(hi - hb).max(2) > 12); fm = nd.binary_fill_holes(fm); hi = hi * np.array(D.get('glove', (1, 1, 1))); H['fist'], H['fist_len'] = Part(piece(hi, fm), [((110, 503), (82, 502))]), 28
    # 무기
    grey = (im.max(-1) - im.min(-1) < 46)
    if 'staff' in D:
        m = largest(nd.binary_closing(poly(S['pole'][0]) & solid & ~((Y > D['hand'][0]) & (Y < D['hand'][1])), iterations=1) | poly(D['fill'])); src = im.copy(); f = poly(D['fill']); src[f] = im[560:600, 97:101].mean((0, 1)) if name == 'mir' else im[580:620, 96:100].mean((0, 1)); H['weapon']['r'] = dict(part=Part(piece(src, m, wpn=True), [(D['staff'][0], D['staff'][1])]), len=D['len'], grip=.46, k=D['k'], pole=True)
    if 'sword' in D:
        bl = poly([(974, 668), (1012, 606), (1034, 610), (1032, 630), (1206, 822), (1196, 826), (1012, 664), (988, 678)]); hd = poly([(930, 570), (946, 572), (1012, 628), (1002, 646), (934, 592)]); src = im.copy(); mid = poly([(950, 582), (1010, 630), (1000, 644), (942, 596)]); src[mid] = (96, 62, 44); src, out = steel(src, (1020, 642), (1201, 823), 11, 26); gd = poly([(974, 668), (1012, 606), (1034, 610), (1030, 636), (1012, 664), (988, 678)]); okg = gd & (grey | PT.gold(im)) & (diff > 14); src[gd] = near(im, okg, gd & ~okg)[gd]; bl = gd | out; m = bl | hd
        if 'bell' in D: m |= poly([(922, 575), (940, 575), (945, 640), (930, 658), (912, 645), (914, 625)]) & solid & ~((im[..., 0] > 200) & (im[..., 1] < 150)); 
        H['weapon']['r'] = dict(part=Part(piece(src, m, wpn=True), [((932, 580), (1201, 823))]), len=206, grip=.15, k=.50)
    if name == 'raon':
        front = nd.binary_dilation(np.hypot((X - 408) / 52, (Y - 567) / 129) < 1, iterations=1); sm = np.hypot((X - 790) / 52, (Y - 563) / 126) < 1; src = im.copy(); hl = sm & (X < 792); src[hl] = im[Y[hl], np.minimum(1584 - X[hl], 1999)]; H['weapon']['l'] = dict(shield=True, open=True, part=(Part(piece(im, front), [((408, 696), (408, 438))]), Part(piece(src, sm), [((790, 689), (790, 437))])), len=104, k=.43)
    if 'dagger' in D:
        bl = poly([(984, 664), (1008, 612), (1020, 618), (1018, 632), (1066, 650), (1119, 706), (1060, 697), (1006, 660), (994, 672)]); hd = poly([(928, 600), (940, 595), (1005, 628), (998, 648), (932, 614)]); src = im.copy(); src[poly([(950, 606), (1003, 632), (997, 645), (944, 616)])] = (92, 64, 48); src, out = steel(src, (1010, 645), (1117, 706), 11, 34); gd = poly([(984, 664), (1008, 612), (1020, 618), (1016, 640), (998, 670)]); src[gd] = (78, 62, 52); bl = gd | out; P = Part(piece(src, bl | hd, wpn=True), [((932, 604), (1117, 706))]); H['weapon'] = {s: dict(part=P, len=120, grip=.22, k=.52) for s in 'rl'}
    if 'hammer' in D: hm = poly(S['pole'][2]) & body; src = im.copy(); src[poly([(930, 590), (1092, 645), (1086, 676), (930, 624)]) | nd.binary_dilation(hm & (X > 905) & (X < 1085) & (im[..., 0] > 128) & (im[..., 0] > im[..., 2] + 30), iterations=3)] = (92, 58, 40); H['weapon']['r'] = dict(part=Part(piece(src, hm, wpn=True), [((846, 586), (1178, 698))]), len=204, grip=.28, k=.58)
    if 'basket' in D: bm = poly([(30, 648), (55, 618), (75, 655), (95, 625), (117, 612), (138, 625), (152, 655), (178, 645), (190, 690), (168, 712), (160, 768), (110, 776), (70, 770), (46, 700), (30, 690)]) & solid & ~(fit & ((X > 148) | (Y < 660))) & ~(skinny(im) & (Y < 645)); H['weapon']['l'] = dict(hang=True, open=True, part=Part(piece(im, nd.binary_opening(largest(bm)) , wpn=True), [((116, 628), (106, 772))]), len=62, k=.43)
    if 'cape' in D:
        P = {}
        for v, q in D['cape'].items(): m = largest(nd.binary_opening(poly(q) & solid, iterations=2)); red = (im[..., 0] > im[..., 1] * 1.6) if name == 'raon' else im.max(-1) < 92; c = PT.CX[v]; src = near(im, nd.binary_erosion(m & red, iterations=2), m & ~red & (nd.binary_erosion(m, iterations=5) | ~solid)); y1 = max(y for _, y in q); P[v] = Part(piece(src, m), [((c, 318), (c, 530)), ((c, 530), (c, 750))], soft=90)
        m = largest(nd.binary_opening(poly(D['cape'][4]) & solid & (Y > 345), iterations=2)); H['cape'] = [Part(piece(im * .62, m, edge=4, hard=True), [((1748, 318), (1748, 530)), ((1748, 530), (1748, 750))], soft=90)] * 2 + [P[2], P[3], P[4]]
    if 'tail' in D: q = poly([(942, 540), (942, 600), (938, 645), (905, 700), (892, 742), (850, 756), (790, 708), (792, 695), (835, 690), (868, 600), (900, 556)]) & body & ~poly([(914, 612), (945, 612), (945, 662), (914, 662)]); H['tail'] = Part(piece(im, q), [((938, 572), (890, 660)), ((890, 660), (800, 712))], soft=40)
    return H
HEROES = {'haeon': haeon, **{n: (lambda n=n: chibi(n)) for n in DEF}}

# ---- 동작 모으기
ORDER = ['haeon', 'raon', 'mir', 'hanui', 'geuru', 'danbi', 'bawi', 'yeoul']
COMBO = {'haeon': ('Spellcast_Shoot', '1H_Melee_Attack_Slice_Diagonal', '1H_Melee_Attack_Chop'), 'raon': ('1H_Melee_Attack_Slice_Diagonal', '1H_Melee_Attack_Slice_Horizontal', '1H_Melee_Attack_Chop'), 'mir': ('Spellcast_Shoot', '1H_Melee_Attack_Slice_Diagonal', 'Spellcast_Raise'), 'hanui': ('2H_Melee_Attack_Stab', '2H_Melee_Attack_Slice', '2H_Melee_Attack_Chop'),
         'geuru': ('Dualwield_Melee_Attack_Slice', 'Dualwield_Melee_Attack_Stab', 'Dualwield_Melee_Attack_Chop'), 'danbi': ('Throw', 'Spellcast_Shoot', 'Spellcast_Raise'), 'bawi': ('2H_Melee_Attack_Slice', '1H_Melee_Attack_Slice_Diagonal', '2H_Melee_Attack_Chop'), 'yeoul': ('1H_Melee_Attack_Slice_Horizontal', '1H_Melee_Attack_Slice_Diagonal', '1H_Melee_Attack_Chop')}
LUNGE = (-4, -9, -12, 6, 24, 30, 26, 10) # 맞히는 순간 앞으로 크게 내딛는다
BEATS = (-.36, -.22, -.10, -.025, .035, .10, .22, .42)
def hit(clip): # 무기 끝이 가장 빠른 순간
    a = MO[clip]; i = BONE['handslot.r']; tip = a[:, i, 0] + a[:, i, 2] * .5; return 1 + int(np.argmax(np.linalg.norm(np.diff(tip, axis=0), axis=1) * (np.arange(len(tip) - 1) > 4)))
def pick_frames(name):
    """(장, 칸) → (동작, 몇 번째 그림, 설정)"""
    P = {}; I = len(MO['Idle']) - 1; idle = dict(pole=True, low=.42, flow=.12)
    for k, c in enumerate((0, 24, 25, 26, 1, 27, 28, 29)): P[0, c] = ('Idle', round(I * k / 8), dict(idle, wag=math.sin(k / 8 * math.tau)))
    W = MO['Running_A']; L = len(W) - 1
    for k in range(12): P[0, k // 2 + (2 if k % 2 == 0 else 18)] = ('Running_A', round(L * k / 12) % L, dict(pole=True, low=.34, flow=.55 + .1 * math.sin(k / 6 * math.tau), tipy=16, tip=.18, wag=math.sin(k / 12 * math.tau), back=.16, air=7 * abs(math.sin((k + 1) / 12 * math.tau))))
    for n, clip in enumerate(COMBO[name]):
        h = hit(clip); m = len(MO[clip]) - 1
        for i, t in enumerate(BEATS): P[1, n * 8 + i] = (clip, int(np.clip(round(h + t * 30), 0, m)), dict(lunge=LUNGE[i] * (.5 if name in ('mir', 'danbi', 'haeon') else 1), flow=.45 if 2 < i < 7 else .25, back=.14 if 2 < i < 6 else 0, wag=(i - 3) * .25))
    P[1, 24] = ('Idle', I // 2, dict(flow=.15, low=.15)); P[1, 25] = P[1, 2] if name in ('mir', 'danbi') else P[1, 18]; R = len(MO['Spellcast_Raise']) - 1; P[1, 26] = ('Spellcast_Raise', round(R * .42), dict(flow=.4)); P[1, 27] = P[1, 20]; P[1, 28] = ('Hit_A', 6, dict(flow=.4)); P[1, 29] = ('Death_A', len(MO['Death_A']) - 1, dict(lie=True, weapon=False))
    P[0, 8], P[0, 9] = P[1, 2], P[1, 4]; P[0, 16], P[0, 17] = P[1, 26], P[1, 20]; D = len(MO['Dodge_Forward']) - 1
    for k, t in enumerate((.18, .4, .7, 1)): P[0, 10 + k] = ('Dodge_Forward', round(D * t), dict(flow=.9, back=.3, air=(6, 15, 11, 2)[k]))
    A = MO['1H_Ranged_Aiming']; P[0, 14], P[0, 15] = ('1H_Ranged_Aiming', 0, dict(weapon=False)), ('1H_Ranged_Aiming', len(A) // 2, dict(weapon=False)); return P
_H = {}
def job(a):
    name, v = a
    if name not in _H: _H.clear(); _H[name] = HEROES[name]()
    H = _H[name]; out = {}; memo = {}
    for (sh, c), (clip, i, o) in pick_frames(name).items():
        key = (clip, i, repr(o))
        if key not in memo:
            f = MO[clip][i]; J = solve(f, H['R']); o = dict(o)
            if o.pop('lie', False):
                low = min(min(q[1] for q in J['leg' + s] + J['arm' + s]) for s in 'rl'); d = np.array([0, 16 - min(low, J['hips'][1], J['neck'][1]), 0]); mid = (J['neck'] + J['hips']) / 2; d = d - (mid[0], 0, mid[2]); J['hips'] = J['hips'] + d; J['neck'] = J['neck'] + d; [J.__setitem__(k, [q + d for q in J[k]]) for k in ('armr', 'arml', 'legr', 'legl')]
            else:
                ground(J, H['R'], o.pop('air', 0)); d = np.array([0, 0, float(o.pop('lunge', 0))]); J['hips'] = J['hips'] + d; J['neck'] = J['neck'] + d; [J.__setitem__(k, [q + d for q in J[k]]) for k in ('armr', 'arml', 'legr', 'legl')]
            if 'back' in o: o['sway'] = -np.array([math.sin(J['yaw']), 0, math.cos(J['yaw'])]) * o['back']
            if 'hang' in H['weapon'].get('l', ()) and not o.get('weapon', True): o.pop('weapon')
            memo[key] = compose(H, J, v, o).astype(np.uint8)
        out[sh, c] = memo[key]
    return out
def save(name, done, out):
    n = ORDER.index(name); nm = 'hero' + (f'_{n}' if n else '')
    for sh, tail in ((0, ''), (1, '_a')):
        o = np.zeros((8 * OUT, 30 * OUT, 6), np.uint8)
        for v, r in enumerate(done):
            for (k, c), a in r.items():
                if k != sh: continue
                o[v * OUT:v * OUT + OUT, c * OUT:c * OUT + OUT] = a
                if 0 < v < 4: o[(8 - v) * OUT:(9 - v) * OUT, c * OUT:c * OUT + OUT] = a[:, ::-1]
        im = Image.fromarray(o[..., :4], 'RGBA'); im.save(out / f'{nm}{tail}.webp', quality=92, alpha_quality=100, method=2, exact=True); al = o[..., 3]; L = lum(o[..., :3].astype(np.float32)); g = (o[..., 5] > 128) & (al > 90); c = (o[..., 4] > 128) & (al > 90) & ~g
        Image.fromarray(np.stack([c * 255, g * 255, np.where(al > 30, np.clip(L * np.where(g, 1.3, 1.7), 0, 255), 0)], -1).astype(np.uint8)).resize((15 * OUT, 4 * OUT), Image.BOX).save(out / f'{nm}{tail}_m.webp', quality=90, method=2)
        if not sh: im.crop((0, 0, 10 * OUT, 8 * OUT)).resize((5 * OUT, 4 * OUT), Image.LANCZOS).save(out / f'{nm}_s.webp', quality=92, alpha_quality=100, method=2, exact=True)
# 몸짓: 줄마다 (동작, 보는 쪽, 구간, 설정) 열 장씩
EMOTE = [('Dance_Loop', 0, (0, 1), {}), ('Cheer', 0, (0, 1), {}), ('Yes', 0, (0, 1), {}), ('Idle_FoldArms_Loop', 0, (0, 1), {}), ('Sit_Floor_Idle', 1, (0, 1), {}), ('Lie_Idle', 2, (0, 1), dict(lie=True, cape=False)), ('Consume', 0, (0, 1), {}), ('Farm_Harvest', 1, (0, 1), dict(cape=False))]
def emote(name):
    H = _H.setdefault(name, None) or HEROES[name](); o = np.zeros((len(EMOTE) * OUT, 10 * OUT, 6), np.uint8)
    for r, (clip, v, span, opt) in enumerate(EMOTE):
        slide = np.zeros(3); tries = 0; cut = 24 if clip == 'Sit_Floor_Idle' else 6; todo = list(enumerate(frames(clip, 10, clip.endswith(('Loop', 'Idle')), span)))
        while todo:
            k, f = todo.pop(0); Fs = [(0, f)] + todo if k == 0 else Fs
            J = solve(f, H['R'], .25); q = dict(opt, weapon=False, bare=name in ('raon', 'geuru'), flow=.12, wag=math.sin(k / 10 * math.tau))
            if clip == 'Dance_Loop': # 좌우로 흔들며 한 팔씩 번갈아 치켜든다
                t = k / 10 * math.tau; C = solve(MO['Cheer'][24], H['R'], 0); J['hips'] = J['hips'] + (9 * math.sin(t), -7 * abs(math.sin(t * 2)), 0); J['neck'] = J['neck'] + (15 * math.sin(t), -7 * abs(math.sin(t * 2)), 0); J['hyaw'] += .2 * math.sin(t)
                for s_, w in (('r', max(0, -math.sin(t)) ** .6), ('l', max(0, math.sin(t)) ** .6)):
                    A, B = J['arm' + s_], C['arm' + s_]; sh = A[0] + (15 * math.sin(t), -7 * abs(math.sin(t * 2)), 0); ua = unit(unit(A[1] - A[0]) * (1 - w) + (unit(B[1] - B[0]) + (0, .5, 0)) * w); fa = unit(unit(A[2] - A[1]) * (1 - w) + (unit(B[2] - B[1]) + (0, .8, 0)) * w); el = sh + ua * H['R']['arm'][0]; J['arm' + s_] = [sh, el, el + fa * H['R']['arm'][1]]; J['hand' + s_] = fa
            if clip in ('Yes', 'Consume'): # 손이 화면 쪽으로 누우면 사라져 보이므로 팔을 옆으로 펴서 잡는다
                t = k / 10 * math.tau; sh, e0, w0 = J['arml']; side = np.sign(sh[0] - J['neck'][0]) or 1; b = .5 - .5 * math.cos(t * 2)
                if clip == 'Yes': ua, fa = unit(np.array([side * .5, -.85, .2])), unit(np.array([side * (.42 - .2 * b), .9, .2])); J['neck'] = J['neck'] + (0, -5 * b, 0)
                else: q['top'] = 'l'; el = sh + unit(np.array([side * .42, -.5, .75])) * H['R']['arm'][0]; ua = unit(el - sh); to = J['neck'] + (side * 14, 20 - 12 * b, 30); fa = unit(np.append((to - el)[:2], 10)); J['neck'] = J['neck'] + (0, -2.5 * b, 0)
                el = sh + ua * H['R']['arm'][0]; J['arml'] = [sh, el, el + fa * H['R']['arm'][1]]; J['handl'] = fa
            if q.pop('lie', False): low = min(min(a[1] for a in J['leg' + s] + J['arm' + s]) for s in 'rl'); d = np.array([0, 34 - min(low, J['hips'][1], J['neck'][1]), 0]); mid = (J['neck'] + J['hips']) / 2; d = d - (mid[0], 0, mid[2])
            else: ground(J, H['R']); d = np.array([-J['hips'][0], (20 - J['hips'][1] + k % 1) if clip == 'Sit_Floor_Idle' else 0, -J['hips'][2]]) * (.3 if clip == 'Dance_Loop' else 1, 1, 1)
            d = d + slide; J['hips'] = J['hips'] + d; J['neck'] = J['neck'] + d; [J.__setitem__(a, [p + d for p in J[a]]) for a in ('armr', 'arml', 'legr', 'legl')]
            if 'hang' in H['weapon'].get('l', ()): q.pop('weapon')
            im = compose(H, J, v, q).astype(np.uint8); ys, xs = np.nonzero(im[..., 3] > 40); push = np.array([max(0, 6 - xs.min()) - max(0, xs.max() - OUT + 7), max(0, ys.max() - OUT + 1 + cut) - max(0, 6 - ys.min())]) # 칸 밖으로 잘리는 몸짓은 줄 전체를 옮겨 처음부터 다시 그린다
            if push.any() and tries < 9: tries += 1; slide = slide + np.array([push[0] * 1.15 + np.sign(push[0]) * 4, push[1] * 1.15 + np.sign(push[1]) * 4, 0]) * N / OUT; todo = list(Fs); continue
            o[r * OUT:r * OUT + OUT, k * OUT:k * OUT + OUT] = im
    return name, o
def save_emote(name, o, out):
    n = ORDER.index(name); nm = 'hero' + (f'_{n}' if n else '') + '_e'; Image.fromarray(o[..., :4], 'RGBA').save(out / f'{nm}.webp', quality=92, alpha_quality=100, method=2, exact=True); al = o[..., 3]; L = lum(o[..., :3].astype(np.float32)); c = (o[..., 4] > 128) & (al > 90)
    Image.fromarray(np.stack([c * 255, c * 0, np.where(al > 30, np.clip(L * 1.7, 0, 255), 0)], -1).astype(np.uint8)).resize((5 * OUT, len(EMOTE) * OUT // 2), Image.BOX).save(out / f'{nm}_m.webp', quality=90, method=2)
# ---- 낚시와 딴청: 칸마다 여덟 방향. 0 들기 1 뒤로 젖히기 2 휘두르기 3 던지기 4·5 기다리기 6 입질 7~10 감기 11·12 들어 올리기 13 눈 감기 14·15 두리번거리기
def rod_part():
    """손에 쥐는 낚싯대 손잡이와 감개. 나머지 대는 게임 안에서 이어 그린다"""
    a = np.zeros((120, 260, 6), np.float32); im = Image.new('RGBA', (1040, 480)); d = ImageDraw.Draw(im); k = lambda *q: [v * 4 for v in q]
    d.rounded_rectangle(k(20, 51, 130, 69), 30, (58, 34, 24, 255)); d.rounded_rectangle(k(23, 54, 127, 66), 22, (196, 142, 88, 255)); d.rectangle(k(26, 54, 124, 57), (226, 180, 122, 255)); [d.rectangle(k(x, 54, x + 2.5, 66), (150, 98, 58, 255)) for x in range(36, 124, 12)]
    d.rectangle(k(126, 53, 246, 67), (58, 34, 24, 255)); d.rectangle(k(126, 56, 246, 64), (140, 84, 48, 255)); d.rectangle(k(126, 56, 246, 58.5), (184, 122, 74, 255)); d.rectangle(k(122, 50, 134, 70), (70, 56, 40, 255)); d.rectangle(k(124, 52, 132, 68), (222, 184, 92, 255))
    d.rectangle(k(146, 64, 154, 76), (70, 60, 60, 255)); d.ellipse(k(134, 72, 166, 104), (44, 34, 36, 255)); d.ellipse(k(137, 75, 163, 101), (176, 186, 200, 255)); d.ellipse(k(143, 81, 157, 95), (92, 100, 118, 255)); d.ellipse(k(140, 77, 150, 84), (232, 238, 244, 255))
    a[..., :4] = np.asarray(im.resize((260, 120), Image.LANCZOS)); return Part(a, [((22, 60), (246, 60))])
ROD = rod_part(); HOLD = {} # (이름, 보는 쪽) → 칸마다 대 끝과 손의 자리(그림 화소)
def reach(J, R, s, to, bend):
    """어깨에서 to까지 팔을 뻗는다. bend: 팔꿈치가 나가는 쪽"""
    sh = J['arm' + s][0]; a, b = R['arm']; d = to - sh; L = np.clip(np.linalg.norm(d), 24, a + b - 1.5); u = unit(d); x = (a * a - b * b + L * L) / (2 * L); n = unit(bend - u * (bend @ u)); el = sh + u * x + n * math.sqrt(max(a * a - x * x, 0)); wr = sh + u * L; J['arm' + s] = [sh, el, wr]; J['hand' + s] = unit(wr - el)
#        대 각도, 손(옆, 어깨 기준 높이, 앞), 몸 기울기(앞), 무릎 굽힘, 앞발
CASTING = [(1.2, (24, -30, 42), .0, 2, 12), (2.3, (30, 34, 2), -.24, 7, 16), (1.05, (22, 22, 56), .18, 6, 22), (.38, (12, -20, 74), .32, 11, 28), (.62, (20, -58, 42), .03, 2, 12), (.64, (20, -56, 42), .02, 2, 12), (.28, (14, -34, 70), .26, 11, 22),
           (1.15, (22, -30, 38), -.20, 12, 22), (1.3, (26, -20, 30), -.30, 15, 24), (1.1, (22, -32, 40), -.20, 12, 22), (.9, (16, -42, 52), -.06, 8, 22), (1.0, (34, -58, 20), -.05, 0, 6), (1.05, (34, -55, 20), -.10, 5, 6)]
def fishing(a):
    name, v = a; H = _H.setdefault(name, None) or HEROES[name](); _H[name] = H; H['eyes'] = EYES[name]; R = H['R']; out = []; hold = []
    def pin(p): q = (Cam(v * math.pi / 4)(p)) / SS * OUT / N; return [round(float(q[0]) - OUT / 2, 1), round(OUT - float(q[1]), 1)]
    for c in range(16):
        if c >= 13:
            f = MO['Idle'][0 if c == 13 else 16]; J = solve(f, R); J['hyaw'] += {14: .62, 15: -.62}.get(c, 0); ground(J, R); o = dict(pole=True, low=.42, flow=.12, wag=0, blink=c == 13)
            out.append(compose(H, J, v, o).astype(np.uint8)); hold.append([0, 0, 0, 0]); continue
        lift, (hx, hy, hz), lean, knee, step = CASTING[c]; J = solve(MO['Unarmed_Idle'][0], R); J['yaw'] = J['pyaw'] = J['hyaw'] = 0.; J['hup'] = unit(np.array([0, 1, lean * .5])); up = unit(np.array([0, 1, lean])); hips = np.array([0, R['leg'] - knee, -lean * 40]); J['hips'] = hips; J['neck'] = hips + up * R['torso']; J['up'] = up
        for s, sg in (('r', -1), ('l', 1)):
            J['arm' + s] = [J['neck'] - up * R['drop'] + np.array([sg * R['shoulder'], 0, 0])] * 3; hp = hips + (sg * R['hipw'], 0, 0); ft = np.array([sg * (R['hipw'] + 7), R['sole'], step if s == 'l' else -step * .8]); d = ft - hp; A, B = R['legs']; L = min(np.linalg.norm(d), A + B - .5); u = unit(d); x = (A * A - B * B + L * L) / (2 * L); n = unit(np.array([sg * .25, 0, 1.]) - u * (np.array([sg * .25, 0, 1.]) @ u)); J['leg' + s] = [hp, hp + u * x + n * math.sqrt(max(A * A - x * x, 0)), hp + u * L]; J['toe' + s] = unit(np.array([sg * .2, -.62, .8]))
        D = unit(np.array([-.34 if c < 11 else -.5, math.sin(lift), math.cos(lift)])); S0 = J['neck'] - up * R['drop']; grip = S0 + np.array([-hx, hy, hz]); butt = grip - D * 34; end = grip + D * 62; rod = (butt - D * 6, end); wind = (c - 7) / 4 * math.tau
        reach(J, R, 'r', grip - D * 4, np.array([-1.3, -.7, -.3])); o = dict(weapon=False, flow=.2 + .5 * (c in (2, 3)) + .15 * (c in (7, 8, 9)), rod=rod, wag=math.sin(c))
        if c >= 11: w = J['arml'][0] + np.array([26, 92, 8.]); reach(J, R, 'l', w, np.array([1, .1, .2])); catch = J['arml'][2] + (0, 14, 0)
        else: q = butt + D * 4 if not 7 <= c <= 10 else grip + D * 12 + np.array([12, 9 * math.sin(wind) - 6, 9 * math.cos(wind)]); reach(J, R, 'l', q, np.array([1.4, -.7, -.2])); catch = grip
        if c in (1, 6, 7, 8): J['hyaw'] += .1
        ground(J, R); d = J['hips'] - hips; o['rod'] = (rod[0] + d, rod[1] + d)
        out.append(compose(H, J, v, o).astype(np.uint8)); hold.append(pin(o['rod'][1]) + pin(catch + d))
    return name, v, out, hold
def save_fishing(name, R, out):
    import json
    n = ORDER.index(name); nm = 'hero' + (f'_{n}' if n else '') + '_f'; o = np.zeros((8 * OUT, 16 * OUT, 6), np.uint8); hold = [None] * 8
    for _, v, fr, hd in R:
        hold[v] = hd
        if 0 < v < 4: hold[8 - v] = [[-a, b, -c, d] for a, b, c, d in hd]
        for c, a in enumerate(fr):
            o[v * OUT:v * OUT + OUT, c * OUT:c * OUT + OUT] = a
            if 0 < v < 4: o[(8 - v) * OUT:(9 - v) * OUT, c * OUT:c * OUT + OUT] = a[:, ::-1]
    Image.fromarray(o[..., :4], 'RGBA').save(out / f'{nm}.webp', quality=92, alpha_quality=100, method=2, exact=True); al = o[..., 3]; L = lum(o[..., :3].astype(np.float32)); g = (o[..., 5] > 128) & (al > 90); c = (o[..., 4] > 128) & (al > 90) & ~g
    Image.fromarray(np.stack([c * 255, g * 255, np.where(al > 30, np.clip(L * np.where(g, 1.3, 1.7), 0, 255), 0)], -1).astype(np.uint8)).resize((8 * OUT, 4 * OUT), Image.BOX).save(out / f'{nm}_m.webp', quality=90, method=2); (out / f'{nm}.json').write_text(json.dumps(hold, separators=(',', ':')))
if __name__ == '__main__':
    from multiprocessing import Pool
    names = sys.argv[1].split(',') if len(sys.argv) > 1 else ORDER; out = Path(sys.argv[2]) if len(sys.argv) > 2 else ROOT.parent / 'art'
    if sys.argv[3:] == ['emote']:
        with Pool(4) as p:
            for n, o in p.imap(emote, names): save_emote(n, o, out); print(n, 'emote', flush=True)
        sys.exit()
    if sys.argv[3:] == ['fish']:
        with Pool(4) as p:
            R = [p.map_async(fishing, [(n, v) for v in range(5)], 1) for n in names]
            for n, r in zip(names, R): save_fishing(n, r.get(), out); print(n, 'fish', flush=True)
        sys.exit()
    with Pool(4) as p:
        R = [p.map_async(job, [(n, v) for v in range(5)], 1) for n in names]
        for n, r in zip(names, R): save(n, r.get(), out); print(n, flush=True)
