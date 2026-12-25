"""The hairdresser's: heads whose hair can be any length, wave and colour. Hair is painted in marker colours, which the
game swaps for a real shade (scripts/art/pixel_art.gd). Called by build_sprites.py."""
import math, os
from PIL import Image, ImageDraw
import build_sprites as B
from build_sprites import rect, ell, poly, px, rgba, hx, FW, FH

# dark, middle, light, crown (shows the roots), strands (highlights)
MARK = {'h0': '#400040', 'h1': '#800080', 'h2': '#ff00ff', 'h3': '#a000ff', 'h4': '#ff0080'}
LENGTHS = ['short', 'bob', 'mid', 'long']
WAVES = ['none', 'cwave', 'root', 'big', 'curl', 'straight']


# --- the people of the town, small ----------------------------------------------------------------
def touch(length, wave, look):
    """Hair as it is worn, laid over what character() has drawn."""
    def f(im, d, y):
        dr = ImageDraw.Draw(im); m = {k: rgba(k) for k in MARK}
        side = d in ('left', 'right'); x0, x1 = 5, 18
        R = lambda a, b, c, e, k: dr.rectangle([a, b, c, e], fill=m[k])
        if look.get('beard') and d != 'up':
            keep = rgba(B.HAIR[look['hair']][1])
            for yy in range(y + 11, y + 13):
                for xx in range(FW):
                    if im.getpixel((xx, yy)) == m['h1'] and (x0 + 2 <= xx <= x1 - 1): im.putpixel((xx, yy), keep)
        end = {'short': 9, 'bob': 11, 'mid': 13, 'long': 16}[length]
        if length == 'mid':
            if side: R(x0, y + 11, x0 + 4, y + 13, 'h1'); R(x0, y + 13, x0 + 4, y + 13, 'h0')
            elif d == 'down': R(x0 - 1, y + 11, x0, y + 13, 'h1'); R(x1, y + 11, x1 + 1, y + 13, 'h0')
            else: R(x0 - 1, y + 10, x1 + 1, y + 13, 'h1'); R(x0 + 1, y + 13, x1 + 1, y + 13, 'h0')
        edge = [(x0 - 1 if length != 'short' and not side else x0, -1)] + ([(x1 + 1 if length != 'short' else x1, 1)] if not side else [])
        if wave == 'wavy':
            for ex, s in edge:
                for yy in range(y + 4, y + end + 1):
                    if (yy - y) % 5 in (0, 1): dr.point((ex + s, yy), fill=m['h1' if s < 0 else 'h0'])
                dr.point((ex + s, y + end), fill=m['h0']); dr.point((ex + s, y + end - 1), fill=m['h1'])
            if d == 'up' or side:
                for yy in range(y + 5, y + end, 4): dr.line([x0 + 1, yy, x0 + (4 if side else 5), yy + 1], fill=m['h0']); (not side) and dr.line([x0 + 8, yy + 1, x1 - 1, yy], fill=m['h0'])
        elif wave == 'curl':
            for i in range(x0 + 1, x1, 3): R(i, y - 1, i + 1, y - 1, 'h1')
            for i in range(x0 + 3, x1 - 2, 4): dr.point((i, y - 2), fill=m['h1'])
            for ex, s in edge:
                for yy in range(y + 1, y + end + 1, 3): R(min(ex + s, ex + s * 2), yy, max(ex + s, ex + s * 2), yy + 1, 'h1' if s < 0 else 'h0')
            for yy in range(y + 1, y + end, 3):
                for xx in range(x0 + 1 + (yy % 2), x1, 4):
                    if im.getpixel((xx, yy)) == m['h1']: dr.point((xx, yy), fill=m['h0'])
        elif wave == 'rolled':
            for r in range(2 if d == 'down' else 3):
                for i in range(3):
                    a = x0 + i * 5 - (r % 2); c = ('p2', 'b3', 'y2')[(i + r) % 3]; yy = y - 1 + r * 4
                    if side and a > x0 + 8 and r > 0: continue
                    dr.rectangle([a, yy, a + 3, yy + 2], fill=rgba(c)); dr.line([a, yy + 2, a + 3, yy + 2], fill=m['h0'])
            return
        pix = im.load()
        for yy in range(max(0, y - 2), y + 17):
            for xx in range(FW):
                if pix[xx, yy] == m['h1']:
                    if yy <= y + 1: pix[xx, yy] = m['h3']
                    elif xx % 4 == 2: pix[xx, yy] = m['h4']
        for xx in range(x0 + 3, x0 + 7):
            if pix[xx, y + 2] in (m['h1'], m['h4']): pix[xx, y + 2] = m['h2']
    return f


