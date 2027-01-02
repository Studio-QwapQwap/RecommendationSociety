"""The gym: machines, the wall behind them and what lies about. Called by build_sprites.py."""
import os
from PIL import Image, ImageDraw
import build_sprites as B
from build_sprites import rect, ell, poly, px, rgba, hx

B.RAMP.setdefault('p', ['ink', 'r0', 'p1', 'p2', 'k3', 's4'])


def plate(x, y, r, c, n):
    return [ell(c, x, y, r, r, g='pl' + n, tone=0), ell('s1', x, y, 1.6, 1.6, g='pc' + n, tone=0, line=False)]


PROPS = {
    # everything is seen from the front; whoever uses it stands in front of it or on it
    'gy_tread': ((34, 46), [
        rect('s1', 5, 5, 3, 26, g='l', tone=0), rect('s1', 26, 5, 3, 26, g='r', tone=0), rect('s0', 6, 2, 22, 9, g='head', tone=0), rect('b2', 9, 4, 10, 5, g='scr', tone=0, line=False),
        px(21, 5, ['gg.r', 'gg.r']), rect('s0', 4, 24, 26, 18, g='belt', tone=0), rect('s1', 8, 25, 18, 16, g='run', tone=0, line=False),
        *[rect('s0', 8, 28 + 4 * i, 18, 1, g='s%d' % i, tone=0, line=False) for i in range(4)], rect('y1', 4, 24, 2, 18, g='e1', tone=0, line=False), rect('y1', 28, 24, 2, 18, g='e2', tone=0, line=False)]),
    'gy_bike': ((18, 38), [
        rect('s1', 8, 7, 2, 18, g='post', tone=0), rect('s0', 3, 5, 12, 3, g='bar', tone=0), rect('b2', 6, 1, 6, 4, g='scr', tone=0), ell('s2', 9, 27, 6.5, 6.5, g='wheel', tone=0),
        ell('r1', 9, 27, 3, 3, g='hub', tone=0), rect('s0', 5, 16, 8, 4, g='seat', tone=0), rect('s0', 2, 34, 14, 3, g='foot', tone=0)]),
    'gy_press': ((34, 40), [
        rect('s1', 6, 6, 3, 28, g='l', tone=0), rect('s1', 25, 6, 3, 28, g='r', tone=0),
        rect('r1', 12, 14, 10, 21, g='pad', tone=0), rect('r2', 12, 14, 10, 2, g='padl', tone=0, line=False), rect('s0', 13, 35, 8, 3, g='foot', tone=0)]),
    'gy_squat': ((34, 62), [
        rect('s0', 4, 2, 3, 54, g='l', tone=0), rect('s0', 27, 2, 3, 54, g='r', tone=0), rect('y1', 4, 2, 26, 4, g='top', tone=0),
        rect('w1', 3, 46, 28, 13, g='deck', tone=0), rect('w2', 3, 46, 28, 2, g='deckl', tone=0, line=False)]),
    'gy_pull': ((20, 60), [
        rect('s1', 3, 3, 3, 52, g='l', tone=0), rect('s1', 14, 3, 3, 52, g='r', tone=0), rect('s0', 2, 1, 16, 4, g='top', tone=0), rect('s2', 9, 5, 1, 12, g='rope', tone=0, line=False),
        *[rect('s0', 7, 22 + 4 * i, 6, 3, g='w%d' % i, tone=0) for i in range(5)], rect('g1', 5, 44, 10, 6, g='seat', tone=0), rect('s0', 2, 55, 16, 3, g='foot', tone=0)]),
    'gy_dumb': ((34, 32), [
        rect('s1', 2, 6, 30, 4, g='b1', tone=0), rect('s1', 2, 18, 30, 4, g='b2', tone=0), rect('s0', 3, 4, 2, 26, g='l', tone=0), rect('s0', 29, 4, 2, 26, g='r', tone=0),
        *[rect(c, 6 + 6 * i, 2 + 12 * k, 4, 5, g='d%d%d' % (i, k), tone=0) for k in range(2) for i, c in enumerate(('r1', 'b1', 'y1', 'g1'))]]),
    'gy_mat': ((34, 18), [rect('v2', 2, 3, 30, 12, g='mat', tone=0), rect('p2', 2, 3, 30, 2, g='l', tone=0, line=False), rect('v1', 6, 3, 1, 12, g='f', tone=0, line=False)]),
    'gy_bar': ((34, 58), [rect('s1', 3, 3, 3, 50, g='l', tone=0), rect('s1', 28, 3, 3, 50, g='r', tone=0), rect('s3', 1, 3, 32, 3, g='bar', tone=0), rect('s0', 0, 52, 9, 3, g='f1', tone=0), rect('s0', 25, 52, 9, 3, g='f2', tone=0)]),
    'gy_bell': ((18, 28), [rect('w2', 1, 12, 16, 14, g='box', tone=0), *[rect('s1', 2 + 7 * i, 2, 6, 3, g='h%d' % i, tone=0) for i in range(2)], *[ell(c, 5 + 7 * i, 8, 3.4, 3.4, g='k%d' % i, tone=0) for i, c in enumerate(('y1', 'r1'))]]),
    'gy_bag': ((18, 56), [rect('s1', 1, 2, 16, 3, g='top', tone=0), rect('s2', 8, 5, 2, 8, g='ch', tone=0, line=False), rect('s0', 2, 50, 14, 4, g='foot', tone=0)]),
    'gy_mirror': ((50, 38), [rect('s2', 1, 1, 48, 35, g='frame', tone=0), rect('b3', 3, 3, 44, 30, g='glass', tone=0), poly('s4', [(8, 30), (22, 4), (27, 4), (13, 30)], g='sh', tone=0, line=False), poly('s4', [(30, 30), (43, 6), (45, 6), (32, 30)], g='sh2', tone=0, line=False)]),
    'gy_towel': ((18, 30), [rect('w2', 2, 8, 14, 20, g='box', tone=0), rect('w1', 4, 14, 10, 11, g='in', tone=-1), *[rect(c, 4, 2 + 3 * i, 10, 3, g='t%d' % i, tone=0) for i, c in enumerate(('s4', 'b3', 's4'))], rect('s4', 5, 18, 8, 6, g='t', tone=0)]),
    # the parts that move, see GymWorld.GEAR
    'gym_bar_red': ((34, 12), [rect('s3', 1, 5, 32, 2, g='bar', tone=0), *plate(5.5, 6, 4, 'r1', 'a'), *plate(28.5, 6, 4, 'r1', 'b')]),
    'gym_bar_blue': ((34, 14), [rect('s3', 1, 6, 32, 2, g='bar', tone=0), *plate(6.5, 7, 5, 'b1', 'a'), *plate(27.5, 7, 5, 'b1', 'b')]),
    'gym_grip': ((18, 6), [rect('s3', 1, 2, 16, 2, g='grip', tone=0)]),
    'gym_bag': ((14, 34), [rect('r1', 2, 2, 10, 30, g='bag', tone=0), rect('r2', 3, 3, 2, 28, g='li', tone=0, line=False), rect('s4', 2, 12, 10, 3, g='band', tone=0, line=False)]),
    'till_gym': ((66, 40), [
        rect('y1', 1, 22, 64, 16, g='front', tone=0), rect('s0', 1, 30, 64, 3, g='band', tone=0, line=False), rect('s4', 0, 16, 66, 7, g='top', tone=0), rect('s0', 8, 2, 16, 12, g='pos', tone=0),
        rect('b2', 10, 4, 12, 8, g='scr', tone=0, line=False), rect('s4', 32, 11, 14, 7, g='book', tone=0), px(34, 13, ['rr.bbb.rr', '.........', 'bbb.rr.bb']), rect('p2', 53, 7, 5, 11, g='jar', tone=0)]),
    'gym_photos': ((44, 26), [*[rect('y1', 1 + 15 * i, 1 + (i % 2) * 3, 13, 18, g='f%d' % i, tone=0) for i in range(3)], *[rect('b3', 3 + 15 * i, 3 + (i % 2) * 3, 9, 14, g='p%d' % i, tone=0, line=False) for i in range(3)],
        *[px(5 + 15 * i, 7 + (i % 2) * 3, ['.kk..', '.kk..', 'rrrrr', 'k.r.k', '..r..']) for i in range(3)]]),
    'big_clock': ((28, 28), [ell('s0', 14, 14, 13, 13, g='rim', tone=0), ell('s4', 14, 14, 10, 10, g='face', tone=0), rect('s0', 13, 7, 2, 8, g='h', tone=0, line=False), rect('r1', 14, 13, 6, 2, g='m', tone=0, line=False)]),
    'gym_poster': ((30, 28), [rect('s4', 1, 1, 28, 26, g='p', tone=0), px(4, 5, ['..kk....kk....kk..', '..kk....kk....kk..', '.bbbb...rr...gggg.', 'k.bb.k.krrk.k.gg.k', '..bb....rr....gg..', '.b..b..r..r..g..g.', '..................', 'wwwwwwwwwwwwwwwwww', '..................', 'wwwwwwwwwwww......', '..................', 'rrrrrrr..bbbbbbbbb', 'rrrrrrr..bbbbbbbbb'])]),
    'water_tank': ((18, 40), [rect('b3', 4, 1, 10, 14, g='jug', tone=0), rect('s4', 6, 3, 2, 9, g='l', tone=0, line=False), rect('s4', 2, 15, 14, 23, g='body', tone=0), rect('b1', 5, 20, 3, 3, g='c', tone=0), rect('r1', 10, 20, 3, 3, g='h', tone=0)]),
    'shoe_shelf': ((34, 28), [rect('w2', 1, 2, 32, 24, g='b', tone=0), *[rect('w1', 3, 5 + 10 * k, 28, 8, g='i%d' % k, tone=-1) for k in range(2)], *[rect(c, 5 + 9 * i, 9 + 10 * k, 7, 4, g='s%d%d' % (i, k), tone=0) for k in range(2) for i, c in enumerate(('r2', 's4', 'b2'))]]),
    'gym_lockers': ((38, 48), [
        rect('s1', 1, 1, 36, 45, g='box', tone=0), *[rect('b2' if (i + k) % 2 else 'b3', 3 + 11 * i, 4 + 20 * k, 10, 18, g='d%d%d' % (i, k), tone=0) for k in range(2) for i in range(3)],
        *[px(6 + 11 * i, 7 + 20 * k, ['dddd', '....', 'dddd']) for k in range(2) for i in range(3)], *[px(10 + 11 * i, 14 + 20 * k, ['y', 'y']) for k in range(2) for i in range(3)], rect('s4', 14, 36, 10, 11, g='towel', tone=0)]),
    'gym_door': ((38, 30), [
        rect('s3', 1, 1, 36, 28, g='frame', tone=0), *[rect('p2' if i % 2 else 'v2', 4 + 5 * i, 4, 5, 25, g='c%d' % i, tone=0, line=False) for i in range(6)],
        rect('s4', 9, 9, 20, 11, g='sign', tone=0), px(11, 11, ['..kk......kk....', '..kk......kk....', '.bbbb....rrrr...', '..bb....rrrrrr..', '..bb.....r..r...', '..bb.....r..r...'])]),
    'stand_fan': ((22, 44), [ell('s2', 11, 11, 10, 10, g='c', tone=0), ell('b3', 11, 11, 7, 7, g='i', tone=0), ell('s0', 11, 11, 2, 2, g='h', tone=0, line=False), rect('s1', 10, 21, 2, 18, g='p', tone=0), rect('s0', 5, 39, 12, 3, g='f', tone=0)]),
    'rubber_tree': ((26, 44), [rect('s4', 7, 32, 12, 11, g='pot', tone=0), rect('w1', 12, 16, 2, 17, g='st', tone=0), *[ell('g1' if i % 2 else 'g2', x, y, 5, 3.4, g='lf%d' % i, tone=0) for i, (x, y) in enumerate(((7, 24), (19, 21), (6, 14), (19, 12), (13, 6)))]]),
}
CAN = lambda a, b: ['..######..', '.#llllll#.', '.#%s#.' % (a * 6), '.#%s#.' % (a * 6), '.#wwwwww#.', '.#ww%sww#.' % (b * 2), '.#wwwwww#.', '.#%s#.' % (a * 6), '.#%s#.' % (a * 6), '..######..']
ICONS = {
    'ing_protein': CAN('v', 'r'), 'ing_ion': CAN('b', 'y'),
    'ing_glove': ['..........', '..######..', '.#rrrrrr#.', '.#rRrrRr##', '.#rrrrrrr#', '.#rrrrrr#.', '..#wwww#..', '..#wwww#..', '..######..', '..........'],
    'emote_wobble': ['.y....y.', 'y..yy..y', '..yyyy..', '.yyyyyy.', '..yyyy..', 'y..yy..y', '.y....y.'],
    'gym_sweat': ['..b......b....', '.bsb....bsb.b.', '.bbb..b.bbb...', '......b.......'],
    'gym_loose': ['##.......##...', '#d#######d#...', '##.......##.##', '....##.....#d#', '...#d######d#.', '....##.....##.'],
    'gym_neck': ['#wwwwwwwwww#', '#wl######lw#', '#ww#....#ww#', '.##......##.'],
    'gym_band1': ['wwwwwwwwwwwwww', 'llllllllllllll'], 'gym_band2': ['yyyyyyyyyyyyyy', 'yyyyyyyyyyyyyy'], 'gym_band3': ['rrrrrrrrrrrrrr', 'rrrrrrrrrrrrrr'],
    'gym_dumbbells': ['##.##............##.##', '#r#r#............#b#b#', '#r#r#............#b#b#', '##.##............##.##'],
    'gym_kettle': ['..####..', '.#....#.', '.######.', '#yyyyyy#', '#yyyyyy#', '.######.'],
    'gym_rope': ['#....................#', '#....................#', '.#..................#.', '.#..................#.', '..#................#..', '...#..............#...', '....##..........##....', '......##########......'],
}


