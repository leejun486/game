#!/usr/bin/env python3
"""Pixel-art ("도트") hero sheets drawn entirely in code.

Each hero is a 48x48 chibi built from pixel primitives (big head, short body) with a coloured
selective outline. Output rows (the LPC numbers the game reads, plus a few of our own):
   4-7  idle   up/left/down/right, 8 frames (breathing, a blink on the last frame)
   8-11 walk   col 0 = standing, cols 1-6 = walk cycle (hair, cape and tails sway)
  12-15 attack 5 frames (wind-up, smear, hit, follow-through, recover)
  16-19 hurt   2 frames (flinch, recover)
  20    fall   6 frames
Left-facing frames are the right-facing ones mirrored.

  python3 tools/build_px_heroes.py                 -> assets/sprites/px_<hero>.png
  python3 tools/build_px_heroes.py --preview out.png
"""
import colorsys
import math
import os
import sys
from PIL import Image

F = 48
COLS = 8
ROWS = 21
UP, LEFT, DOWN, RIGHT = 0, 1, 2, 3


def hx(s, a=255):
    s = s.lstrip('#')
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), a)


def mix(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3)) + (255,)


def vivid(c, sat=1.18, val=1.05):
    h, s, v = colorsys.rgb_to_hsv(c[0] / 255, c[1] / 255, c[2] / 255)
    r, g, b = colorsys.hsv_to_rgb(h, min(1, s * sat), min(1, v * val))
    return (int(r * 255), int(g * 255), int(b * 255), 255)


def ramp(base):
    """light, base, shade, deep: lights lean warm, shadows lean violet (hue-shifted, bright)."""
    c = vivid(hx(base))
    return (mix(c, (255, 248, 214), 0.42), c, mix(c, (70, 36, 120), 0.3), mix(c, (40, 16, 70), 0.55))


def dim(r):
    return (r[2], r[2], r[3], r[3])


