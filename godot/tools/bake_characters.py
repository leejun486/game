"""고를 수 있는 캐릭터의 게임용 그림(art/hero_1~7.png, 초상화)을 만든다. 파일 이름을 주면 모아 보는 그림도 저장한다.
사용: python3 bake_characters.py [저장할파일.png]"""
import sys
from multiprocessing import Pool
from PIL import ImageDraw, ImageFont
from bake_sprites import *
import bake_sprites as B

MAT.update({'navy': ramp('101c3c', '1e3464', '345690', '6488bc'), 'violet': ramp('301848', '54307c', '8050b0', 'b488dc'), 'night': ramp('14141e', '262838', '3c4056', '5e647c'), 'silver': ramp('6c7494', 'a0a8c4', 'd0d6e8', 'ffffff'),
            'blond': ramp('8c5c20', 'c4923c', 'eccb6c', 'fff0b0'), 'foxy': ramp('7c3414', 'b85a20', 'e88a3c', 'f8b870'), 'rose': ramp('7c2448', 'b4446c', 'e07898', 'f8b0c4'), 'jade': ramp('0c4038', '1c7058', '40a880', '90dcb0')})

# 몸에 붙는 것은 z(몸 기울기), 머리에 붙는 것은 hz만큼 앞으로 민다
def mv(L, z): return [(k, a + V(0, 0, z), b + V(0, 0, z) if k == 'c' else b, o, m) for k, a, b, o, m in L]
def axis(d): # y축이 d를 향하는 회전
    y = V(*d) / np.linalg.norm(d); x = np.cross(y, V(0, 0, 1) if abs(y[2]) < 0.9 else V(1, 0, 0)); x /= np.linalg.norm(x); return np.stack([x, y, np.cross(x, y)], 1)
def cape(m): return [cap((0, 0.98, -0.16), (0, 0.34, -0.3), 0.17, 0.3, m), cap((-0.16, 0.98, -0.12), (-0.24, 0.3, -0.3), 0.1, 0.12, m), cap((0.16, 0.98, -0.12), (0.24, 0.3, -0.3), 0.1, 0.12, m)]
def skirt(m, trim): return [ell((0, 0.66 - i * 0.05, 0), (0.25 + i * 0.013, 0.07, 0.23 + i * 0.013), m) for i in range(10)] + [ell((math.sin(a) * 0.34, 0.19, math.cos(a) * 0.32), (0.09, 0.05, 0.09), trim) for a in np.arange(12) * math.tau / 12]
def pony(m): return [ell((0, 1.56, -0.3), (0.11, 0.11, 0.1), 'red'), cap((0, 1.56, -0.36), (0, 1.2, -0.58), 0.13, 0.11, m), cap((0, 1.2, -0.58), (0, 0.78, -0.5), 0.11, 0.03, m)]
def longhair(m): return [cap((0, 1.3, -0.2), (0, 0.78, -0.27), 0.26, 0.19, m), cap((-0.25, 1.3, 0), (-0.27, 0.92, 0.04), 0.09, 0.05, m), cap((0.25, 1.3, 0), (0.27, 0.92, 0.04), 0.09, 0.05, m)]
def pauldron(m): return [ell((s * 0.27, 0.95, 0), (0.15, 0.12, 0.16), m) for s in (-1, 1)]
def ears(m): return [q for s in (-1, 1) for q in (cap((s * 0.18, 1.6, -0.02), (s * 0.26, 1.92, -0.04), 0.13, 0.03, m), cap((s * 0.185, 1.63, 0.07), (s * 0.25, 1.82, 0.04), 0.07, 0.02, 'linen'))]
# 무기: 쥔 손 h에서 d 쪽으로 뻗는다
def sword(h, d, L=0.92):
    h, d = V(*h), V(*d) / np.linalg.norm(d); g = h + d * 0.1; x = np.cross(d, V(0, 1, 0) if abs(d[1]) < 0.8 else V(1, 0, 0)); x /= np.linalg.norm(x)
    return [cap(g, h + d * L, 0.055, 0.03, 'w:steel'), cap(g - x * 0.15, g + x * 0.15, 0.04, 0.04, 'gold'), cap(h, h - d * 0.12, 0.035, 0.035, 'leather')]
