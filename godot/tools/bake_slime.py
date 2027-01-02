"""속이 비치는 방울 몬스터 두 가지(moss 풀빛, slime 물빛)를 손그림처럼 그린다. 사용: python3 bake_slime.py
칸 240, 가로 여덟 자세(서기 2, 뛰기 4, 웅크리기, 덮치기) × 세로 여덟 방향"""
import math, random
import numpy as np
from scipy.ndimage import gaussian_filter
from PIL import Image, ImageDraw
from bake_sprites import ART, JOBS
N, Q = 240, 3; W = N * Q
POSES = JOBS['slime'][1]
LOOK = {'moss': dict(deep=(34, 62, 14), mid=(84, 124, 26), lite=(168, 196, 62), rim=(206, 226, 110), line=(40, 34, 16), strand=[(52, 92, 20), (122, 156, 40), (176, 192, 74), (38, 70, 18)], iris=(46, 126, 196), iris2=(140, 214, 246)),
        'slime': dict(deep=(14, 54, 104), mid=(36, 112, 172), lite=(120, 200, 234), rim=(190, 240, 252), line=(18, 30, 62), strand=[(30, 92, 150), (84, 170, 214), (150, 220, 244), (20, 70, 128)], iris=(70, 74, 170), iris2=(160, 170, 246))}
