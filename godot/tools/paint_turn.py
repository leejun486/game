#!/usr/bin/env python3
"""다섯 방향 선 그림 한 장으로 서기와 걷기 그림을 만든다.
망토(뒤) → 다리 → 몸과 무기(앞) 세 층으로 나누고 다리를 관절로 움직인다. 좌표는 가로 2000 눈금.
채널: RGB, 알파, 옷(물들일 곳), 무기. 실행: python3 tools/paint_turn.py 이름 [나갈 폴더]"""
import math, sys
from multiprocessing import Pool
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd
ROOT = Path(__file__).resolve().parent; sys.path.insert(0, str(ROOT)); from paint_hero import seg, spin, lum
N, FOOT, PAD = 528, 512, 170
K = .372 # 모두 같은 눈금으로 줄인다
LEGS = [[dict(p=[(150, 600), (257, 600), (243, 700), (230, 760), (233, 815), (222, 900), (212, 1018), (108, 1018), (108, 950), (148, 900), (146, 790), (160, 700)], x=(205, 192, 183), y=0), dict(p=[(257, 600), (350, 600), (350, 700), (360, 785), (364, 870), (404, 965), (404, 1018), (306, 1018), (296, 815), (280, 780), (262, 700)], x=(305, 322, 338), y=0)],
        [dict(p=[(560, 600), (668, 600), (662, 690), (648, 735), (632, 800), (622, 830), (622, 890), (606, 1020), (536, 1020), (540, 880), (548, 790), (568, 700)], x=(622, 598, 578), y=6), dict(p=[(668, 600), (746, 600), (746, 700), (742, 812), (736, 880), (794, 958), (794, 992), (676, 992), (668, 800), (672, 740), (664, 690)], x=(706, 706, 704), y=-15)],
        [dict(p=[(940, 600), (1045, 600), (1040, 700), (1022, 790), (1012, 815), (1000, 822), (1002, 900), (992, 922), (1012, 955), (1046, 970), (1062, 990), (1062, 1012), (938, 1012), (936, 790), (950, 720)], x=(995, 980, 972), y=4)],
        [dict(p=[(1261, 600), (1352, 600), (1348, 860), (1332, 992), (1250, 992), (1250, 850), (1256, 780)], x=(1312, 1298, 1288), y=-12), dict(p=[(1352, 600), (1470, 600), (1446, 800), (1484, 960), (1484, 1010), (1350, 1010)], x=(1405, 1402, 1398), y=3)],
        [dict(p=[(1645, 600), (1747, 600), (1735, 780), (1728, 1010), (1618, 1010), (1618, 940), (1640, 850)], x=(1692, 1682, 1676), y=0), dict(p=[(1747, 600), (1860, 600), (1856, 850), (1879, 940), (1879, 1010), (1776, 1010), (1768, 780)], x=(1804, 1814, 1822), y=0)]]
