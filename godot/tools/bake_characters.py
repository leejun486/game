"""캐릭터 예시 그림(게임과 같은 64칸 도트)을 한 장으로 모은다. 사용: python3 bake_characters.py 저장할파일.png"""
import sys
from multiprocessing import Pool
from PIL import ImageDraw, ImageFont
from bake_sprites import *
import bake_sprites as B

MAT.update({'navy': ramp('101c3c', '1e3464', '345690', '6488bc'), 'violet': ramp('301848', '54307c', '8050b0', 'b488dc'), 'night': ramp('14141e', '262838', '3c4056', '5e647c'), 'silver': ramp('6c7494', 'a0a8c4', 'd0d6e8', 'ffffff'),
            'blond': ramp('8c5c20', 'c4923c', 'eccb6c', 'fff0b0'), 'foxy': ramp('7c3414', 'b85a20', 'e88a3c', 'f8b870'), 'rose': ramp('7c2448', 'b4446c', 'e07898', 'f8b0c4'), 'jade': ramp('0c4038', '1c7058', '40a880', '90dcb0')})
def cape(m): return [cap((0, 0.98, -0.16), (0, 0.34, -0.3), 0.17, 0.3, m), cap((-0.16, 0.98, -0.12), (-0.24, 0.3, -0.3), 0.1, 0.12, m), cap((0.16, 0.98, -0.12), (0.24, 0.3, -0.3), 0.1, 0.12, m)]
def skirt(m, trim): return [ell((0, 0.66 - i * 0.05, 0), (0.25 + i * 0.013, 0.07, 0.23 + i * 0.013), m) for i in range(10)] + [ell((math.sin(a) * 0.34, 0.19, math.cos(a) * 0.32), (0.09, 0.05, 0.09), trim) for a in np.arange(12) * math.tau / 12]
def sword(x, L=0.95): return [cap((x, 0.56, 0.16), (x, 0.56 + L * 0.62, 0.16 + L * 0.78), 0.055, 0.03, 'steel'), cap((x - 0.15, 0.6, 0.22), (x + 0.15, 0.6, 0.22), 0.04, 0.04, 'gold'), cap((x, 0.54, 0.12), (x, 0.44, 0.0), 0.035, 0.035, 'leather')]
def shield(x): return [ell((x - 0.1, 0.72, 0.12), (0.08, 0.3, 0.26), 'navy'), ell((x - 0.15, 0.72, 0.12), (0.06, 0.2, 0.17), 'steel'), ell((x - 0.19, 0.72, 0.12), (0.05, 0.08, 0.08), 'gold')]
def pole(x, top, m='wood'): return [cap((x, 0.03, 0.2), (x, top, 0.14), 0.032, 0.032, m)]
def pony(m): return [ell((0, 1.56, -0.3), (0.11, 0.11, 0.1), 'red'), cap((0, 1.56, -0.36), (0, 1.2, -0.58), 0.13, 0.11, m), cap((0, 1.2, -0.58), (0, 0.78, -0.5), 0.11, 0.03, m)]
def longhair(m): return [cap((0, 1.3, -0.2), (0, 0.78, -0.27), 0.26, 0.19, m), cap((-0.25, 1.3, 0), (-0.27, 0.92, 0.04), 0.09, 0.05, m), cap((0.25, 1.3, 0), (0.27, 0.92, 0.04), 0.09, 0.05, m)]
def pauldron(m): return [ell((s * 0.27, 0.95, 0), (0.15, 0.12, 0.16), m) for s in (-1, 1)]
def ears(m): return [q for s in (-1, 1) for q in (cap((s * 0.18, 1.6, -0.02), (s * 0.26, 1.92, -0.04), 0.13, 0.03, m), cap((s * 0.185, 1.63, 0.07), (s * 0.25, 1.82, 0.04), 0.07, 0.02, 'linen'))]
CAST = [
    ('해온', '숲 궁수 · 지금의 주인공', B.HERO, []),
    ('라온', '성문 검사', dict(body='steel', hem='navy', hair='hairR', sleeve='steel', scarf='red'), cape('red') + pauldron('steel') + sword(0.33) + shield(-0.33) + [cap((0, 0.94, 0.2), (0, 0.66, 0.24), 0.07, 0.05, 'navy')]),
    ('미르', '별밤 마법사', dict(body='violet', hem='gold', hair='silver', sleeve='violet'), skirt('violet', 'gold') + longhair('silver') + [ell((0, 1.56, -0.02), (0.56, 0.05, 0.56), 'violet'), ell((0, 1.6, -0.02), (0.34, 0.06, 0.34), 'gold'), cap((0, 1.58, -0.02), (0.02, 1.92, -0.06), 0.31, 0.16, 'violet'), cap((0.02, 1.92, -0.06), (0.2, 2.12, -0.16), 0.15, 0.03, 'violet')] + pole(0.4, 1.35) + [ell((0.4, 1.5, 0.14), (0.13, 0.13, 0.13), 'wind'), cap((0.3, 1.36, 0.14), (0.5, 1.36, 0.14), 0.035, 0.035, 'gold')]),
    ('하늬', '바람 창잡이', dict(body='jade', hem='linen', hair='hairB', sleeve='linen', scarf='sun'), pony('hairB') + pole(0.38, 1.85) + [cap((0.38, 1.85, 0.14), (0.38, 2.2, 0.12), 0.085, 0.01, 'steel'), ell((0.38, 1.8, 0.14), (0.07, 0.07, 0.07), 'red'), cap((0.38, 1.76, 0.14), (0.44, 1.54, 0.16), 0.05, 0.02, 'red')]),
    ('그루', '그림자 도적', dict(body='night', hem='leather', hair='night', streak='night', sleeve='night', scarf='red'), cape('night') + [ell((0, 1.44, -0.07), (0.355, 0.32, 0.33), 'night'), ell((0, 1.17, 0.12), (0.25, 0.1, 0.19), 'red'), cap((0, 1.66, -0.16), (0, 1.62, -0.42), 0.16, 0.03, 'night')] + [q for s in (-1, 1) for q in (cap((s * 0.33, 0.56, 0.14), (s * 0.35, 0.72, 0.54), 0.04, 0.015, 'steel'), ell((s * 0.33, 0.56, 0.14), (0.07, 0.05, 0.05), 'gold'))]),
    ('단비', '약초 치유사', dict(body='linen', hem='jade', hair='blond', sleeve='linen', scarf='jade'), skirt('linen', 'jade') + longhair('blond') + [ell((math.sin(a) * 0.32, 1.57, math.cos(a) * 0.3 - 0.05), (0.07, 0.06, 0.07), ('rose', 'leafC', 'sun')[i % 3]) for i, a in enumerate(np.arange(12) * math.tau / 12)] + [rbox((0.36, 0.52, 0.2), (0.15, 0.1, 0.13), 0.03, 'straw'), ell((0.32, 0.64, 0.2), (0.08, 0.07, 0.08), 'leafC'), ell((0.42, 0.64, 0.18), (0.06, 0.06, 0.06), 'rose')]),
    ('바위', '망치 전사', dict(body='leather', hem='fur', hair='foxy', streak='foxy', beard='foxy', sleeve='skin'), pauldron('fur') + [ell((0, 1.5, -0.03), (0.35, 0.2, 0.33), 'steel'), ell((0, 1.47, -0.03), (0.37, 0.05, 0.35), 'gold')] + [q for s in (-1, 1) for q in (cap((s * 0.33, 1.55, -0.03), (s * 0.5, 1.65, -0.03), 0.085, 0.065, 'horn'), cap((s * 0.5, 1.65, -0.03), (s * 0.54, 1.88, -0.03), 0.065, 0.01, 'horn'))] + pole(0.42, 1.25) + [rbox((0.42, 1.34, 0.15), (0.24, 0.15, 0.16), 0.03, 'rock'), rbox((0.42, 1.34, 0.15), (0.06, 0.17, 0.18), 0.02, 'gold')]),
    ('여울', '여우귀 방울무사', dict(body='linen', hem='red', hair='foxy', streak='linen', sleeve='linen', scarf='red'), skirt('red', 'linen') + ears('foxy') + [cap((0, 0.55, -0.25), (0.12, 0.66, -0.58), 0.11, 0.18, 'foxy'), cap((0.12, 0.66, -0.58), (0.2, 1.02, -0.72), 0.18, 0.05, 'linen')] + sword(0.33, 0.8) + [ell((-0.3, 0.47, 0.12), (0.06, 0.06, 0.06), 'gold')]),
]
def shot(a):
    i, k = a; _, _, look, extra = CAST[i]
    if k == 'big': return a, render(human(dict(), look) + extra, 0.35, 120, 150, 0.0125, -48)
    return a, render(human(dict(), look) + extra, k * math.pi / 4, 76, 84, 0.0285)
