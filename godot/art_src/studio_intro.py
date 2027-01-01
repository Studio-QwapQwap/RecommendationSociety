"""Cuts the studio's logo into the pieces the opening moves, and draws what this game adds: a chest and paws, a cash register and a receipt.

python studio_intro.py <studio logo, transparent, 1254 x 1254> <output folder>
All pieces keep the coordinates of the logo (see PIECES in scripts/ui/studio_intro.gd). Another game: other things.
"""
import math, pathlib, sys
import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFont

SRC, OUT = sys.argv[1], sys.argv[2]
INK, WHITE = (20, 15, 11), (253, 254, 246)
Z = 3        # drawn this much larger, then reduced
SHRINK = .8  # of the logo's own size; enough for a 1080p screen


def save(im, name, box):
    im = im.crop(box)
    im = im.resize((round(im.width * SHRINK), round(im.height * SHRINK)), Image.LANCZOS)
    im.quantize(255, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.NONE).save(f'{OUT}/{name}.png', optimize=True)
    print(name, box, im.size)


def curve(pts, closed=True, n=24):
    """A smooth line through the points."""
    out, k = [], len(pts)
    for i in range(k if closed else k - 1):
        p = [pts[(i + j) % k] if closed else pts[min(max(i + j, 0), k - 1)] for j in (-1, 0, 1, 2)]
        for s in range(n):
            t = s / n
            out.append(tuple(.5 * (2 * p[1][a] + (p[2][a] - p[0][a]) * t + (2 * p[0][a] - 5 * p[1][a] + 4 * p[2][a] - p[3][a]) * t * t
                                   + (3 * p[1][a] - p[0][a] - 3 * p[2][a] + p[3][a]) * t ** 3) for a in (0, 1)))
    return out if closed else out + [pts[-1]]


class Sheet:
    def __init__(self, base=None, pad=200, k=1, about=(0, 0)):
        self.pad, self.k, self.about = pad, k, about
        self.im = Image.new('RGBA', ((1254 + 2 * pad) * Z, (1254 + 2 * pad) * Z), (0, 0, 0, 0))
        if base:
            self.im.paste(base.resize((1254 * Z, 1254 * Z), Image.LANCZOS), (pad * Z, pad * Z))
        self.d = ImageDraw.Draw(self.im)

    def at(self, pts):
        return [tuple((c + (v - c) * self.k + self.pad) * Z for v, c in zip(p, self.about)) for p in pts]

    def fill(self, pts, col):
        self.d.polygon(self.at(pts), fill=col)

    def line(self, pts, w, col=INK):
        p = self.at(pts)
        self.d.line(p, fill=col, width=round(w * Z), joint='curve')
        for x, y in p:
            r = w * Z / 2
            self.d.ellipse((x - r, y - r, x + r, y + r), fill=col)

    def oval(self, x, y, rx, ry, col):
        (a, b), = self.at([(x, y)])
        self.d.ellipse((a - rx * Z, b - ry * Z, a + rx * Z, b + ry * Z), fill=col)

    def done(self):
        return self.im.resize((1254 + 2 * self.pad,) * 2, Image.LANCZOS)


logo = cv2.imdecode(np.fromfile(SRC, np.uint8), -1)
n, part, stats, _ = cv2.connectedComponentsWithStats((logo[..., 3] > 40).astype(np.uint8), connectivity=4)
face = 1 + int(np.argmax(stats[1:, 4]))
rgba = cv2.cvtColor(logo, cv2.COLOR_BGRA2RGBA)
head, words = rgba.copy(), rgba.copy()
head[part != face] = 0
words[(part == face) | (part == 0)] = 0
for k in range(1, n):  # crumbs left by cutting the logo out of its background
    if stats[k, 4] < 400:
        words[part == k] = 0
HEAD, WORDS = (190, 70, 1040, 770), (195, 715, 1055, 1210)
save(Image.fromarray(words), 'words', WORDS)
head = Image.fromarray(head)
save(head, 'head', HEAD)


def face_with(draw):
    s = Sheet(head)
    draw(s)
    save(s.done(), draw.__name__, tuple(v + s.pad for v in HEAD))


def head_wink(s):
    s.oval(750, 426, 36, 43, WHITE)
    s.line(curve([(716, 440), (734, 421), (757, 419), (784, 440)], False), 17)


def head_squint(s):
    s.oval(499, 398, 36, 43, WHITE)
    s.oval(750, 426, 36, 43, WHITE)
    s.line([(470, 372), (528, 401), (468, 424)], 16)
    s.line([(780, 402), (722, 428), (778, 454)], 16)


face_with(head_wink)
face_with(head_squint)

FONTS = pathlib.Path(__file__).parent.parent / 'assets/fonts'
RED, DEEP, CREAM, SHADE = (222, 76, 48), (183, 52, 36), (255, 246, 222), (236, 217, 180)
GOLD, LIGHT, DARK = (252, 196, 44), (255, 229, 122), (212, 146, 22)


def font(name, size):
    return ImageFont.truetype(str(FONTS / name), round(size * Z))


def write(s, x, y, words, f, col=INK, fat=0, anchor='mm'):
    s.d.text(((x + s.pad) * Z, (y + s.pad) * Z), words, font=f, fill=col, anchor=anchor, stroke_width=round(fat * Z), stroke_fill=col)


