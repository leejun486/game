"""풀·꽃·잎 도트 그림과 화면 장식을 만든다. 사용: python3 bake_art.py"""
import math, pathlib, random
import numpy as np
from scipy.ndimage import gaussian_filter
from PIL import Image, ImageDraw

ART = pathlib.Path(__file__).resolve().parent.parent / 'art'
hx = lambda h: tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)

# ── 풀과 꽃: 24칸짜리 8종. 풀잎은 회색조(색은 게임에서 입힘), 꽃머리는 알파 대신 파란 채널로 구분하지 않고 그대로 칠한다
def finish(im, k, name):
    """k배로 그린 것을 줄인다. 빈 곳에는 가까운 색을 채워 테두리에 검은 물이 들지 않게 한다"""
    a = np.array(im).astype(np.float32); h, w = a.shape[0] // k, a.shape[1] // k; A = a[..., 3:] / 255; f = lambda q: q.reshape(h, k, w, k, -1).mean((1, 3)); al = f(A); c = f(a[..., :3] * A)
    for r in (0, 2, 6, 20): b = [gaussian_filter(q, (r, r, 0)) if r else q for q in (c, al)]; out = b[0] / np.maximum(b[1], 1e-5) if r == 0 else np.where(al > 0.02, out, np.where(known, out, b[0] / np.maximum(b[1], 1e-5))); known = (b[1] > 0.02) if r == 0 else known | (b[1] > 0.02)
    Image.fromarray(np.clip(np.concatenate([out, al * 255], 2), 0, 255).astype(np.uint8)).save(ART / name)