def shield(c): x, y, z = c; return [ell((x, y, z), (0.08, 0.3, 0.26), 'navy'), ell((x - 0.05, y, z), (0.06, 0.2, 0.17), 'steel'), ell((x - 0.09, y, z), (0.05, 0.08, 0.08), 'gold')]
def staff(h, d, lo=0.55, hi=0.78):
    h, d = V(*h), V(*d) / np.linalg.norm(d); t = h + d * hi; x = axis(d)[:, 0]
    return [cap(h - d * lo, t, 0.032, 0.032, 'wood'), ell(t + d * 0.15, (0.13, 0.13, 0.13), 'w:wind'), cap(t - x * 0.1, t + x * 0.1, 0.035, 0.035, 'gold')]
def spear(h, d, lo, hi):
    h, d = V(*h), V(*d) / np.linalg.norm(d); t = h + d * hi
    return [cap(h - d * lo, t, 0.032, 0.032, 'wood'), cap(t, t + d * 0.34, 0.085, 0.01, 'w:steel'), ell(t - d * 0.05, (0.07, 0.07, 0.07), 'red'), cap(t - d * 0.09, t - d * 0.26 + V(0.04, -0.06, 0), 0.05, 0.02, 'red')]
def dagger(h, d): h, d = V(*h), V(*d) / np.linalg.norm(d); return [cap(h, h + d * 0.44, 0.045, 0.015, 'w:steel'), ell(h, (0.07, 0.06, 0.06), 'gold')]
def hammer(h, d, lo, hi):
    h, d = V(*h), V(*d) / np.linalg.norm(d); t = h + d * hi; R = axis(d)
    return [cap(h - d * lo, t, 0.034, 0.034, 'wood'), rbox(t, (0.24, 0.15, 0.16), 0.03, 'w:rock', R), rbox(t, (0.06, 0.17, 0.18), 0.02, 'gold', R)]
def basket(x, y, z): return [rbox((x, y, z), (0.15, 0.1, 0.13), 0.03, 'w:straw'), ell((x - 0.04, y + 0.12, z), (0.08, 0.07, 0.08), 'leafC'), ell((x + 0.06, y + 0.12, z - 0.02), (0.06, 0.06, 0.06), 'rose')]

HX = (0.3, 0.57) # 가만히 있을 때 오른손
CROWN = [ell((math.sin(a) * 0.32, 1.57, math.cos(a) * 0.3 - 0.05), (0.07, 0.06, 0.07), ('rose', 'leafC', 'sun')[i % 3]) for i, a in enumerate(np.arange(12) * math.tau / 12)]
WITCH = [ell((0, 1.56, -0.02), (0.56, 0.05, 0.56), 'c:violet'), ell((0, 1.6, -0.02), (0.34, 0.06, 0.34), 'gold'), cap((0, 1.58, -0.02), (0.02, 1.92, -0.06), 0.31, 0.16, 'c:violet'), cap((0.02, 1.92, -0.06), (0.2, 2.12, -0.16), 0.15, 0.03, 'c:violet')]
HELM = [ell((0, 1.5, -0.03), (0.35, 0.2, 0.33), 'steel'), ell((0, 1.47, -0.03), (0.37, 0.05, 0.35), 'gold')] + [q for s in (-1, 1) for q in (cap((s * 0.33, 1.55, -0.03), (s * 0.5, 1.65, -0.03), 0.085, 0.065, 'horn'), cap((s * 0.5, 1.65, -0.03), (s * 0.54, 1.88, -0.03), 0.065, 0.01, 'horn'))]
HOOD = [ell((0, 1.44, -0.07), (0.355, 0.32, 0.33), 'night'), ell((0, 1.17, 0.12), (0.25, 0.1, 0.19), 'red'), cap((0, 1.66, -0.16), (0, 1.62, -0.42), 0.16, 0.03, 'night')]
TAIL = [cap((0, 0.55, -0.25), (0.12, 0.66, -0.58), 0.11, 0.18, 'foxy'), cap((0.12, 0.66, -0.58), (0.2, 1.02, -0.72), 0.18, 0.05, 'linen')]

