"""Cuts the studio's logo into the pieces the opening moves, and draws the shop clerk's cap and the gold badge.

python studio_intro.py <studio logo, transparent, 1254 x 1254> <output folder>
All pieces keep the coordinates of the logo (see PIECES in scripts/ui/studio_intro.gd). For another game: another cap.
"""
import math, sys
import cv2
import numpy as np
from PIL import Image, ImageDraw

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

# --- The clerk's cap: red, with an empty cream front for the badge
RED, DEEP, CREAM, SHADE = (222, 76, 48), (183, 52, 36), (255, 246, 222), (236, 217, 180)
s = Sheet(k=.86, about=(618, 252)) # the ears stick out on both sides
dome = curve([(338, 196), (344, 84), (408, -22), (520, -84), (640, -98), (760, -76), (866, -6), (920, 100), (922, 216), (780, 196), (630, 186), (480, 184)])
s.line(dome + dome[:1], 44)
s.fill(dome, RED)
s.fill(curve([(922, 216), (920, 100), (866, -6), (800, -56), (842, 50), (850, 205)]), DEEP)
front = curve([(452, 192), (462, 70), (520, -22), (632, -56), (744, -18), (800, 78), (806, 204), (630, 190)])
s.fill(front, CREAM)
s.fill(curve([(806, 204), (800, 78), (744, -18), (700, -40), (752, 70), (756, 198)]), SHADE)
s.line(front + front[:1], 12)
s.oval(640, -104, 40, 25, INK)
s.oval(640, -107, 23, 11, RED)
brim = curve([(316, 212), (400, 176), (520, 158), (640, 154), (770, 164), (880, 190), (954, 236), (936, 282), (850, 262), (740, 246), (628, 240), (510, 242), (400, 258), (326, 272), (300, 244)])
s.line(brim + brim[:1], 40)
s.fill(brim, RED)
s.fill(curve([(326, 272), (400, 258), (510, 242), (628, 240), (740, 246), (850, 262), (936, 282), (948, 258), (850, 238), (740, 222), (628, 216), (510, 218), (400, 234), (306, 254)]), DEEP)
s.line(curve([(400, 200), (500, 182), (600, 177)], False), 9, (247, 140, 104))
CAP = (280, -150, 985, 320)
save(s.done(), 'cap', tuple(v + s.pad for v in CAP))

# --- The badge: first place, in gold
GOLD, LIGHT, DARK = (252, 196, 44), (255, 229, 122), (212, 146, 22)
s = Sheet()
cx, cy = 629, 100
rim = [(cx + (108 + 9 * math.cos(12 * a)) * math.cos(a), cy + (108 + 9 * math.cos(12 * a)) * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 400)]
s.line(rim, 26)
s.fill(rim, GOLD)
s.oval(cx, cy, 88, 88, DARK)
s.oval(cx - 2, cy - 3, 82, 82, LIGHT)
s.line([(cx - 58, cy - 26), (cx - 38, cy - 42), (cx - 38, cy + 40)], 19)        # 1
s.oval(cx + 12, cy - 22, 27, 25, INK)
s.oval(cx + 12, cy - 22, 11, 9, LIGHT)
s.line([(cx - 14, cy + 17), (cx + 38, cy + 14)], 14)                              # wi
s.line([(cx + 12, cy + 18), (cx + 12, cy + 43)], 14)
s.line([(cx + 56, cy - 45), (cx + 56, cy + 46)], 16)
BADGE = (494, -35, 764, 235)
save(s.done(), 'badge', tuple(v + s.pad for v in BADGE))
