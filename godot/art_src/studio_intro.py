"""Cuts the studio's logo into the pieces the opening moves, and draws what this game adds: the whole malamute in five poses, a cash register and a receipt.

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


# --- The whole malamute, one picture for each pose: body, legs and head in one piece, with the line of the head all round.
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


def leg(s, path, wide, sock, pads=False, line=True, bare=.3):
    """A front leg that grows out of the shoulder: grey above, white from the sock on, a round paw at its end."""
    whole = limb(path, wide)
    x, y = path[-1]
    rx, ry = wide[-1] * .6, wide[-1] * .47
    paw = [(x + rx * math.copysign(abs(math.cos(a)) ** .8, math.cos(a)), y + ry * math.copysign(abs(math.sin(a)) ** .8, math.sin(a))) for a in np.linspace(0, 2 * math.pi, 80)]
    k = len(whole) // 2
    if line:
        b = round(k * bare)
        s.line(whole[b:k], LINE * .86)
        s.line(whole[k:2 * k - b], LINE * .86)
        s.line(paw + paw[:1], LINE * .86)
    s.fill(whole, FUR)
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


def tufts(start, *bows):
    """An outline of fur: each bow is (bend, tip, where the next one starts)."""
    out, at = [start], start
    for bend, tip, then in bows:
        for i in range(1, 61):
            t = i / 60
            out.append(tuple((1 - t) ** 2 * at[a] + 2 * t * (1 - t) * bend[a] + t * t * tip[a] for a in (0, 1)))
        out.append(then)
        at = then
    return out


def both(side, axis=620):
    """A left side and its mirror image, as one closed shape."""
    return side + [(2 * axis - x, y) for x, y in side[::-1]]


BODY = both(tufts((470, 590), ((350, 660), (322, 786), (348, 778)), ((312, 850), (302, 940), (328, 930)), ((290, 1000), (306, 1082), (332, 1068)), ((340, 1120), (420, 1142), (440, 1140))))
BELLY = both(tufts((500, 700), ((440, 830), (452, 930), (472, 918)), ((450, 1000), (492, 1070), (506, 1056)), ((540, 1118), (580, 1122), (620, 1122))))
# The ruff: white fur that hangs from the cheeks over the shoulders and the chest
RUFF = [(453, 600), ((411, 674), (422, 738), (453, 716)), ((459, 774), (511, 802), (522, 769)), ((537, 818), (601, 839), (605, 802)),
        ((635, 830), (687, 823), (689, 790)), ((729, 798), (770, 777), (762, 744)), ((799, 753), (824, 716), (804, 682)), ((804, 641), (793, 600), (793, 600))]


def torso(s):
    for x in (452, 788):  # the hind feet
        s.oval(x, 1124, 122, 66, INK)
    s.line(BODY + BODY[:1], LINE)
    s.fill(BODY, FUR)
    s.fill(BELLY, WHITE)
    for x in (452, 788):
        s.oval(x, 1124, 95, 40, WHITE)


def ruff(s):
    shape = tufts(*RUFF)
    s.fill([(x, y + 24) for x, y in shape if y > 660], SHADOW)
    s.fill(shape, WHITE)
    at = RUFF[0]
    for k, (bend, tip, then) in enumerate(RUFF[1:-1]):  # hooks like those of the fur on the face, thick at the tip
        side = 0 if k < 3 else 1
        pen = [tuple((1 - t) ** 2 * at[a] + 2 * t * (1 - t) * bend[a] + t * t * tip[a] for a in (0, 1)) for t in np.linspace(.45, 1, 40)]
        if side:
            pen = [tuple(tip[a] + (then[a] - tip[a]) * t + (8 * math.sin(math.pi * t) if a == 0 else 0) for a in (0, 1)) for t in np.linspace(1, 0, 40)]
        for j, (x, y) in enumerate(pen):
            r = 1.5 + 6 * math.sin(math.pi * min(1, .12 + .8 * j / 40)) ** .8
            s.oval(x, y, r, r, INK)
        at = then


def layer(draw, lean, about):
    f = Sheet()
    draw(f)
    im = f.done()
    return im.rotate(lean, Image.BICUBIC, center=(about[0] + f.pad, about[1] + f.pad)) if lean else im


def pose(name, face, lean, move, legs, front=True, bow=0):
    """bow: the whole upper body leans on the paw that stays."""
    pivot = (826, 830)
    top = turned(face, lean, (625, 700), move, 200)
    if bow:
        top = top.rotate(bow, Image.BICUBIC, center=(pivot[0] + 200, pivot[1] + 200))
    im = layer(torso, bow, pivot)
    legs_only = layer(lambda f: [leg(f, **l) for l in legs], 0, pivot)
    hair = layer(ruff, bow, pivot)
    for part in (legs_only, hair, top):
        im.alpha_composite(part)
    box = tuple(v + 200 for v in POSE)
    save(im, name, box)
    if front:
        solid = np.array(legs_only)[..., 3]
        furry = legs_only.copy()
        furry.alpha_composite(hair)  # its tips lie on the legs, also in front of the till
        im = np.array(furry)
        im[..., 3] = (solid * (1 - np.array(top)[..., 3] / 255.0)).astype(np.uint8)
        im[:EDGE - 60 + 200, :, 3] = 0  # above the edge the whole picture shows them already
        save(Image.fromarray(im), name + '_front', box)


def faced(draw):
    s = Sheet(head)
    draw(s)
    return s.done().crop((200, 200, 1454, 1454))


squint = faced(head_squint)
def closed(face):
    """The logo is open under the chin; here the ruff goes on there."""
    f = Sheet(face)
    f.line([(709, 705), (725, 705)], 8, WHITE)
    return f.done().crop((200, 200, 1454, 1454))


calm, squint = closed(head), closed(squint)
LEFT = dict(path=[(440, 640), (416, 756), (414, 820)], wide=[170, 152, 148], sock=.6)
RIGHT = dict(path=[(800, 640), (824, 756), (826, 820)], wide=[170, 152, 148], sock=.6)
pose('dog_up', calm, 0, (0, 0), [dict(path=[(430, 640), (430, 770), (474, 846)], wide=[160, 146, 138], sock=.52), dict(path=[(810, 640), (810, 770), (766, 846)], wide=[160, 146, 138], sock=.52)], False)
pose('dog_land', squint, 0, (0, 16), [LEFT, RIGHT])
pose('dog_rest', calm, 0, (0, 0), [LEFT, RIGHT])
pose('dog_reach', calm, -3, (8, -4), [dict(path=[(440, 640), (404, 752), (402, 806)], wide=[170, 150, 146], sock=.55, pads=True), RIGHT])
pose('dog_press', squint, 1, (-6, 8), [dict(path=[(440, 650), (418, 812), (424, 896)], wide=[176, 158, 150], sock=.5), RIGHT], bow=4)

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
    s.oval(425, 666, 82, 60, INK)
    s.oval(425, 664, 68, 46, DARK)
    s.oval(425, 644 + k, 78, 54, INK)
    s.oval(425, 642 + k, 64, 41, GOLD)
    s.oval(416, 632 + k, 38, 19, LIGHT)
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