FAR = [(1030, 690), (1052, 600), (1062, 640), (1062, 800), (1081, 900), (1081, 975), (990, 975), (990, 815), (1015, 800)] # 옆모습에서 안쪽 다리
GATHER = [(820, 820), (822, 817), (820,), (815, 824), (822, 822)] # 바짓단이 끝나는 높이
VIEW = [(28, 428), (438, 812), (838, 1198), (1200, 1584), (1585, 1976)]; CX = [255, 658, 1000, 1352, 1748]
POLE = [[(35, 130), (112, 130), (112, 350), (100, 480), (134, 980), (116, 984), (70, 560)], [(440, 130), (520, 130), (520, 350), (510, 480), (548, 810), (564, 978), (560, 990), (548, 988), (526, 860), (480, 560)], [(1132, 130), (1198, 130), (1198, 400), (1112, 960), (1084, 960), (1125, 560)], [(1508, 130), (1580, 130), (1580, 400), (1484, 965), (1480, 974), (1466, 972), (1466, 945), (1505, 600)], [(1890, 130), (1970, 130), (1970, 400), (1884, 972), (1866, 972), (1866, 945), (1892, 560)]]
c3 = lambda c: (c[..., 0], c[..., 1], c[..., 2], c.max(-1), c.min(-1))
def green(c): r, g, b, x, n = c3(c); return (g > r + 12) & (g > b + 12)
def purple(c): r, g, b, x, n = c3(c); return (b > g + 16) & (r > g + 2) & (x > 45)
def gold(c): r, g, b, x, n = c3(c); return (r > 140) & (g > 108) & (r > b + 40)
def skin(c): r, g, b, x, n = c3(c); return (r > 195) & (r > g + 24) & (g > b) & (r < g + 75)
def brown(c): r, g, b, x, n = c3(c); return (r > g + 20) & (g > b + 6) & (r > 62) & (r < 175)
SPEC = {
 'raon': dict(head=1.24, neck=296, hem=None, cut=640, view=[(60, 475), (480, 852), (856, 1212), (1170, 1600), (1530, 1940)], gaps=[(1855, 555)], cloth=lambda c: (c[..., 2] > c[..., 0] + 22) & (c.max(-1) - c.min(-1) > .28 * c.max(-1)),
    pole=[[(125, 640), (150, 600), (165, 622), (335, 822), (326, 829), (316, 823), (128, 664)], [(555, 640), (580, 600), (602, 622), (785, 822), (768, 825), (560, 666)], [(995, 640), (1010, 610), (1040, 632), (1205, 824), (1183, 825), (1000, 674)], None, None], mend=(0, 1, 2),
    weapon=[[(70, 560), (165, 560), (340, 830), (300, 830), (70, 680)], [(490, 560), (600, 560), (790, 830), (750, 830), (490, 680)], [(915, 565), (1035, 590), (1210, 830), (1170, 830), (915, 680)], [(1415, 565), (1500, 590), (1595, 820), (1560, 820), (1415, 660)], [(1860, 560), (1930, 560), (1930, 680), (1860, 680)]],
    back=(0, 1, 2), fill={0: [(160, 600), (350, 600), (358, 762), (150, 768)], 1: [(570, 600), (750, 600), (750, 752), (566, 758)]}),
 'mir': dict(head=1.16, neck=318, hem=lambda c: purple(c) | gold(c), cut=735, solid=440, small=400, robe=.55, cloth=purple, pole=POLE, mend=(1,), hair=lambda c: (c.min(-1) > 120) & (c[..., 2] >= c[..., 0] - 4) & (c.max(-1) - c.min(-1) < 50), fill={0: [(196, 690), (318, 690), (318, 826), (186, 830)], 1: [(625, 690), (760, 690), (755, 822), (616, 826)]}),
 'hanui': dict(head=1.22, neck=308, hem=green, cut=600, solid=0, cloth=green, pole=[[(35, 130), (112, 130), (112, 350), (100, 480), (134, 980), (116, 984), (78, 560), (66, 430), (38, 425)], [(440, 130), (520, 130), (520, 350), (510, 480), (544, 810), (551, 860), (551, 900), (549, 935), (550, 980), (540, 980), (526, 860), (488, 560), (476, 430), (448, 425)], [(1132, 130), (1198, 130), (1198, 425), (1168, 432), (1112, 960), (1084, 960), (1125, 560)], [(1508, 130), (1580, 130), (1580, 425), (1546, 432), (1484, 965), (1480, 974), (1466, 972), (1466, 945), (1505, 600)], [(1890, 130), (1970, 130), (1970, 425), (1936, 432), (1884, 972), (1866, 972), (1866, 945), (1892, 560)]], mend=(), hair=lambda c: (c.max(-1) < 92) & (c.max(-1) - c.min(-1) < 26), fill={}),
 'danbi': dict(head=1.22, neck=318, hem=green, cut=780, solid=0, robe=.62, cloth=green, pole=[None] * 5, mend=(), hair=lambda c: (c[..., 0] > 130) & (c[..., 0] > c[..., 2] + 38) & (c[..., 0] < c[..., 1] + 62) & (c[..., 0] > c[..., 1] + 8), fill={}),
 'geuru': dict(head=1.2, neck=312, hem=None, cut=644, low=660, gaps=[(1855, 574), (1636, 577), (1441, 588)], cloth=lambda c: (c[..., 2] > c[..., 0] + 14) & (c.max(-1) < 125), mend=(1, 2), hair=lambda c: np.zeros(c.shape[:2], bool), view=[(34, 477), (488, 864), (861, 1195), (1194, 1569), (1555, 1960)],
    pole=[[(110, 600), (158, 590), (158, 620), (112, 665), (40, 712), (34, 706), (95, 630)], [(508, 585), (535, 590), (575, 612), (600, 640), (665, 705), (660, 710), (600, 680), (553, 668), (550, 655), (515, 610)], [(928, 592), (960, 600), (1020, 620), (1118, 703), (1110, 708), (1010, 672), (985, 670), (984, 655), (930, 625)], [(1425, 592), (1455, 600), (1498, 618), (1568, 708), (1560, 712), (1485, 672), (1468, 665), (1430, 620)], [(1852, 597), (1880, 605), (1910, 615), (1957, 688), (1950, 692), (1895, 660), (1855, 620)]],
    keep={0: [(352, 588), (400, 605), (415, 610), (476, 708), (468, 712), (385, 668), (384, 645), (355, 610)], 1: [(745, 585), (800, 605), (864, 690), (856, 694), (780, 652), (748, 610)], 2: [(1065, 575), (1110, 595), (1195, 660), (1190, 665), (1090, 645), (1070, 625)]},
    cape={3: [(1190, 600), (1197, 749), (1227, 778), (1229, 741), (1245, 744), (1253, 757), (1291, 767), (1316, 765), (1333, 758), (1344, 760), (1354, 769), (1404, 791), (1395, 600)], 4: [(1600, 600), (1609, 769), (1633, 795), (1636, 757), (1657, 754), (1678, 763), (1736, 782), (1767, 781), (1804, 765), (1825, 755), (1855, 762), (1857, 797), (1884, 770), (1870, 600)]},
    fill={0: [(165, 630), (350, 630), (350, 772), (165, 766)], 1: [(575, 630), (742, 630), (738, 766), (570, 763)]},
    legs=[[dict(LEGS[0][0], p=[(171, 630), (257, 636), (242, 712), (230, 765), (230, 808), (222, 822), (222, 900), (212, 1018), (108, 1018), (108, 950), (148, 900), (150, 826), (156, 798), (164, 770), (169, 700)]), dict(LEGS[0][1], p=[(257, 636), (344, 630), (345, 740), (351, 770), (358, 797), (364, 870), (404, 965), (404, 1018), (306, 1018), (296, 822), (284, 806), (283, 770), (269, 712)])],
          [dict(LEGS[1][0], p=[(579, 630), (668, 630), (664, 670), (643, 740), (633, 765), (630, 802), (622, 822), (622, 890), (606, 1020), (536, 1020), (540, 880), (555, 812), (556, 795), (565, 765), (574, 740)]), dict(LEGS[1][1], p=[(668, 630), (743, 630), (739, 740), (736, 760), (740, 797), (734, 820), (736, 880), (794, 958), (794, 992), (676, 992), (668, 812), (666, 795), (671, 750), (666, 700)])],
          [dict(LEGS[2][0], p=[(953, 630), (1038, 630), (1037, 690), (1031, 740), (1023, 790), (1012, 820), (1002, 826), (1002, 900), (992, 922), (1012, 955), (1046, 970), (1062, 990), (1062, 1012), (938, 1012), (936, 830), (939, 795), (951, 742)])], LEGS[3], LEGS[4]]),
 'yeoul': dict(head=1.22, neck=308, hem=lambda c: (c[..., 0] > c[..., 1] * 2.3) & (c[..., 0] > 90), cut=600, low=650, trim=15, solid=0, small=0, cloth=lambda c: (c[..., 0] > c[..., 1] * 2.3) & (c[..., 0] > 90), mend=(0, 1, 2), fill={}, hair=lambda c: np.zeros(c.shape[:2], bool),
    view=[(28, 428), (440, 790), (790, 1204), (1180, 1592), (1596, 1985)], pole=[[(60, 565), (95, 565), (165, 595), (165, 622), (335, 822), (326, 829), (316, 823), (128, 664), (110, 680), (60, 650)], [(485, 565), (520, 565), (600, 595), (602, 622), (785, 822), (768, 825), (568, 668), (550, 680), (485, 650)], [(912, 570), (945, 570), (1034, 605), (1040, 632), (1205, 824), (1183, 825), (1004, 668), (975, 682), (945, 655), (912, 655)], [(1415, 575), (1500, 600), (1595, 815), (1580, 818), (1455, 685), (1415, 665)], [(1836, 575), (1912, 605), (1985, 825), (1970, 828), (1870, 685), (1836, 660)]],
    tail={0: [[(246, 644), (262, 644), (300, 740), (246, 740)], [(338, 650), (372, 655), (380, 668), (425, 690), (425, 795), (350, 795), (343, 740)]], 1: [[(440, 680), (510, 655), (560, 645), (582, 640), (582, 700), (572, 760), (440, 760)]], 2: [[(790, 700), (880, 590), (935, 548), (940, 600), (918, 640), (952, 660), (952, 750), (790, 760)]], 3: [[(1180, 700), (1290, 560), (1345, 545), (1345, 640), (1320, 720), (1255, 752), (1180, 752)]], 4: [[(1600, 788), (1600, 690), (1720, 560), (1745, 545), (1772, 570), (1768, 660), (1730, 720), (1625, 788)]]}),
 'bawi': dict(head=1.12, neck=300, hem=lambda c: brown(c), cut=690, low=716, solid=440, cloth=brown, mend=(0, 1), fill={}, far=[(1040, 700), (1070, 700), (1056, 800), (1040, 880), (1095, 940), (1095, 972), (1010, 972), (1000, 900), (1005, 820), (1030, 800)], hair=lambda c: (c[..., 0] > 140) & (c[..., 0] > c[..., 1] + 62) & (c[..., 1] > c[..., 2] + 8),
    pole=[[(30, 565), (65, 565), (190, 655), (205, 620), (275, 630), (272, 670), (256, 715), (240, 775), (165, 755), (170, 680), (40, 600)], [(445, 565), (480, 565), (620, 655), (640, 620), (722, 630), (718, 670), (706, 715), (688, 772), (606, 755), (616, 690), (455, 600)], [(842, 570), (870, 570), (1095, 655), (1125, 615), (1190, 625), (1186, 710), (1145, 766), (1085, 750), (1095, 690), (850, 610)], [(1348, 565), (1380, 565), (1510, 650), (1520, 612), (1582, 625), (1575, 700), (1560, 750), (1488, 735), (1500, 680), (1350, 605)], [(1786, 550), (1822, 555), (1905, 650), (1912, 612), (1975, 625), (1970, 750), (1890, 745), (1895, 680), (1790, 590)]],
    legs=[[dict(p=[(150, 680), (262, 680), (250, 740), (236, 800), (228, 830), (214, 900), (206, 1016), (105, 1016), (110, 960), (140, 920), (143, 800)], x=(215, 192, 178), y=0), dict(p=[(262, 680), (362, 680), (372, 800), (366, 900), (404, 975), (404, 1016), (308, 1016), (292, 840), (278, 790)], x=(308, 326, 340), y=0)],
          [dict(p=[(560, 680), (668, 680), (655, 760), (642, 800), (634, 825), (618, 890), (606, 1020), (535, 1020), (542, 900), (544, 790)], x=(615, 592, 574), y=4), dict(p=[(668, 680), (752, 680), (758, 800), (746, 880), (796, 960), (796, 992), (676, 992), (668, 820), (672, 760)], x=(708, 710, 708), y=-12)],
          [dict(p=[(940, 680), (1052, 680), (1040, 740), (1030, 800), (1010, 815), (1004, 900), (1012, 940), (1064, 985), (1064, 1012), (934, 1012), (930, 800)], x=(995, 975, 965), y=4)],
          [dict(p=[(1252, 680), (1352, 680), (1342, 740), (1334, 820), (1332, 990), (1246, 990), (1244, 780)], x=(1308, 1290, 1280), y=-10), dict(p=[(1352, 680), (1448, 680), (1448, 830), (1484, 965), (1484, 1010), (1362, 1010), (1350, 780)], x=(1402, 1398, 1394), y=3)],
          [dict(p=[(1638, 680), (1748, 680), (1732, 760), (1724, 850), (1704, 1010), (1616, 1010), (1616, 960), (1636, 780)], x=(1694, 1680, 1668), y=0), dict(p=[(1750, 680), (1856, 680), (1864, 830), (1880, 960), (1880, 1010), (1794, 1010), (1772, 800)], x=(1806, 1818, 1828), y=0)]])}