def people():
    looks = {k: v for k, v in B.LOOKS.items() if k.startswith('cit-')}
    for name, look in looks.items():
        sheet = Image.new('RGBA', (FW * 3 * 4, FH * 4 * 4))
        for i, length in enumerate(LENGTHS):
            for j, wave in enumerate(('flat', 'wavy', 'curl', 'rolled')):
                style = 'short' if wave == 'rolled' else {'mid': 'bob'}.get(length, length)
                mine = dict(look, hair='mark', style=style, phone=False, touch=touch('short' if wave == 'rolled' else length, wave, look))
                for row, d in enumerate(('down', 'up', 'left', 'right')):
                    for f in range(3):
                        sheet.paste(B.character(d, f, mine), ((i * 3 + f) * FW, (j * 4 + row) * FH))
        sheet.save(os.path.join(B.OUT, 'salon_%s.png' % name))


# --- the face in the mirror -------------------------------------------------------------------------
PW, PH, CX = 48, 54, 23.5


def width_at(y, length, wave):
    """Half the width of the hair at this height, 0 where there is none."""
    top = {'root': 3, 'curl': 3, 'straight': 6}.get(wave, 5)
    end = {'short': 27, 'bob': 37, 'mid': 44, 'long': 52}[length]
    if y < top or y > end: return 0
    full = {'root': 17.5, 'curl': 17, 'straight': 15}.get(wave, 16)
    cy = 21
    w = full * math.sqrt(max(0, 1 - ((cy - y) / (cy - top + 0.6)) ** 2)) if y < cy else full
    if y >= cy:
        t = (y - cy) / max(1, end - cy)
        if length == 'short': w -= 2.5 * t
        elif wave == 'none': w += -1.0 * t
        elif wave == 'cwave': w += (3.2 * max(0, (y - (end - 7)) / 7)) - 0.8
        elif wave == 'root': w -= 3 * t
        elif wave == 'big': w += 1.9 * math.sin((y - cy) / 3.0) + 0.8
        elif wave == 'curl': w += 1.6
        elif wave == 'straight': w += 0.2
        if y == end and wave != 'straight': w -= 2
    if wave == 'curl': w += 1.5 * math.sin(y * 1.55)
    return w


