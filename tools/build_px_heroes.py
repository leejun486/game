#!/usr/bin/env python3
"""Pixel-art ("도트") hero sheets drawn entirely in code.

Each hero is a 32x32 chibi built from pixel primitives (big head, short body), with an auto outline.
Output uses the LPC row numbers the game reads:
  walk 8 up / 9 left / 10 down / 11 right  (col 0 = standing, cols 1-6 = walk cycle)
  attack 12-15 (4 frames), hurt/fall 20 (6 frames)
Left-facing frames are the right-facing ones mirrored.

  python3 tools/build_px_heroes.py            -> assets/sprites/px_<hero>.png
  python3 tools/build_px_heroes.py --preview  -> also a big preview grid in the scratch dir
"""
import math
import os
import sys
from PIL import Image

F = 32
COLS = 7
ROWS = 21
UP, LEFT, DOWN, RIGHT = 0, 1, 2, 3


def hx(s):
    s = s.lstrip('#')
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), 255)


def mix(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3)) + (255,)


def ramp(base):
    """light, base, shade, deep from one hex colour."""
    c = hx(base)
    return (mix(c, (255, 250, 230), 0.35), c, mix(c, (30, 18, 40), 0.32), mix(c, (20, 10, 30), 0.55))


class Cv:
    def __init__(self):
        self.p = [[None] * F for _ in range(F)]

    def px(self, x, y, c):
        if c is not None and 0 <= x < F and 0 <= y < F:
            self.p[y][x] = c

    def get(self, x, y):
        return self.p[y][x] if 0 <= x < F and 0 <= y < F else None

    def rect(self, x, y, w, h, c):
        for j in range(h):
            for i in range(w):
                self.px(x + i, y + j, c)

    def srect(self, x, y, w, h, r, light=True):
        """rect with a lit top-left and shaded right/bottom edge (r = ramp)."""
        self.rect(x, y, w, h, r[1])
        for j in range(h):
            self.px(x + w - 1, y + j, r[2])
        for i in range(w):
            self.px(x + i, y + h - 1, r[2])
        if light and w > 2 and h > 2:
            for j in range(h - 1):
                self.px(x, y + j, r[0])

    def line(self, x0, y0, x1, y1, c):
        dx, dy = abs(x1 - x0), -abs(y1 - y0)
        sx, sy = (1 if x0 < x1 else -1), (1 if y0 < y1 else -1)
        err = dx + dy
        while True:
            self.px(x0, y0, c)
            if x0 == x1 and y0 == y1:
                break
            e2 = 2 * err
            if e2 >= dy:
                err += dy
                x0 += sx
            if e2 <= dx:
                err += dx
                y0 += sy

    def disc(self, cx, cy, r, c):
        for y in range(int(cy - r - 1), int(cy + r + 2)):
            for x in range(int(cx - r - 1), int(cx + r + 2)):
                if (x - cx) ** 2 + (y - cy) ** 2 <= r * r:
                    self.px(x, y, c)

    def mirror(self):
        o = Cv()
        for y in range(F):
            o.p[y] = self.p[y][::-1]
        return o

    def outline(self, oc):
        out = [row[:] for row in self.p]
        for y in range(F):
            for x in range(F):
                if self.p[y][x] is None:
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        q = self.get(x + dx, y + dy)
                        if q is not None and q[3] == 255:
                            out[y][x] = oc
                            break
        self.p = out

    def image(self):
        im = Image.new('RGBA', (F, F), (0, 0, 0, 0))
        for y in range(F):
            for x in range(F):
                if self.p[y][x] is not None:
                    im.putpixel((x, y), self.p[y][x])
        return im


SKIN = ramp('#ffd9b8')
EYE = hx('#2a1830')
WHITE = hx('#ffffff')
BLUSH = hx('#ff9a9a')
STEEL = ramp('#c9d3de')
GOLD = ramp('#f4c04a')
WOOD = ramp('#9a6236')

HEROES = {
    'knight': dict(
        outline=hx('#2a1418'), hair=ramp('#7a3b20'), cloth=ramp('#c8343a'), cloth2=ramp('#8e2230'),
        trim=GOLD, pants=ramp('#4a3a48'), boots=ramp('#5a4a4e'), helm=STEEL, plume=ramp('#e8443a'),
        cape=ramp('#a82430'), weapon='sword', armor=True),
    'elf': dict(
        outline=hx('#1c2414'), hair=ramp('#f2d27a'), cloth=ramp('#4fa64a'), cloth2=ramp('#2f7a3c'),
        trim=ramp('#a8743c'), pants=ramp('#6b4a2e'), boots=ramp('#7a5232'), hood=ramp('#3e8c44'),
        eye=hx('#2f6e3a'), weapon='bow', ears=True, quiver=True),
    'mage': dict(
        outline=hx('#2a1626'), hair=ramp('#5c3a78'), cloth=ramp('#f08cb4'), cloth2=ramp('#c85a8c'),
        trim=ramp('#ffe7a8'), pants=ramp('#7a3a6a'), boots=ramp('#5a2c4e'), fur=ramp('#ff9a44'),
        eye=hx('#c0283c'), weapon='fire', mask=True, sleeves=True, tail=True),
    'shaman': dict(
        outline=hx('#241a28'), hair=ramp('#2a2236'), cloth=ramp('#f6f4ff'), cloth2=ramp('#d8d6ee'),
        trim=ramp('#d8343c'), skirt=ramp('#d8343c'), boots=ramp('#f6f4ff'), pants=ramp('#d8343c'),
        eye=hx('#3a2450'), weapon='bell', long_hair=True, sleeves=True, ribbon=ramp('#ff5a6a')),
    'hwarang': dict(
        outline=hx('#141a2c'), hair=ramp('#262236'), cloth=ramp('#3f7fd8'), cloth2=ramp('#2a56a8'),
        trim=ramp('#f2efe6'), pants=ramp('#e8e4da'), boots=ramp('#3a3244'), band=ramp('#e03a3a'),
        eye=hx('#1e2244'), weapon='sword2', topknot=True),
}