def wear(body, head, arms):
    """arms(동작, 오른손) → 무기. 동작은 0 평소, 2.4 내지르기, 1 거두기. 구르거나 낚시할 때는 무기를 거둔다"""
    def f(pose, z, hz):
        out = mv(body, z * 0.5) + mv(head, hz)
        if 'roll' in pose or 'fish' in pose: return out
        k = pose.get('shoot', 0); return out + arms(k, V(*HX, 0.07 - pose.get('arm', 0) * 0.2), V(-HX[0], HX[1], 0.07 + pose.get('arm', 0) * 0.2))
    return f
# 동작별 손 위치: [오른손, 왼손]
CUT = {2.4: [(0.1, 0.88, 0.44), (-0.28, 0.72, 0.12)], 1: [(-0.2, 0.74, 0.36), (-0.3, 0.7, 0.05)]}
CAST_ = {2.4: [(0.2, 1.0, 0.42), (-0.16, 0.95, 0.4)], 1: [(0.24, 0.86, 0.3), (-0.24, 0.8, 0.26)]}
JAB = {2.4: [(0.14, 0.86, 0.34), (-0.02, 0.86, 0.5)], 1: [(0.28, 0.8, 0.02), (0.06, 0.84, 0.34)]}
TWO = {2.4: [(0.16, 0.92, 0.46), (-0.16, 0.8, 0.46)], 1: [(0.4, 0.8, 0.2), (-0.4, 0.8, 0.2)]}
SMASH = {2.4: [(0.07, 0.72, 0.42), (-0.05, 0.8, 0.34)], 1: [(0.12, 0.9, 0.38), (-0.04, 0.86, 0.34)]}
def H(k, D): return D[k][0]
CAST = [
    ('해온', '숲 궁수', B.HERO),
    ('라온', '성문 검사', dict(body='c:steel', hem='navy', hair='hairR', sleeve='c:steel', scarf='red', hands=CUT, extra=wear(cape('red') + pauldron('c:steel') + [cap((0, 0.94, 0.2), (0, 0.66, 0.24), 0.07, 0.05, 'navy')], [],
        lambda k, r, l: (sword(r, (0.03, 0.62, 0.78)) + shield(l + V(-0.1, 0.13, 0.04))) if not k else sword(H(k, CUT), (-0.15, 0.12, 1) if k > 2 else (-1, -0.1, 0.45)) + shield((-0.4, 0.78, 0.1))))),
    ('미르', '별밤 마법사', dict(body='c:violet', hem='gold', hair='silver', sleeve='c:violet', hands=CAST_, extra=wear(skirt('c:violet', 'gold'), longhair('silver') + WITCH,
        lambda k, r, l: staff(r + V(0.08, 0, 0.05), (0, 1, 0)) if not k else staff(H(k, CAST_), (0, 0.72, 0.7) if k > 2 else (0, 0.95, 0.3), 0.6, 0.62)))),
    ('하늬', '바람 창잡이', dict(body='c:jade', hem='linen', hair='hairB', sleeve='linen', scarf='sun', hands=JAB, extra=wear([], pony('hairB'),
        lambda k, r, l: spear(r + V(0.06, 0, 0.06), (0, 1, 0), 0.54, 1.28) if not k else spear(H(k, JAB), (-0.06, 0.03, 1), 0.8 if k > 2 else 0.6, 0.72 if k > 2 else 0.8)))),
    ('그루', '그림자 도적', dict(body='c:night', hem='leather', hair='night', streak='night', sleeve='c:night', scarf='red', hands=TWO, extra=wear(cape('c:night'), HOOD,
        lambda k, r, l: (dagger(r, (0.05, 0.35, 0.95)) + dagger(l, (-0.05, 0.35, 0.95))) if not k else dagger(TWO[k][0], (-0.35, 0.1, 1) if k > 2 else (0.8, 0.1, 0.6)) + dagger(TWO[k][1], (0.35, 0, 1) if k > 2 else (-0.8, 0.1, 0.6))))),
    ('단비', '약초 치유사', dict(body='c:linen', hem='jade', hair='blond', sleeve='linen', scarf='jade', hands=CAST_, extra=wear(skirt('c:linen', 'jade'), longhair('blond') + CROWN,
        lambda k, r, l: basket(r[0] + 0.06, 0.5, r[2] + 0.1) if not k else basket(0.34, 0.56, 0.02) + [ell(V(*CAST_[k][i]) + V(0, 0.08, 0.1), (0.07, 0.06, 0.07), m) for i, m in ((0, 'leafC'), (1, 'rose'))]))),
    ('바위', '망치 전사', dict(body='c:leather', hem='fur', hair='foxy', streak='foxy', beard='foxy', sleeve='skin', hands=SMASH, extra=wear(pauldron('fur'), HELM,
        lambda k, r, l: hammer(r + V(0.1, 0, 0.06), (0, 1, 0), 0.54, 0.74) if not k else hammer(H(k, SMASH), (0, -0.42, 1) if k > 2 else (0, 0.12, 1), 0.3, 0.66)))),
    ('여울', '여우귀 방울무사', dict(body='linen', hem='red', hair='foxy', streak='linen', sleeve='linen', scarf='red', hands=CUT, extra=wear(skirt('c:red', 'linen') + TAIL, ears('foxy'),
        lambda k, r, l: (sword(r, (0.03, 0.62, 0.78), 0.8) + [ell(l + V(0, -0.1, 0.04), (0.06, 0.06, 0.06), 'gold')]) if not k else sword(H(k, CUT), (-0.15, 0.12, 1) if k > 2 else (-1, -0.1, 0.45), 0.84)))),
]
# ── 장비 그림: 32칸. 가로는 등급 다섯, 세로는 캐릭터별 무기 여덟 줄과 갑옷, 장신구. 색은 scripts/gear.gd와 같다
WEAPON = [None, ramp('3c4250', '6a7484', 'a0acb8', 'dfe8ee'), ramp('7a1c10', 'c8401c', 'f88a30', 'ffe080'), ramp('1c4478', '3c84c4', '84ccf4', 'e4faff'), ramp('14645c', '2cae9c', '7cecd4', 'f0fff8'), ramp('3a1c70', '7c48cc', 'bc98f8', 'f8ecff'), ramp('445010', '8cac20', 'd0ec50', 'fcffc8')]
ARMOR = [None, ramp('46281a', '7a4828', 'ac7440', 'd8a868'), ramp('1c3c24', '34683a', '5c9a48', '9cd068'), ramp('3a3e4c', '626a7a', '949eaa', 'd0d8dc'), ramp('1c5470', '3494ac', '78d0d8', 'dcfcf8'), ramp('1c2450', '384c98', '6c8cdc', 'd0e0ff'), ramp('4c1034', '962c54', 'dc6484', 'ffc4d0')]
def bow(): P = [(0.3 - 0.36 * k * k, 0.62 * k, 0) for k in (-1, -.66, -.33, 0, .33, .66, 1)]; return [cap(a, b, 0.055, 0.055, 'w:wood') for a, b in zip(P, P[1:])] + [cap(P[2], P[4], 0.075, 0.075, 'gold'), cap(P[0], P[-1], 0.014, 0.014, 'linen')]
D1 = (0.62, 0.78, 0)
ICON = [bow(), sword((-0.34, -0.42, 0), D1, 1.1), staff((-0.1, -0.14, 0), D1, 0.5, 0.45), spear((-0.1, -0.14, 0), D1, 0.55, 0.38), dagger((-0.3, -0.25, 0), (0.5, 0.86, 0)) + dagger((0.12, -0.25, 0.1), (0.5, 0.86, 0)), basket(0, -0.1, 0), hammer((-0.1, -0.14, 0), D1, 0.5, 0.45), sword((-0.34, -0.42, 0), D1, 1.0) + [ell((-0.42, -0.1, 0.1), (0.1, 0.1, 0.1), 'gold')]]
def coat(): return [cap((0, 0.3, 0), (0, -0.36, 0), 0.24, 0.34, 'c:linen'), cap((-0.22, 0.24, 0), (-0.46, -0.12, 0), 0.13, 0.11, 'c:linen'), cap((0.22, 0.24, 0), (0.46, -0.12, 0), 0.13, 0.11, 'c:linen'), cap((-0.3, -0.16, 0.12), (0.3, -0.16, 0.12), 0.08, 0.08, 'gold'), ell((0, 0.46, 0.04), (0.17, 0.08, 0.14), 'leather')]
def loop(r, m, y=0.1, t=0.035): return [ell((math.sin(a) * r, y + math.cos(a) * r, 0), (t * 1.6, t * 1.6, t * 1.6), m) for a in np.arange(20) * math.tau / 20]
CHARM = [loop(0.36, 'gold') + [cap((0, -0.1, 0.05), (0, -0.16, 0.05), 0.16, 0.19, 'red'), cap((0, -0.16, 0.05), (0, -0.4, 0.05), 0.15, 0.15, 'glow'), cap((0, -0.44, 0.05), (0, -0.48, 0.05), 0.18, 0.14, 'red')], loop(0.36, 'leather') + [ell((0, -0.34, 0.05), (0.14, 0.2, 0.08), 'wind'), cap((0, -0.2, 0.08), (0, -0.48, 0.12), 0.02, 0.02, 'jade')], loop(0.2, 'red', 0.34) + [ell((x, y, 0.05), (0.2, 0.2, 0.16), 'wool') for x, y in ((-0.14, -0.1), (0.14, -0.1), (0, -0.26), (0, 0.02))] + [ell((0, -0.12, 0.24), (0.07, 0.07, 0.04), 'gold')], loop(0.34, 'gold', -0.1, 0.05) + [ell((0, 0.3, 0.05), (0.17, 0.15, 0.13), 'navy'), ell((-0.04, 0.36, 0.16), (0.05, 0.04, 0.03), 'glint')], loop(0.3, 'leather', 0.24) + [cap((0, -0.04, 0), (-0.1, -0.3, 0), 0.15, 0.1, 'horn'), cap((-0.1, -0.3, 0), (0.12, -0.54, 0), 0.1, 0.015, 'horn'), ell((0, 0.0, 0.1), (0.1, 0.06, 0.08), 'wind')], loop(0.34, 'gold', 0.12, 0.03) + [ell((0, -0.24, 0.05), (0.2, 0.2, 0.14), 'drop'), cap((0, -0.14, 0.05), (0, 0.1, 0.05), 0.13, 0.03, 'drop'), ell((-0.07, -0.18, 0.18), (0.05, 0.06, 0.03), 'glint')], loop(0.34, 'leather', 0.12, 0.03) + [ell((0, -0.26, 0.05), (0.17, 0.2, 0.14), 'sun'), ell((0, -0.1, 0.05), (0.2, 0.11, 0.17), 'wood'), cap((0, -0.02, 0.05), (0, 0.1, 0.05), 0.035, 0.03, 'wood'), ell((-0.06, -0.24, 0.18), (0.04, 0.06, 0.03), 'glint')]]
def dye(im, rp):
    im = im.copy()
    if rp:
        for y, x in np.argwhere((im[..., 3] > 127) & (im[..., 3] < 255)): v = im[y, x, 3] % 8; im[y, x, :3] = np.array(rp[v % 4]) * (0.55 if v > 3 else 1)
    return solid(im)