def foliage():
    """풀과 꽃 열 칸. 붓으로 한 번에 그은 듯 끝이 뾰족한 잎"""
    N, K, Q = 128, 10, 8; im = Image.new('RGBA', (N * K * Q, N * Q)); d = ImageDraw.Draw(im); R = random.Random(4); U = R.uniform # 여덟 배로 그려 네 배로 줄인다(한 칸 256)
    def stroke(c, x, h, lean, w, col, y0=0.0, tip=0.0, bend=1.9, n=18):
        """(x, y0)에서 h만큼 솟아 lean만큼 휘는 잎 하나. col(t)는 높이에 따른 색"""
        P = [(x + lean * t ** bend, N - y0 - h * (t - 0.10 * abs(lean) / 40 * t * t)) for t in np.linspace(0, 1, n)]
        for a, ((x0, ya), (x1, yb)) in enumerate(zip(P, P[1:])):
            wa, wb = (w * (tip + (1 - tip) * (1 - (k / (n - 1)) ** 1.7)) * (0.75 + 0.25 * min(1, k / 4)) / 2 for k in (a, a + 1)); e = lambda px: min(c * N + N - 1.5, max(c * N + 1.5, c * N + px)); g = col(a / (n - 2))
            d.polygon([(e(x0 - wa) * Q, ya * Q), (e(x0 + wa) * Q, ya * Q), (e(x1 + wb) * Q, yb * Q - 2), (e(x1 - wb) * Q, yb * Q - 2)], fill=g); lt = tuple(min(255, int(v * 1.13)) for v in g[:3]) + (255,)
            if w > 3: d.polygon([(e(x0 - wa) * Q, ya * Q), (e(x0 - wa * 0.1) * Q, ya * Q), (e(x1 - wb * 0.1) * Q, yb * Q - 2), (e(x1 - wb) * Q, yb * Q - 2)], fill=lt) # 빛 받는 쪽
    def green(lo, hi): return lambda t: (int((lo + (hi - lo) * t) * 0.9), int(lo + (hi - lo) * t), int((lo + (hi - lo) * t) * 0.8), 255)
    def tuft(c, n, h0, h1, w=5.4):
        for i in range(n): k = i / n; stroke(c, U(14, 114), U(h0, h1) * (1.0 - 0.25 * k), U(-26, 26), U(w * 0.75, w * 1.2), green(R.randint(96, 124) + 14 * k, R.randint(196, 246)))
    for c in range(3): tuft(c, 40, 52 + c * 4, 96 + c * 12, 2.9)
    def petal(c, x, y, a, l, w, col): # 잎 모양 꽃잎
        ux, uy = math.cos(a), math.sin(a); P = [(x + ux * l * t - uy * w * s * math.sin(math.pi * t ** 0.8), y + uy * l * t + ux * w * s * math.sin(math.pi * t ** 0.8)) for s in (1, -1) for t in (np.linspace(0, 1, 9) if s > 0 else np.linspace(1, 0, 9))]; d.polygon([((c * N + min(N - 2, max(2, p))) * Q, q * Q) for p, q in P], fill=hx(col))
    def stalks(c, n, h0, h1, head, w=3.0):
        tuft(c, 16, 34, 70, 2.9)
        for i in range(n): x = 14 + (i + 0.5) / n * 100 + U(-5, 5); h = U(h0, h1); ln = U(-9, 9); stroke(c, x, h, ln, w, lambda t: (int(52 + 34 * t), int(96 + 44 * t), 44, 255), tip=0.6); head(c, x + ln, N - h, math.atan2(-h, ln * 1.9))
    def ear(cols): # 이삭처럼 달리는 꽃
        def f(c, x, y, a):
            for k in range(11):
                t = k / 10; l = 9.0 * (1 - 0.40 * t)
                for s in (-1, 1): petal(c, x + math.cos(a) * (t * 36 - 18), y + math.sin(a) * (t * 36 - 18), a + s * (0.55 - 0.3 * t), l * 0.8, 1.5, cols[min(len(cols) - 1, int(t * len(cols) * 0.8 + U(0, 1.1)))])
            petal(c, x + math.cos(a) * 15, y + math.sin(a) * 15, a, 10, 2.2, cols[-1])
        return f
    def daisy(cols, mid, n=7, r=10.5, w=3.4):
        def f(c, x, y, a):
            b = U(0, 1)
            for k in range(n): q = b + k / n * math.tau; petal(c, x, y, q, r * (0.82 + 0.18 * abs(math.cos(q))), w, cols[k % len(cols)])
            d.ellipse([(c * N + x - 3) * Q, (y - 3) * Q, (c * N + x + 3) * Q, (y + 3) * Q], fill=hx(mid))
        return f
    def reed(c, x, y, a): d.rounded_rectangle([(c * N + x - 4) * Q, (y - 12) * Q, (c * N + x + 4) * Q, (y + 16) * Q], 16, fill=hx('5c3420')); d.rounded_rectangle([(c * N + x - 3) * Q, (y - 10) * Q, (c * N + x - 0.5) * Q, (y + 13) * Q], 8, fill=hx('8a5632'))
    stalks(3, 9, 62, 100, ear(['a88a3c', 'cfae4e', 'e8cd6c', 'f8e79c'])); stalks(4, 6, 60, 100, ear(['56347c', '7c50a4', 'a676c4', 'cca4de'])); stalks(5, 5, 44, 84, daisy(['4c84d8', '70a8f0', 'a0ccff'], 'fff0a0')); stalks(6, 5, 44, 84, daisy(['ffffff', 'e8ecf4', 'd6deea'], 'f4c440', 9)); stalks(7, 5, 44, 84, daisy(['c83020', 'f05038', 'ff7850'], 'ffd060', 5, 10, 4.8)); stalks(8, 3, 96, 110, reed, 4.0)
    tuft(8, 6, 70, 104, 5.0); tuft(9, 9, 16, 32, 5.0); finish(im, Q // 2, 'foliage.png')

def leaves():
    """나무에 붙이는 잎 뭉치 네 칸. 밝기만 담고 색은 게임에서 입힌다"""
    N, K, Q = 128, 4, 4; im = Image.new('RGBA', (N * K * Q, N * Q)); d = ImageDraw.Draw(im); R = random.Random(9); U = R.uniform
    for c in range(K):
        pts = sorted(((64 + math.cos(a) * r, 64 + math.sin(a) * r) for a, r in ((U(0, math.tau), 48 * math.sqrt(R.random())) for _ in range(120 if c < 3 else 80))), key=lambda p: -p[1] + U(-9, 9))
        for x, y in pts:
            q = math.hypot(x - 64, y - 64); a = math.atan2(y - 50, x - 64) + U(-0.9, 0.9) * (1 if q > 26 else 3.4); x -= math.cos(a) * 7; y -= math.sin(a) * 7; l, w = (U(15, 22), U(4.2, 6.0)) if c < 3 else (U(20, 28), U(2.6, 3.6)); v = int(np.clip(134 + (80 - y) * 1.35 + U(-22, 22), 66, 240)); ux, uy = math.cos(a), math.sin(a)
            def leaf(s0, s1, g): P = [(x + ux * l * t - uy * w * s * math.sin(math.pi * t ** 0.75), y + uy * l * t + ux * w * s * math.sin(math.pi * t ** 0.75)) for s in (s0, s1) for t in (np.linspace(0, 1, 9) if s == s0 else np.linspace(1, 0, 9))]; d.polygon([((c * N + min(N - 2, max(2, p))) * Q, min(N - 2, max(2, q)) * Q) for p, q in P], fill=(g, g, g, 255))
            leaf(1.25, -1.25, int(v * 0.62)); leaf(1, -1, v); up = -1 if ux > 0 else 1; leaf(0, up, min(255, int(v * 1.14)))
    finish(im, Q, 'leaves.png')

# ── 금속 장식: 네 배로 그려 줄인다
S = 4
LO, MI, HI, INK = hx('5a3820'), hx('b98850'), hx('f2d49a'), hx('1c120e')
def canvas(w, h): i = Image.new('RGBA', (w * S, h * S)); return i, ImageDraw.Draw(i)
def done(i, name): i.resize((i.width // S, i.height // S), Image.LANCZOS).save(ART / name)
def circ(d, x, y, r, **k): d.ellipse([(x - r) * S, (y - r) * S, (x + r) * S, (y + r) * S], **k)
def poly(d, pts, **k): d.polygon([(x * S, y * S) for x, y in pts], **k)
def metal(im, cx, cy, r, w):
    """빛이 왼쪽 위에서 드는 금속 고리"""
    a = np.array(im); H, W = a.shape[:2]; y, x = np.mgrid[0:H, 0:W] / S; x = x - cx; y = y - cy; q = np.hypot(x, y)
    t = (q - (r - w)) / w; m = (t > 0) & (t < 1); ang = (-x - y) / (q + 1e-6) / 1.414
    prof = np.sin(np.clip(t, 0, 1) * math.pi); sh = np.clip(0.42 + 0.3 * prof + 0.28 * ang * (1 - 1.7 * np.clip(t, 0, 1)) + 0.05 * np.sin(np.arctan2(y, x) * 24), 0, 1)
    for k in range(3):
        c = np.where(sh < 0.5, LO[k] + (MI[k] - LO[k]) * sh * 2, MI[k] + (HI[k] - MI[k]) * (sh - 0.5) * 2); a[..., k] = np.where(m, c, a[..., k])
    a[..., 3] = np.where(m, 255, a[..., 3])
    for e in (r, r - w): z = np.abs(q - e) < 0.9; a[z] = INK
    return Image.fromarray(a)
def stud(d, x, y, r, c=MI): circ(d, x, y, r + 1.3, fill=INK); circ(d, x, y, r, fill=LO); circ(d, x - 0.4, y - 0.5, r * 0.78, fill=c); circ(d, x - r * 0.3, y - r * 0.35, r * 0.3, fill=HI)
def gem(d, x, y, r, c=MI, sx=0.72):
    poly(d, [(x, y - r - 2), (x + r * sx + 2, y), (x, y + r + 2), (x - r * sx - 2, y)], fill=INK); poly(d, [(x, y - r), (x + r * sx, y), (x, y + r), (x - r * sx, y)], fill=LO); poly(d, [(x, y - r), (x + r * sx * 0.2, y), (x, y + r), (x - r * sx, y)], fill=c); poly(d, [(x, y - r), (x, y - r * 0.1), (x - r * sx * 0.9, y)], fill=HI)

def portrait(n):
    # 초상화 틀 136x160, 중심 (68,80) 반지름 58
    i, d = canvas(136, 160); circ(d, 68, 80, 54, fill=hx('5c4a3c'))
    a = np.array(i); H, W = a.shape[:2]; y, x = np.mgrid[0:H, 0:W] / S; q = np.clip(np.hypot(x - 60, y - 60) / 80, 0, 1); m = a[..., 3] > 0
    for k, (c0, c1) in enumerate(zip(hx('e6d2a6'), hx('6e5a48'))): a[..., k] = np.where(m, c0 + (c1 - c0) * q, a[..., k])
    i = Image.fromarray(a); p = Image.open(ART / f'portrait{n}.png').convert('RGBA'); al = np.array(p)[..., 3] > 60; y0 = int(np.nonzero(al.any(1))[0][0]); w = 384 if n == '' else 300 if n in ('_2', '_6') else 250; y0 = max(0, y0 - 14); p = p.crop((192 - w // 2, y0, 192 + w // 2, y0 + w * 352 // 384)).resize((384, 352), Image.LANCZOS); p = p.resize((p.width * S // 4, p.height * S // 4), 1)
    lay = Image.new('RGBA', i.size); lay.paste(p.resize((int(p.width * 1.16), int(p.height * 1.16)), 1), (int(11 * S), int(30 * S))); mask = Image.new('L', i.size); ImageDraw.Draw(mask).ellipse([14 * S, 26 * S, 122 * S, 134 * S], fill=255)
    i.paste(lay, (0, 0), Image.fromarray(np.minimum(np.array(lay)[..., 3], np.array(mask)))); i = metal(i, 68, 80, 60, 9); d = ImageDraw.Draw(i)
    poly(d, [(40, 26), (54, 12), (68, 20), (82, 12), (96, 26), (82, 24), (68, 30), (54, 24)], fill=INK); poly(d, [(44, 24), (55, 15), (68, 23), (81, 15), (92, 24), (82, 21), (68, 27), (54, 21)], fill=MI); gem(d, 68, 13, 10, hx('e8c070'))
    stud(d, 9, 80, 4); stud(d, 127, 80, 4); gem(d, 68, 141, 18, LO, 1.25); poly(d, [(48, 141), (68, 125), (88, 141), (68, 157)], fill=hx('2a1a14')); done(i, f'ui_portrait{n}.png')

def ui():
    for n in [''] + [f'_{k}' for k in range(1, 8)]: portrait(n)
    # 막대 틀: 속은 비우고 게임에서 채운다
    for name, w, h in (('ui_bar_hp', 330, 36), ('ui_bar_mp', 226, 28)):
        i, d = canvas(w, h); e = h * 0.5
        out = [(0, 2), (w - e - 8, 2), (w - 8, h / 2), (w - e - 8, h - 2), (0, h - 2)]; poly(d, out, fill=INK); poly(d, [(0, 3.5), (w - e - 9, 3.5), (w - 10.5, h / 2), (w - e - 9, h - 3.5), (0, h - 3.5)], fill=MI); d.line([(0, 4.5 * S), ((w - e - 9) * S, 4.5 * S)], fill=HI, width=S); d.line([(0, (h - 4.5) * S), ((w - e - 9) * S, (h - 4.5) * S)], fill=LO, width=S)
        poly(d, [(0, 7), (w - e - 12, 7), (w - 16, h / 2), (w - e - 12, h - 7), (0, h - 7)], fill=INK)
        a = np.array(i); k = Image.new('L', i.size); ImageDraw.Draw(k).polygon([(x * S, y * S) for x, y in [(0, 8.5), (w - e - 13, 8.5), (w - 18, h / 2), (w - e - 13, h - 8.5), (0, h - 8.5)]], fill=255); z = np.array(k) > 0; a[z] = (20, 12, 12, 200); i = Image.fromarray(a); d = ImageDraw.Draw(i); gem(d, w - 7, h / 2, 6); done(i, name + '.png')
        Image.fromarray(np.where(z[..., None], 255, 0).astype(np.uint8).repeat(4, 2)).resize((w, h), Image.LANCZOS).save(ART / (name + '_fill.png'))
    # 지도 틀 312, 시계 틀 156
    i, d = canvas(312, 312); i = metal(i, 156, 156, 140, 15); d = ImageDraw.Draw(i)
    for k in range(32):
        a = k * math.tau / 32; circ(d, 156 + math.cos(a) * 132.5, 156 + math.sin(a) * 132.5, 1.6 if k % 4 else 0.1, fill=LO)
    for x, y in ((156, 23), (289, 156), (156, 289), (23, 156)): gem(d, x, y, 22, LO, 1.0); circ(d, x, y, 15, fill=INK); circ(d, x, y, 13.5, fill=MI); circ(d, x, y, 11, fill=hx('2a1a14'))
    for a in (0.785, 2.356, 3.927, 5.498): gem(d, 156 + math.cos(a) * 139, 156 + math.sin(a) * 139, 8)
    done(i, 'ui_map.png')
    i, d = canvas(156, 156); i = metal(i, 78, 78, 70, 10); d = ImageDraw.Draw(i); [stud(d, 78 + math.cos(a) * 65, 78 + math.sin(a) * 65, 3.2) for a in np.arange(8) * math.tau / 8]
    for k in range(5): a = k * math.tau / 5; circ(d, 26 + math.cos(a) * 8, 26 + math.sin(a) * 8, 7, fill=INK); circ(d, 26 + math.cos(a) * 8, 26 + math.sin(a) * 8, 5.8, fill=hx('ffe8ea'))
    circ(d, 26, 26, 4.5, fill=hx('f0b040')); done(i, 'ui_clock.png')
    # 지명판 268x48
    i, d = canvas(268, 48); f = lambda m: [(m, 24), (18 + m * 0.6, 4 + m), (250 - m * 0.6, 4 + m), (268 - m, 24), (250 - m * 0.6, 44 - m), (18 + m * 0.6, 44 - m)]
    poly(d, f(0), fill=INK); poly(d, f(1.6), fill=MI); poly(d, f(4.5), fill=INK); poly(d, f(5.8), fill=hx('33211a')); [poly(d, [(x, 24), (x + s * 9, 15), (x + s * 5, 24), (x + s * 9, 33)], fill=HI) for x, s in ((14, 1), (254, -1))]; done(i, 'ui_plate.png')
    # 기술 틀 128(중심 64, 반지름 48), 큰 틀 152(반지름 56)
    for name, sz, r, big in (('ui_skill', 128, 46, False), ('ui_skill_big', 152, 54, True)):
        i, d = canvas(sz, sz); c = sz / 2
        for a in (0, 1, 2, 3):
            t = a * math.pi / 2; n = r + (16 if big else 12); px = lambda ang, q: (c + math.cos(ang) * q, c + math.sin(ang) * q)
            poly(d, [px(t, n + 2), px(t + 0.2, r - 2), px(t - 0.2, r - 2)], fill=INK); poly(d, [px(t, n), px(t + 0.13, r), px(t - 0.13, r)], fill=HI)
        i = metal(i, c, c, r, 8); d = ImageDraw.Draw(i); [stud(d, c + math.cos(a) * (r - 4), c + math.sin(a) * (r - 4), 2.6) for a in (0.785, 2.356, 3.927, 5.498)]; done(i, name + '.png')
    i, d = canvas(112, 34); f = lambda m: [(m, 17), (13 + m * 0.6, 3 + m), (99 - m * 0.6, 3 + m), (112 - m, 17), (99 - m * 0.6, 31 - m), (13 + m * 0.6, 31 - m)]; poly(d, f(0), fill=INK); poly(d, f(1.5), fill=MI); poly(d, f(4), fill=hx('2a1a14')); done(i, 'ui_key.png')
    # 대화 틀(늘여 쓰는 96칸)
    i, d = canvas(96, 96); d.rectangle([0, 0, 96 * S, 96 * S], fill=INK); d.rectangle([2 * S, 2 * S, 94 * S - 1, 94 * S - 1], fill=MI); d.rectangle([3 * S, 3 * S, 94 * S - 1, 94 * S - 1], fill=LO); d.rectangle([4 * S, 4 * S, 92 * S - 1, 92 * S - 1], fill=MI); d.rectangle([7 * S, 7 * S, 89 * S - 1, 89 * S - 1], fill=INK); d.rectangle([9 * S, 9 * S, 87 * S - 1, 87 * S - 1], fill=hx('2b1b15'))
    [gem(d, x, y, 7, MI, 1) for x in (11, 85) for y in (11, 85)]; done(i, 'ui_panel.png')
    # 기술 그림 96
    def arrow(d, x, y, ang, L, tip='f0f4f8', w=4):
        u = (math.cos(ang), math.sin(ang)); v = (-u[1], u[0]); P = lambda a, b: (x + u[0] * a + v[0] * b, y + u[1] * a + v[1] * b)
        poly(d, [P(-L, -w / 2 - 1.5), P(L * .7, -w / 2 - 1.5), P(L * .7, w / 2 + 1.5), P(-L, w / 2 + 1.5)], fill=INK); poly(d, [P(-L, -w / 2), P(L * .7, -w / 2), P(L * .7, w / 2), P(-L, w / 2)], fill=hx('a8683c')); poly(d, [P(L * .55, -9), P(L * 1.15, 0), P(L * .55, 9)], fill=INK); poly(d, [P(L * .6, -6.5), P(L * 1.06, 0), P(L * .6, 6.5)], fill=hx(tip)); poly(d, [P(L * .6, 0), P(L * 1.06, 0), P(L * .6, 6.5)], fill=hx('98a8bc'))
        for s in (-1, 1): poly(d, [P(-L - 5, s * 7), P(-L + 8, s * 7), P(-L + 13, s * 1.5), P(-L, s * 1.5)], fill=hx('d23c38' if s < 0 else '962430'))
    def base(c0, c1):
        i, d = canvas(96, 96); a = np.array(i); y, x = np.mgrid[0:96 * S, 0:96 * S] / S; q = np.clip(np.hypot(x - 48, y - 40) / 52, 0, 1); m = np.hypot(x - 48, y - 48) < 47
        for k in range(3): a[..., k] = np.where(m, c0[k] + (c1[k] - c0[k]) * q, 0)
        a[..., 3] = m * 255; i = Image.fromarray(a); return i, ImageDraw.Draw(i)
    i, d = base(hx('4c6a58'), hx('101c1c')); [arrow(d, 48 + k * 13, 48 + k * 13, -0.8, 22) for k in (-1, 0, 1)]; done(i, 'ic_q.png')
    i, d = base(hx('8a3014'), hx('240a0c'))
    for c, s in (('c83418', 1), ('f47a20', .74), ('ffd050', .46)): poly(d, [(48 + (x - 48) * s, 84 + (y - 84) * s) for x, y in [(20, 70), (18, 50), (28, 34), (32, 46), (40, 14), (54, 34), (60, 22), (74, 46), (78, 64), (66, 84), (34, 84)]], fill=hx(c))
    arrow(d, 50, 48, -0.8, 25, 'fff4c0'); done(i, 'ic_r.png')
    i, d = base(hx('5a7a3a'), hx('0e1c12')); d.ellipse([16 * S, 64 * S, 80 * S, 84 * S], outline=hx('b4e860'), width=3 * S); [arrow(d, x, y, 1.57 + (x - 48) * 0.006, 19) for x, y in ((28, 36), (68, 36), (48, 50))]; done(i, 'ic_t.png')
    # 다른 일곱 캐릭터의 기술
    def blade(d, x, y, ang, L, c='e8f0fa', w=6):
        u = (math.cos(ang), math.sin(ang)); v = (-u[1], u[0]); P = lambda a, b: (x + u[0] * a + v[0] * b, y + u[1] * a + v[1] * b)
        poly(d, [P(-L * .35, -w - 2), P(L * .8, -w - 1), P(L * 1.15, 0), P(L * .8, w + 1), P(-L * .35, w + 2)], fill=INK); poly(d, [P(-L * .35, -w), P(L * .8, -w + 1), P(L * 1.05, 0), P(-L * .35, 0)], fill=hx(c)); poly(d, [P(-L * .35, 0), P(L * 1.05, 0), P(L * .8, w - 1), P(-L * .35, w)], fill=hx('98a8bc'))
        poly(d, [P(-L * .45, -w * 2.2), P(-L * .28, -w * 2.2), P(-L * .28, w * 2.2), P(-L * .45, w * 2.2)], fill=MI); poly(d, [P(-L * .9, -w * .6), P(-L * .45, -w * .6), P(-L * .45, w * .6), P(-L * .9, w * .6)], fill=hx('8a5434'))
    def sweep(d, x, y, r, a0, a1, c, w=9):
        n = 24; out = [(x + r * math.cos(a0 + (a1 - a0) * i / n), y + r * math.sin(a0 + (a1 - a0) * i / n)) for i in range(n + 1)]; inn = [(x + (r - w * math.sin(i / n * math.pi)) * math.cos(a0 + (a1 - a0) * i / n), y + (r - w * math.sin(i / n * math.pi)) * math.sin(a0 + (a1 - a0) * i / n)) for i in range(n + 1)]; poly(d, out + inn[::-1], fill=hx(c))
    def star(d, x, y, r, c='ffe070', n=5, k=.45, a=-math.pi / 2):
        for rr, cc in ((r + 2.5, INK), (r, hx(c))): poly(d, [(x + rr * (1 if i % 2 == 0 else k) * math.cos(a + i * math.pi / n), y + rr * (1 if i % 2 == 0 else k) * math.sin(a + i * math.pi / n)) for i in range(n * 2)], fill=cc)
    def flame(d, x, y, s, cs=('c83418', 'f47a20', 'ffd050')):
        for c, k in zip(cs, (1, .72, .42)): poly(d, [(x + px * s * k, y + 14 * s + (py - 14) * s * k) for px, py in [(-13, 4), (-9, -8), (-4, -2), (0, -20), (6, -8), (10, -12), (13, 4), (8, 14), (-8, 14)]], fill=hx(c))
    def leaf(d, x, y, r, a, c='7cc850'):
        u = (math.cos(a), math.sin(a)); v = (-u[1], u[0])
        for k, cc in ((1.18, INK), (1, hx(c))): poly(d, [(x + u[0] * r * k * t + v[0] * r * k * b, y + u[1] * r * k * t + v[1] * r * k * b) for t, b in ((-1, 0), (-.4, .42), (.3, .4), (1, 0), (.3, -.4), (-.4, -.42))], fill=cc)
    def hex_(d, x, y, r, c, c2): poly(d, [(x + (r + 2.5) * math.cos(i * math.pi / 3), y + (r + 2.5) * math.sin(i * math.pi / 3)) for i in range(6)], fill=INK); poly(d, [(x + r * math.cos(i * math.pi / 3), y + r * math.sin(i * math.pi / 3)) for i in range(6)], fill=hx(c)); poly(d, [(x, y)] + [(x + r * math.cos(i * math.pi / 3), y + r * math.sin(i * math.pi / 3)) for i in range(3, 6)], fill=hx(c2))
    NAVY, NIGHT, JADE, DARK, GREEN, EARTH, FOX = [(hx(a), hx(b)) for a, b in (('4a6ea8', '0e1830'), ('5a3c90', '120a26'), ('3c9080', '0a241e'), ('50507a', '0e0e18'), ('7aa850', '14260e'), ('9a7040', '241408'), ('a8502c', '280c0a'))]
    def T(n, k, bg, *f):
        i, d = base(*bg)
        for g in f: g(d)
        done(i, f'ic_{k}_{n}.png')
    T(1, 'q', NAVY, lambda d: sweep(d, 48, 48, 36, 0.4, 6.0, 'bfe6ff', 12), lambda d: blade(d, 46, 50, -0.8, 24))
    T(1, 'r', NAVY, lambda d: [sweep(d, 20 - k * 7, 48, 40, -0.7, 0.7, 'bfe6ff', 5) for k in (0, 1)], lambda d: (poly(d, [(36, 22), (78, 22), (78, 52), (57, 78), (36, 52)], fill=INK), poly(d, [(39, 25), (75, 25), (75, 51), (57, 73), (39, 51)], fill=hx('b4c2d0')), poly(d, [(57, 25), (75, 25), (75, 51), (57, 73)], fill=hx('7a8aa2')), star(d, 57, 45, 11)))
    T(1, 't', NAVY, lambda d: [sweep(d, 20 + k * 13, 48, 32, -1.05, 1.05, c, 13) for k, c in ((0, '5a9ce0'), (1, '9ad4ff'), (2, 'f0fcff'))])
    T(2, 'q', NIGHT, lambda d: [star(d, 48 + 29 * math.cos(a), 48 + 29 * math.sin(a), 8) for a in np.arange(8) * math.pi / 4], lambda d: star(d, 48, 48, 11, 'ffffff'))
    T(2, 'r', NIGHT, lambda d: [poly(d, [(12 + o, 10), (22 + o, 8), (62, 50), (50, 62)], fill=hx(c)) for o, c in ((0, 'c8602c'), (8, 'f4a040'))], lambda d: star(d, 58, 60, 21))
    T(2, 't', NIGHT, lambda d: d.ellipse([16 * S, 66 * S, 80 * S, 84 * S], outline=hx('c8a8ff'), width=3 * S), lambda d: [star(d, x, y, r) for x, y, r in ((30, 28, 10), (64, 24, 8), (48, 50, 13), (72, 52, 7), (24, 56, 6))])
    def lance(d, x, y, a, L): arrow(d, x, y, a, L, 'f0f6fa', 5)
    T(3, 'q', JADE, lambda d: [lance(d, 44, 48 + k * 19, 0, 27) for k in (-1, 1, 0)])
    T(3, 'r', JADE, lambda d: lance(d, 48, 40, 1.57, 27), lambda d: [sweep(d, 48, 62, 30 - k * 9, 0.35, 2.8, 'a8ffe0', 6) for k in (0, 1)])
    T(3, 't', JADE, lambda d: [sweep(d, 48, 48, r, a, a + 4.2, c, 8) for r, a, c in ((38, 0, '7ae0c0'), (27, 2, 'b8ffe4'), (16, 4, 'ffffff'))])
    T(4, 'q', DARK, lambda d: [star(d, x, y, r, 'd0d4e8', 4, .32, .3) for x, y, r in ((30, 62, 15), (50, 32, 15), (68, 62, 15))])
    T(4, 'r', DARK, lambda d: [poly(d, [(x - 15, 80), (x - 12, 42), (x, 34), (x + 12, 42), (x + 15, 80)], fill=c) or circ(d, x, 28, 11, fill=c) for x, c in ((34, hx('30305a')), (50, hx('181828')))], lambda d: [circ(d, x, 27, 2, fill=hx('ff6a6a')) for x in (46, 54)], lambda d: blade(d, 66, 58, -1.1, 18, w=4))
    T(4, 't', DARK, lambda d: sweep(d, 48, 48, 38, 0.3, 3.0, 'b8b0ff', 11), lambda d: sweep(d, 48, 48, 38, 3.44, 6.14, 'b8b0ff', 11), lambda d: blade(d, 44, 52, -0.8, 22, w=4), lambda d: blade(d, 52, 52, -2.34, 22, w=4))
    T(5, 'q', GREEN, lambda d: [([circ(d, x + 8 * math.cos(a), y + 8 * math.sin(a), 6, fill=hx(c)) for a in np.arange(5) * math.tau / 5], circ(d, x, y, 5, fill=hx('ffe070'))) for x, y, c in ((28, 62, 'ff9ac0'), (44, 30, 'ffffff'), (70, 50, 'ff9ac0'))])
    T(5, 'r', GREEN, lambda d: (poly(d, [(39, 20), (57, 20), (57, 39), (76, 39), (76, 57), (57, 57), (57, 76), (39, 76), (39, 57), (20, 57), (20, 39), (39, 39)], fill=INK), poly(d, [(42, 23), (54, 23), (54, 42), (73, 42), (73, 54), (54, 54), (54, 73), (42, 73), (42, 54), (23, 54), (23, 42), (42, 42)], fill=hx('c8ffb0'))), lambda d: leaf(d, 70, 26, 13, -0.8))
    T(5, 't', GREEN, lambda d: [poly(d, [(x - 7, 82), (x + o - 2, 50), (x + o * 2, t), (x + o + 5, 52), (x + 7, 82)], fill=hx(c)) for x, t, o, c in ((26, 26, 5, '2c6a30'), (70, 24, -5, '2c6a30'), (48, 12, 3, '4c9a3c'))], lambda d: [leaf(d, x, y, 9, a) for x, y, a in ((34, 52, -.5), (62, 46, -2.6), (56, 64, -.4), (40, 30, -2.5))])
    T(6, 'q', EARTH, lambda d: [sweep(d, 48, 68, r, math.pi * 1.05, math.pi * 1.95, c, 6) for r, c in ((40, 'c89858'), (29, 'f0c888'))], lambda d: (poly(d, [(44, 14), (52, 14), (52, 48), (44, 48)], fill=hx('8a5434')), poly(d, [(26, 44), (70, 44), (70, 72), (26, 72)], fill=INK), poly(d, [(29, 47), (67, 47), (67, 69), (29, 69)], fill=hx('98a4ac')), poly(d, [(44, 47), (52, 47), (52, 69), (44, 69)], fill=MI)))
    T(6, 'r', EARTH, lambda d: [hex_(d, 48 + x, 48 + y, 15, '7c8890', 'b8c4c8') for x, y in ((0, -27), (23, -13), (23, 14), (0, 27), (-23, 14), (-23, -13), (0, 0))])
    T(6, 't', EARTH, lambda d: (poly(d, [(8, 62), (26, 54), (38, 62), (54, 50), (68, 58), (90, 44), (84, 62), (66, 72), (52, 66), (36, 76), (24, 68)], fill=INK), poly(d, [(14, 62), (26, 57), (38, 66), (54, 54), (68, 62), (84, 50), (66, 68), (52, 62), (36, 72), (24, 64)], fill=hx('ffb050'))), lambda d: [hex_(d, x, y, r, '8a7460', 'c8ac88') for x, y, r in ((26, 38, 8), (48, 30, 10), (68, 32, 8))])
    T(7, 'q', FOX, lambda d: [flame(d, x, y, s) for x, y, s in ((28, 58, .95), (68, 58, .95), (48, 36, 1.1))])
    T(7, 'r', FOX, lambda d: (circ(d, 48, 50, 25, fill=INK), circ(d, 48, 50, 22, fill=hx('e6b042')), circ(d, 41, 42, 7, fill=hx('ffe9a0')), poly(d, [(28, 54), (68, 54), (68, 58), (28, 58)], fill=INK), circ(d, 48, 64, 4, fill=INK), circ(d, 48, 22, 6, fill=hx('d03a38'))), lambda d: [sweep(d, 48, 50, 38, a, a + 1, 'ffe0a0', 5) for a in (-.5, 2.64)])
    T(7, 't', FOX, lambda d: [flame(d, 48 + 28 * math.cos(a), 46 + 28 * math.sin(a), .58) for a in np.arange(7) * math.tau / 7], lambda d: star(d, 48, 48, 10, 'fff0c0', 4, .4))
    i = Image.new('RGBA', (10, 10)); d = ImageDraw.Draw(i); d.ellipse([0, 0, 9, 9], fill=hx('7a4a18')); d.ellipse([1, 1, 8, 8], fill=hx('e8aa3c')); d.rectangle([3, 2, 4, 6], fill=hx('fff0a8')); i.resize((20, 20), 0).save(ART / 'ic_gold.png')

foliage(); leaves(); ui()

def potion():
    i, d = canvas(72, 72); circ(d, 36, 36, 36, fill=hx('241a20')); circ(d, 36, 30, 26, fill=hx('3a2a34')); poly(d, [(30, 14), (42, 14), (42, 26), (54, 44), (50, 58), (22, 58), (18, 44), (30, 26)], fill=INK); poly(d, [(32, 16), (40, 16), (40, 27), (51, 45), (48, 55), (24, 55), (21, 45), (32, 27)], fill=hx('d8ecf0')); poly(d, [(26, 38), (46, 38), (51, 45), (48, 55), (24, 55), (21, 45)], fill=hx('e0404c')); poly(d, [(27, 41), (32, 41), (28, 52), (25, 52)], fill=hx('ff9a9c')); d.rectangle([30 * S, 10 * S, 42 * S, 16 * S], fill=hx('a8703c')); done(i, 'ic_potion.png')
potion()

def items():
    """가방 그림 24칸: 물고기 4, 재료 4, 요리 7"""
    im = Image.new('RGBA', (24 * 16, 24)); c = lambda h: hx(h)
    def put(i, f):
        q = Image.new('RGBA', (24, 24)); f(ImageDraw.Draw(q)); a = np.array(q); m = a[..., 3] > 0; e = np.zeros_like(m)
        for dy, dx in ((0, 1), (1, 0), (0, -1), (-1, 0)): e |= np.roll(m, (dy, dx), (0, 1))
        a[e & ~m] = hx('24140f'); im.paste(Image.fromarray(a), (i * 24, 0))
    def fish(body, back, belly, fin, n):
        def f(d):
            d.polygon([(6, 12), (2, 7), (2, 17)], fill=c(fin)); d.polygon([(10, 12 - n), (15, 12 - n), (12, 9 - n)], fill=c(fin)); d.polygon([(11, 11 + n), (15, 11 + n), (11, 14 + n)], fill=c(fin))
            d.ellipse([5, 12 - n, 21, 11 + n], fill=c(body)); d.chord([5, 12 - n, 21, 11 + n], 190, 350, fill=c(back)); d.chord([5, 12 - n, 21, 11 + n], 20, 160, fill=c(belly))
            for x in (9, 12, 15): d.point([(x, 11), (x + 1, 12)], fill=c(back))
            d.rectangle([18, 10, 19, 11], fill=c('1a1014')); d.point((18, 10), fill=c('ffffff'))
        return f
    def cat(d): fish('5a6a94', '3a4468', 'c0cce8', '4a5680', 5)(d); d.line([(21, 13), (23, 16)], fill=c('c0cce8')); d.line([(20, 15), (21, 18)], fill=c('c0cce8'))
    put(0, fish('b8ccd8', '7a98b0', 'f0f8fc', '8aa8bc', 4)); put(1, fish('d88848', 'a85a30', 'f8d8a0', 'b8603a', 6)); put(2, cat); put(3, fish('f4c440', 'c88a20', 'fff0a0', 'e89028', 6))
    def mush(d): d.rectangle([10, 12, 14, 20], fill=c('f4e4c4')); d.rectangle([13, 12, 14, 20], fill=c('d0b890')); d.chord([3, 3, 21, 21], 180, 360, fill=c('b8683c')); d.chord([5, 4, 17, 18], 180, 300, fill=c('dc9458')); [d.rectangle([x, y, x + 1, y + 1], fill=c('ffe8c0')) for x, y in ((8, 7), (14, 6), (17, 9))]
    def meat(d): d.line([(15, 15), (20, 20)], fill=c('f4ecdc'), width=3); d.rectangle([19, 18, 21, 20], fill=c('ffffff')); d.ellipse([3, 3, 17, 17], fill=c('a83c3c')); d.ellipse([4, 4, 14, 14], fill=c('d86058')); d.arc([5, 5, 14, 14], 180, 300, fill=c('ffc8b8'))
    def carrot(d): d.polygon([(9, 8), (17, 12), (4, 21)], fill=c('f08030')); d.polygon([(13, 10), (17, 12), (4, 21)], fill=c('c85a20')); d.line([(8, 13), (11, 14)], fill=c('ffb060')); [d.line([(13, 9), p], fill=c(k), width=2) for p, k in (((12, 2), '5f9a3c'), ((18, 3), '86b84c'), ((20, 8), '5f9a3c'))]
    def radish(d): d.ellipse([5, 8, 16, 20], fill=c('f6f0e4')); d.chord([5, 8, 16, 20], 300, 90, fill=c('d4ccc0')); d.chord([5, 8, 16, 20], 200, 330, fill=c('c8e0a0')); d.line([(8, 19), (5, 22)], fill=c('e4dccc')); [d.line([(11, 9), p], fill=c(k), width=2) for p, k in (((9, 2), '5f9a3c'), ((14, 2), '86b84c'), ((18, 5), '5f9a3c'))]
    put(4, mush); put(5, meat); put(6, carrot); put(7, radish)
    def grill(d): d.line([(3, 21), (21, 3)], fill=c('c89858'), width=2); d.ellipse([6, 7, 18, 17], fill=c('b06a30')); d.ellipse([7, 7, 16, 14], fill=c('e0a050')); [d.line([(x, 8), (x - 2, 15)], fill=c('6a3418')) for x in (10, 13, 16)]; d.polygon([(6, 14), (2, 13), (6, 19)], fill=c('b06a30')); d.point((16, 10), fill=c('1a1014'))
    def bowl(soup, hi, bits, rim='8a5a3a'):
        def f(d):
            d.chord([2, 4, 21, 22], 0, 180, fill=c(rim)); d.chord([2, 4, 14, 21], 60, 180, fill=c('b88050')); d.ellipse([2, 8, 21, 17], fill=c('d8a870')); d.ellipse([4, 9, 19, 16], fill=c(soup)); d.arc([4, 9, 19, 16], 180, 300, fill=c(hi))
            for (x, y, w, h), k in bits: d.rectangle([x, y, x + w, y + h], fill=c(k))
            d.line([(8, 5), (9, 2)], fill=c('f0f4f8')); d.line([(14, 5), (15, 2)], fill=c('f0f4f8'))
        return f
    put(8, grill); put(9, bowl('8a4a28', 'c88048', [((7, 10, 5, 3), 'e8a058'), ((13, 11, 3, 2), 'f6f0e4')])); put(10, bowl('6a3a28', 'a86848', [((6, 10, 3, 2), 'c85a50'), ((11, 12, 3, 2), 'e0b080'), ((14, 10, 3, 2), 'c85a50'), ((9, 9, 2, 1), '7fb048')]))
    put(11, bowl('e8c878', 'fff0b0', [((7, 11, 2, 2), 'f08030'), ((12, 10, 2, 2), 'fffaf0'), ((15, 12, 1, 1), '5f9a3c'), ((10, 13, 2, 1), 'b8683c')])); put(12, bowl('d0402c', 'ff8a5a', [((7, 10, 5, 3), '7a88b0'), ((13, 12, 2, 1), 'f08030'), ((15, 10, 1, 1), '86b84c')]))
    put(13, bowl('f0b83c', 'fff4b0', [((6, 9, 9, 4), 'ffd860'), ((7, 9, 5, 1), 'fff8d0'), ((15, 11, 2, 1), 'd84a3a'), ((11, 14, 3, 1), '5f9a3c')], 'c84a3a')); put(14, bowl('2a2024', '4a3c40', [((8, 11, 3, 2), '140c10'), ((13, 10, 2, 2), '5a4a48')]))
    im.save(ART / 'items.png')
items()