class Cv:
    def __init__(self):
        self.p = [[None] * F for _ in range(F)]

    def px(self, x, y, c):
        x, y = int(round(x)), int(round(y))
        if c is not None and 0 <= x < F and 0 <= y < F:
            self.p[y][x] = c

    def get(self, x, y):
        return self.p[y][x] if 0 <= x < F and 0 <= y < F else None

    def rect(self, x, y, w, h, c):
        for j in range(h):
            for i in range(w):
                self.px(x + i, y + j, c)

    def srect(self, x, y, w, h, r, light=True):
        self.rect(x, y, w, h, r[1])
        for j in range(h):
            self.px(x + w - 1, y + j, r[2])
        for i in range(w):
            self.px(x + i, y + h - 1, r[2])
        if light and w > 2 and h > 2:
            for j in range(h - 1):
                self.px(x, y + j, r[0])

    def line(self, x0, y0, x1, y1, c, w=1):
        x0, y0, x1, y1 = int(round(x0)), int(round(y0)), int(round(x1)), int(round(y1))
        dx, dy = abs(x1 - x0), -abs(y1 - y0)
        sx, sy = (1 if x0 < x1 else -1), (1 if y0 < y1 else -1)
        err = dx + dy
        while True:
            if w == 1:
                self.px(x0, y0, c)
            else:
                self.rect(x0 - (w - 1) // 2, y0 - (w - 1) // 2, w, w, c)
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

    def ellipse(self, cx, cy, rx, ry, c):
        for y in range(int(cy - ry - 1), int(cy + ry + 2)):
            for x in range(int(cx - rx - 1), int(cx + rx + 2)):
                if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1:
                    self.px(x, y, c)

    def mirror(self):
        o = Cv()
        for y in range(F):
            o.p[y] = self.p[y][::-1]
        return o

    def outline(self, oc):
        """selective outline: each edge pixel takes a deep tone of the colour it borders."""
        out = [row[:] for row in self.p]
        for y in range(F):
            for x in range(F):
                if self.p[y][x] is None:
                    best = None
                    for dx, dy in ((0, 1), (0, -1), (1, 0), (-1, 0)):
                        q = self.get(x + dx, y + dy)
                        if q is not None and q[3] == 255:
                            best = q
                            break
                    if best is not None:
                        out[y][x] = mix(mix(best, (0, 0, 0), 0.62), oc, 0.55)
        self.p = out

    def image(self):
        im = Image.new('RGBA', (F, F), (0, 0, 0, 0))
        for y in range(F):
            for x in range(F):
                if self.p[y][x] is not None:
                    im.putpixel((x, y), self.p[y][x])
        return im


SKIN = ramp('#ffd4b0')
SKIN = (hx('#fff0dc'), hx('#ffd8ba'), hx('#f0a88e'), hx('#c06e66'))
EYE = hx('#2a1636')
WHITE = hx('#ffffff')
BLUSH = hx('#ff8fa0')
STEEL = (hx('#ffffff'), hx('#d6e2f0'), hx('#8a9cc0'), hx('#55628a'))
GOLD = (hx('#fff6b8'), hx('#ffcc3a'), hx('#e0862a'), hx('#9a4a22'))
WOOD = (hx('#e8a868'), hx('#b8703a'), hx('#7a4228'), hx('#4a2418'))
OBANG = (hx('#ff4a5a'), hx('#ffd23a'), hx('#4aa8ff'), hx('#3ad08a'), hx('#ffffff'))

HEROES = {
    'knight': dict(
        outline=hx('#2a0c1c'), hair=ramp('#c8642e'), cloth=ramp('#e8303c'), cloth2=ramp('#b81e3a'),
        trim=GOLD, pants=ramp('#4c3a5e'), boots=ramp('#6a4a3e'), helm=(hx('#f4f8ff'), hx('#b8c8e2'), hx('#7a88b0'), hx('#4a5280')), plume=ramp('#ff3c44'),
        cape=ramp('#d42838'), eye=hx('#7a3a1e'), weapon='sword', armor=True),
    'elf': dict(
        outline=hx('#0e2a1c'), hair=ramp('#ffe08a'), cloth=ramp('#52c85a'), cloth2=ramp('#2e9a52'),
        trim=ramp('#c88a4a'), pants=ramp('#8a5a36'), boots=ramp('#9a5e34'), hood=ramp('#36b062'),
        eye=hx('#1e8a5a'), weapon='bow', ears=True, quiver=True, cape=ramp('#2e9a52'), short_cape=True),
    'mage': dict(
        outline=hx('#2a0c2c'), hair=ramp('#7a4ac8'), cloth=ramp('#ff8ec0'), cloth2=ramp('#e05a9a'),
        trim=ramp('#fff0b0'), pants=ramp('#8a3a7a'), boots=ramp('#6a2c5e'), fur=ramp('#ff9a3c'),
        eye=hx('#d02a5a'), weapon='fire', mask=True, sleeves=True, tail=True),
    'shaman': dict(
        outline=hx('#22102c'), hair=ramp('#3a2c5a'), cloth=ramp('#fbf8ff'), cloth2=ramp('#e0dcf4'),
        trim=ramp('#ff3c4c'), skirt=ramp('#ff3044'), boots=ramp('#fbf8ff'), pants=ramp('#ff3044'),
        eye=hx('#6a2c9a'), weapon='bell', long_hair=True, sleeves=True, ribbon=ramp('#ff4a62')),
    'hwarang': dict(
        outline=hx('#0c1430'), hair=ramp('#2e2a4e'), cloth=ramp('#3a8cff'), cloth2=ramp('#2a62d0'),
        trim=ramp('#fffaf0'), pants=ramp('#f2eee6'), boots=ramp('#3e3456'), band=ramp('#ff3640'),
        eye=hx('#2a3a9a'), weapon='sword2', topknot=True),
}


# ---------------------------------------------------------------- face
def eyes_front(cv, h, y0, mood):
    eye = h.get('eye', EYE)
    for ex in (17, 28):
        if mood == 'blink':
            cv.rect(ex, y0 + 15, 3, 1, EYE)
        elif mood == 'hurt':  # > <
            if ex < 24:
                cv.px(ex, y0 + 13, EYE); cv.px(ex + 1, y0 + 14, EYE); cv.px(ex + 2, y0 + 15, EYE); cv.px(ex + 1, y0 + 16, EYE); cv.px(ex, y0 + 17, EYE)
            else:
                cv.px(ex + 2, y0 + 13, EYE); cv.px(ex + 1, y0 + 14, EYE); cv.px(ex, y0 + 15, EYE); cv.px(ex + 1, y0 + 16, EYE); cv.px(ex + 2, y0 + 17, EYE)
        elif mood == 'fierce':
            cv.rect(ex, y0 + 14, 3, 3, eye)
            cv.rect(ex, y0 + 14, 3, 1, EYE)
            cv.px(ex + (0 if ex < 24 else 2), y0 + 13, EYE)
            cv.px(ex + 1, y0 + 15, WHITE)
        else:
            cv.rect(ex, y0 + 13, 3, 4, eye)
            cv.rect(ex, y0 + 13, 3, 1, EYE)
            cv.px(ex + (0 if ex < 24 else 2), y0 + 12, EYE)
            cv.px(ex, y0 + 14, WHITE); cv.px(ex + 1, y0 + 14, WHITE)
            cv.px(ex + 2, y0 + 16, mix(eye, (255, 255, 255), 0.5))
    cv.rect(15, y0 + 17, 2, 1, BLUSH); cv.rect(31, y0 + 17, 2, 1, BLUSH)
    if mood == 'hurt':
        cv.rect(23, y0 + 18, 2, 2, SKIN[3])
    elif mood == 'fierce':
        cv.rect(22, y0 + 19, 4, 1, SKIN[3])
    else:
        cv.px(23, y0 + 19, SKIN[3]); cv.px(24, y0 + 19, SKIN[3])


def eye_side(cv, h, y0, mood, ex=29):
    eye = h.get('eye', EYE)
    if mood == 'blink':
        cv.rect(ex, y0 + 15, 3, 1, EYE)
    elif mood == 'hurt':
        cv.px(ex + 2, y0 + 13, EYE); cv.px(ex + 1, y0 + 14, EYE); cv.px(ex, y0 + 15, EYE); cv.px(ex + 1, y0 + 16, EYE); cv.px(ex + 2, y0 + 17, EYE)
    elif mood == 'fierce':
        cv.rect(ex, y0 + 14, 3, 3, eye); cv.rect(ex, y0 + 14, 3, 1, EYE); cv.px(ex + 2, y0 + 13, EYE); cv.px(ex + 2, y0 + 15, WHITE)
    else:
        cv.rect(ex, y0 + 13, 3, 4, eye); cv.rect(ex, y0 + 13, 3, 1, EYE); cv.px(ex + 2, y0 + 12, EYE)
        cv.px(ex + 2, y0 + 14, WHITE); cv.px(ex + 1, y0 + 14, WHITE)
    cv.rect(ex, y0 + 18, 2, 1, BLUSH)
    cv.px(33, y0 + 19, SKIN[3])


# ---------------------------------------------------------------- head
def head(cv, h, d, b, mood, sway, hx_=0):
    hair = h['hair']
    y0 = 3 + b
    ox = hx_
    if h.get('long_hair'):
        if d == UP:
            for y in range(y0 + 10, y0 + 33):
                w = 22 if y < y0 + 28 else 22 - (y - y0 - 28) * 2
                for x in range(24 - w // 2, 24 + w // 2):
                    cv.px(x + ox + (sway if y > y0 + 24 else 0), y, hair[1] if 15 < x < 32 else hair[2])
            for x in range(16, 32, 3):
                cv.line(x + ox, y0 + 14, x + ox + sway, y0 + 30, hair[2])
        elif d == RIGHT:
            for y in range(y0 + 10, y0 + 32):
                for x in range(14, 22):
                    cv.px(x + ox - (sway if y > y0 + 22 else 0), y, hair[1] if x > 15 else hair[2])
            cv.line(17 + ox, y0 + 14, 17 + ox - sway, y0 + 30, hair[2])
        else:
            for y in range(y0 + 12, y0 + 28):
                cv.px(13 + ox, y, hair[2]); cv.px(14 + ox, y, hair[1]); cv.px(33 + ox, y, hair[1]); cv.px(34 + ox, y, hair[2])
    # skull
    for y in range(y0, y0 + 22):
        k = y - y0
        inset = {0: 5, 1: 3, 2: 2, 3: 1, 4: 1, 20: 1, 21: 3}.get(k, 0)
        for x in range(13 + inset, 35 - inset):
            cv.px(x + ox, y, hair[1])
    if d == DOWN:
        for y in range(y0 + 8, y0 + 22):
            k = y - y0
            inset = 4 if k == 21 else 2 if k == 20 else 1 if k == 19 else 0
            for x in range(15 + inset, 33 - inset):
                cv.px(x + ox, y, SKIN[1])
        for x in range(18, 30):
            cv.px(x + ox, y0 + 21, SKIN[2])
        # fringe
        fringe = [10, 11, 12, 10, 9, 10, 11, 12, 12, 11, 9, 10, 11, 12, 11, 10, 9, 10]
        for i, x in enumerate(range(15, 33)):
            for y in range(y0 + 5, y0 + fringe[i] + 1):
                cv.px(x + ox, y, hair[1])
            cv.px(x + ox, y0 + fringe[i], hair[2])
            if i % 4 == 1:
                cv.px(x + ox, y0 + fringe[i] - 2, hair[2])
        for y in range(y0 + 8, y0 + 20):
            cv.px(13 + ox, y, hair[1]); cv.px(14 + ox, y, hair[1] if y < y0 + 17 else hair[2])
            cv.px(34 + ox, y, hair[1]); cv.px(33 + ox, y, hair[1] if y < y0 + 17 else hair[2])
        # glossy shine band
        cv.rect(17 + ox, y0 + 3, 4, 1, hair[0]); cv.rect(16 + ox, y0 + 4, 2, 1, hair[0]); cv.px(27 + ox, y0 + 3, hair[0]); cv.px(28 + ox, y0 + 3, hair[0])
        eyes_front(cv, h, y0, mood) if not h.get('mask') else None
    elif d == RIGHT:
        for y in range(y0 + 8, y0 + 22):
            k = y - y0
            inset = 4 if k == 21 else 2 if k == 20 else 1 if k == 19 else 0
            for x in range(22, 35 - inset):
                cv.px(x + ox, y, SKIN[1])
        cv.px(34 + ox, y0 + 16, SKIN[1]); cv.px(35 + ox, y0 + 16, SKIN[2])  # nose tip
        for x in range(22, 31):
            cv.px(x + ox, y0 + 21, SKIN[2])
        fringe = [12, 11, 10, 11, 12, 11, 10, 9, 10, 11]
        for i, x in enumerate(range(23, 33)):
            for y in range(y0 + 5, y0 + fringe[i] + 1):
                cv.px(x + ox, y, hair[1])
            cv.px(x + ox, y0 + fringe[i], hair[2])
        for y in range(y0 + 6, y0 + 9):
            cv.px(33 + ox, y, hair[1])
        for y in range(y0 + 8, y0 + 20):
            for x in range(13, 23):
                cv.px(x + ox, y, hair[1] if x < 22 else hair[2])
        for x in range(14, 22, 3):
            cv.line(x + ox, y0 + 9, x + ox, y0 + 18, hair[2])
        cv.rect(21 + ox, y0 + 13, 3, 4, SKIN[1]); cv.px(22 + ox, y0 + 15, SKIN[2]); cv.rect(21 + ox, y0 + 17, 2, 1, SKIN[2])
        cv.rect(15 + ox, y0 + 3, 5, 1, hair[0]); cv.rect(14 + ox, y0 + 4, 2, 1, hair[0])
        if not h.get('mask'):
            eye_side(cv, h, y0, mood)
    else:
        for x in range(15, 33):
            cv.px(x + ox, y0 + 21, hair[2])
        cv.rect(18 + ox, y0 + 3, 6, 1, hair[0]); cv.rect(17 + ox, y0 + 4, 2, 1, hair[0])
        for x in (17, 21, 25, 30):
            cv.line(x + ox, y0 + 9, x + ox + (1 if x > 24 else -1), y0 + 20, hair[2])
    if h.get('ears'):
        e = SKIN
        if d in (DOWN, UP):
            for i in range(5):
                c1, c2 = (e[1], e[2]) if d == DOWN else (e[2], e[3])
                cv.px(12 - i + ox, y0 + 14 - i, c1); cv.px(12 - i + ox, y0 + 15 - i, c2); cv.px(11 - i + ox, y0 + 15 - i, c2)
                cv.px(35 + i + ox, y0 + 14 - i, c1); cv.px(35 + i + ox, y0 + 15 - i, c2); cv.px(36 + i + ox, y0 + 15 - i, c2)
            if d == DOWN:
                cv.px(13 + ox, y0 + 15, e[1]); cv.px(34 + ox, y0 + 15, e[1])
        else:
            for i in range(6):
                cv.px(20 - i + ox, y0 + 14 - i, e[1]); cv.px(20 - i + ox, y0 + 15 - i, e[2]); cv.px(19 - i + ox, y0 + 15 - i, e[2])
    headwear(cv, h, d, y0, mood, sway, ox)


def headwear(cv, h, d, y0, mood, sway, ox):
    if h.get('helm'):  # 강철 기사: a slim crested circlet-helm; the face stays open
        st, pl = h['helm'], h['plume']
        # a close dome hugging the skull: lit top, steel middle, red band and gold rim at the brow
        for y in range(y0 - 1, y0 + 7):
            k = y - y0 + 1
            inset = {0: 6, 1: 4, 2: 2, 3: 1, 4: 1}.get(k, 0)
            col = st[0] if k < 2 else st[1] if k < 5 else h['cloth'][1] if k == 5 else GOLD[1]
            for x in range(13 + inset, 35 - inset):
                cv.px(x + ox, y, col)
            if k < 5:
                cv.px(13 + inset + ox, y, st[2]) if k > 1 else None
                cv.px(34 - inset + ox, y, st[2])
        cv.rect(17 + ox, y0 + 1, 3, 1, WHITE)
        if d == DOWN:
            cv.rect(22 + ox, y0 + 3, 4, 3, GOLD[1]); cv.px(23 + ox, y0 + 3, GOLD[0]); cv.px(25 + ox, y0 + 5, GOLD[2])  # crest gem
            cv.px(23 + ox, y0 + 4, hx('#ff3c44')); cv.px(24 + ox, y0 + 4, hx('#ff3c44'))
            for y in range(y0 + 7, y0 + 15):  # cheek guards along the hair
                cv.px(12 + ox, y, st[1]); cv.px(13 + ox, y, st[2]); cv.px(35 + ox, y, st[1]); cv.px(34 + ox, y, st[2])
        elif d == RIGHT:
            for y in range(y0 + 7, y0 + 13):
                cv.px(13 + ox, y, st[2]); cv.px(14 + ox, y, st[1])
            cv.rect(31 + ox, y0 + 3, 3, 3, GOLD[1])
        else:
            for y in range(y0 + 7, y0 + 11):
                cv.rect(13 + ox, y, 22, 1, st[1] if y < y0 + 10 else st[2])
        # plume flowing back, swaying
        if d == RIGHT:
            for i in range(9):
                cv.rect(20 - i + ox - (sway if i > 4 else 0), y0 - 4 + i // 2, 3, 2, pl[1] if i < 6 else pl[2])
            cv.rect(20 + ox, y0 - 5, 3, 1, pl[0])
        else:
            for i in range(5):
                cv.rect(22 + ox, y0 - 6 + i, 4, 1, pl[1])
            cv.rect(22 + ox, y0 - 6, 3, 1, pl[0]); cv.px(25 + ox, y0 - 3, pl[2]); cv.px(21 + ox, y0 - 4, pl[2]); cv.px(26 + ox, y0 - 5, pl[2])
            if d == UP:
                for i in range(6):
                    cv.rect(22 + ox + (sway if i > 2 else 0), y0 + i, 4, 1, pl[1] if i < 4 else pl[2])
    if h.get('hood'):  # 궁수: a pointed forest hood with a red feather
        ho = h['hood']
        for y in range(y0 - 1, y0 + 8):
            k = y - y0 + 1
            inset = {0: 7, 1: 4, 2: 2, 3: 1}.get(k, 0)
            for x in range(12 + inset, 36 - inset):
                cv.px(x + ox, y, ho[1])
        cv.rect(16 + ox, y0, 7, 1, ho[0]); cv.rect(15 + ox, y0 + 1, 2, 1, ho[0])
        cv.rect(12 + ox, y0 + 7, 24, 1, ho[2])
        if d == DOWN:
            for y in range(y0 + 7, y0 + 17):
                cv.px(12 + ox, y, ho[2]); cv.px(13 + ox, y, ho[1]); cv.px(35 + ox, y, ho[2]); cv.px(34 + ox, y, ho[1])
        elif d == RIGHT:
            for y in range(y0 + 7, y0 + 22):
                for x in range(12, 18):
                    cv.px(x + ox, y, ho[1] if x > 12 else ho[2])
            cv.line(13 + ox, y0 + 21, 9 + ox - sway, y0 + 26, ho[2], 2)  # hood tip
        else:
            for y in range(y0 + 7, y0 + 22):
                for x in range(13, 35):
                    cv.px(x + ox, y, ho[1] if 14 < x < 33 else ho[2])
            cv.line(24 + ox, y0 + 21, 24 + ox + sway, y0 + 26, ho[1], 2)
            cv.line(18 + ox, y0 + 9, 19 + ox, y0 + 20, ho[2]); cv.line(30 + ox, y0 + 9, 29 + ox, y0 + 20, ho[2])
        fx, s = (31, 1) if d != RIGHT else (15, -1)
        red, yel = hx('#ff4a40'), hx('#ffd23a')
        for i in range(6):
            cv.px(fx + ox + s * (i // 2), y0 + 2 - i, red)
            cv.px(fx + ox + s * (i // 2) + s, y0 + 2 - i, red if i < 4 else yel)
        cv.px(fx + ox + s * 3, y0 - 4, yel)
    if h.get('mask'):  # 여우 도사: fox ears; a white fox mask pushed up on the head, face visible
        fu = h['fur']
        ears = ((16, 1), (31, -1)) if d != RIGHT else ((19, 1), (27, 1))
        for x, s in ears:
            for i in range(7):
                w = max(1, 5 - (i * 2) // 3)
                for k in range(w):
                    cv.px(x + ox + (k if s > 0 else -k), y0 + 2 - i, fu[1] if k < w - 1 else fu[2])
            for i in range(3):
                cv.px(x + ox + s, y0 + 1 - i, hx('#ffd6e4'))
            cv.px(x + ox, y0 - 4, hx('#fff4ea'))
        m, red = hx('#fffdf8'), hx('#ff2e4a')
        if d == DOWN:
            # mask tilted onto the right side of the head
            cv.ellipse(29 + ox, y0 + 6, 5, 4, m)
            cv.rect(25 + ox, y0 + 8, 9, 1, hx('#e6dcd6'))
            cv.px(27 + ox, y0 + 5, EYE); cv.px(31 + ox, y0 + 5, EYE)
            cv.px(26 + ox, y0 + 4, red); cv.px(32 + ox, y0 + 4, red); cv.px(29 + ox, y0 + 3, red); cv.px(29 + ox, y0 + 2, red)
            cv.px(29 + ox, y0 + 9, hx('#e6dcd6'))
            eyes_front(cv, h, y0, mood)
            # red fox-line eyeliner
            cv.px(16 + ox, y0 + 13, red); cv.px(31 + ox, y0 + 13, red)
        elif d == RIGHT:
            cv.ellipse(30 + ox, y0 + 5, 4, 4, m)
            cv.rect(33 + ox, y0 + 5, 2, 2, m)
            cv.px(31 + ox, y0 + 4, EYE); cv.px(30 + ox, y0 + 2, red); cv.px(30 + ox, y0 + 1, red)
            eye_side(cv, h, y0, mood)
            cv.px(32 + ox, y0 + 13, red)
        else:
            cv.rect(15 + ox, y0 + 6, 18, 1, hx('#ff2e4a'))  # mask cord
    if h.get('ribbon'):
        rb = h['ribbon']
        if d == UP:  # a big red bow tying the long hair at the nape
            cv.ellipse(19 + ox, y0 + 16, 3, 2, rb[1]); cv.ellipse(29 + ox, y0 + 16, 3, 2, rb[1])
            cv.px(18 + ox, y0 + 15, rb[0]); cv.px(28 + ox, y0 + 15, rb[0])
            cv.rect(23 + ox, y0 + 15, 3, 3, rb[2])
            cv.line(23 + ox, y0 + 18, 21 + ox + sway, y0 + 23, rb[1], 2); cv.line(25 + ox, y0 + 18, 27 + ox + sway, y0 + 23, rb[1], 2)
        elif d == DOWN:
            cv.ellipse(31 + ox, y0 + 5, 3, 2, rb[1]); cv.px(30 + ox, y0 + 4, rb[0]); cv.px(33 + ox, y0 + 6, rb[2])
            cv.line(13 + ox, y0 + 4, 21 + ox, y0 + 2, GOLD[1]); cv.disc(13 + ox, y0 + 4, 1, GOLD[0])  # binyeo
            cv.px(14 + ox, y0 + 6, OBANG[0])
        else:
            cv.ellipse(15 + ox, y0 + 11, 2, 3, rb[1]); cv.px(15 + ox, y0 + 9, rb[0])
            cv.line(15 + ox, y0 + 14, 13 + ox - sway, y0 + 19, rb[2], 2)
            cv.line(14 + ox, y0 + 3, 21 + ox, y0 + 1, GOLD[1])
    if h.get('topknot'):  # 화랑: a sangtu topknot with a long red headband
        hr, bd = h['hair'], h['band']
        tx = 20 if d == RIGHT else 21
        cv.ellipse(tx + 3 + ox, y0 - 2, 4, 3, hr[1]); cv.px(tx + 1 + ox, y0 - 3, hr[0]); cv.px(tx + 2 + ox, y0 - 4, hr[0])
        cv.rect(tx + ox, y0 + 1, 7, 1, GOLD[1]); cv.px(tx + 3 + ox, y0 - 5, GOLD[1]); cv.px(tx + 3 + ox, y0 - 6, GOLD[0])
        if d == DOWN:
            cv.rect(13 + ox, y0 + 6, 22, 2, bd[1]); cv.rect(13 + ox, y0 + 7, 22, 1, bd[2]); cv.rect(22 + ox, y0 + 6, 4, 2, GOLD[1]); cv.px(23 + ox, y0 + 6, GOLD[0])
        elif d == RIGHT:
            cv.rect(13 + ox, y0 + 6, 21, 2, bd[1]); cv.rect(13 + ox, y0 + 7, 21, 1, bd[2])
            cv.line(13 + ox, y0 + 7, 7 + ox - sway, y0 + 14, bd[1], 2)
            cv.line(14 + ox, y0 + 8, 9 + ox - sway * 2, y0 + 17, bd[2], 2)
        else:
            cv.rect(13 + ox, y0 + 6, 22, 2, bd[1]); cv.rect(13 + ox, y0 + 7, 22, 1, bd[2])
            cv.line(23 + ox, y0 + 8, 20 + ox + sway, y0 + 20, bd[1], 2)
            cv.line(25 + ox, y0 + 8, 28 + ox + sway, y0 + 19, bd[2], 2)


# ---------------------------------------------------------------- body
def legs(cv, h, d, step, lift):
    pants, boots = h['pants'], h['boots']
    if h.get('skirt'):
        if d in (DOWN, UP):
            for i, x in enumerate((18, 26)):
                cv.srect(x, 43 - lift[i], 4, 3, boots if d == DOWN else dim(boots), light=False)
        else:
            cv.srect(22 + step, 43, 5, 3, boots, light=False)
            cv.srect(22 - step, 43, 4, 3, dim(boots), light=False)
        return
    if d in (DOWN, UP):
        for i, x in enumerate((18, 26)):
            y = 37 - lift[i]
            cv.srect(x, y, 4, 5, pants, light=False)
            cv.srect(x, y + 5, 4, 4, boots, light=False)
            cv.rect(x, y + 5, 4, 1, boots[0])
    else:
        for dx, back in ((-step, True), (step, False)):
            x = 21 + dx
            rp, rb = (dim(pants), dim(boots)) if back else (pants, boots)
            cv.srect(x, 37, 4, 5, rp, light=False)
            cv.srect(x, 42, 6 if not back else 5, 4, rb, light=False)
            cv.rect(x, 42, 5, 1, rb[0])


def torso(cv, h, d, b):
    c, c2, trim = h['cloth'], h['cloth2'], h['trim']
    y = 26 + b
    if h.get('skirt'):  # 무녀: white jeogori over a long flared chima
        sk = h['skirt']
        if d in (DOWN, UP):
            for j in range(15):
                w = 14 + j // 2 * 2
                cv.rect(24 - w // 2, y + 5 + j, w, 1, sk[1])
                cv.px(24 - w // 2, y + 5 + j, sk[0]); cv.px(24 + w // 2 - 1, y + 5 + j, sk[2])
            for x in (19, 23, 27):
                cv.line(x, y + 9, x + (x - 24) // 3, y + 19, sk[2])
            cv.rect(24 - 14, y + 19, 28, 1, sk[3])
            cv.srect(17, y, 14, 7, c)
            if d == DOWN:
                cv.line(21, y, 24, y + 4, c2[2]); cv.line(27, y, 24, y + 4, c2[2])
                cv.rect(21, y + 5, 7, 2, trim[1]); cv.rect(23, y + 7, 2, 4, trim[1]); cv.px(25, y + 8, trim[2]); cv.px(26, y + 10, trim[2])
        else:
            for j in range(15):
                w = 12 + j // 2
                cv.rect(24 - w // 2, y + 5 + j, w, 1, sk[1])
                cv.px(24 + w // 2 - 1, y + 5 + j, sk[2])
            cv.rect(24 - 10, y + 19, 20, 1, sk[3])
            cv.srect(19, y, 11, 7, c)
            cv.rect(26, y + 5, 4, 2, trim[1])
        return
    if d in (DOWN, UP):
        cv.srect(17, y, 14, 11, c)
        if h.get('armor'):
            cv.srect(18, y + 1, 12, 6, c2)
            cv.rect(18, y + 1, 12, 1, c[0])
            if d == DOWN:
                cv.line(24, y + 1, 24, y + 6, c2[2])
                cv.disc(23.5, y + 3.5, 1.5, GOLD[1]); cv.px(23, y + 3, GOLD[0])
            cv.rect(17, y + 7, 14, 2, GOLD[1]); cv.rect(17, y + 8, 14, 1, GOLD[2])
            if d == DOWN:
                cv.rect(22, y + 7, 4, 2, STEEL[1]); cv.px(22, y + 7, STEEL[0])
            for x in range(17, 31, 3):  # tasset plates
                cv.srect(x, y + 9, 3, 3, c2, light=False)
        elif h.get('topknot'):
            if d == DOWN:
                cv.line(20, y, 24, y + 5, trim[1], 2); cv.line(28, y, 24, y + 5, trim[1], 2)
                cv.line(21, y, 24, y + 4, trim[2])
            cv.rect(17, y + 6, 14, 2, h['band'][1]); cv.rect(17, y + 7, 14, 1, h['band'][2])
            cv.line(21, y + 8, 20, y + 11, h['band'][1], 2)
            cv.rect(17, y + 10, 5, 3, c2[1]); cv.rect(26, y + 10, 5, 3, c2[1])
            cv.rect(17, y + 12, 5, 1, c2[2]); cv.rect(26, y + 12, 5, 1, c2[2])
        else:
            if d == DOWN:
                cv.line(21, y, 24, y + 3, trim[1]); cv.line(27, y, 24, y + 3, trim[1])
            cv.rect(17, y + 6, 14, 2, trim[1]); cv.rect(17, y + 7, 14, 1, trim[2])
            if d == DOWN:
                cv.rect(23, y + 6, 2, 2, GOLD[1])
            if h.get('sleeves'):
                cv.rect(17, y + 10, 14, 3, c2[1]); cv.rect(17, y + 12, 14, 1, c2[2])
                if d == DOWN:
                    cv.line(24, y + 8, 24, y + 12, c2[2])
            else:
                cv.rect(17, y + 9, 14, 2, c2[1])
    else:
        cv.srect(19, y, 11, 11, c)
        if h.get('armor'):
            cv.srect(20, y + 1, 9, 6, c2); cv.rect(20, y + 1, 9, 1, c[0])
            cv.rect(19, y + 7, 11, 2, GOLD[1]); cv.rect(19, y + 8, 11, 1, GOLD[2])
            for x in range(19, 30, 3):
                cv.srect(x, y + 9, 3, 3, c2, light=False)
        elif h.get('topknot'):
            cv.line(28, y, 26, y + 5, trim[1], 2)
            cv.rect(19, y + 6, 11, 2, h['band'][1])
            cv.rect(19, y + 10, 10, 3, c2[1]); cv.rect(19, y + 12, 10, 1, c2[2])
        else:
            cv.line(28, y, 26, y + 3, trim[1])
            cv.rect(19, y + 6, 11, 2, trim[1])
            if h.get('sleeves'):
                cv.rect(19, y + 10, 11, 3, c2[1]); cv.rect(19, y + 12, 11, 1, c2[2])
    if h.get('armor'):  # pauldrons
        if d in (DOWN, UP):
            cv.ellipse(16, y + 1, 3, 2.4, STEEL[1]); cv.ellipse(31, y + 1, 3, 2.4, STEEL[1])
            cv.rect(14, y, 3, 1, STEEL[0]); cv.rect(30, y, 3, 1, STEEL[0])
            cv.rect(13, y + 3, 7, 1, STEEL[2]); cv.rect(28, y + 3, 7, 1, STEEL[2])
        else:
            cv.ellipse(24, y + 1, 4, 2.4, STEEL[1]); cv.rect(22, y, 4, 1, STEEL[0]); cv.rect(20, y + 3, 9, 1, STEEL[2])


def arm(cv, h, sx, sy, ex, ey, dark=False):
    """shoulder (sx, sy) to hand (ex, ey): a thick sleeve with a hand (or gauntlet) at the end."""
    c = dim(h['cloth']) if dark else h['cloth']
    wide = h.get('sleeves')
    cv.line(sx, sy, ex, ey - 1, c[1], 3)
    cv.line(sx + 1, sy + 1, ex + 1, ey - 1, c[2])
    if wide:  # hanbok sleeve billows at the cuff
        cv.ellipse(ex, ey - 2, 2.6, 2.2, c[1])
        cv.rect(int(ex) - 2, int(ey) - 1, 5, 1, h['trim'][1] if not dark else c[2])
    sk = STEEL if h.get('armor') else SKIN
    if dark:
        sk = dim(sk)
    cv.rect(int(ex) - 1, int(ey), 3, 3, sk[1]); cv.px(ex + 1, ey + 2, sk[2]); cv.px(ex - 1, ey, sk[0])


def back_items(cv, h, d, b, sway):
    y = 26 + b
    if h.get('cape'):
        cp = h['cape']
        L = 12 if not h.get('short_cape') else 7
        if d == UP:
            for j in range(L):
                w = 16 + j // 2
                xo = sway if j > L // 2 else 0
                cv.rect(24 - w // 2 + xo, y + j, w, 1, cp[1])
                cv.px(24 - w // 2 + xo, y + j, cp[0]); cv.px(24 + w // 2 - 1 + xo, y + j, cp[2])
            for x in range(18, 31, 4):
                cv.line(x, y + 4, x + sway, y + L - 1, cp[2])
            cv.rect(17, y, 14, 1, GOLD[1])
        elif d == RIGHT:
            for j in range(L):
                xo = -(j * (1 + abs(sway))) // 5
                cv.rect(15 + xo, y + j, 6, 1, cp[1] if j < L - 3 else cp[2])
                cv.px(15 + xo, y + j, cp[2])
        else:
            cv.rect(14, y + 3, 3, L - 3, cp[2]); cv.rect(31, y + 3, 3, L - 3, cp[2])
    if h.get('quiver'):
        if d == UP:
            cv.srect(27, y - 4, 5, 13, WOOD)
            cv.rect(27, y - 4, 5, 1, GOLD[1])
            for i, c in enumerate((hx('#ffffff'), hx('#ff4a40'), hx('#ffffff'), hx('#ffd23a'))):
                cv.rect(27 + i + (i > 1), y - 7, 1, 3, c)
            cv.line(18, y + 1, 30, y + 9, h['trim'][2])
        elif d == RIGHT:
            cv.srect(15, y - 3, 4, 12, WOOD)
            cv.rect(15, y - 6, 1, 3, hx('#ffffff')); cv.rect(17, y - 7, 1, 4, hx('#ff4a40'))
        else:
            cv.rect(31, y - 5, 1, 3, hx('#ffffff')); cv.rect(33, y - 6, 1, 4, hx('#ff4a40'))
    if h.get('tail'):
        fu = h['fur']
        tip = hx('#fff6ec')
        if d == UP:
            cv.ellipse(24 + sway, y + 14, 4, 5, fu[1]); cv.ellipse(25 + sway, y + 12, 2, 3, fu[0]); cv.ellipse(24 + sway * 2, y + 18, 3, 2, tip)
        elif d == RIGHT:
            cv.ellipse(14 - sway, y + 9, 5, 4, fu[1]); cv.ellipse(13 - sway, y + 7, 3, 2, fu[0]); cv.ellipse(10 - sway * 2, y + 6, 2.5, 2.5, tip)
        else:
            cv.ellipse(34 + sway, y + 10, 3, 3, fu[2]); cv.ellipse(36 + sway, y + 8, 2, 2, tip)


# ---------------------------------------------------------------- weapons
def blade(cv, x, y, ang, length, kind='sword'):
    ca, sa = math.cos(ang), math.sin(ang)
    pxx, pyy = -sa, ca
    hilt = GOLD if kind == 'sword' else (hx('#ff8a90'), hx('#ff3640'), hx('#b01e3a'), hx('#6a1028'))
    cv.line(x - ca * 3, y - sa * 3, x, y, WOOD[2], 2)
    cv.disc(x - ca * 4, y - sa * 4, 1, hilt[1])
    for k in range(-3, 4):
        cv.px(x + ca * 1.5 + pxx * k, y + sa * 1.5 + pyy * k, hilt[1] if abs(k) < 3 else hilt[2])
    bx0, by0 = x + ca * 2.5, y + sa * 2.5
    bx1, by1 = x + ca * length, y + sa * length
    side = 1 if pyy >= 0 else -1
    cv.line(bx0 + pxx * side, by0 + pyy * side, bx1 - ca * 2 + pxx * side, by1 - sa * 2 + pyy * side, STEEL[2])
    cv.line(bx0 - pxx * side, by0 - pyy * side, bx1 - ca * 2 - pxx * side, by1 - sa * 2 - pyy * side, STEEL[1])
    cv.line(bx0, by0, bx1, by1, STEEL[0])
    if kind == 'sword2':  # a blue spirit glint on the hwarang's blade
        cv.px(bx0 + ca * 4, by0 + sa * 4, hx('#9ad8ff'))


def bow(cv, x, y, ang, pull, arrow=True):
    ca, sa = math.cos(ang), math.sin(ang)
    pxx, pyy = -sa, ca
    r = 10
    pts = []
    for i in range(-7, 8):
        a = i / 7 * 1.0
        bend = math.cos(a) * r - r * math.cos(1.0)
        pts.append((x + ca * (bend - 1) + pxx * math.sin(a) * r * 1.05, y + sa * (bend - 1) + pyy * math.sin(a) * r * 1.05))
    nx, ny = x - ca * pull, y - sa * pull
    cv.line(pts[0][0], pts[0][1], nx, ny, hx('#fff6e0'))
    cv.line(pts[-1][0], pts[-1][1], nx, ny, hx('#fff6e0'))
    for (ax, ay), (bx, by) in zip(pts, pts[1:]):
        cv.line(ax, ay, bx, by, WOOD[1], 2)
    for (ax, ay), (bx, by) in zip(pts[3:-3], pts[4:-3]):
        cv.line(ax, ay, bx, by, WOOD[0])
    cv.disc(pts[7][0], pts[7][1], 1, GOLD[1])
    cv.px(pts[0][0], pts[0][1], GOLD[1]); cv.px(pts[-1][0], pts[-1][1], GOLD[1])
    if arrow and pull > 0:
        cv.line(nx, ny, x + ca * 9, y + sa * 9, WOOD[0])
        cv.line(x + ca * 9, y + sa * 9, x + ca * 11, y + sa * 11, STEEL[0], 2)
        cv.px(nx - ca + pxx, ny - sa + pyy, hx('#ff4a40')); cv.px(nx - ca - pxx, ny - sa - pyy, hx('#ff4a40'))


def flame(cv, x, y, s):
    cols = (hx('#ffffff'), hx('#b8f4ff'), hx('#52c4ff'), hx('#3a6cff'))
    cv.disc(x, y, s + 0.8, cols[3])
    cv.disc(x, y - 0.5, s, cols[2])
    cv.disc(x, y - 0.5, max(0.6, s - 1.2), cols[1])
    cv.px(x, y - 1, cols[0])
    for k in range(int(s * 1.6) + 1):
        cv.px(x + (k % 2) * (1 if s > 2 else 0), y - s - 1 - k, cols[2 if k < s else 3])


def bells(cv, x, y, swing, big=False):
    """무녀방울: handle, a cluster of golden bells, five-colour (obang) streamers."""
    cv.line(x, y, x, y + 4, WOOD[1], 2)
    pos = ((-2, 5), (1, 5), (-3, 8), (0, 8), (3, 8), (-1, 11), (2, 11))
    for dx, dy in pos:
        bx, by = x + dx + swing, y + dy
        cv.rect(bx, by, 2, 2, GOLD[1]); cv.px(bx, by, GOLD[0]); cv.px(bx + 1, by + 1, GOLD[2])
    for i, c in enumerate(OBANG):
        cv.line(x, y + 3, x + (i - 2) * 2 + swing * 2, y + 9 + abs(i - 2), c)


def swoosh(cv, cx, cy, r, a0, a1, width=3):
    n = 30
    for i in range(n):
        t = i / (n - 1)
        a = a0 + (a1 - a0) * t
        for w in range(width):
            rr = r - w
            c = (255, 255, 255, 255) if w == 0 else (190, 236, 255, 230) if w == 1 else (120, 190, 255, 170)
            if t < 0.25 and w > 0:
                continue
            cv.px(cx + math.cos(a) * rr, cy + math.sin(a) * rr, c)


def sparkle(cv, x, y, n):
    c = hx('#fff6b0')
    cv.px(x, y, WHITE)
    for k in range(1, n + 1):
        cv.px(x + k, y, c); cv.px(x - k, y, c); cv.px(x, y + k, c); cv.px(x, y - k, c)


# ---------------------------------------------------------------- poses
SH_L, SH_R = (16, 28), (31, 28)  # front shoulders (before bob)


def pose(h, d, b, sw, atk=None, hurt=None):
    """arm targets and the weapon drawer for a frame."""
    w = h['weapon']
    P = {'draw': None, 'under': False}
    if d in (DOWN, UP):
        P['l'] = (SH_L[0], SH_L[1] + b, 15, 35 + b + sw)
        P['r'] = (SH_R[0], SH_R[1] + b, 32, 35 + b - sw)
    else:
        P['back'] = (24, 28 + b, 25 - sw, 35 + b)
        P['front'] = (24, 28 + b, 25 + sw, 35 + b)
    if hurt is not None:
        if d in (DOWN, UP):
            P['l'] = (SH_L[0], SH_L[1] + b, 12, 30 + b); P['r'] = (SH_R[0], SH_R[1] + b, 35, 30 + b)
        else:
            P['front'] = (24, 28 + b, 21, 31 + b); P['back'] = (24, 28 + b, 19, 30 + b)
        return P
    if atk is None:
        idle_weapon(h, d, b, sw, P)
        return P
    f = atk
    if w in ('sword', 'sword2'):
        if d == DOWN:
            angs = [-2.4, -0.5, 1.95, 2.25, 1.4]
            hands = [(33, 22), (35, 30), (22, 40), (19, 39), (30, 37)]
            hx_, hy = hands[f]
            P['r'] = (SH_R[0], SH_R[1], hx_, hy)
            P['draw'] = lambda cv: (f == 1 and swoosh(cv, 24, 30, 17, -2.5, 0.6, 4), f == 2 and swoosh(cv, 24, 30, 16, -1.2, 2.2, 3),
                                    blade(cv, hx_, hy, angs[f], 17, w))
        elif d == UP:
            angs = [-0.6, -2.0, -2.9, -3.2, -2.4]
            hands = [(14, 24), (13, 20), (12, 26), (13, 27), (14, 28)]
            hx_, hy = hands[f]
            P['l'] = (SH_L[0], SH_L[1], hx_, hy)
            P['draw'] = lambda cv: (f == 1 and swoosh(cv, 24, 22, 16, -0.6, -2.9, 3), blade(cv, hx_, hy, angs[f], 17, w))
        else:
            angs = [-2.3, -0.9, 0.55, 0.85, 0.2]
            hands = [(21, 24), (29, 25), (32, 34), (30, 36), (28, 35)]
            hx_, hy = hands[f]
            P['front'] = (25, 28, hx_, hy)
            P['under'] = f == 0
            P['draw'] = lambda cv: (f == 1 and swoosh(cv, 23, 30, 18, -2.0, 1.0, 4), f == 2 and swoosh(cv, 23, 30, 17, -1.2, 1.2, 3),
                                    blade(cv, hx_, hy, angs[f], 17, w))
    elif w == 'bow':
        pulls = [2, 6, 7, 0, 0]
        if d == DOWN:
            P['l'] = (SH_L[0], SH_L[1], 23, 33); P['r'] = (SH_R[0], SH_R[1], 25, 33 - pulls[f] // 2)
            P['draw'] = lambda cv: (bow(cv, 24, 37, math.pi / 2, pulls[f]), f == 3 and sparkle(cv, 24, 46, 2))
        elif d == UP:
            P['l'] = (SH_L[0], SH_L[1], 23, 24); P['r'] = (SH_R[0], SH_R[1], 25, 26 + pulls[f] // 2)
            P['under'] = True
            P['draw'] = lambda cv: bow(cv, 24, 18, -math.pi / 2, pulls[f])
        else:
            P['front'] = (25, 28, 34, 30); P['back'] = (24, 28, 30 - pulls[f], 30)
            P['draw'] = lambda cv: (bow(cv, 34, 30, 0, pulls[f]), f == 3 and sparkle(cv, 46, 30, 2))
    else:
        rise = [2, 7, 8, 6, 3][f]
        if d == DOWN:
            P['l'] = (SH_L[0], SH_L[1], 12, 33 - rise); P['r'] = (SH_R[0], SH_R[1], 35, 33 - rise)
        elif d == UP:
            P['l'] = (SH_L[0], SH_L[1], 12, 33 - rise); P['r'] = (SH_R[0], SH_R[1], 35, 33 - rise)
        else:
            P['front'] = (25, 28, 31, 33 - rise); P['back'] = (24, 28, 28, 32 - rise)
        if w == 'fire':
            size = [1.5, 2.5, 4, 3, 1.5][f]
            if d == DOWN:
                P['draw'] = lambda cv: (flame(cv, 12, 31 - rise, size), flame(cv, 36, 31 - rise, size), f == 2 and sparkle(cv, 24, 22, 3))
            elif d == UP:
                P['under'] = True
                P['draw'] = lambda cv: (flame(cv, 11, 31 - rise, size), flame(cv, 37, 31 - rise, size))
            else:
                P['draw'] = lambda cv: (flame(cv, 33, 31 - rise, size + 0.5), f == 2 and sparkle(cv, 40, 22, 3))
        else:
            swing = [0, 3, -3, 2, 0][f]
            if d == DOWN:
                P['draw'] = lambda cv: (bells(cv, 35, 31 - rise, swing), f in (1, 2, 3) and sparkle(cv, 24, 6 if f == 2 else 9, 3 if f == 2 else 2))
            elif d == UP:
                P['draw'] = lambda cv: bells(cv, 12, 31 - rise, swing)
            else:
                P['draw'] = lambda cv: (bells(cv, 31, 31 - rise, swing), f in (1, 2, 3) and sparkle(cv, 38, 12, 3 if f == 2 else 2))
    return P


def idle_weapon(h, d, b, sw, P):
    w = h['weapon']
    if d == DOWN:
        hx_, hy = 32, 35 + b - sw
        if w in ('sword', 'sword2'):
            P['draw'] = lambda cv: blade(cv, hx_, hy + 1, -math.pi / 2 + 0.3, 16, w)
        elif w == 'bow':
            P['draw'] = lambda cv: bow(cv, hx_ + 2, hy, 0, 0)
        elif w == 'fire':
            P['draw'] = lambda cv: flame(cv, hx_ + 2, hy - 1, 1.5)
        else:
            P['draw'] = lambda cv: bells(cv, hx_ + 1, hy - 1, sw)
    elif d == RIGHT:
        hx_, hy = 25 + sw, 35 + b
        if w in ('sword', 'sword2'):
            P['draw'] = lambda cv: blade(cv, hx_, hy + 1, -math.pi / 2 + 0.6, 16, w)
        elif w == 'bow':
            P['draw'] = lambda cv: bow(cv, hx_ + 3, hy, 0, 0)
        elif w == 'fire':
            P['draw'] = lambda cv: flame(cv, hx_ + 3, hy - 1, 1.5)
        else:
            P['draw'] = lambda cv: bells(cv, hx_ + 2, hy - 1, -sw)
    else:
        P['under'] = True
        if w in ('sword', 'sword2'):
            P['draw'] = lambda cv: blade(cv, 15, 35 + b + sw, -math.pi / 2 - 0.35, 16, w)
        elif w == 'bow':
            P['draw'] = lambda cv: bow(cv, 13, 33 + b, math.pi, 0)
        elif w == 'fire':
            P['draw'] = lambda cv: flame(cv, 13, 35 + b + sw, 1.5)
        else:
            P['draw'] = lambda cv: bells(cv, 14, 34 + b + sw, sw)


def figure(h, d, ll=0, rl=0, b=0, sw=0, step=0, sway=0, atk=None, hurt=None, mood='open'):
    cv = Cv()
    P = pose(h, d, b, sw, atk, hurt)
    if atk is not None and mood == 'open':
        mood = 'fierce'
    if hurt is not None:
        mood = 'hurt' if hurt == 0 else 'blink'
    hx_ = 0
    if hurt == 0:
        hx_ = {DOWN: 0, UP: 0, RIGHT: -1}[d]
    draw = P['draw'] or (lambda cv: None)
    if d == UP:
        if P['under']:
            draw(cv)
        legs(cv, h, d, step, (ll, rl))
        torso(cv, h, d, b)
        arm(cv, h, *P['l']); arm(cv, h, *P['r'])
        head(cv, h, d, b, mood, sway, hx_)
        back_items(cv, h, d, b, sway)
        if not P['under']:
            draw(cv)
    elif d == DOWN:
        back_items(cv, h, d, b, sway)
        legs(cv, h, d, step, (ll, rl))
        torso(cv, h, d, b)
        arm(cv, h, *P['l']); arm(cv, h, *P['r'])
        head(cv, h, d, b, mood, sway, hx_)
        draw(cv)
    else:
        back_items(cv, h, d, b, sway)
        arm(cv, h, *P['back'], dark=True)
        legs(cv, h, d, step, (ll, rl))
        torso(cv, h, d, b)
        head(cv, h, d, b, mood, sway, hx_)
        if P['under']:
            draw(cv)
        arm(cv, h, *P['front'])
        if not P['under']:
            draw(cv)
    cv.outline(h['outline'])
    return cv


WALK = [  # (left lift, right lift, bob, arm swing, side stride, sway)
    (0, 0, 0, 0, 0, 0),
    (1, 0, -1, 2, 3, -1), (3, 0, -2, 2, 2, -1), (1, 0, -1, 1, 0, 0),
    (0, 1, -1, -2, -3, 1), (0, 3, -2, -2, -2, 1), (0, 1, -1, -1, 0, 0),
]
IDLE = [0, 0, 0, 1, 1, 1, 0, 0]  # body sinks 1px on the breath out; frame 7 blinks


def build(name, h):
    sheet = Image.new('RGBA', (F * COLS, F * ROWS), (0, 0, 0, 0))

    def put(row, col, cv):
        sheet.paste(cv.image(), (col * F, row * F))

    for d in (UP, DOWN, RIGHT):
        for i, bb in enumerate(IDLE):
            cv = figure(h, d, b=bb, sway=1 if bb else 0, mood='blink' if i == 7 else 'open')
            put(4 + d, i, cv)
            if d == RIGHT:
                put(4 + LEFT, i, cv.mirror())
        for i, (ll, rl, b, sw, st, sy) in enumerate(WALK):
            cv = figure(h, d, ll, rl, b, sw, st, sy)
            put(8 + d, i, cv)
            if d == RIGHT:
                put(8 + LEFT, i, cv.mirror())
        for f in range(5):
            cv = figure(h, d, b=[0, -1, 1, 1, 0][f], atk=f)
            put(12 + d, f, cv)
            if d == RIGHT:
                put(12 + LEFT, f, cv.mirror())
        for f in range(2):
            cv = figure(h, d, b=[1, 0][f], hurt=f)
            put(16 + d, f, cv)
            if d == RIGHT:
                put(16 + LEFT, f, cv.mirror())
    base = figure(h, DOWN, hurt=0).image()
    for f in range(6):
        k = f / 5
        im = base.rotate(-k * 85, resample=Image.NEAREST, center=(24, 45))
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
        rows = [10, 11, 8, 4 + 2, 14, 15, 12, 18, 19]
        S = 3
        pv = Image.new('RGBA', (F * COLS * S, F * len(rows) * S), (86, 120, 86, 255))
        for k, sh in enumerate(sheets.values()):
            pk = pv.copy()
            for ri, r in enumerate(rows):
                strip = sh.crop((0, r * F, F * COLS, (r + 1) * F)).resize((F * COLS * S, F * S), Image.NEAREST)
                pk.paste(strip, (0, ri * F * S), strip)
            pk.save(dst.replace('.png', f'_{list(sheets)[k]}.png'))
        print('preview', dst)


if __name__ == '__main__':
    main()
