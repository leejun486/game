#!/usr/bin/env python3
"""마을 사람 여덟 명의 그림(tools/painted/npc_*.webp, 다섯 방향)을 여덟 방향 × 여덟 칸 그림으로 만든다. 숨쉬기와 고갯짓은 게임의 셰이더가 맡는다.
칸: 0 가만히 1 눈 감기 2 말하기 3 손 반쯤 들기 4 손 들기 5 손 들고 말하기 6 손 들고 눈 감기 7 웃으며 말하기.  실행: python3 tools/paint_folk.py [이름,이름] [나갈 폴더]"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as nd
import paint_rig as R
from paint_rig import N, SS, OUT, FOOT, ROOT
CELL = 384; COLS = 8
# 키(결과 화소), 눈, 입(x, y, 반너비), 팔(윗단, 팔꿈치, 손끝, 굵기)
P = {
'elder': dict(cuff=590, tall=314, eyes=[[(158, 322.6, 13, 9), (216, 322.6, 13, 9)], [(603, 322.6, 13, 9), (646, 322, 10, 9)], [(1026, 322.6, 8, 9)]], mouth=[], arm=[((300, 440), (318, 520), (318, 640), 46), ((475, 440), (465, 530), (488, 640), 48), ((925, 450), (915, 540), (935, 650), 52)]),
'bori': dict(cuff=530, tall=322, eyes=[[(164.5, 278, 18, 14), (228, 278, 18, 14)], [(609, 278, 16, 14), (657, 278, 10, 14)], [(1019, 278, 9, 14)]], mouth=[(196, 314, 9), (633, 314, 8), (1027, 314, 5)], arm=[((300, 430), (310, 500), (320, 625), 40), ((500, 430), (482, 500), (475, 625), 42), ((945, 430), (935, 490), (975, 620), 46)]),
'smith': dict(tall=338, eyes=[[(163, 256, 14, 8), (214, 256, 14, 8)], [(595, 255, 13, 8), (631, 255, 8, 8)], [(997, 256, 8, 9)]], mouth=[(189, 303, 9), (621, 302, 7), (1008, 303, 5)], arm=[((315, 420), (325, 480), (320, 620), 42), ((455, 420), (455, 480), (465, 620), 46), ((915, 420), (910, 490), (950, 625), 46)]),
'dalrae': dict(cuff=585, tall=318, eyes=[[(153, 295, 17, 15), (220, 295, 17, 15)], [(593, 290, 16, 15), (641, 290, 10, 15)], [(1001, 288, 8, 14)]], mouth=[(183, 332, 9), (617, 326, 8), (1014, 323, 5)], arm=[((290, 480), (300, 525), (310, 635), 36), ((495, 480), (480, 525), (480, 625), 38), ((940, 480), (935, 540), (955, 640), 38)]),
'sori': dict(cuff=592, tall=258, eyes=[[(151, 345, 17, 14), (214, 345, 17, 14)], [(592, 345, 16, 14), (644, 345, 11, 14)], [(1015, 345, 9, 15)]], mouth=[(182, 379, 10), (618, 379, 8), (1027, 376, 5)], arm=[((270, 490), (290, 560), (296, 635), 33), ((500, 490), (490, 560), (488, 635), 34), ((950, 490), (945, 560), (965, 640), 36)]),
'haru': dict(cuff=620, tall=308, eyes=[[(142, 343, 16, 13), (200.6, 343, 16, 13)], [(587, 343, 15, 13), (635, 343, 10, 13)], [(1009, 343, 9, 13)]], mouth=[(173, 378, 10), (611, 377, 8), (1018, 377, 5)], arm=[((265, 525), (280, 575), (280, 665), 32), ((490, 520), (480, 575), (485, 665), 34), ((950, 520), (955, 580), (965, 670), 34)]),
'dodam': dict(cuff=565, tall=308, eyes=[[(149, 317, 16, 14), (212, 317, 16, 14)], [(590.6, 315, 15, 14), (640, 315, 10, 14)], [(1007, 315, 8, 14)]], mouth=[(180, 354, 10), (613, 353, 8), (1014, 352, 5)], arm=[((285, 470), (302, 530), (312, 630), 31), ((485, 470), (478, 530), (477, 630), 36), ((955, 470), (950, 530), (960, 630), 36)]),
'mulsae': dict(cuff=587, tall=312, eyes=[[(152, 346.5, 15, 10), (214, 346, 15, 10)], [(603, 346, 14, 10), (652, 346, 9, 10)], [(1036, 348, 8, 10)]], mouth=[(180, 393, 8), (631, 393, 7), (1047, 393, 4)], arm=[((295, 525), (305, 570), (308, 650), 34), ((495, 520), (480, 570), (485, 650), 38), ((955, 530), (955, 570), (965, 660), 38)]),
}
DIR = [(.42, -1), (.62, -.72), (.9, -.5)] # 든 손이 가리키는 쪽
def cut(name):
    """배경을 걷어 낸 그림(알파를 곱한 RGB + 알파)과 다섯 사람의 자리"""
    im = np.asarray(Image.open(ROOT / 'painted' / f'npc_{name}.webp').convert('RGB')).astype(np.float32); bg = np.median(im[:60], (0, 1)); d = np.abs(im - bg).max(2); flat = nd.uniform_filter(d, 5) < 7; lab, n = nd.label(flat & (d < 14)); size = np.r_[0, nd.sum(lab > 0, lab, range(1, n + 1))]; out = (size > 34)[lab]; out = nd.binary_dilation(out, iterations=2) & (d < 26) | out
    solid = nd.binary_opening(~out, iterations=1); lab, n = nd.label(solid); size = np.r_[0, nd.sum(solid, lab, range(1, n + 1))]; big = [i for i in range(1, n + 1) if size[i] > 15000]; solid = np.isin(lab, big); box = sorted([b for i, b in enumerate(nd.find_objects(lab), 1) if i in big], key=lambda b: b[1].start)
    core = nd.binary_erosion(solid, iterations=2); rim = solid & ~nd.binary_erosion(solid, iterations=7); pale = solid & ~core & (np.abs(im - bg).max(-1) < 90) | rim & (im.max(-1) - im.min(-1) < 26) & (im.min(-1) > 120) & (np.abs(im - bg).max(-1) < (26 if name in ('elder', 'mulsae') else 60)); core &= ~nd.binary_dilation(pale); im = R.near(im, core, pale); al = np.clip(nd.gaussian_filter(solid.astype(np.float32), .8), 0, 1) * (nd.binary_dilation(solid)); im = R.near(im, core, nd.binary_dilation(solid, iterations=2) & ~solid); return im, al, box, lab
def say(q, x, y, w):
    """벌린 입"""
    q = q.copy(); Y, X = np.mgrid[:q.shape[0], :q.shape[1]].astype(float); s = q[int(y - 9):int(y - 5), int(x - 3):int(x + 4), :3].reshape(-1, 3).mean(0); k = np.clip((1.05 - np.hypot((X - x) / (w + 5), (Y - y) / 5)) * 6, 0, 1)[..., None]; q[..., :3] = q[..., :3] * (1 - k) + s * k; h = w * .8; top = y - 2
    d = np.maximum(np.hypot((X - x) / w, np.maximum(Y - top, 0) / h), np.where(Y < top, 1 + (top - Y) / 2, 0)); k = np.clip((1.12 - d) * 6, 0, 1)[..., None]; q[..., :3] = q[..., :3] * (1 - k) + np.array([62, 28, 30.]) * k; k = np.clip((.84 - d) * 6, 0, 1)[..., None]; c = np.where((Y > top + h * .5)[..., None], np.array([226, 122, 112.]), np.array([146, 52, 52.])); q[..., :3] = q[..., :3] * (1 - k) + c * k; return q
def one(a):
    name, v = a; D = P[name]; im, al, box, lab = cut(name); b = box[v]; k = D['tall'] / (box[0][0].stop - box[0][0].start) * N / OUT * SS; me = lab == lab[b][lab[b] > 0][0]; me = nd.binary_dilation(me, iterations=3); q = np.dstack([im, al * 255 * me]).astype(np.float32); feet = b[0].stop; x0, x1 = b[1].start - 30, b[1].stop + 30; low = nd.binary_dilation(al[feet - 60:feet] > .5)[:, max(b[1].start, 0):b[1].stop].any(0); xs = np.nonzero(low)[0] + b[1].start; cx = (xs.min() + xs.max()) / 2 if v != 2 else (b[1].start * .5 + b[1].stop * .5 + (xs.min() + xs.max()) / 2) / 2
    def put(layers): # 그림을 두 배 눈금 판에 올리고 주인공과 같은 먹선과 명암을 입힌다
        can = R.blank()
        for L, dark in layers: R.lay(can, L, dark=dark, form=.16 if dark == 0 else .1)
        raw = can[..., :4].copy(); o = R.finish(can); a = np.stack([np.asarray(Image.fromarray(raw[..., c]).resize((OUT, OUT), Image.LANCZOS)) for c in range(4)], -1); c0 = a[..., :3] * 255 / np.maximum(a[..., 3:], 1); w = np.clip((a[..., 3:] - 200) / 55, 0, 1) * .62; o[..., :3] = o[..., :3] * (1 - w) + np.clip(c0, 0, 255) * .97 * w; m = (OUT - CELL) // 2; return o[OUT - CELL:, m:m + CELL, :4].astype(np.uint8)
    def big(z): # z: 알파를 곱하지 않은 RGBA
        o = R.blank(); f = z.copy(); f[..., :3] *= f[..., 3:] / 255; a0 = np.array([cx, feet]); T = np.array([N / 2 * SS, (FOOT + 14) * SS]); M = 1 / k; s = .5 * M if M > 1 else 0; f = np.dstack([nd.gaussian_filter(f[..., c], s) if s else f[..., c] for c in range(4)]); off = a0 - T * M
        for c in range(4): o[..., c] = nd.affine_transform(f[..., c], [M, M], (off[1], off[0]), output_shape=(N * SS, N * SS), order=1)
        return o
    base = big(q)
    if v > 2: f0 = put([(base, 0)]); return name, v, [f0] * COLS
    eye = lambda z: R.shut(z, D['eyes'][v]); mo = D['mouth'][v] if D['mouth'] else None; talk = lambda z: say(z, *mo) if mo else z
    # 팔 떼기
    S, E, H, r = D['arm'][v]; S, E, H = (np.array(p, float) for p in (S, E, H)); Y, X = np.mgrid[:q.shape[0], :q.shape[1]].astype(float)
    def seg(A, B): d = B - A; t = np.clip(((X - A[0]) * d[0] + (Y - A[1]) * d[1]) / (d @ d), 0, 1); return np.hypot(X - A[0] - d[0] * t, Y - A[1] - d[1] * t)
    u = (H - E) / np.linalg.norm(H - E); along = (X - E[0]) * u[0] + (Y - E[1]) * u[1]; rr = r * (1 - .28 * np.clip(along / np.linalg.norm(H - E), 0, 1)) if 'cuff' in D else r * (1 - .2 * np.clip(along / np.linalg.norm(H - E), 0, 1)); solid = q[..., 3] > 128; ink = im.max(-1) < 74; line = np.minimum(seg(S, E), seg(E, H)); reg = (line < rr) & (Y > S[1] - r * .3) & solid
    if 'cuff' in D: skin = (im[..., 0] > 120) & (im[..., 0] - im[..., 2] > 34) & (im[..., 1] > im[..., 0] * .58) & (im[..., 1] < im[..., 0] * .93) & (im[..., 2] > im[..., 1] * .58); low = Y > D['cuff'] + 6; hnd = nd.binary_closing(reg & low & skin, iterations=3); hnd = R.largest(nd.binary_opening(hnd, iterations=2)) & reg; reg = reg & ~low | nd.binary_dilation(hnd, iterations=5) & solid & (low | (Y > D['cuff'] - 6))
    seed = (line < r * .4) & solid & reg; wall = nd.binary_closing(ink, iterations=1) & reg; L, n = nd.label(nd.binary_opening(reg & ~wall, iterations=1)); ids = np.unique(L[seed & (L > 0)]); arm = nd.binary_dilation(np.isin(L, ids), iterations=5) & reg; arm = nd.binary_fill_holes(arm | seed); arm = R.largest(nd.binary_opening(arm, iterations=3) & solid)
    fore = arm & (along > -r * .55); gone = nd.binary_dilation(fore & (along > r * .25), iterations=4) & (Y > E[1] - r * .5); body = q.copy() # 팔꿈치 아래만 움직인다
    if v < 2: # 몸 바깥의 손은 지우고, 치마와 겹친 곳만 옷으로 메운다
        side = np.sign(H[0] - cx); free = solid & ~nd.binary_dilation(arm, iterations=3); rows = np.nonzero(gone.any(1))[0]; ya, yb = rows[0], min(rows[-1] + 3, feet - 1)
        def edge(y):
            x = int(cx)
            while 0 < x + side < q.shape[1] - 1 and free[int(y), int(x + side)]: x += int(side)
            return x
        ea, eb = edge(ya), edge(yb); e = ea + (eb - ea) * (Y - ya) / max(yb - ya, 1); inner = (X - e) * side <= 0; fill = gone & inner; body[..., 3][gone & ~inner] = 0; fill |= nd.binary_dilation(gone, iterations=3) & inner & ink
    else: fill = gone & solid
    ok = solid & (line > r * 1.12) & ~nd.binary_dilation(gone | arm, iterations=3) & ~ink & (Y > E[1] - 10); ii = nd.distance_transform_edt(~ok, sampling=(4, 1), return_distances=False, return_indices=True); g = im.copy(); g[fill] = im[ii[0][fill], ii[1][fill]]
    if v == 2: # 옆모습은 손 아래 치맛자락의 세로 주름을 그대로 끌어 올린다. 옷이 짧은 사람은 앞쪽 천에서 가져온다
        rows = np.nonzero(fill.any(1))[0]; yb = rows[-1] + 5
        if name in ('haru', 'dodam', 'mulsae'): c = ok & (Y > E[1] + 12) & (Y < H[1] - 4) & (X > H[0] - 4) & (X < H[0] + 60); tone = im[c]; b_ = tone @ np.array([-.4, .1, .3]) if name != 'haru' else tone[:, 1] - tone[:, 0] * .9; tone = np.median(tone[b_ >= np.median(b_)], 0); sh = 1 - .10 * np.sin((X - H[0]) / 7.) ** 4 - .10 * np.clip((Y - H[1] + 30) / 40, 0, 1); g[fill] = (tone * sh[..., None])[fill]
        else: ys = np.clip(yb + (yb - Y) * .12, yb, yb + 14).astype(int); col = np.dstack([nd.gaussian_filter(im[..., c], (3, 1)) for c in range(3)]); g[fill] = col[ys, X.astype(int)][fill]
    sm = np.dstack([nd.gaussian_filter(g[..., c], (7, 3)) for c in range(3)]); body[..., :3] = np.where(fill[..., None], sm, body[..., :3]); body[..., 3][fill] = 255; body[..., 3] = np.minimum(body[..., 3], nd.gaussian_filter((body[..., 3] > 128).astype(np.float32), .8) * 255 * 1.02)
    lb, n = nd.label(body[..., 3] > 90); sz = np.r_[0, nd.sum(lb > 0, lb, range(1, n + 1))]; body[..., 3][nd.binary_dilation((sz < 2500)[lb] & (lb > 0), iterations=2) & ~nd.binary_dilation((sz >= 2500)[lb], iterations=1)] = 0 # 떨어져 남은 부스러기
    z = np.dstack([im, np.where(fore, q[..., 3], 0) * np.clip(nd.gaussian_filter(fore.astype(np.float32), 1) * 1.4, 0, 1), np.zeros(im.shape[:2]), np.zeros(im.shape[:2])]).astype(np.float32); part = R.Part(z, [(S, E), (E, H)], soft=r * .9); to = lambda p: (np.asarray(p, float) - (cx, feet)) * k + np.array([N / 2, FOOT + 14]) * SS
    def hand(raise_, wob=0.):
        u0 = R.unit(H - E); u1 = R.unit(np.array(DIR[v], float)); a0, a1 = np.arctan2(u0[1], u0[0]), np.arctan2(u1[1], u1[0]); da = (a1 - a0 + np.pi) % (2 * np.pi) - np.pi; a = a0 + da * raise_ + wob; l = np.linalg.norm(H - E) * (1 - .12 * raise_); G = E + np.array([np.cos(a), np.sin(a)]) * l; o = R.blank(); part.draw(o, [(to(S), to(E)), (to(E), to(G))], k, k); return o
    B = lambda f: big(f(body)); I = lambda z: z
    return name, v, [put([(base, 0)]), put([(big(eye(q)), 0)]), put([(big(talk(q)), 0)]), put([(B(talk), 0), (hand(.55), .3)]), put([(B(I), 0), (hand(1), .3)]), put([(B(talk), 0), (hand(.88, .12), .3)]), put([(B(eye), 0), (hand(1), .3)]), put([(big(talk(eye(q))), 0)])]
def save(name, rows, out):
    o = np.zeros((8 * CELL, COLS * CELL, 4), np.uint8)
    for _, v, fr in rows:
        for c, a in enumerate(fr):
            o[v * CELL:v * CELL + CELL, c * CELL:c * CELL + CELL] = a
            if 0 < v < 4: o[(8 - v) * CELL:(9 - v) * CELL, c * CELL:c * CELL + CELL] = a[:, ::-1]
    Image.fromarray(o, 'RGBA').save(out / f'{name}.webp', quality=93, alpha_quality=100, method=2, exact=True)
if __name__ == '__main__':
    from multiprocessing import Pool
    names = sys.argv[1].split(',') if len(sys.argv) > 1 else list(P); out = Path(sys.argv[2]) if len(sys.argv) > 2 else ROOT.parent / 'art'
    with Pool(4) as p:
        W = [p.map_async(one, [(n, v) for v in range(5)], 1) for n in names]
        for n, r in zip(names, W): save(n, r.get(), out); print(n, flush=True)