def pre(a): a = a.copy(); k = a[..., 3:4] / 255; a[..., :3] *= k; a[..., 4:] *= k; return a
def free(o): o = np.clip(o, 0, 255); al = o[..., 3:4]; k = np.where(al > 1, 255 / np.maximum(al, 1), 0); o[..., :3] *= k; o[..., 4:] *= k; return np.clip(o, 0, 255)
def warp(s, M, size):
    """M: 결과 → 원본. 그림이 있는 곳만 계산한다"""
    o = np.zeros((size[1], size[0], s.shape[2]), np.float32); al = s[..., 3] > 0; ys = np.nonzero(al.any(1))[0]
    if not len(ys): return o
    xs = np.nonzero(al.any(0))[0]; A = np.array(M, float); I = np.linalg.inv(A[:, :2]); c = np.array([[x, y] for x in (xs[0] - 1, xs[-1] + 1) for y in (ys[0] - 1, ys[-1] + 1)], float); q = (c - A[:, 2]) @ I.T
    x0, y0 = np.maximum(np.floor(q.min(0)).astype(int) - 1, 0); x1, y1 = np.minimum(np.ceil(q.max(0)).astype(int) + 2, size)
    if x1 <= x0 or y1 <= y0: return o
    off = [A[1, 0] * x0 + A[1, 1] * y0 + A[1, 2], A[0, 0] * x0 + A[0, 1] * y0 + A[0, 2]]
    for k in range(s.shape[2]): o[y0:y1, x0:x1, k] = nd.affine_transform(s[..., k], [[A[1, 1], A[1, 0]], [A[0, 1], A[0, 0]]], off, (y1 - y0, x1 - x0), order=1)
    return o
def over(d, s): d *= 1 - s[..., 3:4] / 255; d += s
def near(a, good, want):
    """want 자리를 가장 가까운 good 화소로 채운다"""
    i = nd.distance_transform_edt(~good, return_distances=False, return_indices=True); o = a.copy(); o[want] = a[i[0][want], i[1][want]]; return o