def shade(x, y, length, wave):
    s = x - CX
    band = 11 + 0.022 * s * s
    if abs(y - band) < 1.2 and abs(s) < 12 and not (int(x) % 5 == 0): return 'h2'
    if wave == 'curl' and (int(x + (y // 3) * 2) % 5 == 0 and y % 3 != 0): return 'h0'
    if wave == 'big' and y > 14 and int(x + 2.2 * math.sin(y / 3.0)) % 6 == 0: return 'h0'
    if wave not in ('curl', 'big') and y > 14 and int(x) % 6 == (0 if s < 0 else 5) and abs(s) > 8: return 'h0'
    if wave == 'straight' and int(x) % 6 == 2 and y > 20: return 'h2'
    if s > 12: return 'h0'
    if y < 9: return 'h3'
    if int(x) % 7 == 3 and y > 12: return 'h4'
    return 'h1'


def heads():
    m = {k: rgba(k) for k in MARK}
    back = Image.new('RGBA', (PW * 4, PH * 6)); front = Image.new('RGBA', (PW * 4, PH * 6))
    for i, length in enumerate(LENGTHS):
        for j, wave in enumerate(WAVES):
            b = Image.new('RGBA', (PW, PH)); f = Image.new('RGBA', (PW, PH))
            for y in range(PH):
                w = width_at(y, length, wave)
                for x in range(PW):
                    s = x - CX
                    if w and abs(s) <= w:
                        c = shade(x, y, length, wave)
                        # behind the neck it is dark
                        b.putpixel((x, y), m['h0' if y > 26 and abs(s) < 10 else c])
                        fringe = {'straight': 19, 'curl': 18 + (1 if x % 4 < 2 else -1), 'root': 16}.get(wave, 17) + (1.2 * math.sin(x * 0.9) if wave in ('none', 'cwave', 'big') else 0)
                        part = -4 if wave != 'straight' else 99
                        open_at = fringe - (0 if part == 99 else max(0, 5 - abs(s - part)) * 0.9)
                        if y <= open_at or (abs(s) >= 11 and y <= {'short': 24}.get(length, 99) and (y < 30 or abs(s) >= 11.5)):
                            f.putpixel((x, y), m['h0'] if abs(y - open_at) < 1 and abs(s) < 11 else m[c] if False else m[c] if c not in m else m[c])
            back.paste(B.outline(b), (i * PW, j * PH)); front.paste(f, (i * PW, j * PH))
    back.save(os.path.join(B.OUT, 'salon_back.png')); front.save(os.path.join(B.OUT, 'salon_front.png'))
    # Faces: one for each neighbour, under the salon's cape
    looks = [v for k, v in B.LOOKS.items() if k.startswith('cit-') and k[4:].isdigit()] + [B.LOOKS['cit-next-door']]
    sheet = Image.new('RGBA', (PW * 9, PH * 4))
    for n, look in enumerate(looks):
        im = Image.new('RGBA', (PW, PH)); dr = ImageDraw.Draw(im); sk = B.SKIN[look.get('skin', 0)]
        dr.polygon([(4, 53), (6, 46), (15, 41), (32, 41), (41, 46), (43, 53)], fill=hx('#7fc4b8')); dr.polygon([(30, 41), (41, 46), (43, 53), (34, 53)], fill=hx('#5ea79c'))
        dr.line([(12, 44), (10, 53)], fill=hx('#5ea79c')); dr.line([(24, 45), (24, 53)], fill=hx('#5ea79c'))
        dr.rectangle([19, 34, 28, 42], fill=rgba(sk[0])); dr.rectangle([17, 41, 30, 43], fill=rgba('s4')); dr.line([17, 43, 30, 43], fill=rgba('s2'))
        dr.ellipse([11, 9, 36, 37], fill=rgba(sk[1])); dr.rectangle([9, 23, 11, 28], fill=rgba(sk[1])); dr.rectangle([36, 23, 38, 28], fill=rgba(sk[0]))
        dr.arc([12, 10, 36, 37], 20, 100, fill=rgba(sk[0]))
        B.outline(im)
        for ex in (17, 28):
            dr.rectangle([ex, 23, ex + 2, 27], fill=rgba('ink')); dr.point((ex, 23), fill=rgba('s4')); dr.point((ex + 1, 24), fill=rgba('s4'))
            dr.line([ex - 1, 20, ex + 2, 20], fill=rgba(B.HAIR[look['hair']][0]))
        dr.rectangle([13, 29, 16, 30], fill=rgba('p2')); dr.rectangle([31, 29, 34, 30], fill=rgba('p2')); dr.point((23, 29), fill=rgba(sk[0])); dr.point((24, 29), fill=rgba(sk[0]))
        if look.get('beard'):
            dr.chord([14, 24, 33, 38], 20, 160, fill=rgba(B.HAIR[look['hair']][1]))
        if look.get('glasses'):
            for ex in (15, 26): dr.rectangle([ex, 21, ex + 6, 28], outline=rgba('s0'))
            dr.line([21, 24, 26, 24], fill=rgba('s0'))
        sheet.paste(im, (n % 9 * PW, n // 9 * PH))
    sheet.save(os.path.join(B.OUT, 'salon_faces.png'))
    for k, r in {'calm': ['.....', 'r...r', '.rrr.'], 'happy': ['rrrrr', 'rwwwr', '.rrr.'], 'sad': ['.rrr.', 'r...r', '.....'], 'open': ['.rr..', 'r##r.', '.rr..']}.items():
        B.grid(r).save(os.path.join(B.OUT, 'salon_mouth_%s.png' % k))
    # a wig stand for the pictures on the wall and in the office
    im = Image.new('RGBA', (PW, PH)); dr = ImageDraw.Draw(im)
    dr.ellipse([12, 9, 35, 37], fill=hx('#efe2cf')); dr.rectangle([20, 34, 27, 48], fill=hx('#dcc8ab')); dr.rectangle([13, 47, 34, 51], fill=rgba('w2')); dr.rectangle([13, 47, 34, 48], fill=rgba('w3'))
    dr.line([17, 25, 19, 25], fill=hx('#b89f80')); dr.line([28, 25, 30, 25], fill=hx('#b89f80')); dr.line([22, 32, 25, 32], fill=hx('#b89f80'))
    B.outline(im).save(os.path.join(B.OUT, 'salon_wig.png'))


B.RAMP.setdefault('p', ['ink', 'r0', 'p1', 'p2', 'k3', 's4'])


# --- furniture ------------------------------------------------------------------------------------------
BULB = lambda x, y: ell('y3', x, y, 1.4, 1.4, g='bulb%d_%d' % (x, y), tone=0, line=False)
PROPS = {
    # a mirror on the wall with bulbs round it, a shelf, and the chair in front with its back to us
    'hr_chair': ((34, 62), [
        rect('w2', 3, 1, 28, 33, g='frame', tone=0), rect('b3', 6, 4, 22, 25, g='glass', tone=0), poly('s4', [(8, 14), (15, 5), (18, 5), (8, 18)], g='shine', tone=0, line=False),
        *[BULB(4.5, y) for y in (6, 13, 20, 27)], *[BULB(29.5, y) for y in (6, 13, 20, 27)],
        rect('s3', 1, 31, 32, 5, g='shelf', tone=0), rect('s2', 1, 34, 32, 2, g='shelfe', tone=0, line=False), rect('p2', 5, 26, 3, 6, g='bo1', tone=0), rect('g2', 9, 27, 3, 5, g='bo2', tone=0), rect('s0', 24, 28, 6, 3, g='dry', tone=0),
        rect('s1', 15, 53, 4, 5, g='pole', tone=0), ell('s0', 17, 58, 9, 2.6, g='foot', tone=0),
        rect('r1', 6, 45, 22, 8, g='seat', tone=0), rect('r2', 6, 45, 22, 2, g='seat2', tone=0, line=False), rect('s1', 3, 40, 4, 9, g='al', tone=0), rect('s1', 27, 40, 4, 9, g='ar', tone=0)]),
    'hr_basin': ((34, 44), [
        rect('w3', 2, 1, 30, 9, g='shelf', tone=0), rect('p2', 5, 2, 4, 6, g='b1', tone=0), rect('b2', 11, 3, 4, 5, g='b2', tone=0), rect('g2', 17, 2, 4, 6, g='b3', tone=0), rect('s4', 24, 4, 6, 4, g='t', tone=0),
        ell('s4', 17, 18, 13, 6, g='bowl', tone=0), ell('b3', 17, 17.5, 9.5, 3.4, g='water', tone=0), rect('s1', 15, 10, 3, 6, g='tap', tone=0), rect('s2', 9, 23, 16, 5, g='under', tone=0),
        rect('g1', 5, 27, 24, 8, g='rest', tone=0), rect('g2', 5, 27, 24, 2, g='rest2', tone=0, line=False), rect('g0', 7, 35, 20, 4, g='rest3', tone=0), rect('s0', 8, 39, 3, 4, g='l1', tone=0), rect('s0', 23, 39, 3, 4, g='l2', tone=0)]),
    'hr_mix': ((34, 38), [
        rect('w3', 2, 1, 30, 14, g='rack', tone=-1), rect('w1', 4, 3, 26, 10, g='in', tone=-1),
        *[rect(c, 5 + 5 * i, 4, 3, 8, g='tube%d' % i, tone=0) for i, c in enumerate(('r2', 'y2', 'w1', 'v2', 'g2'))],
        rect('s3', 1, 19, 32, 7, g='top', tone=0), rect('w3', 1, 25, 32, 12, g='front', tone=0), rect('w2', 4, 28, 11, 6, g='d1', tone=0), rect('w2', 19, 28, 11, 6, g='d2', tone=0),
        ell('s4', 11, 19, 4.5, 2.6, g='bowl', tone=0), ell('v2', 11, 18.4, 2.8, 1.2, g='dye', tone=0, line=False), rect('w1', 20, 17, 8, 2, g='brush', tone=0)]),
    'hr_towel': ((18, 40), [
        rect('w3', 1, 1, 16, 38, g='body', tone=0), rect('w1', 3, 4, 12, 9, g='i1', tone=-1), rect('w1', 3, 15, 12, 9, g='i2', tone=-1), rect('w2', 3, 26, 12, 11, g='door', tone=0),
        rect('s4', 4, 8, 10, 4, g='t1', tone=0), rect('p2', 4, 5, 10, 3, g='t2', tone=0), rect('b3', 4, 19, 10, 4, g='t3', tone=0), rect('s4', 4, 16, 10, 3, g='t4', tone=0), px(12, 31, ['y'])]),
    'hr_heat': ((18, 52), [
        rect('s1', 8, 18, 2, 28, g='pole', tone=0), poly('s0', [(3, 50), (8, 45), (10, 45), (15, 50)], g='foot', tone=0),
        ell('s3', 9, 11, 8, 9, g='hood', tone=0), ell('y1', 9, 14, 5.5, 5, g='glow', tone=0), rect('s0', 6, 22, 6, 4, g='box', tone=0), px(8, 23, ['gr'])]),
    'hr_sofa': ((50, 30), [
        rect('y1', 2, 3, 46, 14, g='back', tone=0), rect('y2', 2, 3, 46, 3, g='backt', tone=0, line=False), rect('y2', 5, 14, 20, 8, g='s1', tone=0), rect('y2', 25, 14, 20, 8, g='s2', tone=0),
        rect('y1', 1, 10, 5, 15, g='al', tone=0), rect('y1', 44, 10, 5, 15, g='ar', tone=0), rect('y1', 5, 21, 40, 4, g='fr', tone=0), rect('w0', 4, 25, 3, 4, g='l1', tone=0), rect('w0', 43, 25, 3, 4, g='l2', tone=0)]),
    'till_salon': ((66, 40), [
        rect('p2', 1, 24, 64, 14, g='front', tone=0), rect('s4', 1, 17, 64, 9, g='top', tone=0), rect('p1', 1, 34, 64, 3, g='line', tone=0, line=False),
        rect('s0', 6, 3, 18, 13, g='pos', tone=0), rect('b2', 8, 5, 14, 8, g='scr', tone=0, line=False), px(10, 7, ['ssssss.yyy', '..........', 'ssss...yyy']), rect('s1', 12, 16, 6, 4, g='foot', tone=0),
        rect('s4', 31, 13, 13, 8, g='book', tone=0), px(33, 15, ['rr.bb.rr', '........', 'bb.rr.bb']), rect('g2', 50, 5, 4, 14, g='b1', tone=0), rect('p1', 56, 8, 4, 11, g='b2', tone=0), rect('s4', 51, 9, 2, 5, g='b1l', tone=0, line=False)]),
    'dye_shelf': ((124, 34), [
        *[rect('w3', 1, 12 + 16 * r, 122, 4, g='board%d' % r, tone=0) for r in range(2)],
        *[rect(('w1', 's1', 'r1', 'y1', 'y3', 'b0', 'g3', 'p2', 'v2', 'r3')[(i + 3 * r) % 10], 4 + 12 * i, 2 + 16 * r, 8, 10, g='tube%d%d' % (r, i), tone=0) for r in range(2) for i in range(10)],
        *[rect('s4', 5 + 12 * i, 5 + 16 * r, 6, 3, g='lab%d%d' % (r, i), tone=0, line=False) for r in range(2) for i in range(10)]]),
    'scissor_rack': ((58, 16), [
        rect('w2', 1, 1, 56, 4, g='bar', tone=0), px(6, 5, ['m...m', '.m.m.', '..m..', '.m.m.', 'r...r', 'rr.rr']), px(17, 5, ['dddddddd', 'd.d.d.d.', 'd.d.d.d.']), px(29, 5, ['m...m', '.m.m.', '..m..', '.m.m.', 'b...b', 'bb.bb']), rect('v2', 39, 5, 4, 8, g='brush', tone=0), px(46, 5, ['dddddddd', 'd.d.d.d.', 'd.d.d.d.'])]),
    'hair_photos': ((44, 26), [*[rect('w1', 1 + 15 * i, 1 + (i % 2) * 3, 13, 18, g='f%d' % i, tone=0) for i in range(3)], *[rect('s4', 3 + 15 * i, 3 + (i % 2) * 3, 9, 14, g='p%d' % i, tone=0, line=False) for i in range(3)],
        *[px(4 + 15 * i, 5 + (i % 2) * 3, r) for i, r in enumerate((['.TTTTT.', 'TTTTTTT', 'TkkkkkT', 'T#kkk#T', 'TkkkkkT', 'T.kkk.T', 'TgggggT'], ['..RRR..', '.RRRRR.', '.Rkkkk.', '.#kkk#.', '.kkkkk.', '..kkk..', '.bbbbb.'], ['.yyyyy.', 'yyyyyyy', 'ykkkkky', 'y#kkk#y', 'ykkkkky', 'yykkkyy', 'ypppppy']))]]),
    'round_mirror': ((26, 26), [ell('y1', 13, 13, 12, 12, g='rim', tone=0), ell('b3', 13, 13, 9, 9, g='glass', tone=0), poly('s4', [(7, 14), (13, 6), (16, 6), (7, 18)], g='shine', tone=0, line=False)]),
    'pole_sign': ((12, 34), [rect('s1', 2, 1, 8, 5, g='cap', tone=0), rect('s4', 3, 6, 6, 22, g='tube', tone=0), px(3, 7, ['rr..bb', '.rr..b', 'b.rr..', 'bb.rr.', '.bb.rr', '..bb.r', 'r..bb.', 'rr..bb', '.rr..b', 'b.rr..', 'bb.rr.', '.bb.rr', '..bb.r', 'r..bb.', 'rr..bb', '.rr..b', 'b.rr..', 'bb.rr.', '.bb.rr', '..bb.r']), rect('s1', 2, 28, 8, 5, g='base', tone=0)]),
    'magazines': ((22, 24), [rect('w2', 1, 11, 20, 4, g='top', tone=0), rect('w1', 3, 15, 3, 8, g='l1', tone=0), rect('w1', 16, 15, 3, 8, g='l2', tone=0), rect('p2', 4, 8, 11, 3, g='m1', tone=0), rect('b2', 5, 5, 11, 3, g='m2', tone=0), rect('y2', 4, 2, 11, 3, g='m3', tone=0)]),
    'hang_plant': ((22, 40), [rect('w2', 6, 1, 10, 7, g='pot', tone=0), *[px(2 + 4 * i, 7, [('g.' if (k + i) % 2 else 'Gg') for k in range(n)]) for i, n in enumerate((16, 26, 30, 22, 13))]]),
    'tea_shelf': ((26, 34), [rect('w2', 1, 12, 24, 21, g='body', tone=0), rect('w3', 1, 10, 24, 4, g='top', tone=0), rect('w1', 4, 17, 8, 13, g='d1', tone=0), rect('w1', 14, 17, 8, 13, g='d2', tone=0), rect('g3', 4, 3, 6, 7, g='pot', tone=0), rect('s4', 13, 6, 4, 4, g='c1', tone=0), rect('s4', 19, 6, 4, 4, g='c2', tone=0)]),
}


def tiles():
    def wall(d):
        d.rectangle([0, 0, 31, 31], fill=hx('#fbe3d3')); d.rectangle([0, 0, 31, 1], fill=hx('#d8a88f'))
        for x in range(0, 32, 8): d.line([x, 2, x, 26], fill=hx('#f6d5c1'))
        d.rectangle([0, 21, 31, 27], fill=rgba('s4')); d.rectangle([0, 20, 31, 21], fill=hx('#d8a88f')); d.rectangle([0, 27, 31, 27], fill=rgba('s2'))
    B.tile('wall_salon', 's4', wall)
    def oak(d):
        for r in range(4):
            y = r * 8; d.rectangle([0, y, 31, y + 7], fill=hx('#ecd2a8' if r % 2 else '#f1dab4')); d.line([0, y + 7, 31, y + 7], fill=hx('#d5b385')); x = (r * 11 + 6) % 32
            d.line([x, y, x, y + 6], fill=hx('#d5b385')); d.line([(x + 9) % 26, y + 3, (x + 9) % 26 + 5, y + 3], fill=hx('#e3c596'))
    B.tile('salon_oak', 'w4', oak)
    im = Image.new('RGBA', (16, 24)); d = ImageDraw.Draw(im)
    d.rectangle([0, 0, 15, 23], fill=rgba('ink')); d.rectangle([0, 1, 15, 8], fill=rgba('s4')); d.rectangle([0, 7, 15, 8], fill=rgba('s2')); d.rectangle([0, 10, 15, 22], fill=rgba('p2')); d.rectangle([0, 10, 15, 10], fill=rgba('k3')); d.rectangle([0, 19, 15, 21], fill=rgba('p1'))
    im.save(os.path.join(B.OUT, 'tile_bar_salon.png'))


TUBE = lambda a, b: ['...####...', '...#ll#...', '..######..', '.#%s%s%s%s%s%s#.' % (a, a, a, a, a, b), '.#%s%s%s%s%s%s#.' % (a, a, a, a, a, b), '.#wwwwwl#.', '.#w%s%s%swl#.' % (a, a, a), '.#wwwwwl#.', '.#%s%s%s%s%s%s#.' % (a, a, a, a, a, b), '..######..']
ROD = lambda a, b: ['..........', '.##....##.', '#mm####mm#', '#m%s%s%s%s%sm#.' % (a, a, a, a, b), '#mm####mm#', '.##....##.', '#mm####mm#', '#m%s%s%s%s%sm#.' % (a, a, a, a, b), '#mm####mm#', '.##....##.']
ICONS = {
    'ing_towel': ['..........', '.########.', '#wwwwwwwl#', '#wssswwwl#', '.########.', '#ccccccca#', '#cwwwccca#', '.########.', '#wwwwwwwl#', '.########.'],
    'ing_dye_natural': TUBE('t', 'T'), 'ing_dye_ash': TUBE('m', 'd'), 'ing_dye_red': TUBE('R', 'D'), 'ing_dye_orange': TUBE('o', 'Y'), 'ing_dye_highlight': TUBE('c', 'y'), 'ing_dye_ink': TUBE('N', '#'), 'ing_dye_mint': TUBE('e', 'g'),
    'ing_perm_cwave': ROD('p', 'P'), 'ing_perm_root': ROD('y', 'Y'), 'ing_perm_big': ROD('b', 'B'), 'ing_perm_curl': ROD('g', 'G'), 'ing_perm_straight': ROD('v', 'V'),
    'ing_care': ['..######..', '.#yyyyyY#.', '..######..', '.#ccccca#.', '.#cwwwca#.', '.#cwppca#.', '.#cwwwca#.', '.#ccccca#.', '.#ccccca#.', '..######..'],
    'ing_shampoo': ['...###....', '...#l###..', '....#..#..', '..######..', '.#ssssbb#.', '.#swwwsb#.', '.#swbwsb#.', '.#swwwsb#.', '.#ssssbb#.', '..######..'],
    'emote_talk': ['.######.', '########', '#w#w#w##', '########', '.######.', '..##....', '.#......'],
    'emote_mirror': ['..yyyy..', '.yssssy.', 'yswsssy.', 'yssssy..', '.yyyy...', '...tt...', '....tt..'],
    'salon_bowl': ['..........', '.######...', '#wwwwww#..', '#vvvvvv##T', '#lvvvvl#T.', '.#llll#T..', '..####....'],
    'salon_hairs': ['...T....d.....T..', '.T..TT...dd..T...', '..TT..dd...TT..d.', '....d....T....d..'],
}


def build():
    B.PAL.update(MARK); B.HAIR['mark'] = ('h0', 'h1')
    people(); heads(); tiles()
    for k, r in ICONS.items():
        B.grid(r).save(os.path.join(B.OUT, k + '.png'))
    im = Image.new('RGBA', (24, 14)); d = ImageDraw.Draw(im)  # the cape, seen from behind
    d.polygon([(7, 1), (16, 1), (20, 12), (3, 12)], fill=hx('#7fc4b8')); d.polygon([(14, 1), (16, 1), (20, 12), (16, 12)], fill=hx('#5ea79c')); d.line([8, 1, 15, 1], fill=rgba('s4')); d.line([10, 4, 9, 12], fill=hx('#5ea79c'))
    B.outline(im).save(os.path.join(B.OUT, 'salon_cape.png'))
    old, B.PROPS = B.PROPS, PROPS
    B.props(); B.PROPS = old


if __name__ == '__main__':
    build()