def gear():
    N = 32; out = np.zeros((N * 10, N * 7, 4), np.uint8)
    for row in range(9):
        im = render(ICON[row] if row < 8 else coat(), 0.25 if row in (5, 6) else 0, N, N, 0.046, 16)
        for t in range(7): out[row * N:row * N + N, t * N:t * N + N] = dye(im, (WEAPON if row < 8 else ARMOR)[t])
    for t in range(7): out[9 * N:, t * N:t * N + N] = solid(render(CHARM[t], 0, N, N, 0.04, 16))
    Image.fromarray(out).save(ART / 'gear.png')
POSES = B.JOBS['hero'][1]; CELL = 96
def shot(a):
    i, k = a; look = CAST[i][2]
    if k == 'big': return a, solid(render(human(dict(), look), 0.35, 120, 150, 0.0125, -48))
    if k == 'face': return a, solid(render(human(dict(), look), 0.35, 96, 150, 0.0125, 0)[8:96])
    if isinstance(k, tuple): return a, render(human(POSES[k[1]], look), k[0] * math.pi / 4, CELL, CELL, 0.035)
    return a, solid(render(human(dict(), look), k * math.pi / 4, 76, 84, 0.0285))
if __name__ == '__main__':
    N = range(1, len(CAST)); jobs = [(i, k) for i in range(len(CAST)) for k in ('big', 'face', 0, 1, 2, 4)] + [(i, (d, f)) for i in N for d in range(8) for f in range(len(POSES))]
    with Pool() as p: R = dict(p.imap_unordered(shot, jobs, 4))
    for i in N:
        im = np.zeros((8 * CELL, len(POSES) * CELL, 4), np.uint8)
        for d in range(8):
            for f in range(len(POSES)): im[d * CELL:(d + 1) * CELL, f * CELL:(f + 1) * CELL] = R[i, (d, f)]
        Image.fromarray(im).save(ART / f'hero_{i}.png'); Image.fromarray(R[i, 'face']).save(ART / f'portrait_{i}.png')
    gear()
    if len(sys.argv) < 2: sys.exit()
    F = ART.parent / 'fonts'; big = ImageFont.truetype(str(F / 'Galmuri11-Bold.ttf'), 36); small = ImageFont.truetype(str(F / 'Galmuri9.ttf'), 20); W, HH, TOP = 800, 400, 120
    im = Image.new('RGBA', (W * 2 + 60, TOP + HH * 4 + 30), (38, 30, 28, 255)); d = ImageDraw.Draw(im); d.text((40, 38), '고를 수 있는 캐릭터', font=ImageFont.truetype(str(F / 'Galmuri11-Bold.ttf'), 48), fill=(255, 227, 163))
    for i, (n, job, _) in enumerate(CAST):
        x, y = 20 + i % 2 * (W + 20), TOP + i // 2 * HH; d.rectangle([x, y, x + W, y + HH - 20], fill=(74, 98, 70), outline=(185, 136, 80), width=4); d.rectangle([x + 20, y + 24, x + 260, y + 324], fill=(104, 134, 92), outline=(38, 24, 20), width=3)
        q = Image.fromarray(R[i, 'big']); q = q.resize((q.width * 2, q.height * 2), 0); im.paste(q, (x + 20, y + 24), q); d.text((x + 24, y + 334), n, font=big, fill=(255, 246, 226)); d.text((x + 120, y + 346), job, font=small, fill=(255, 227, 163))
        for j, k in enumerate((0, 1, 2, 4)): q = Image.fromarray(R[i, k]); q = q.resize((q.width * 3, q.height * 3), 0); im.paste(q, (x + 236 + j * 128, y + 56), q)
    im.save(sys.argv[1])