HAND = {'geuru': [(125, 612), (552, 632), (978, 635), (1465, 632), (1880, 625)], 'raon': [(140, 618), (560, 618), (1003, 622), (1478, 625), (1885, 625)], 'yeoul': [(130, 612), (548, 612), (982, 625), (1468, 620), (1883, 620)], 'bawi': [(120, 625), (545, 630), (980, 635), (1475, 635), (1890, 635)]}
HAND['mir'] = HAND['hanui'] = [(92, 505), (505, 505), (1138, 498), (1522, 503), (1912, 503)]
def body(name, v):
    S = SPEC[name]; im = np.asarray(Image.open(ROOT / 'painted' / f'{name}_turn.webp').convert('RGB').resize((2000, 1125), Image.LANCZOS)).astype(np.float32); H, W = im.shape[:2]
    bg = np.stack([nd.gaussian_filter1d(np.median(im[[*range(30), *range(H - 30, H)]], 0)[:, c], 40) for c in range(3)], -1)[None]; im[1000:, 1879:] = bg[:, 1879:]
    # 몸 안의 빈 곳: 정말 뚫린 곳만 바탕으로 본다 (은빛 갑옷과 은발은 바탕과 색이 비슷하다)
    lab, n = nd.label(np.abs(im - bg).max(2) < 11); good = np.zeros(n + 1, bool); good[np.unique(np.r_[lab[0], lab[-1], lab[:, 0], lab[:, -1]])] = True; size = np.r_[0, nd.sum(lab > 0, lab, range(1, n + 1))]
    if 'gaps' in S:
        for x, y in S['gaps']: q = lab[y - 12:y + 12, x - 12:x + 12]; good[np.bincount(q[q > 0]).argmax()] = True
    else: cy = np.r_[0, [o[0].start for o in nd.find_objects(lab)]]; good |= (size > 45) & (cy > S['solid']) | (size > 1200)
    if name in ('yeoul', 'bawi'): # 칼날과 망치의 밝은 곳은 뚫린 곳이 아니다
        m = Image.new('L', (W, H)); [ImageDraw.Draw(m).polygon(q, fill=1) for q in S['pole']]; inn = nd.sum(np.asarray(m), lab, range(1, n + 1)); good[1:] &= ~(inn > .6 * size[1:])
    good[0] = False; cut = skin_off(im, bg, good[lab])
    x0, x1 = S.get('view', VIEW)[v]; a = np.zeros((H, x1 - x0 + PAD * 2, 6), np.float32); a[:, PAD:-PAD, :4] = cut[:, x0:x1]; ox = x0 - PAD; h, w = a.shape[:2]; Y = np.arange(h)[:, None]
    def poly(p):
        m = Image.new('L', (w, h)); p and ImageDraw.Draw(m).polygon([(x - ox, y) for x, y in p], fill=255); return np.asarray(m) > 0
    lab, n = nd.label(a[..., 3] > 0); sz = np.r_[0, nd.sum(a[..., 3] > 0, lab, range(1, n + 1))]; big = lab == int(np.argmax(sz)) if name in ('raon', 'mir', 'yeoul', 'geuru') else (sz > S.get('small', 60))[lab]; keep = nd.binary_dilation(big, iterations=2)
    if name == 'raon' and v == 4: keep |= poly([(1730, 755), (1780, 755), (1780, 815), (1730, 815)]) | poly([(1600, 720), (1650, 720), (1640, 840), (1600, 840)])
    a *= keep[..., None]; c = a[..., :3]; al = a[..., 3]; r, g, b = c[..., 0], c[..., 1], c[..., 2]; mx, mn = c.max(-1), c.min(-1); sat = (mx - mn) / np.maximum(mx, 1)
    pole = nd.binary_dilation(poly(S['pole'][v]), iterations=2) & (al > 0); red = (r > g * 1.55) & (r > b * 1.4) & (al > 90); cape = red & (r > 60); blue = S['cloth'](c) & (al > 90) & (Y < S.get('low', 900)); a[..., 4] = blue * 255
    wp = poly(S['weapon'][v]) & (sat < .2) & (mx > 60) if 'weapon' in S else pole & ~skin(c); a[..., 5] = (wp & (al > 90)) * 255
    if S['hem'] is None: rob = nd.binary_dilation(red, iterations=2) & (Y < 790); pass
    else:
        q = nd.binary_opening(S['hem'](c) & (al > 90) & (Y > S['cut'] - 60) & (Y < S.get('low', 890)), iterations=1); rob = nd.binary_dilation(q, iterations=4) & (Y < 892)
        if not (name == 'mir' and v < 2): bot = np.where(q.any(0), h - 1 - np.argmax(q[::-1], 0), 0); xs = np.nonzero(bot)[0]; rob = Y < (nd.maximum_filter1d(np.interp(np.arange(w), xs, bot[xs]), 7) + S.get('trim', 4))[None]
    if 'cape' in S: rob = poly(S['cape'].get(v))
    if S['hem'] and S['cut'] < 690: rob |= nd.binary_dilation(nd.binary_opening(skin(c) & (Y < 672), iterations=2), iterations=5)
    tail = np.zeros((h, w), bool) # 여우 꼬리
    for t in S.get('tail', {}).get(v, ()): tail |= nd.binary_dilation(poly(t) & (al > 0) & (mx > 105) & ((r > b + 60) | (mn > 120)), iterations=3) & ~pole & (al > 0)
    wrap = nd.binary_closing((mn > 108) & (sat < .3) & (al > 90) & (Y > 790) & (Y < 845), iterations=2)
    if name == 'geuru': wrap = nd.binary_closing((b > r + 20) & (al > 90) & (Y > 800) & (Y < 850), iterations=2)
    B = type('B', (), {})(); B.w, B.h, B.hip = w, h, 588; B.cx = CX[v] - ox; B.legs = []; legs = np.zeros((h, w), bool)
    B.robe = S.get('robe', 1)
    for L, ga in zip(S.get('legs', LEGS)[v], GATHER[v]):
        p = poly(L['p']); m = p & (al > 0) & ~pole & ~rob & ~tail & (Y >= S['cut']); legs |= m; q = a * m[..., None]; core = nd.binary_erosion(m, iterations=3); yo = L['y']
        if v in S['mend']: q = near(q, core & blue if name == 'raon' and v < 3 else core, p & pole & (Y < 815)); q = near(q, core, p & pole & (Y >= 815))
        if tail.any() and v >= 3: q = near(q, core, p & tail & ~rob)
        if name == 'geuru' and v >= 3: q = near(q, core, p & rob & (Y > 640))
        if name == 'raon' and v >= 3: q = near(q, core & blue, p & rob & (Y > 640)) # 망토 뒤에 가린 허벅지
        full = (q[..., 3] > 128).sum(1); cut_y = next(y for y in range(S['cut'], 900) if full[y] >= max(30, .93 * full[y + 10])) + 4
        wr = wrap if name in ('raon', 'hanui', 'bawi', 'yeoul', 'geuru') else np.zeros_like(wrap)
        def part(y0, y1, grow, kind=0):
            if y1 <= y0 + 8: return np.zeros_like(a)
            o = q * ((Y >= y0) & (Y < y1))[..., None]
            if kind == 1: o = q * ((Y >= y0) & (Y < y1 + 5) & ~wr)[..., None]
            if kind == 2 and wr.any(): o = q * (((Y >= y0) | (Y > y0 - 18) & wr) & (Y < y1))[..., None]; y0 += 6
            for y in range(y0 - grow, y0) if grow else (): u = q[y0 + ((y0 - y) % 6 if th else 3)]; u = tint(u, name) if not th else u; o[y] = np.where(o[y, :, 3:4] > 200, o[y], u)
            return pre(o)
        j = [(x - ox, y + yo) for x, y in zip(L['x'], (588, 742, 890))]; cu = (868 if name != 'bawi' else 886) + yo; sh = max(ga + 3, cut_y); th = cut_y < ga - 8
        B.legs.append(dict(j=j, dx=0, thigh=part(cut_y, ga, max(cut_y - 564, 0), 1) if th else np.zeros_like(a), shin=part(sh, max(cu + 2, sh + 9), 36 if th else sh - 760, 2 if th else 0), boot=part(max(cu, sh + 8), h, 0)))
    if len(B.legs) == 1: L = B.legs[0]; B.legs = [dict(L, j=[(x + 12, y - 12) for x, y in L['j']], dx=12, up=-12), L]
    far = poly(S.get('far', FAR)) & ~legs & ~pole & (~rob if S['hem'] else True) & (Y > max(S['cut'], 640)) if v == 2 else np.zeros((h, w), bool)
    if name == 'raon' and v == 2: far &= ~((Y < 700) & (r + g + b > 300)) # 방패
    back = np.zeros((h, w), bool); f = poly(S['fill'].get(v)); tone = cape
    if v in S.get('back', ()): back = (red & (Y > 560) | nd.binary_dilation(red, iterations=3) & (mx < 90) & (Y > 560)) & (Y < 832) & ~legs & ~pole
    if name == 'raon' and v == 1: back |= poly([(650, 740), (676, 740), (676, 825), (650, 825)]) & ~legs & ~pole
    if name == 'raon' and v == 4: back |= poly([(1730, 755), (1779, 755), (1779, 818), (1730, 818)]) & ~legs
    if name == 'mir' and v < 2: back = f & ~legs & (Y > 754) & ~nd.binary_dilation(gold(c), iterations=2); tone = purple(c)
    if v < 3: back |= tail & ~legs & ~rob
    if name == 'geuru' and v < 3: held = nd.binary_dilation(poly(S['keep'][v]) | nd.binary_opening(skin(c) & (Y < 665), iterations=2), iterations=3); back = (Y > 642) & (al > 0) & ~legs & ~pole & ~far & ~held; tone = back
    bk = a * (back | (poly([(880, 600), (946, 600), (940, 660), (880, 660)]) & ~pole if name == 'geuru' and v == 2 else False))[..., None]
    if f.any(): f &= ~back; bk = near(bk, nd.binary_erosion(back & tone, iterations=1), f); bk[f, :3] *= .8; bk[f, 3] = 255; bk[f, 4] = 0
    fr = a * (~legs & ~back & ~far)[..., None]; hair = np.zeros((h, w), bool)
    if 'hair' in S: hair = nd.binary_dilation(nd.binary_opening((S['hair'](c) & (Y < 480) | skin(c) & (Y < 336)) & (al > 90), iterations=2), iterations=3) & ~pole & (al > 0)
    lab, n = nd.label(hair | (Y < S['neck']) & (al > 0) & ~pole); hair = lab == np.argmax(np.bincount(lab[lab > 0])) if n else hair
    head = lambda q: bighead(q, CX[v] - ox, S['neck'], S['head'], hair | (Y < S['neck']) & ~pole, pole)
    # 무기를 떼어 낸 몸 (공격할 때 무기만 손을 중심으로 돌린다)
    hx, hy = HAND[name][v] if name in HAND else (0, 0); B.hand = (hx - ox, hy); ring = (np.arange(w)[None] - B.hand[0]) ** 2 + (Y - hy) ** 2 < 46 ** 2
    grip = nd.binary_dilation(nd.binary_opening(skin(c) & ring, iterations=1), iterations=3) & (al > 0) if name != 'raon' else np.zeros((h, w), bool)
    wpn = pole & ~grip & ~(blue & (name == 'raon')); rest = fr * (~pole | grip)[..., None]; hole = nd.binary_closing(np.pad(rest[..., 3] > 128, 30), iterations=14)[30:-30, 30:-30] & pole & ~grip & ~legs; rest = near(rest, nd.binary_erosion(rest[..., 3] > 200, iterations=3), hole)
    B.bare, B.wpn, B.grip = head(pre(rest)), pre(a * wpn[..., None]), pre(a * grip[..., None])
    B.back, B.front, B.full = pre(bk), head(pre(fr)), head(pre(a)); B.neck = S['neck']; B.sole = np.nonzero((B.full[..., 3] > 128).any(1))[0][-1]; return B
