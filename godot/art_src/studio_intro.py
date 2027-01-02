"""Cuts the studio's logo into the pieces the opening moves, and draws what this game adds: the whole husky in five poses, a cash register and a receipt.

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


# --- The whole husky, one picture for each pose: body, legs and head in one piece, with the line of the head all round.
# <pose> is all of it; <pose>_front is only the front legs, drawn again over the edge of the till (EDGE).
FUR, SHADOW, PAD = (87, 88, 91), (226, 224, 212), (134, 116, 112)
LINE = 58   # half of it is outside, as thick as the line round the head
EDGE = 816  # the edge of the till in these pictures
POSE = (130, 40, 1100, 1210)


def turned(im, angle, about, move, pad):
    """The head, leaning."""
    sheet = Image.new('RGBA', (1254 + 2 * pad,) * 2, (0, 0, 0, 0))
    sheet.paste(im, (pad, pad))
    return sheet.rotate(angle, Image.BICUBIC, center=(about[0] + pad, about[1] + pad), translate=move)


def limb(path, wide):
    """The outline of a leg along a path, with its width at each point."""
    mid = curve(path, False, 16)
    at = np.linspace(0, len(path) - 1, len(mid))
    w = np.interp(at, range(len(path)), wide) / 2
    left, right = [], []
    for k, (x, y) in enumerate(mid):
        a, b = mid[max(k - 1, 0)], mid[min(k + 1, len(mid) - 1)]
        dx, dy = b[0] - a[0], b[1] - a[1]
        n = math.hypot(dx, dy) or 1
        left.append((x - dy / n * w[k], y + dx / n * w[k]))
        right.append((x + dy / n * w[k], y - dx / n * w[k]))
    return left + right[::-1]


def leg(s, path, wide, sock, pads=False, line=True):
    """A front leg that grows out of the shoulder: grey above, white from the sock on, a round paw at its end."""
    whole = limb(path, wide)
    x, y = path[-1]
    rx, ry = wide[-1] * .6, wide[-1] * .47
    paw = [(x + rx * math.copysign(abs(math.cos(a)) ** .8, math.cos(a)), y + ry * math.copysign(abs(math.sin(a)) ** .8, math.sin(a))) for a in np.linspace(0, 2 * math.pi, 80)]
    if line:
        s.line(whole, LINE * .86)
        s.line(paw + paw[:1], LINE * .86)
    s.fill(whole, FUR)
    k = len(whole) // 2
    a = round(k * sock)
    lower = whole[a:k] + whole[k:2 * k - a]
    (x0, y0), (x1, y1) = whole[a], whole[2 * k - a - 1]
    n = 4
    teeth = [(x1 + (x0 - x1) * i / (2 * n), y1 + (y0 - y1) * i / (2 * n) - (20 if i % 2 else 0)) for i in range(1, 2 * n)]
    s.fill(lower + teeth, WHITE)
    s.fill(paw, WHITE)
    if pads:
        s.fill(curve([(x, y + 2), (x - 30, y + 17), (x - 34, y + 40), (x - 15, y + 48), (x, y + 45), (x + 15, y + 48), (x + 34, y + 40), (x + 30, y + 17)]), PAD)
        for dx, dy in ((-46, -4), (-17, -25), (17, -25), (46, -4)):
            s.oval(x + dx, y + dy, 13, 16, PAD)
    else:
        s.fill([(px, max(py, y + ry * .62)) for px, py in paw if py >= y + ry * .3], SHADOW)


def torso(s):
    hips = curve([(470, 600), (398, 690), (372, 800), (372, 930), (388, 1060), (440, 1120), (620, 1136), (800, 1120), (852, 1060), (868, 930), (868, 800), (842, 690), (770, 600), (620, 570)])
    for x in (478, 762):  # the hind feet
        s.oval(x, 1118, 104, 62, INK)
    s.line(hips + hips[:1], LINE)
    s.fill(hips, FUR)
    bib = [(476, 640), (462, 730), (492, 760), (474, 812), (506, 846), (494, 900), (526, 940), (540, 1040), (580, 1100), (660, 1100), (700, 1040), (714, 940), (746, 900), (734, 846), (766, 812), (748, 760), (778, 730), (764, 640)]
    s.fill(bib, WHITE)
    for x in (478, 762):
        s.oval(x, 1118, 78, 38, WHITE)


def pose(name, face, lean, move, legs, front=True):
    top = turned(face, lean, (625, 700), move, 200)
    s = Sheet()
    torso(s)
    for l in legs:
        leg(s, **l)
    im = s.done()
    im.alpha_composite(top)
    box = tuple(v + s.pad for v in POSE)
    save(im, name, box)
    if front:
        f = Sheet()
        for l in legs:
            leg(f, **l)
        im = np.array(f.done())
        im[..., 3] = (im[..., 3] * (1 - np.array(top)[..., 3] / 255.0)).astype(np.uint8)  # the head is in front of the legs
        im[:EDGE - 60 + s.pad, :, 3] = 0  # above the edge the whole picture shows them already
        save(Image.fromarray(im), name + '_front', box)


def faced(draw):
    s = Sheet(head)
    draw(s)
    return s.done().crop((200, 200, 1454, 1454))


squint = faced(head_squint)
LEFT = dict(path=[(446, 690), (418, 750), (414, 820)], wide=[130, 128, 140], sock=.45)
RIGHT = dict(path=[(794, 690), (822, 750), (826, 820)], wide=[130, 128, 140], sock=.45)
pose('dog_up', head, 0, (0, 0), [dict(path=[(440, 690), (446, 770), (478, 850)], wide=[126, 122, 128], sock=.42), dict(path=[(800, 690), (794, 770), (762, 850)], wide=[126, 122, 128], sock=.42)], False)
pose('dog_land', squint, 0, (0, 16), [LEFT, RIGHT])
pose('dog_rest', head, 0, (0, 0), [LEFT, RIGHT])
pose('dog_reach', head, -3, (8, -4), [dict(path=[(446, 690), (416, 750), (408, 816)], wide=[128, 126, 138], sock=.45, pads=True), RIGHT])
pose('dog_press', squint, 4, (-16, 14), [dict(path=[(446, 690), (424, 800), (424, 946)], wide=[136, 130, 140], sock=.4), RIGHT])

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