# ---------------------------------------------------------------- body parts
def legs(cv, h, d, step, lift):
    """step: side stride offset, lift: (left, right) lift in px for front/back views."""
    pants, boots = h['pants'], h['boots']
    if h.get('skirt'):
        # long skirt: only the shoe tips peek out under the hem
        if d in (DOWN, UP):
            for i, x in enumerate((12, 17)):
                y = 28 - lift[i]
                cv.rect(x, y, 3, 2, boots[1] if d == DOWN else boots[2])
        else:
            cv.rect(15 + step, 28, 3, 2, boots[1])
            cv.rect(15 - step, 28, 3, 2, boots[2])
        return
    if d in (DOWN, UP):
        for i, x in enumerate((12, 17)):
            y = 25 - lift[i]
            cv.srect(x, y, 3, 3, pants, light=False)
            cv.srect(x, y + 3, 3, 2, boots, light=False)
            cv.px(x, y + 3, boots[0])
    else:
        for k, (dx, back) in enumerate(((-step, True), (step, False))):
            x = 14 + dx
            r_p = pants if not back else (pants[2], pants[2], pants[3], pants[3])
            r_b = boots if not back else (boots[2], boots[2], boots[3], boots[3])
            up = 1 if (step != 0 and back == (k == 0) and abs(step) >= 2 and False) else 0
            cv.srect(x, 25 - up, 3, 3, r_p, light=False)
            cv.srect(x, 28 - up, 4 if not back else 3, 2, r_b, light=False)