def tint(u, name):
    u = u.copy(); c = {'danbi': (226, 178, 150), 'mir': (66, 55, 50)}.get(name)
    if c: inner = nd.binary_erosion(u[:, 3] > 200, iterations=3); u[inner, :3] = c; u[~inner, :3] = 20
    return u
def skin_off(im, bg, out):
    d = np.abs(im - bg).max(2); edge = nd.binary_dilation(out, iterations=2) & ~out; al = np.where(out, 0., 1.); al[edge] = np.clip((d[edge] - 4) / 90, 0, 1); k = np.maximum(al, .05)[..., None]
    return np.dstack([np.where(edge[..., None], np.clip((im - bg * (1 - k)) / k, 0, 255), im), al * 255]).astype(np.float32)
def bighead(a, cx, neck, k, m, pole):
    """머리와 머리카락만 목을 기준으로 키운다. 무기는 그 앞에 둔다"""
    t = a * m[..., None]; o = a.copy(); o[:neck] *= ~m[:neck, :, None]; t[neck:neck + 4, int(cx - 50):int(cx + 50)] = a[neck:neck + 4, int(cx - 50):int(cx + 50)]; i = 1 / k; over(o, warp(t, [[i, 0, cx * (1 - i)], [0, i, (neck + 3) * (1 - i)]], (a.shape[1], a.shape[0]))); over(o, a * (pole & (np.arange(a.shape[0])[:, None] < 520))[..., None]); return o