def tiles():
    def wall(d):
        d.rectangle([0, 0, 31, 31], fill=hx('#565b73')); d.rectangle([0, 0, 31, 1], fill=rgba('s0'))
        for x in range(0, 32, 16): d.line([x, 2, x, 26], fill=hx('#4c5067'))
        d.rectangle([0, 17, 31, 20], fill=hx('#f5c542')); d.rectangle([0, 27, 31, 31], fill=hx('#3d4054'))
    B.tile('wall_gym', 's1', wall)
    def rubber(d):
        d.rectangle([0, 0, 31, 31], fill=hx('#7d839b')); d.line([0, 0, 31, 0], fill=hx('#70768e')); d.line([0, 0, 0, 31], fill=hx('#70768e'))
        for i, (x, y) in enumerate(((5, 6), (17, 4), (27, 11), (9, 17), (21, 20), (4, 27), (14, 28), (28, 26))): d.point((x, y), fill=hx(('#f5c542', '#9fd6e8', '#a7adc2')[i % 3]))
    B.tile('gym_rubber', 's2', rubber)


def icons():
    """A small round badge for each machine: what a course is mostly about."""
    art = {'press': ['r........r', 'rrrrrrrrrr', 'r........r', '...kk.....', '..bbbb....'], 'squat': ['b........b', 'bbbbkkbbbb', 'b...kk...b', '...rrrr...', '..k....k..'], 'pull': ['.mmmmmmmm.', '..k....k..', '..k.kk.k..', '...gggg...', '....gg....'],
           'tread': ['....kk....', '...rrr.k..', '..k.rr....', '....b.b...', '..bb...b..'], 'bell': ['...yyyy...', '...y..y...', '..yyyyyy..', '.yyyyyyyy.', '..yyyyyy..'], 'mat': ['....kk..n.', '..kvvvk.n.', '....vv.nn.', '...v..v...', '..k....k..']}
    for k, rows in art.items():
        im = Image.new('RGBA', (14, 14)); d = ImageDraw.Draw(im); d.ellipse([0, 0, 13, 13], fill=rgba('s4'), outline=rgba('ink'))
        im.alpha_composite(B.grid(rows), (2, 4)); im.save(os.path.join(B.OUT, 'gym_icon_%s.png' % k))


def build():
    tiles(); icons()
    for k, r in ICONS.items():
        B.grid(r).save(os.path.join(B.OUT, k + '.png'))
    old, B.PROPS = B.PROPS, PROPS
    B.props(); B.PROPS = old


if __name__ == '__main__':
    build()