sm = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
def cell(c, d, p):
    sq, bob, lean = p.get('sq', 1.0), p.get('bob', 0), p.get('lean', 0); th = d * math.pi / 4; yy, xx = np.mgrid[0:W, 0:W].astype(np.float32); cx = W * 0.5; base = W - (11 + bob * 120) * Q; H = 128 * sq * Q; A = 82 / math.sqrt(sq) * Q
    dx = math.sin(th) * lean * 14 * Q; up = (base - yy) / H; x = (xx - cx - dx * np.clip(up, 0, 1)) / A; y = up * 2 - 1
    # 아래가 퍼진 둥근 몸
    wob = 1 + 0.10 * np.clip(-y, 0, 1) ** 1.5; r = (np.abs(x / wob) ** 2.25 + np.abs(np.where(y < 0, y * 1.0, y)) ** np.where(y < 0, 3.6, 2.1)); f = r ** 0.5; inside = f < 1; col = np.zeros((W, W, 3), np.float32); k = lambda n: np.array(c[n], np.float32)
    lo = sm(0.9, -0.9, y); g = sm(0.25, 1.0, f); t = np.clip(0.30 + 0.60 * lo - 0.25 * sm(0, 1, y), 0, 1)[..., None]; col = k('deep') * (1 - t) + k('mid') * t; glow = (np.exp(-(((x - 0.25) / 0.62) ** 2 + ((y + 0.48) / 0.42) ** 2)))[..., None]; col = col * (1 - glow * 0.62) + k('lite') * glow * 0.62
    im = Image.fromarray(np.clip(col, 0, 255).astype(np.uint8)).convert('RGBA'); R = random.Random(5); lay = Image.new('RGBA', im.size); D = ImageDraw.Draw(lay) # 속에 비치는 풀잎
    for i in range(90):
        a = R.uniform(0, math.tau); z = math.cos(a + th); px = math.sin(a + th) * R.uniform(0.2, 0.95) * A + cx; h = R.uniform(0.25, 0.85) * H * (0.7 + 0.3 * z); by = base - R.uniform(0, 0.25) * H; ln = R.uniform(-0.25, 0.45) * A; w = R.uniform(1.6, 3.4) * Q; s = c['strand'][i % 4]; P = [(px + ln * q ** 1.8, by - h * q) for q in np.linspace(0, 1, 9)]
        for j in range(8): ww = max(1, int(w * (1 - j / 8))); D.line([P[j], P[j + 1]], fill=s + (int(120 + 50 * z),), width=ww)
    a = np.array(lay.filter(__import__('PIL.ImageFilter', fromlist=['x']).GaussianBlur(Q * 0.7))).astype(np.float32); al = a[..., 3:] / 255 * (1 - g[..., None] * 0.6); col = np.array(im)[..., :3] * (1 - al) + a[..., :3] * al
    # 테두리 빛, 어두운 가장자리
    edge = sm(0.72, 0.90, f) * sm(1.0, 0.93, f); col += (k('rim') - col) * (edge * (0.25 + 0.55 * sm(-0.2, -0.9, y) + 0.35 * sm(0.0, 1.0, -x * 0.6 + y * 0.8)))[..., None] * 0.75; col *= (1 - 0.38 * sm(0.55, 0.85, f) * sm(0.92, 0.80, f))[..., None]
    hi = np.exp(-(((x * 0.86 + y * 0.5 - 0.02 + 0.30) / 0.34) ** 2 + ((-x * 0.5 + y * 0.86 - 0.86) / 0.085) ** 2)) ; hi = sm(0.45, 0.62, hi); col += (255 - col) * (hi * 0.90)[..., None]; h2 = sm(0.5, 0.7, np.exp(-(((x + 0.66) / 0.055) ** 2 + ((y - 0.12) / 0.10) ** 2))); col += (255 - col) * (h2 * 0.8)[..., None]
    im = Image.fromarray(np.dstack([np.clip(col, 0, 255), inside * 255]).astype(np.uint8)); D = ImageDraw.Draw(im)
    def tri(z): return z > 0.12
    for s in (-1, 1): # 눈
        q = th + s * 0.40; z = math.cos(q)
        if not tri(z): continue
        ex = cx + math.sin(q) * A * 0.84 + dx * 0.4; ey = base - H * 0.40; w = 15.5 * Q * (0.35 + 0.65 * z); h = 19 * Q * (0.9 + 0.1 * sq); o = Q * 2.2; E = lambda a, b, u, v, f: D.ellipse([a - u, b - v, a + u, b + v], fill=f)
        E(ex, ey, w + o, h + o, c['line']); E(ex, ey, w, h, (244, 250, 252)); m = math.sin(th) * 2.5 * Q; E(ex + m, ey + 1.5 * Q, w * 0.80, h * 0.84, c['iris']); E(ex + m, ey + 7 * Q, w * 0.58, h * 0.46, c['iris2']); E(ex + m, ey - 1 * Q, w * 0.42, h * 0.50, (20, 24, 40)); E(ex + m - w * 0.28, ey - h * 0.38, w * 0.30, h * 0.24, (255, 255, 255)); E(ex + m + w * 0.34, ey + h * 0.36, w * 0.13, h * 0.11, (255, 255, 255))
    z = math.cos(th)
    if tri(z): mx = cx + math.sin(th) * A * 0.86; my = base - H * 0.235; D.arc([mx - 8 * Q * z, my - 8 * Q, mx + 8 * Q * z, my + 4 * Q], 20, 160, fill=c['line'], width=int(2.4 * Q))
    # 머리 위 나뭇가지와 이슬, 새잎
    def limb(P, w0, w1, colr):
        n = len(P) - 1
        for j in range(n): w = w0 + (w1 - w0) * j / n; D.line([P[j], P[j + 1]], fill=colr, width=max(1, int(w))); D.ellipse([P[j][0] - w / 2, P[j][1] - w / 2, P[j][0] + w / 2, P[j][1] + w / 2], fill=colr)
    tx, ty = cx + dx, base - H + 4 * Q; cs = math.cos(th); sw = 1.0 if abs(cs) > 0.5 else 0.72
    br = [[(tx, ty), (tx + 1 * Q, ty - 13 * Q), (tx, ty - 24 * Q)], [(tx, ty - 20 * Q), (tx - 15 * Q * sw, ty - 30 * Q), (tx - 27 * Q * sw, ty - 30 * Q)], [(tx, ty - 21 * Q), (tx + 14 * Q * sw, ty - 31 * Q), (tx + 25 * Q * sw, ty - 36 * Q)]]
    for g_, c_ in ((4.5, c['line']), (0, (112, 72, 40))):
        for P in br: limb(P, (8 if P is br[0] else 5.5) * Q + g_ * Q, 3.4 * Q + g_ * Q, c_)
    for (ax, ay), s in (((tx - 27 * Q * sw, ty - 30 * Q), 7), ((tx + 25 * Q * sw, ty - 36 * Q), 6)):
        D.ellipse([ax - (s + 2) * Q, ay - (s + 2) * Q, ax + (s + 2) * Q, ay + (s + 2) * Q], fill=c['line']); D.ellipse([ax - s * Q, ay - s * Q, ax + s * Q, ay + s * Q], fill=(150, 214, 232)); D.ellipse([ax - s * .65 * Q, ay - s * .7 * Q, ax - s * .05 * Q, ay - s * .1 * Q], fill=(255, 255, 255))
    lf = lambda o, g_, f_: D.polygon([(tx + o * (4 * math.sin(math.pi * t) * s + 0) * Q + o * t * 15 * Q, ty - 24 * Q - t * 17 * Q + s * 5.5 * math.sin(math.pi * t) * Q * g_) for s in (1, -1) for t in (np.linspace(0, 1, 9) if s > 0 else np.linspace(1, 0, 9))], fill=f_)
    for o in (-1, 1): lf(o, 1.5, c['line']); lf(o, 0.95, (140, 190, 60))
    a = np.array(im).astype(np.float32); al = a[..., 3] / 255; big = np.clip(gaussian_filter(al, 1.0 * Q) * 9, 0, 1) # 먹선
    rgb = np.where(al[..., None] > 0.5, a[..., :3], np.array(c['line'], np.float32)); o = np.dstack([rgb * big[..., None], big * 255]).reshape(N, Q, N, Q, 4).mean((1, 3)); o[..., :3] /= np.maximum(o[..., 3:] / 255, 1e-3); o[o[..., 3] < 2, :3] = c['line']; return np.clip(o, 0, 255).astype(np.uint8)
if __name__ == '__main__':
    for n, c in LOOK.items(): Image.fromarray(np.concatenate([np.concatenate([cell(c, d, p) for p in POSES], 1) for d in range(8)], 0)).save(ART / f'{n}.webp', quality=92, alpha_quality=100, method=4, exact=True)