def step(b, v, ph, act=None):
    """걷는 한 장면. ph 한 바퀴에 두 걸음"""
    yaw = v * math.pi / 4; fx, fy = math.sin(yaw), math.cos(yaw) * .36; flat = abs(math.cos(yaw)); size = (b.w, b.h); can = np.zeros((b.h, b.w, 6), np.float32); pose = []; sc = .72
    for i, L in enumerate(b.legs):
        p = (ph + i * .5) % 1; th = b.robe * math.radians(25) * math.cos(p * math.tau) + math.radians(3); sw = max(0, math.sin((p - .5) * math.tau)); kn = math.radians(7 + 9 * max(0, math.sin(p * math.tau)) + (52 - 18 * flat) * sw * (1.25 - p * .5))
        if act: th, kn = [math.radians(q) for q in act['legs'][i]]
        d = lambda t: np.array([math.sin(t) * fx, math.cos(t) + math.sin(t) * fy]); h, k, a = [np.array(q, float) for q in L['j']]; l0, l1 = k[1] - h[1], a[1] - k[1]
        K1 = h + d(th) * l0 + (k[0] - h[0], 0); A1 = K1 + d(th - kn) * l1 + (a[0] - k[0], 0); pose.append([L, h, K1, A1, (th - kn * .9) * abs(fx) * .8, math.sin(th) * math.cos(yaw), i])
    low = max(q[3][1] - q[0]['j'][2][1] + 45 * sc * abs(math.sin(q[4])) for q in pose); dy = -low * .8 - 3
    sway = math.radians(2.6) * abs(fx) + math.radians(1.1) * math.cos(ph * math.tau) * flat; M = spin((b.cx, b.hip), (b.cx, b.hip + dy), sway); M2 = spin((b.cx, b.hip), (b.cx, b.hip + dy), sway * .4 + math.radians(1.6) * math.sin(ph * math.tau * 2) * abs(fx))
    if act: sway = math.radians(act.get('lean', 0)) * (1 if fx > .1 else 0); M = M2 = spin((b.cx, b.hip), (b.cx, b.hip + dy), sway)
    over(can, warp(b.back, M2, size)); order = sorted(pose, key=lambda q: q[5]) if flat > .9 else pose if v == 2 else sorted(pose, key=lambda q: -q[6]) if v == 1 else pose
    for L, h, K1, A1, rot, _, i in order:
        o = np.array([0, dy]); off = np.array([L['dx'], L.get('up', 0)]); j = [np.array(q) - off for q in L['j']]; lay = np.zeros_like(can)
        over(lay, warp(L['shin'], seg(j[1], j[2], K1 + o, A1 + o), size)); over(lay, warp(L['boot'], spin(j[2], A1 + o, -rot), size)); over(lay, warp(L['thigh'], seg(j[0], j[1], h + o, K1 + o), size))
        if v == 2 and i == 0: lay[..., :3] *= .74
        over(can, lay)
    if not act: over(can, warp(b.front, M, size)); return can
    over(can, warp(b.bare, M, size)); r = act.get('turn')
    if r is not None and b.wpn.any(): # 손을 중심으로 돌린 무기
        R = np.vstack([spin(b.hand, b.hand, math.radians(-r)), [0, 0, 1]]); m = np.vstack([M, [0, 0, 1]]); over(can, warp(b.wpn, (R @ m)[:2], size)); over(can, warp(b.grip, M, size))
    return can
def place(b, a, S, dx=0, dy=0):
    k = kx = K; h, w = a.shape[:2]; s = np.stack([np.asarray(Image.fromarray(a[..., c], 'F').resize((round(w * kx), round(h * k)), Image.LANCZOS)) for c in range(6)], -1)
    o = np.zeros((N, N, 6), np.float32); x = round(N / 2 - b.cx * kx + dx); y = round(FOOT - b.sole * k + dy); h, w = s.shape[:2]; X0, Y0, X1, Y1 = max(0, x), max(0, y), min(N, x + w), min(N, y + h); o[Y0:Y1, X0:X1] = s[Y0 - y:Y1 - y, X0 - x:X1 - x]; return free(o)
# 손 그림이 오기 전까지 쓰는 공격: [들기, 더 들기, 내치기, 마무리, 거두기]의 무기 각도(도, +는 시계 반대)
SWING = {'dagger': {0: (-105, -120, 30, 45, -10), 1: (125, 140, 45, 5, 15), 2: (125, 140, 45, 5, 15), 3: (125, 140, 50, 10, 15), 4: (110, 125, 60, 20, 10)}, 'chop': {0: (135, 150, -25, -35, 10), 1: (140, 155, 40, -5, 15), 2: (140, 155, 42, -5, 15), 3: (135, 150, 45, 0, 15), 4: (120, 135, 60, 20, 10)}, 'pole': {0: (22, 30, -48, -62, -20), 1: (18, 26, -72, -82, -30), 2: (18, 26, -78, -88, -30), 3: (18, 26, -72, -82, -30), 4: (14, 20, -40, -50, -20)}, 'staff': {0: (12, 18, -22, -28, -8), 1: (16, 24, -32, -38, -12), 2: (16, 24, -34, -40, -12), 3: (16, 24, -32, -38, -12), 4: (10, 14, -20, -26, -8)}}
WAY = {'geuru': 'dagger', 'raon': 'chop', 'yeoul': 'chop', 'bawi': 'chop', 'mir': 'staff', 'danbi': 'staff', 'hanui': 'pole'}
STAND, BACK, LUNGE, DEEP = ((0, 2), (0, 2)), ((14, 12), (-12, 6)), ((30, 12), (-26, 10)), ((38, 26), (-32, 12))
# 공격 자세 그림: up 치켜들기, cut 내치기. cx 허리의 가운데, head 머리의 가운데, over 무기가 머리 앞에 오는 방향, arm 무기 자리
POSE = {('raon', 'up'): dict(cx=[248, 655, 1000, 1356, 1750], head=[255, 672, 1021, 1366, 1747], neck=302, over=(3,),
    arm=[[(15, 325), (15, 295), (88, 220), (110, 240), (345, 110), (352, 122), (200, 215), (140, 255), (135, 305)], [(430, 330), (430, 300), (495, 222), (518, 240), (735, 102), (742, 112), (610, 212), (550, 262), (548, 305)], [(880, 335), (880, 300), (915, 215), (938, 215), (1003, 84), (1006, 100), (952, 235), (945, 268), (905, 335)], [(1268, 102), (1300, 102), (1505, 228), (1532, 220), (1608, 303), (1602, 332), (1485, 310), (1485, 275), (1400, 228), (1300, 145)], [(1652, 112), (1682, 110), (1890, 230), (1908, 220), (1988, 298), (1982, 328), (1868, 305), (1866, 275), (1800, 238), (1690, 165)]]),
  ('raon', 'cut'): dict(cx=[248, 655, 1000, 1356, 1750], head=[255, 672, 1018, 1368, 1747], neck=304, over=(), cross=(1, 2, 3),
    arm=[[(8, 722), (8, 700), (62, 518), (82, 518), (122, 580), (60, 665)], [(698, 594), (738, 518), (752, 524), (752, 550), (872, 630), (946, 712), (936, 717), (888, 706), (722, 594)], [(1138, 588), (1178, 503), (1195, 510), (1192, 535), (1387, 636), (1431, 688), (1420, 692), (1360, 685), (1164, 572), (1154, 592)], [(1530, 608), (1543, 562), (1543, 526), (1553, 528), (1569, 538), (1563, 555), (1694, 636), (1733, 688), (1722, 692), (1658, 684), (1548, 594)], [(1866, 500), (1890, 500), (1932, 530), (1963, 690), (1950, 695), (1878, 585)]])}