if __name__ == '__main__':
    F = ART.parent / 'fonts'; big = ImageFont.truetype(str(F / 'Galmuri11-Bold.ttf'), 36); small = ImageFont.truetype(str(F / 'Galmuri9.ttf'), 20); W, H, TOP = 800, 400, 120
    im = Image.new('RGBA', (W * 2 + 60, TOP + H * 4 + 30), (38, 30, 28, 255)); d = ImageDraw.Draw(im); d.text((40, 38), '캐릭터 예시', font=ImageFont.truetype(str(F / 'Galmuri11-Bold.ttf'), 48), fill=(255, 227, 163))
    with Pool() as p: R = dict(p.imap_unordered(shot, [(i, k) for i in range(len(CAST)) for k in ('big', 0, 1, 2, 4)]))
    for i, (n, job, _, _) in enumerate(CAST):
        x, y = 20 + i % 2 * (W + 20), TOP + i // 2 * H; d.rectangle([x, y, x + W, y + H - 20], fill=(74, 98, 70), outline=(185, 136, 80), width=4); d.rectangle([x + 20, y + 24, x + 260, y + 324], fill=(104, 134, 92), outline=(38, 24, 20), width=3)
        q = Image.fromarray(R[i, 'big']); q = q.resize((q.width * 2, q.height * 2), 0); im.paste(q, (x + 20, y + 24), q); d.text((x + 24, y + 334), n, font=big, fill=(255, 246, 226)); d.text((x + 120, y + 346), job, font=small, fill=(255, 227, 163))
        for j, k in enumerate((0, 1, 2, 4)): q = Image.fromarray(R[i, k]); q = q.resize((q.width * 3, q.height * 3), 0); im.paste(q, (x + 236 + j * 128, y + 56), q)
    im.save(sys.argv[1])
