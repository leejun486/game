"""풀·꽃·잎 도트 그림과 화면 장식을 만든다. 사용: python3 bake_art.py"""
import math, pathlib, random
import numpy as np
from PIL import Image, ImageDraw

ART = pathlib.Path(__file__).resolve().parent.parent / 'art'
hx = lambda h: tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)

# ── 풀과 꽃: 24칸짜리 8종. 풀잎은 회색조(색은 게임에서 입힘), 꽃머리는 알파 대신 파란 채널로 구분하지 않고 그대로 칠한다
def foliage():
    N, K = 24, 10; im = Image.new('RGBA', (N * K, N)); px = im.load(); R = random.Random(4)
    def put(c, x, y, col):
        if 0 <= x < N and 0 <= y < N: px[c * N + x, y] = col
    def blade(c, x, h, lean, lo, hi, w=1):
        for i in range(h):
            t = i / max(1, h - 1); g = lo + (hi - lo) * t; xx = int(round(x + lean * t * t))
            for k in range(w if t < 0.75 else 1): put(c, xx + k, N - 1 - i, (int(g * 0.9), int(g), int(g * 0.8), 255))
    for c in range(3): # 풀
        for _ in range(11): blade(c, R.randint(2, N - 4), R.randint(8, 13 + c * 3), R.uniform(-4, 4), R.randint(105, 140), R.randint(205, 255), R.choice([1, 2, 2]))
    def stalks(c, n, hmin, hmax, head):
        for _ in range(6): blade(c, R.randint(3, N - 4), R.randint(5, 9), R.uniform(-3, 3), 110, 215, 1)
        for i in range(n):
            x = int((i + 0.5) / n * (N - 4)) + R.randint(1, 3); h = R.randint(hmin, hmax)
            for j in range(h): px[c * N + x, N - 1 - j] = (52 + j * 3, 96 + j * 4, 44, 255)
            head(c, x, N - 1 - h)
    def spike(cols):
        def f(c, x, y):
            for j in range(-3, 4):
                for i in range(-1, 2):
                    if abs(i) == 1 and (j == -3 or R.random() < 0.25): continue
                    put(c, x + i, y + j, hx(cols[min(len(cols) - 1, max(0, (3 - j) * len(cols) // 7 + R.randint(-1, 0)))]))
        return f
    def daisy(cols, mid):
        def f(c, x, y):
            for i, j in ((-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (1, -1), (-1, 1), (1, 1)):
                if i * j == 0 or R.random() < 0.6: put(c, x + i, y + j, hx(R.choice(cols)))
            put(c, x, y, hx(mid))
        return f
    stalks(3, 5, 11, 18, spike(['a88a3c', 'cfae4e', 'e8cd6c', 'f8e79c']))
    stalks(4, 5, 11, 18, spike(['56347c', '7c50a4', 'a676c4', 'cca4de']))
    stalks(5, 4, 9, 15, daisy(['4c84d8', '70a8f0', 'a0ccff'], 'fff0a0'))
    stalks(6, 4, 9, 15, daisy(['ffffff', 'e8ecf4', 'd0d8e8'], 'f4c440'))
    stalks(7, 4, 9, 16, daisy(['c02c34', 'e84c44', 'ff7c60'], 'ffd860'))
    for i in range(7): # 갈대
        x = R.randint(2, N - 4); h = R.randint(13, 18); blade(8, x, h, R.uniform(-2, 2), 90, 200)
        if i % 2: [put(8, x + a, N - 1 - h - j, hx(['4c2c1c', '70442a'][a])) for j in range(-1, 4) for a in range(2)]
    for _ in range(5): blade(9, R.randint(4, N - 6), R.randint(5, 8), R.uniform(-5, 5), 80, 190, 3) # 넓은 잎
    im.save(ART / 'foliage.png')

def leaves():
    N, K = 32, 4; im = np.zeros((N, N * K, 4), np.uint8); R = random.Random(9)
    for c in range(K):
        n = 46 if c < 3 else 30
        pts = []
        for _ in range(n):
            a, r = R.uniform(0, math.tau), 12 * math.sqrt(R.random()); pts.append((15 + math.cos(a) * r, 15 + math.sin(a) * r))
        pts.sort(key=lambda p: -p[1])
        for i, (x, y) in enumerate(pts): # 작은 네모 잎을 아래부터 겹친다
            w, h = R.choice([(3, 3), (4, 3), (3, 4), (4, 4)]) if c < 3 else R.choice([(2, 5), (5, 2), (2, 4)])
            v = int(np.clip(120 + (20 - y) * 5 + R.randint(-28, 28), 62, 255)); x0, y0 = int(x), int(y)
            for yy in range(y0, min(N, y0 + h)):
                for xx in range(x0, min(N, x0 + w)):
                    e = v - 34 if yy == y0 + h - 1 else v
                    im[yy, c * N + xx] = (e, e, e, 255)
    Image.fromarray(im).save(ART / 'leaves.png')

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

def ui():
    # 초상화 틀 136x160, 중심 (68,80) 반지름 58
    i, d = canvas(136, 160); circ(d, 68, 80, 54, fill=hx('5c4a3c'))
    a = np.array(i); H, W = a.shape[:2]; y, x = np.mgrid[0:H, 0:W] / S; q = np.clip(np.hypot(x - 60, y - 60) / 80, 0, 1); m = a[..., 3] > 0
    for k, (c0, c1) in enumerate(zip(hx('e6d2a6'), hx('6e5a48'))): a[..., k] = np.where(m, c0 + (c1 - c0) * q, a[..., k])
    i = Image.fromarray(a); p = Image.open(ART / 'portrait.png'); p = p.resize((p.width * S, p.height * S), 0)
    lay = Image.new('RGBA', i.size); lay.paste(p.resize((int(p.width * 1.16), int(p.height * 1.16)), 0), (int(11 * S), int(30 * S))); mask = Image.new('L', i.size); ImageDraw.Draw(mask).ellipse([14 * S, 26 * S, 122 * S, 134 * S], fill=255)
    i.paste(lay, (0, 0), Image.fromarray(np.minimum(np.array(lay)[..., 3], np.array(mask)))); i = metal(i, 68, 80, 60, 9); d = ImageDraw.Draw(i)
    poly(d, [(40, 26), (54, 12), (68, 20), (82, 12), (96, 26), (82, 24), (68, 30), (54, 24)], fill=INK); poly(d, [(44, 24), (55, 15), (68, 23), (81, 15), (92, 24), (82, 21), (68, 27), (54, 21)], fill=MI); gem(d, 68, 13, 10, hx('e8c070'))
    stud(d, 9, 80, 4); stud(d, 127, 80, 4); gem(d, 68, 141, 18, LO, 1.25); poly(d, [(48, 141), (68, 125), (88, 141), (68, 157)], fill=hx('2a1a14')); done(i, 'ui_portrait.png')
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
    i = Image.new('RGBA', (10, 10)); d = ImageDraw.Draw(i); d.ellipse([0, 0, 9, 9], fill=hx('7a4a18')); d.ellipse([1, 1, 8, 8], fill=hx('e8aa3c')); d.rectangle([3, 2, 4, 6], fill=hx('fff0a8')); i.resize((20, 20), 0).save(ART / 'ic_gold.png')

foliage(); leaves(); ui()

def potion():
    i, d = canvas(72, 72); circ(d, 36, 36, 36, fill=hx('241a20')); circ(d, 36, 30, 26, fill=hx('3a2a34')); poly(d, [(30, 14), (42, 14), (42, 26), (54, 44), (50, 58), (22, 58), (18, 44), (30, 26)], fill=INK); poly(d, [(32, 16), (40, 16), (40, 27), (51, 45), (48, 55), (24, 55), (21, 45), (32, 27)], fill=hx('d8ecf0')); poly(d, [(26, 38), (46, 38), (51, 45), (48, 55), (24, 55), (21, 45)], fill=hx('e0404c')); poly(d, [(27, 41), (32, 41), (28, 52), (25, 52)], fill=hx('ff9a9c')); d.rectangle([30 * S, 10 * S, 42 * S, 16 * S], fill=hx('a8703c')); done(i, 'ic_potion.png')
potion()