def box(s, x0, y0, x1, y1, r, col, ink=0):
    p = lambda v: (v + s.pad) * Z
    if ink:
        s.d.rounded_rectangle((p(x0 - ink), p(y0 - ink), p(x1 + ink), p(y1 + ink)), (r + ink) * Z, fill=INK)
    s.d.rounded_rectangle((p(x0), p(y0), p(x1), p(y1)), r * Z, fill=col)


# --- The chest under the head, most of it behind the till
GREY_FUR, PAD = (87, 88, 91), (134, 116, 112)
s = Sheet()
chest = curve([(470, 620), (404, 700), (366, 800), (352, 960), (352, 1120), (620, 1140), (888, 1120), (888, 960), (874, 800), (836, 700), (770, 620), (620, 600)])
s.line(chest + chest[:1], 36)
s.fill(chest, GREY_FUR)
s.fill(curve([(500, 620), (462, 720), (470, 860), (520, 1000), (560, 1136), (680, 1136), (720, 1000), (770, 860), (778, 720), (740, 620), (620, 600)]), WHITE)
CHEST = (320, 590, 920, 1160)
save(s.done(), 'chest', tuple(v + s.pad for v in CHEST))

# --- A front paw: one round, plump shape without toes; and the same one with its pads, when it is held up
PAW = (510, 540, 730, 720)
for up in (False, True):
    s = Sheet()
    mitt = curve([(620, 566), (560, 574), (532, 622), (544, 672), (584, 694), (620, 697), (656, 694), (696, 672), (708, 622), (680, 574)])
    s.line(mitt + mitt[:1], 32)
    s.fill(mitt, WHITE)
    if up:
        s.fill(curve([(620, 626), (590, 642), (584, 668), (604, 678), (620, 674), (636, 678), (656, 668), (650, 642)]), PAD)
        for x, y in ((572, 622), (602, 600), (638, 600), (668, 622)):
            s.oval(x, y, 13, 16, PAD)
    else:
        s.fill(curve([(546, 664), (584, 681), (620, 684), (656, 681), (694, 664), (680, 684), (656, 694), (620, 697), (584, 694), (560, 684)]), (226, 222, 210))
    save(s.done(), 'paw_up' if up else 'paw', tuple(v + s.pad for v in PAW))

# --- The cash register, before and after the big key is pressed
REGISTER = (225, 505, 1015, 905)
for on in (False, True):
    s = Sheet()
    body = [(300, 548), (940, 548), (984, 872), (256, 872)]
    s.line(body + body[:1], 40)
    s.fill(body, RED)
    s.fill([(906, 548), (940, 548), (984, 872), (936, 872)], DEEP)
    s.fill([(262, 832), (978, 832), (984, 872), (256, 872)], DEEP)
    box(s, 300, 540, 940, 572, 12, CREAM, 12)
    # The big key
    k = 14 if on else 0
    s.oval(425, 708, 82, 62, INK)
    s.oval(425, 706, 68, 48, DARK)
    s.oval(425, 684 + k, 78, 56, INK)
    s.oval(425, 682 + k, 64, 43, GOLD)
    s.oval(416, 672 + k, 38, 20, LIGHT)
    # The display
    box(s, 548, 606, 892, 750, 20, (32, 52, 50), 15)
    write(s, 720, 680, '추천 1개' if on else '환영해요', font('Galmuri11-Bold.ttf', 74), (122, 240, 168) if on else (96, 158, 132))
    # The mouth of the printer
    box(s, 330, 790, 910, 826, 14, (48, 30, 26), 10)
    save(s.done(), 'register_on' if on else 'register', tuple(v + s.pad for v in REGISTER))

# --- The receipt: what comes out first is at the bottom
PAPER, GREY = (255, 254, 250), (232, 226, 214)
RECEIPT = (335, 790, 905, 1400)
s = Sheet()
teeth = [(360 + 520 * i / 26, 1372 if i % 2 else 1350) for i in range(27)]
sheet = [(360, 800), (880, 800)] + teeth[::-1]
s.line(sheet + sheet[:1], 24)
s.fill(sheet, PAPER)
s.fill([(856, 800), (880, 800), (880, 1350), (856, 1358)], GREY)
big = font('Pretendard-Bold.otf', 112)
write(s, 612, 888, 'STUDIO', big, fat=3)
write(s, 610, 996, 'QWAPQWAP', font('Pretendard-Bold.otf', 76), fat=3)
dash = lambda y: [s.line([(x, y), (x + 16, y)], 7) for x in range(398, 826, 33)]
dash(1076)
small = font('Pretendard-Bold.otf', 62)
write(s, 396, 1132, '추천', small, anchor='lm')
write(s, 828, 1132, '1개', small, anchor='rm')
dash(1186)
x, n = 400, 0
while x < 820:  # bars
    w = (6, 12, 6, 18, 6, 9)[n * 5 % 6]
    s.fill([(x, 1216), (x + w, 1216), (x + w, 1312), (x, 1312)], INK)
    x, n = x + w + (8, 12, 7)[n % 3], n + 1
save(s.done(), 'receipt', tuple(v + s.pad for v in RECEIPT))