def pose(name, kind, v):
    S = POSE[name, kind]; im = np.asarray(Image.open(ROOT / 'painted' / f'{name}_{kind}.webp').convert('RGB').resize((2000, 1125), Image.LANCZOS)).astype(np.float32); H, W = im.shape[:2]
    bg = np.stack([nd.gaussian_filter1d(np.median(im[[*range(30), *range(H - 30, H)]], 0)[:, c], 40) for c in range(3)], -1)[None]; im[1000:, 1879:][(np.arange(W - 1879) + 1879)[None].repeat(H - 1000, 0) > 1896 - 0] = bg[0, 1940]
    lab, n = nd.label(np.abs(im - bg).max(2) < 11); good = np.r_[0, nd.sum(lab > 0, lab, range(1, n + 1))] > S.get('gap', 1200); good[np.unique(np.r_[lab[0], lab[-1], lab[:, 0], lab[:, -1]])] = True; good[0] = False; cut = skin_off(im, bg, good[lab])
    def flat(p): q = Image.new('L', (W, H)); ImageDraw.Draw(q).polygon(p, fill=1); return np.asarray(q) > 0
    own = {i: flat(S['arm'][i]) for i in S.get('cross', ())}; solid = cut[..., 3] > 0; free_ = solid.copy()
    for q in own.values(): free_ &= ~q # 옆 사람과 겹친 무기는 떼어 두었다가 주인에게 붙인다
    lab, n = nd.label(free_); sz = np.r_[0, nd.sum(lab > 0, lab, range(1, n + 1))]; top = np.argsort(-sz)[:5]; top = sorted(top, key=lambda i: nd.center_of_mass(lab == i)[1]); m = lab == top[v]
    if v - 1 in own: # 무기에 잘려 떨어진 조각도 제 몸으로 돌려준다
        for i in np.unique(lab[nd.binary_dilation(own[v - 1], iterations=3)]):
            if i and i not in top and sz[i] > 200: m = m | (lab == i)
        q = own[v - 1]; r = 60; hole = nd.binary_closing(np.pad(m, r), iterations=r)[r:-r, r:-r] & nd.binary_dilation(q, iterations=2); cut = near(cut, m & ~nd.binary_dilation(q, iterations=4) & nd.binary_erosion(m, iterations=2), hole); m = m | hole
    if v in own: # 무기 둘레에 묻어온 옆 사람의 옷은 뺀다
        gray = own[v] & solid & (im.max(-1) - im.min(-1) < 42) & (im.max(-1) > 78); gray = nd.binary_closing(nd.binary_opening(gray, iterations=1), iterations=4); m = m | nd.binary_dilation(gray, iterations=2) & own[v]
    if own: keep = nd.label(m)[0]; m = keep == np.argmax(np.bincount(keep[keep > 0]))
    xs = np.nonzero(m.any(0))[0]; x0, x1 = xs[0], xs[-1] + 1; ox = x0 - PAD
    a = np.zeros((H, x1 - x0 + PAD * 2, 6), np.float32); a[:, PAD:-PAD, :4] = (cut * nd.binary_dilation(m, iterations=1)[..., None])[:, x0:x1]; h, w = a.shape[:2]; c = a[..., :3]; al = a[..., 3]; mx, mn = c.max(-1), c.min(-1)
    q = Image.new('L', (w, h)); ImageDraw.Draw(q).polygon([(x - ox, y) for x, y in S['arm'][v]], fill=255); area = np.asarray(q) > 0; steel = area & (al > 90) & (mx - mn < .2 * mx + 8) & (mx > 70); blade = nd.binary_dilation(nd.binary_opening(steel, iterations=2), iterations=4) & area & (al > 0)
    a[..., 4] = (SPEC[name]['cloth'](c) & (al > 90)) * 255; a[..., 5] = steel * 255; X = np.arange(w)[None]; Y = np.arange(h)[:, None]; cx = S['head'][v] - ox; nk = S['neck']; box = (abs(X - cx) < S.get('half', 76)) & (Y < nk) & (al > 0) & ~blade; l2, n2 = nd.label(box); box = l2 == np.argmax(np.bincount(l2[l2 > 0])); t = a * box[..., None]; o = pre(a * ~(box)[..., None]); t = pre(t)
    k = SPEC[name]['head']; i = 1 / k; t[nk:nk + 4, int(cx - 45):int(cx + 45)] = pre(a)[nk:nk + 4, int(cx - 45):int(cx + 45)]; over(o, warp(t, [[i, 0, cx * (1 - i)], [0, i, (nk + 3) * (1 - i)]], (w, h)))
    if v in S['over']: over(o, pre(a * blade[..., None]))
    B = type('B', (), {})(); B.w, B.h, B.cx, B.pic = w, h, S['cx'][v] - ox, o; B.sole = np.nonzero((al > 128).any(1))[0][-1]; return B