def torso(cv, h, d, b):
    c, c2, trim = h['cloth'], h['cloth2'], h['trim']
    y = 18 + b
    if h.get('skirt'):
        # 무녀: white jeogori over a long red chima
        sk = h['skirt']
        if d in (DOWN, UP):
            for j in range(9):
                w = 10 + (j + 1) // 2
                cv.rect(16 - w // 2 - (w % 2), y + 3 + j - (1 if j == 0 else 0), w + (w % 2), 1, sk[1])
            for j in range(9):
                cv.px(16 - (10 + (j + 1) // 2) // 2 - 1, y + 3 + j, sk[0])
                cv.px(16 + (10 + (j + 1) // 2) // 2, y + 3 + j, sk[2])
            for i in range(10, 22, 3):
                cv.px(i, y + 10, sk[2])
            cv.srect(11, y, 10, 5, c)
            if d == DOWN:
                cv.line(16, y, 16, y + 3, c2[2])
                cv.rect(15, y + 3, 3, 1, h['trim'][1])  # goreum ribbon
                cv.px(16, y + 4, h['trim'][1])
                cv.px(17, y + 5, h['trim'][2])
        else:
            for j in range(9):
                w = 8 + (j + 1) // 2
                cv.rect(16 - w // 2, y + 3 + j, w, 1, sk[1])
                cv.px(16 + w // 2 - 1, y + 3 + j, sk[2])
            cv.srect(12, y, 8, 5, c)
        return
    if d in (DOWN, UP):
        cv.srect(11, y, 10, 7, c)
        if h.get('armor'):
            cv.rect(12, y + 1, 8, 4, c2[1])
            cv.rect(12, y + 1, 8, 1, c[0])
            if d == DOWN:
                cv.px(15, y + 2, trim[1]); cv.px(16, y + 2, trim[1]); cv.px(15, y + 3, trim[2]); cv.px(16, y + 3, trim[2])
            cv.rect(11, y + 5, 10, 1, trim[2])
            cv.rect(11, y + 5, 10, 1, h['pants'][1])
            cv.rect(11, y + 5, 10, 1, trim[1])
            cv.rect(11, y + 6, 10, 1, c2[2])
        elif h.get('topknot'):  # durumagi: white collar crossing left over right, red sash
            if d == DOWN:
                cv.line(13, y, 16, y + 3, trim[1]); cv.line(19, y, 16, y + 3, trim[1])
                cv.line(14, y, 16, y + 2, trim[2])
            cv.rect(11, y + 4, 10, 1, h['band'][1])
            cv.px(14, y + 5, h['band'][1]); cv.px(14, y + 6, h['band'][2])
            cv.rect(11, y + 6, 10, 1, c2[2])
            # robe flaps over the legs
            cv.rect(11, y + 7, 4, 2, c2[1]); cv.rect(17, y + 7, 4, 2, c2[1])
            cv.px(14, y + 8, c2[2]); cv.px(20, y + 8, c2[2])
        else:
            if d == DOWN:
                cv.line(14, y, 16, y + 2, trim[1]); cv.line(18, y, 16, y + 2, trim[1])
            cv.rect(11, y + 4, 10, 1, trim[1])
            cv.px(16, y + 4, GOLD[0])
            cv.rect(11, y + 6, 10, 1, c2[1])
            if h.get('sleeves'):  # robe skirt hanging to the knees
                cv.rect(11, y + 7, 10, 2, c2[1])
                cv.rect(11, y + 8, 10, 1, c2[2])
                cv.line(16, y + 5, 16, y + 8, c2[2]) if d == DOWN else None
    else:
        cv.srect(12, y, 8, 7, c)
        if h.get('armor'):
            cv.rect(13, y + 1, 6, 4, c2[1]); cv.rect(13, y + 1, 6, 1, c[0])
            cv.rect(12, y + 5, 8, 1, trim[1]); cv.rect(12, y + 6, 8, 1, c2[2])
        elif h.get('topknot'):
            cv.line(18, y, 17, y + 3, trim[1])
            cv.rect(12, y + 4, 8, 1, h['band'][1])
            cv.rect(12, y + 7, 7, 2, c2[1]); cv.px(18, y + 8, c2[2])
        else:
            cv.line(18, y, 17, y + 2, trim[1])
            cv.rect(12, y + 4, 8, 1, trim[1])
            if h.get('sleeves'):
                cv.rect(12, y + 7, 8, 2, c2[1]); cv.rect(12, y + 8, 8, 1, c2[2])
    if h.get('armor'):  # pauldrons
        if d in (DOWN, UP):
            cv.srect(9, y - 1, 4, 3, STEEL); cv.srect(19, y - 1, 4, 3, STEEL)
        else:
            cv.srect(14, y - 1, 5, 3, STEEL)


def arm(cv, h, x, y, length=5, wide=False, dark=False):
    c = h['cloth']
    if dark:
        c = (c[2], c[2], c[3], c[3])
    w = 3 if wide else 2
    cv.srect(x, y, w, length, c, light=False)
    if wide:  # hanbok sleeve flares at the cuff
        cv.rect(x - 1 if x < 16 else x, y + length - 2, w + 1, 2, c[1] if not dark else c[2])
        cv.rect(x - 1 if x < 16 else x, y + length - 1, w + 1, 1, h['trim'][1] if h.get('trim') and not dark else c[2])
    sk = SKIN if not dark else (SKIN[2], SKIN[2], SKIN[3], SKIN[3])
    if h.get('armor'):
        sk = STEEL
    cv.rect(x if not wide else x + (0 if x < 16 else 1), y + length, 2, 2, sk[1])
    cv.px(x + (1 if not wide or x < 16 else 2), y + length + 1, sk[2])


def head(cv, h, d, b):
    """big chibi head: x 8..23, y 3..18 (+bob)."""
    hair = h['hair']
    y0 = 3 + b
    # back-of-head long hair (drawn first, behind everything else on the head)
    if h.get('long_hair') and d != DOWN:
        if d == UP:
            cv.srect(9, y0 + 8, 14, 13, hair)
            for x in range(10, 22, 2):
                cv.px(x, y0 + 20, hair[2])
        else:
            cv.srect(8, y0 + 8, 8, 13, hair)
    # skull silhouette
    def blob(col, x0, x1, ya, yb):
        for y in range(ya, yb + 1):
            inset = 0
            if y == ya:
                inset = 3
            elif y == ya + 1:
                inset = 1
            elif y == yb:
                inset = 2
            elif y == yb - 1:
                inset = 1
            for x in range(x0 + inset, x1 - inset + 1):
                cv.px(x, y, col)
    blob(hair[1], 8, 23, y0, y0 + 15)
    if d == DOWN:
        # face
        for y in range(y0 + 6, y0 + 16):
            inset = 2 if y >= y0 + 14 else 1 if y >= y0 + 13 else 0
            for x in range(10 + inset, 22 - inset):
                cv.px(x, y, SKIN[1])
        for x in range(11, 21):
            cv.px(x, y0 + 15, SKIN[2])
        # bangs: jagged fringe
        fringe = [7, 8, 7, 6, 7, 8, 8, 7, 6, 7, 8, 7]
        for i, x in enumerate(range(10, 22)):
            for y in range(y0 + 4, y0 + fringe[i] + 1):
                cv.px(x, y, hair[1])
            cv.px(x, y0 + fringe[i], hair[2])
        # side locks
        for y in range(y0 + 6, y0 + 14):
            cv.px(9, y, hair[1]); cv.px(22, y, hair[1])
            cv.px(10, y, hair[2] if y < y0 + 11 else SKIN[1])
            cv.px(21, y, hair[2] if y < y0 + 11 else SKIN[1])
        # shine
        cv.rect(12, y0 + 2, 3, 1, hair[0]); cv.px(11, y0 + 3, hair[0])
        # eyes
        eye = h.get('eye', EYE)
        for ex in (12, 18):
            cv.rect(ex, y0 + 9, 2, 3, eye)
            cv.px(ex, y0 + 9, EYE)
            cv.px(ex + 1, y0 + 9, EYE)
            cv.px(ex, y0 + 10, WHITE)
            cv.px(ex + 1, y0 + 11, mix(eye, (255, 255, 255), 0.35))
        cv.px(11, y0 + 12, BLUSH); cv.px(20, y0 + 12, BLUSH)
        cv.px(15, y0 + 13, SKIN[3]); cv.px(16, y0 + 13, SKIN[3])
    elif d == RIGHT:
        for y in range(y0 + 6, y0 + 16):
            inset = 2 if y >= y0 + 14 else 1 if y >= y0 + 13 else 0
            for x in range(15, 23 - inset):
                cv.px(x, y, SKIN[1])
        for x in range(15, 21):
            cv.px(x, y0 + 15, SKIN[2])
        fringe = [8, 7, 6, 7, 8, 7, 6]
        for i, x in enumerate(range(15, 22)):
            for y in range(y0 + 4, y0 + fringe[i] + 1):
                cv.px(x, y, hair[1])
            cv.px(x, y0 + fringe[i], hair[2])
        cv.px(22, y0 + 5, hair[1]); cv.px(22, y0 + 6, hair[2])
        # hair mass at the back, ear in front of it
        for y in range(y0 + 6, y0 + 14):
            for x in range(8, 15):
                cv.px(x, y, hair[1] if x < 14 else hair[2])
        cv.rect(14, y0 + 9, 2, 3, SKIN[1]); cv.px(14, y0 + 11, SKIN[2])
        cv.rect(10, y0 + 2, 4, 1, hair[0])
        eye = h.get('eye', EYE)
        cv.rect(19, y0 + 9, 2, 3, eye)
        cv.px(19, y0 + 9, EYE); cv.px(20, y0 + 9, EYE)
        cv.px(20, y0 + 10, WHITE)
        cv.px(20, y0 + 12, BLUSH)
        cv.px(22, y0 + 13, SKIN[3])
    else:  # UP: back of the head
        for x in range(10, 22):
            cv.px(x, y0 + 14, hair[2])
        cv.rect(12, y0 + 2, 4, 1, hair[0])
        for x in (12, 15, 19):
            cv.line(x, y0 + 8, x, y0 + 13, hair[2])
    if h.get('ears'):  # elf: long pointed ears
        if d == DOWN:
            for i in range(3):
                cv.px(7 - i, y0 + 9 - i, SKIN[1]); cv.px(24 + i, y0 + 9 - i, SKIN[1])
                cv.px(7 - i, y0 + 10 - i, SKIN[2]); cv.px(24 + i, y0 + 10 - i, SKIN[2])
            cv.px(8, y0 + 10, SKIN[1]); cv.px(23, y0 + 10, SKIN[1])
        elif d == RIGHT:
            for i in range(4):
                cv.px(13 - i, y0 + 9 - i, SKIN[1]); cv.px(13 - i, y0 + 10 - i, SKIN[2])
        else:
            for i in range(3):
                cv.px(7 - i, y0 + 9 - i, SKIN[2]); cv.px(24 + i, y0 + 9 - i, SKIN[2])
    headwear(cv, h, d, y0)


def headwear(cv, h, d, y0):
    if h.get('helm'):  # 강철 기사: open-face sallet with a red plume
        st = h['helm']
        for y in range(y0 - 1, y0 + 7):
            inset = 3 if y == y0 - 1 else 1 if y == y0 else 0
            for x in range(7 + inset, 25 - inset):
                cv.px(x, y, st[1])
        cv.rect(10, y0, 5, 1, st[0]); cv.px(9, y0 + 1, st[0])
        cv.rect(7, y0 + 6, 18, 1, st[2])
        cv.rect(7, y0 + 5, 18, 1, h['cloth'][1])  # red band
        if d == DOWN:
            cv.rect(15, y0 + 5, 2, 4, st[1]); cv.px(16, y0 + 8, st[2])  # nasal
            for y in range(y0 + 6, y0 + 13):
                cv.px(8, y, st[1]); cv.px(9, y, st[2]); cv.px(23, y, st[1]); cv.px(22, y, st[2])
        elif d == RIGHT:
            for y in range(y0 + 6, y0 + 14):
                for x in range(8, 15):
                    cv.px(x, y, st[1] if x > 9 else st[2])
            cv.rect(10, y0 + 13, 5, 1, st[2])
        else:
            for y in range(y0 + 6, y0 + 15):
                for x in range(8, 24):
                    cv.px(x, y, st[1] if 9 < x < 22 else st[2])
            cv.rect(9, y0 + 14, 14, 1, st[2])
        pl = h['plume']
        if d == RIGHT:
            for i in range(6):
                cv.rect(13 - i, y0 - 3 + i // 2, 2, 2, pl[1] if i < 4 else pl[2])
            cv.px(14, y0 - 3, pl[0])
        else:
            cv.rect(15, y0 - 4, 2, 4, pl[1]); cv.px(15, y0 - 4, pl[0]); cv.px(16, y0 - 1, pl[2])
            cv.rect(14, y0 - 3, 1, 2, pl[2]); cv.rect(17, y0 - 3, 1, 2, pl[2])
    if h.get('hood'):  # 궁수: green hood with a feather
        ho = h['hood']
        for y in range(y0 - 1, y0 + 6):
            inset = 4 if y == y0 - 1 else 2 if y == y0 else 1 if y == y0 + 1 else 0
            for x in range(8 + inset, 24 - inset):
                cv.px(x, y, ho[1])
        cv.rect(8, y0 + 5, 16, 1, ho[2])
        cv.rect(11, y0, 5, 1, ho[0])
        if d == DOWN:
            for y in range(y0 + 5, y0 + 12):
                cv.px(8, y, ho[2]); cv.px(23, y, ho[2])
        elif d == RIGHT:
            for y in range(y0 + 5, y0 + 15):
                for x in range(8, 12):
                    cv.px(x, y, ho[1] if x > 8 else ho[2])
            cv.line(9, y0 + 14, 6, y0 + 17, ho[2])
        else:
            for y in range(y0 + 5, y0 + 15):
                for x in range(9, 23):
                    cv.px(x, y, ho[1] if 10 < x < 21 else ho[2])
            cv.line(16, y0 + 14, 16, y0 + 17, ho[2]); cv.px(15, y0 + 16, ho[1]); cv.px(17, y0 + 16, ho[1])
        fx = 21 if d != RIGHT else 10
        cv.line(fx, y0 + 1, fx + (2 if d != RIGHT else -2), y0 - 3, hx('#e8463c'))
        cv.px(fx + (1 if d != RIGHT else -1), y0 - 2, hx('#ffd36a'))
    if h.get('mask'):  # 여우 도사: fox ears on top, white fox mask
        fu = h['fur']
        for side in ((10, 1), (21, -1)) if d != RIGHT else ((13, 1), (18, 1)):
            x, s = side
            for i in range(5):
                w = max(1, 4 - i)
                for k in range(w):
                    cv.px(x + (k if s > 0 else -k) + (i // 2) * s * 0, y0 + 1 - i, fu[1] if k < w - 1 else fu[2])
            cv.px(x + s, y0, hx('#ffe0ea')); cv.px(x + s, y0 - 1, hx('#ffe0ea'))
        if d == DOWN:
            m = hx('#fbfaf6')
            for y in range(y0 + 7, y0 + 12):
                for x in range(11, 21):
                    cv.px(x, y, m)
            cv.rect(11, y0 + 11, 10, 1, hx('#dcd6d0'))
            cv.rect(15, y0 + 12, 2, 1, m)  # snout
            for ex in (12, 18):
                cv.rect(ex, y0 + 9, 2, 1, EYE)
                cv.px(ex + (0 if ex < 16 else 1), y0 + 8, hx('#d8283c'))
                cv.px(ex + (-1 if ex < 16 else 2), y0 + 9, hx('#d8283c'))
            cv.px(15, y0 + 7, hx('#d8283c')); cv.px(16, y0 + 7, hx('#d8283c'))
            cv.px(16, y0 + 13, SKIN[3])
        elif d == RIGHT:
            m = hx('#fbfaf6')
            for y in range(y0 + 7, y0 + 12):
                for x in range(16, 23):
                    cv.px(x, y, m)
            cv.rect(22, y0 + 9, 2, 2, m)
            cv.rect(16, y0 + 11, 7, 1, hx('#dcd6d0'))
            cv.rect(19, y0 + 9, 2, 1, EYE); cv.px(21, y0 + 8, hx('#d8283c')); cv.px(18, y0 + 9, hx('#d8283c'))
            cv.line(15, y0 + 8, 15, y0 + 10, hx('#d8283c'))
    if h.get('ribbon') and d != DOWN:
        rb = h['ribbon']
        if d == UP:  # a red bow tying the long hair at the nape
            cv.rect(12, y0 + 12, 3, 2, rb[1]); cv.rect(17, y0 + 12, 3, 2, rb[1])
            cv.px(12, y0 + 12, rb[0]); cv.px(19, y0 + 13, rb[2])
            cv.rect(15, y0 + 12, 2, 2, rb[2])
            cv.px(15, y0 + 14, rb[1]); cv.px(14, y0 + 15, rb[1]); cv.px(16, y0 + 14, rb[1]); cv.px(17, y0 + 15, rb[1])
        else:
            cv.rect(9, y0 + 6, 3, 2, rb[1]); cv.rect(10, y0 + 8, 1, 3, rb[2])
    if h.get('ribbon') and d == DOWN:
        rb = h['ribbon']
        cv.rect(20, y0 + 3, 3, 2, rb[1]); cv.px(21, y0 + 3, rb[0]); cv.px(23, y0 + 5, rb[2])
        # binyeo hair pin
        cv.line(19, y0 + 2, 25, y0 + 1, GOLD[1])
    if h.get('topknot'):  # 화랑: sangtu topknot with a red headband
        hr, bd = h['hair'], h['band']
        if d == RIGHT:
            cv.srect(11, y0 - 4, 5, 5, hr); cv.rect(12, y0 - 1, 3, 1, GOLD[1])
        else:
            cv.srect(13, y0 - 4, 6, 5, hr); cv.rect(14, y0 - 1, 4, 1, GOLD[1])
            cv.px(14, y0 - 3, hr[0])
        if d == DOWN:
            cv.rect(10, y0 + 4, 12, 1, bd[1]); cv.rect(10, y0 + 5, 12, 1, bd[2])
            cv.px(16, y0 + 4, GOLD[0])
        elif d == RIGHT:
            cv.rect(9, y0 + 4, 13, 1, bd[1]); cv.rect(9, y0 + 5, 13, 1, bd[2])
            cv.line(9, y0 + 5, 5, y0 + 10, bd[1]); cv.line(10, y0 + 6, 7, y0 + 11, bd[2])
        else:
            cv.rect(8, y0 + 4, 16, 1, bd[1]); cv.rect(8, y0 + 5, 16, 1, bd[2])
            cv.line(15, y0 + 6, 13, y0 + 13, bd[1]); cv.line(17, y0 + 6, 19, y0 + 12, bd[2])


def back_items(cv, h, d, b):
    """things worn on the back: cape, quiver, fox tail. Visible mostly from behind/side."""
    y = 18 + b
    if h.get('cape'):
        cp = h['cape']
        if d == UP:
            for j in range(10):
                w = 12 + j // 3
                cv.rect(16 - w // 2, y + j, w, 1, cp[1])
                cv.px(16 - w // 2, y + j, cp[0]); cv.px(16 + w // 2 - 1, y + j, cp[2])
            for x in range(11, 21, 3):
                cv.line(x, y + 4, x, y + 9, cp[2])
        elif d == RIGHT:
            for j in range(10):
                cv.rect(10 - j // 4, y + j, 4, 1, cp[2] if j > 6 else cp[1])
        else:
            cv.rect(9, y + 2, 2, 7, cp[2]); cv.rect(21, y + 2, 2, 7, cp[2])
    if h.get('quiver'):
        qv = WOOD
        if d == UP:
            cv.srect(17, y - 2, 4, 9, qv)
            for i, c in enumerate((hx('#f2f2f2'), hx('#e8463c'), hx('#f2f2f2'))):
                cv.rect(17 + i, y - 4, 1, 2, c)
            cv.line(12, y, 20, y + 6, h['trim'][2])
        elif d == RIGHT:
            cv.srect(9, y - 1, 3, 8, qv)
            cv.rect(9, y - 3, 1, 2, hx('#f2f2f2')); cv.rect(10, y - 4, 1, 2, hx('#e8463c'))
        else:
            cv.rect(20, y - 3, 1, 2, hx('#f2f2f2')); cv.rect(21, y - 4, 1, 2, hx('#e8463c'))
    if h.get('tail'):
        fu = h['fur']
        if d == UP:
            cv.disc(16, y + 9, 3, fu[1]); cv.disc(17, y + 7, 2, fu[0]); cv.rect(15, y + 11, 3, 1, hx('#fff4ea'))
        elif d == RIGHT:
            cv.disc(9, y + 6, 3, fu[1]); cv.disc(7, y + 4, 2, fu[0]); cv.px(6, y + 3, hx('#fff4ea')); cv.px(5, y + 2, hx('#fff4ea'))
        else:
            cv.disc(22, y + 6, 2.5, fu[2]); cv.px(24, y + 4, hx('#fff4ea'))


# ---------------------------------------------------------------- weapons
def blade(cv, x, y, ang, length, kind='sword'):
    """a weapon held at (x, y) pointing along ang (radians, 0 = right, screen y down)."""
    ca, sa = math.cos(ang), math.sin(ang)
    px_, py_ = -sa, ca  # perpendicular
    if kind in ('sword', 'sword2'):
        hilt = GOLD if kind == 'sword' else ramp('#e03a3a')
        # grip behind the hand
        cv.line(x, y, int(round(x - ca * 2)), int(round(y - sa * 2)), WOOD[2])
        for k in (-2, -1, 0, 1, 2):
            cv.px(int(round(x + ca + px_ * k)), int(round(y + sa + py_ * k)), hilt[1] if abs(k) < 2 else hilt[2])
        bx0, by0 = x + ca * 2, y + sa * 2
        bx1, by1 = x + ca * length, y + sa * length
        side = 1 if py_ >= 0 else -1
        cv.line(int(round(bx0 + px_ * side)), int(round(by0 + py_ * side)), int(round(bx1 - ca + px_ * side)), int(round(by1 - sa + py_ * side)), STEEL[2])
        cv.line(int(round(bx0)), int(round(by0)), int(round(bx1)), int(round(by1)), STEEL[0])
    elif kind == 'bow':
        # bow arc perpendicular to the aim, string through the hand
        r = 6
        pts = []
        for i in range(-5, 6):
            a = i / 5 * 1.05
            pts.append((x + ca * (math.cos(a) * r - r + 2) + px_ * math.sin(a) * r, y + sa * (math.cos(a) * r - r + 2) + py_ * math.sin(a) * r))
        for (ax, ay), (bx, by) in zip(pts, pts[1:]):
            cv.line(int(round(ax)), int(round(ay)), int(round(bx)), int(round(by)), WOOD[1])
        cv.line(int(round(pts[0][0])), int(round(pts[0][1])), int(round(pts[-1][0])), int(round(pts[-1][1])), hx('#f4efe0'))
        cv.px(int(round(pts[5][0])), int(round(pts[5][1])), WOOD[0])


def bow_draw(cv, x, y, ang, pull):
    """bow drawn back by pull px with an arrow nocked."""
    ca, sa = math.cos(ang), math.sin(ang)
    px_, py_ = -sa, ca
    r = 6
    pts = []
    for i in range(-5, 6):
        a = i / 5 * 1.0
        pts.append((x + ca * (math.cos(a) * r - r + 3) + px_ * math.sin(a) * r, y + sa * (math.cos(a) * r - r + 3) + py_ * math.sin(a) * r))
    nx, ny = x - ca * pull, y - sa * pull
    cv.line(int(round(pts[0][0])), int(round(pts[0][1])), int(round(nx)), int(round(ny)), hx('#f4efe0'))
    cv.line(int(round(pts[-1][0])), int(round(pts[-1][1])), int(round(nx)), int(round(ny)), hx('#f4efe0'))
    for (ax, ay), (bx, by) in zip(pts, pts[1:]):
        cv.line(int(round(ax)), int(round(ay)), int(round(bx)), int(round(by)), WOOD[1])
    if pull > 0:
        cv.line(int(round(nx)), int(round(ny)), int(round(x + ca * 6)), int(round(y + sa * 6)), WOOD[0])
        cv.px(int(round(x + ca * 7)), int(round(y + sa * 7)), STEEL[0])
        cv.px(int(round(nx - ca)), int(round(ny - sa)), hx('#e8463c'))


def flame(cv, x, y, s):
    """foxfire: a blue-white wisp."""
    cols = (hx('#ffffff'), hx('#a8f0ff'), hx('#4ab8ff'), hx('#2a6cd8'))
    cv.disc(x, y, s + 0.6, cols[3])
    cv.disc(x, y - 1, s, cols[2])
    cv.disc(x, y - 1, max(0.5, s - 1), cols[1])
    cv.px(x, y - 1, cols[0])
    for k in range(s + 1):
        cv.px(x, y - s - 1 - k, cols[2 if k < s else 3])


def bells(cv, x, y, swing):
    """무녀방울: a handle with a cluster of golden bells."""
    cv.line(x, y, x, y + 3, WOOD[1])
    for dx, dy in ((-1, 4), (1, 4), (0, 6), (-2, 6), (2, 6)):
        bx = x + dx + swing
        cv.px(bx, y + dy, GOLD[1]); cv.px(bx, y + dy + 1, GOLD[2]); cv.px(bx - 1 if dx < 0 else bx, y + dy, GOLD[0])
    cv.line(x, y + 2, x + 3 + swing, y + 5, hx('#ff5a6a'))
    cv.line(x, y + 2, x - 3 + swing, y + 6, hx('#5aa8ff'))


# ---------------------------------------------------------------- frames
WALK = [  # (left lift, right lift, bob, arm swing, side stride)
    (0, 0, 0, 0, 0),
    (1, 0, -1, 1, 2), (2, 0, -1, 1, 1), (0, 0, 0, 0, 0),
    (0, 1, -1, -1, -2), (0, 2, -1, -1, -1), (0, 0, 0, 0, 0),
]
WALK[3] = (0, 0, 0, 0, -1)
WALK[6] = (0, 0, 0, 0, 1)


def figure(h, d, ll=0, rl=0, b=0, sw=0, step=0, atk=None):
    """draw one facing (UP/DOWN/RIGHT; LEFT is mirrored by the caller). atk = (frame) or None."""
    cv = Cv()
    wide = bool(h.get('sleeves'))
    wpn = h['weapon']
    hand = None  # where the weapon hand ends up
    pose = attack_pose(h, d, atk) if atk is not None else None

    if d == UP:
        # weapon in front of the hero is hidden behind the body: draw it first
        if pose:
            pose['draw'](cv)
        legs(cv, h, d, step, (ll, rl))
        torso(cv, h, d, b)
        la = pose['la'] if pose else 19 + b + sw
        ra = pose['ra'] if pose else 19 + b - sw
        arm(cv, h, 9, la, wide=wide); arm(cv, h, 21 if not wide else 20, ra, wide=wide)
        head(cv, h, d, b)
        back_items(cv, h, d, b)
        if not pose:
            idle_weapon(cv, h, d, b, sw)
    elif d == DOWN:
        back_items(cv, h, d, b)
        if not pose:
            idle_weapon_back(cv, h, d, b)
        legs(cv, h, d, step, (ll, rl))
        torso(cv, h, d, b)
        la = pose['la'] if pose else 19 + b + sw
        ra = pose['ra'] if pose else 19 + b - sw
        arm(cv, h, 9, la, wide=wide); arm(cv, h, 21 if not wide else 20, ra, wide=wide)
        head(cv, h, d, b)
        if pose:
            pose['draw'](cv)
        else:
            idle_weapon(cv, h, d, b, sw)
    else:  # RIGHT
        back_items(cv, h, d, b)
        ba = pose['ba'] if pose else 19 + b
        arm(cv, h, 13 + (0 if not pose else 0), ba, dark=True, wide=wide)
        if not pose:
            idle_weapon_back(cv, h, d, b)
        legs(cv, h, d, step, (ll, rl))
        torso(cv, h, d, b)
        head(cv, h, d, b)
        fa = pose['fa'] if pose else (16 - sw, 19 + b)
        if pose and pose.get('under'):
            pose['draw'](cv)
        arm(cv, h, fa[0], fa[1], wide=wide)
        if pose and not pose.get('under'):
            pose['draw'](cv)
        elif not pose:
            idle_weapon(cv, h, d, b, sw)
    cv.outline(h['outline'])
    return cv


def idle_weapon_back(cv, h, d, b):
    pass


def idle_weapon(cv, h, d, b, sw):
    w = h['weapon']
    y = 19 + b
    if d == DOWN:
        hx_, hy = 22, y - sw + 6
        if w in ('sword', 'sword2'):
            blade(cv, hx_, hy, -math.pi / 2 + 0.25, 10, w)
        elif w == 'bow':
            blade(cv, hx_, hy - 1, 0, 0, 'bow')
        elif w == 'fire':
            flame(cv, 23, hy - 1 + (sw > 0), 1)
        elif w == 'bell':
            bells(cv, 22, hy - 1, sw)
    elif d == RIGHT:
        hx_, hy = 17 - sw, y + 6
        if w in ('sword', 'sword2'):
            blade(cv, hx_, hy, -math.pi / 2 + 0.55, 10, w)
        elif w == 'bow':
            blade(cv, hx_ + 1, hy, 0, 0, 'bow')
        elif w == 'fire':
            flame(cv, hx_ + 2, hy - 1, 1)
        elif w == 'bell':
            bells(cv, hx_ + 1, hy - 1, -sw)
    else:  # UP: weapons peek over the shoulder
        if w in ('sword', 'sword2'):
            blade(cv, 10, y + 6 + sw, -math.pi / 2 - 0.25, 10, w)
            # re-draw arm hand over the grip
        elif w == 'bow':
            cv.line(9, y + 1, 13, y - 5, WOOD[1])


def attack_pose(h, d, f):
    """arm positions and a weapon-draw closure for attack frame f (0..3)."""
    w = h['weapon']
    y = 19
    P = {}
    if w in ('sword', 'sword2'):
        # wind up -> fast slash -> follow through -> recover
        if d == DOWN:
            angs = [-2.3, -0.4, 1.9, 1.2]
            hands = [(22, 16), (23, 21), (16, 27), (19, 25)]
            P['la'] = y; P['ra'] = [y - 4, y, y + 2, y + 1][f]
            a, (hx_, hy) = angs[f], hands[f]
            P['draw'] = lambda cv: (blade(cv, hx_, hy, a, 11, w), f == 1 and swoosh(cv, 16, 20, 11, -2.6, 0.9))
        elif d == UP:
            angs = [-0.9, -2.1, -3.0, -2.6]
            hands = [(10, 15), (9, 13), (8, 17), (9, 18)]
            P['la'] = [y - 4, y - 5, y - 1, y][f]; P['ra'] = y
            a, (hx_, hy) = angs[f], hands[f]
            P['draw'] = lambda cv: blade(cv, hx_, hy, a, 11, w)
        else:
            angs = [-2.2, -0.7, 0.55, 0.3]
            hands = [(14, 17), (19, 18), (21, 24), (19, 24)]
            P['ba'] = y; P['fa'] = [(14, y - 3), (17, y - 2), (17, y + 1), (16, y + 1)][f]
            a, (hx_, hy) = angs[f], hands[f]
            P['under'] = f == 0
            P['draw'] = lambda cv: (blade(cv, hx_, hy, a, 11, w), f == 1 and swoosh(cv, 15, 20, 12, -1.6, 0.9))
    elif w == 'bow':
        pulls = [1, 4, 0, 0]
        if d == DOWN:
            P['la'] = y; P['ra'] = y - 1
            P['draw'] = lambda cv: bow_draw(cv, 18, 24, math.pi / 2, pulls[f])
        elif d == UP:
            P['la'] = y - 2; P['ra'] = y - 2
            P['draw'] = lambda cv: bow_draw(cv, 16, 14, -math.pi / 2, pulls[f])
        else:
            P['ba'] = y - 1; P['fa'] = (18, y - 1)
            P['draw'] = lambda cv: bow_draw(cv, 21, 22, 0, pulls[f])
    else:  # casters: arms rise, the charm or flame flares
        rise = [1, 4, 4, 2][f]
        if d == DOWN:
            P['la'] = y - rise; P['ra'] = y - rise
        elif d == UP:
            P['la'] = y - rise; P['ra'] = y - rise
        else:
            P['ba'] = y - rise; P['fa'] = (17, y - rise)
        if w == 'fire':
            size = [1, 2, 3, 1][f]
            if d == DOWN:
                P['draw'] = lambda cv: (flame(cv, 11, 23 - rise, size - 1 if size > 1 else 1), flame(cv, 22, 23 - rise, size))
            elif d == UP:
                P['draw'] = lambda cv: (flame(cv, 7, 22 - rise, size), flame(cv, 25, 22 - rise, size))
            else:
                P['draw'] = lambda cv: flame(cv, 22, 22 - rise, size)
        else:
            swing = [0, 2, -2, 1][f]
            if d == DOWN:
                P['draw'] = lambda cv: (bells(cv, 22, 22 - rise, swing), f in (1, 2) and sparkle(cv, 16, 4, f))
            elif d == UP:
                P['draw'] = lambda cv: bells(cv, 10, 18 - rise, swing)
            else:
                P['draw'] = lambda cv: (bells(cv, 19, 22 - rise, swing), f in (1, 2) and sparkle(cv, 24, 10, f))
    return P


def swoosh(cv, cx, cy, r, a0, a1):
    """white arc trail behind a fast slash."""
    n = 14
    for i in range(n):
        a = a0 + (a1 - a0) * i / (n - 1)
        x, y = cx + math.cos(a) * r, cy + math.sin(a) * r
        cv.px(int(round(x)), int(round(y)), (255, 255, 255, 200) if i > 3 else (210, 230, 255, 140))
    return True


def sparkle(cv, x, y, f):
    c = hx('#fff6b0')
    cv.px(x, y, WHITE)
    for k in (1, 2) if f == 1 else (1,):
        cv.px(x + k, y, c); cv.px(x - k, y, c); cv.px(x, y + k, c); cv.px(x, y - k, c)
    return True


def build(name, h):
    sheet = Image.new('RGBA', (F * COLS, F * ROWS), (0, 0, 0, 0))

    def put(row, col, cv):
        sheet.paste(cv.image(), (col * F, row * F))

    for d in (UP, DOWN, RIGHT):
        for i, (ll, rl, b, sw, st) in enumerate(WALK):
            cv = figure(h, d, ll, rl, b, sw, st)
            put(8 + d, i, cv)
            if d == RIGHT:
                put(8 + LEFT, i, cv.mirror())
        for f in range(4):
            cv = figure(h, d, atk=f)
            put(12 + d, f, cv)
            if d == RIGHT:
                put(12 + LEFT, f, cv.mirror())
    # hurt / fall: the front pose tilts and sinks
    base = figure(h, DOWN).image()
    for f in range(6):
        k = f / 5
        im = base.rotate(-k * 80, resample=Image.NEAREST, center=(16, 29))
        sheet.paste(im, (f * F, 20 * F), im)
    return sheet


def main():
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    out = os.path.join(root, 'assets', 'sprites')
    sheets = {}
    for name, h in HEROES.items():
        sh = build(name, h)
        sh.save(os.path.join(out, f'px_{name}.png'))
        sheets[name] = sh
        print('wrote', f'px_{name}.png', sh.size)
    if '--preview' in sys.argv:
        dst = sys.argv[sys.argv.index('--preview') + 1]
        rows = [10, 11, 8, 9, 12 + 2, 12 + 3, 12 + 0]
        S = 6
        pv = Image.new('RGBA', (F * COLS * S, F * len(rows) * len(sheets) * S // 1), (70, 96, 70, 255))
        for k, sh in enumerate(sheets.values()):
            for ri, r in enumerate(rows):
                strip = sh.crop((0, r * F, F * COLS, (r + 1) * F)).resize((F * COLS * S, F * S), Image.NEAREST)
                pv.paste(strip, (0, (k * len(rows) + ri) * F * S), strip)
        pv.save(dst)
        print('preview', dst)


if __name__ == '__main__':
    main()