def view(q):
    name, v = q; S = SPEC[name]; b = body(name, v); F = {0: place(b, b.full, S)}; A = {}; side = 1 if 0 < v < 4 else 0; near_ = 1 if v == 0 else -1 if v == 4 else 0
    br = b.full.copy(); q = warp(b.front, [[1, 0, 0], [0, 1.007, -.007 * b.hip - 2]], (b.w, b.h)); over(br, q); up = (b.front[..., 3] > 0) & (q[..., 3] < 1) & (np.arange(b.h)[:, None] < b.neck + 40); br[up] = 0; F[1] = place(b, br, S)
    for i in range(12): F[2 + i // 2 if i % 2 == 0 else 18 + i // 2] = place(b, step(b, v, i / 12), S)
    w = SWING[WAY[name]][v]; soft = b.robe
    def do(legs, lean, turn, go=0, dy=0): return place(b, step(b, v, 0, dict(legs=tuple((t * soft, k) for t, k in legs), lean=lean, turn=turn)), S, go * side, dy + go * .35 * near_)
    for i, a in enumerate([(BACK, -5, w[0], -5), (BACK, -8, w[1], -9), (LUNGE, 11, w[2], 14), (LUNGE, 13, w[3], 17), (BACK, 4, w[4], 7)]): A[i] = do(*a)
    for i, a in enumerate([(BACK, 6, w[3], 4), (BACK, 8, w[3], 2), (LUNGE, 9, w[2], 16), (LUNGE, 2, w[0], 18), (BACK, 0, w[4], 9)]): A[5 + i] = do(*a)
    for i, a in enumerate([(STAND, -7, w[0], -8), (BACK, -11, w[1], -13), (DEEP, 15, w[2], 20), (DEEP, 18, w[3], 24), (LUNGE, 7, w[4], 12)]): A[10 + i] = do(*a)
    got = {k: pose(name, k, v) for k in ('up', 'cut') if (name, k) in POSE}
    def put(k, lean, go=0, dy=0): p = got[k]; c = (p.cx, p.sole); return place(p, warp(p.pic, spin(c, c, math.radians(lean * side)), (p.w, p.h)), S, go * side, dy + go * .35 * near_)
    if 'up' in got: A[0], A[1], A[7], A[8], A[10], A[11] = put('up', 0, -3), put('up', -4, -8), put('up', 4, 12), put('up', 1, 12), put('up', -2, -6), put('up', -7, -13)
    if 'cut' in got: A[2], A[3], A[5], A[6], A[12], A[13] = put('cut', 0, 12), put('cut', 3, 16), put('cut', -3, 2), put('cut', -6, -1), put('cut', 3, 18), put('cut', 6, 23)
    A[15] = F[0]; F[8], F[9], F[16], F[17] = A[1], A[2], A[10], A[3]; F[14], F[15] = do(STAND, 0, None), do(STAND, -4, None)
    ball = free(step(b, v, 0, dict(legs=((84, 165), (70, 165)), lean=58))); pil = Image.merge('RGBA', [Image.fromarray(ball[..., c].astype(np.uint8)) for c in range(4)]); ext = Image.merge('RGB', [Image.fromarray(ball[..., c].astype(np.uint8)) for c in (4, 5, 3)]); bb = pil.getbbox()
    for i in range(4): # 웅크린 몸을 굴린다
        deg = -i * 90 if side else 0; r = [x.crop(bb).resize((round((bb[2] - bb[0]) * K * 1.02), round((bb[3] - bb[1]) * K * (.8 if side else (.72, .6, .6, .72)[i]))), Image.LANCZOS).rotate(deg, expand=True) for x in (pil, ext)]; o = np.zeros((N, N, 6), np.float32); rw, rh = r[0].size; x, y = (N - rw) // 2, FOOT - rh - (4, 18, 12, 2)[i]; o[y:y + rh, x:x + rw, :4] = np.asarray(r[0]); o[y:y + rh, x:x + rw, 4:] = np.asarray(r[1])[..., :2]; F[10 + i] = o
    face = None
    if v == 0: k = .98 if name not in ('mir', 'bawi') else .86; cx = b.cx; y = max(0, b.neck - 225 - (30 if name == 'mir' else 0)); p = free(b.full.copy())[y:y + int(352 / k) + 1, int(cx - 192 / k):int(cx + 192 / k) + 1, :4]; face = Image.fromarray(p.astype(np.uint8), 'RGBA').resize((384, 352), Image.LANCZOS)
    pack = lambda D: {c: np.clip(a, 0, 255).astype(np.uint8) for c, a in D.items()}; return pack(F), pack(A), face
ORDER = ['haeon', 'raon', 'mir', 'hanui', 'geuru', 'danbi', 'bawi', 'yeoul']
def save(name, done, out):
    n = ORDER.index(name)
    for tail, cols, pick in (('', 24, 0), ('_a', 16, 1)):
        o = np.zeros((8 * N, cols * N, 6), np.uint8)
        for v, r in enumerate(done):
            for c, a in r[pick].items():
                o[v * N:v * N + N, c * N:c * N + N] = a
                if 0 < v < 4: o[(8 - v) * N:(9 - v) * N, c * N:c * N + N] = a[:, ::-1]
        im = Image.fromarray(o[..., :4], 'RGBA'); im.save(out / f'hero_{n}{tail}.webp', quality=93, alpha_quality=100, method=3, exact=True); al = o[..., 3]; L = lum(o[..., :3].astype(np.float32)); g = (o[..., 5] > 128) & (al > 90); c = (o[..., 4] > 128) & (al > 90) & ~g
        d = np.stack([c * 255, g * 255, np.where(al > 30, np.clip(L * np.where(g, 1.3, 1.7), 0, 255), 0)], -1).astype(np.uint8); Image.fromarray(d).resize((cols * N // 2, 4 * N), Image.BOX).save(out / f'hero_{n}{tail}_m.webp', quality=92, method=3)
        if not tail: im.crop((0, 0, 10 * N, 8 * N)).resize((5 * N, 4 * N), Image.LANCZOS).save(out / f'hero_{n}_s.webp', quality=92, alpha_quality=100, method=3, exact=True)
    done[0][2].save(out / f'portrait_{n}.png')
if __name__ == '__main__':
    names = sys.argv[1].split(','); out = Path(sys.argv[2]) if len(sys.argv) > 2 else ROOT.parent / 'art'
    with Pool(4) as p:
        every = p.map(view, [(name, v) for name in names for v in range(5)], 1)
        p.starmap(save, [(name, every[z * 5:z * 5 + 5], out) for z, name in enumerate(names)], 1)
