"""Builds every sprite in assets/sprites. Run: python art_src/build_sprites.py
Props go through the pixel-dot-art skill (.agents/skills/pixel-dot-art): one palette, top-left light,
tinted outlines, no stray pixels. Characters, products, icons and tiles are placed pixel by pixel here.
"""
import json, os, subprocess, sys, tempfile
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', 'assets', 'sprites')
DOT = os.path.join(HERE, '..', '..', '.agents', 'skills', 'pixel-dot-art', 'scripts', 'dot.py')

PAL = {
    'ink': '#3a2430',
    'w0': '#5c3226', 'w1': '#8f5230', 'w2': '#c07f45', 'w3': '#e3ae6b', 'w4': '#f7d9a0',
    'r0': '#7a2438', 'r1': '#b8373f', 'r2': '#e2604a', 'r3': '#f79a6b',
    'g0': '#1f4a3d', 'g1': '#2f7a45', 'g2': '#5cae4b', 'g3': '#a4d65e',
    'b0': '#223a6b', 'b1': '#2f66ad', 'b2': '#4a9fdf', 'b3': '#8fd7f2',
    's0': '#5a5a78', 's1': '#8f93ad', 's2': '#c5cbd8', 's3': '#eef0ea', 's4': '#ffffff',
    'y1': '#d98b2b', 'y2': '#f7c53b', 'y3': '#fff0a0',
    'p1': '#c4587f', 'p2': '#f08aa8', 'v1': '#6b4a9e', 'v2': '#a47bd0',
    'k1': '#e39a72', 'k2': '#f9cfa3', 'k3': '#ffe6c7',
}
RAMP = {
    'w': ['ink', 'w0', 'w1', 'w2', 'w3', 'w4'], 'r': ['ink', 'r0', 'r1', 'r2', 'r3', 'w4'],
    'g': ['ink', 'g0', 'g1', 'g2', 'g3', 'y3'], 'b': ['ink', 'b0', 'b1', 'b2', 'b3', 's4'],
    's': ['ink', 's0', 's1', 's2', 's3', 's4'], 'y': ['w0', 'w1', 'y1', 'y2', 'y3', 's4'],
    'v': ['ink', 'b0', 'v1', 'v2', 'p2', 's4'], 'k': ['w0', 'w1', 'k1', 'k2', 'k3', 's4'],
}


def rgba(name):
    h = PAL[name][1:]
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


# --- pixel grids -------------------------------------------------------------
KEY = {'#': 'ink', 'w': 's4', 'W': 's3', 'l': 's2', 'm': 's1', 'd': 's0',
       'r': 'r2', 'R': 'r1', 'o': 'r3', 'y': 'y2', 'Y': 'y1', 'c': 'y3', 'g': 'g2', 'G': 'g1', 'e': 'g3',
       'b': 'b2', 'B': 'b1', 'N': 'b0', 's': 'b3', 't': 'w2', 'T': 'w1', 'D': 'w0', 'n': 'w3', 'a': 'w4',
       'p': 'p2', 'P': 'p1', 'v': 'v2', 'V': 'v1', 'k': 'k2', 'K': 'k1'}


def grid(rows):
    w = max(len(r) for r in rows)
    im = Image.new('RGBA', (w, len(rows)))
    for y, r in enumerate(rows):
        for x, c in enumerate(r):
            if c not in '. ':
                im.putpixel((x, y), rgba(KEY[c]))
    return im


def outline(im, col='ink'):
    """1px outline drawn outside the silhouette (4-neighbour, so corners stay clean)."""
    w, h = im.size
    src = im.copy()
    for y in range(h):
        for x in range(w):
            if src.getpixel((x, y))[3] == 0 and any(
                0 <= x + dx < w and 0 <= y + dy < h and src.getpixel((x + dx, y + dy))[3] == 255
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                im.putpixel((x, y), rgba(col))
    return im


PRODUCTS = {  # 10x10, one per brand id
    'rb-1': ['....##....', '...#dd#...', '..######..', '.#ww#wll#.', '.#ww#wll#.', '.#wbbwll#.', '.#wwwwll#.', '.#wwwlll#.', '..#wlll#..', '...####...'],
    'rb-2': ['..####....', '.#wlm#....', '.#lmd#....', '.#wlm#....', '.#lmd#....', '#.####.#..', '#..##..#..', '.######...', '...##.....', '.######...'],
    'rb-3': ['..........', '.########.', '#wwwwwwll#', '#wwwwwwll#', '##########', '#WbWWbWll#', '#WWWWWWll#', '#WWWWWlll#', '.########.', '..........'],
    'rb-4': ['..........', '##########', '#mlmlmlml#', '#dddddddd#', '#lblmlrlm#', '#dddddddd#', '#mwwwwwwl#', '#dddddddd#', '##########', '..........'],
    'au-call': ['..........', '.####.....', '#dmmd#....', '#dmmmd#...', '#ddmmd#...', '.#dddd##..', '..###bb##.', '....#BbbB#', '.....####.', '..........'],
    'au-quiet': ['..######..', '.#vvvvvV#.', '#v######V#', '#v#....#V#', '##......##', '#vV#..#vV#', '#vV#..#vV#', '#vV#..#vV#', '.##....##.', '..........'],
    'au-bean': ['..........', '..........', '.###..###.', '#eeg##eeg#', '#eggG#eggG', '#ggG##ggG#', '.##G#.##G#', '..##...##.', '..........', '..........'],
    'au-wire': ['..........', '.##....##.', '#yY#..#yY#', '#YY#..#YY#', '.##....##.', '.#......#.', '..#....#..', '...#..#...', '....##....', '....##....'],
    'au-tip': ['..........', '...####...', '..#pppP#..', '..#pppP#..', '...#pP#...', '..#pppP#..', '.#ppppPP#.', '.#pppPPP#.', '..######..', '..........'],
    'au-run': ['.##....##.', '#yy#..#yy#', '#yY#..#yY#', '#r##..##r#', '#r#....#R#', '#r#....#R#', '#rr#..#rR#', '.#rrwwrR#.', '..#wrrw#..', '...####...'],
    'au-hat': ['.......##.', '...####ww#', '..#aaa#wl#', '.#aa##aw#.', '#aa#..#an#', '#a#....#n#', '#ss#..#ss#', '#sbB##sbB#', '#sbB##sbB#', '.##....##.'],
    'au-bare': ['..######..', '.#mddddd#.', '#md####dd#', '#d#....#d#', '##......##', '#md#..#md#', '#mdd##mdd#', '#mdd##mdd#', '#ddd##ddd#', '.###..###.'],
    'au-kids': ['.##....##.', '#yy####yY#', '#ypyyyypY#', '.#yyyyyY#.', '.#y#yy#Y#.', '.#yywwyY#.', '.#yw##wY#.', '..#ywwY#..', '...####...', '..........'],
    'au-case': ['..........', '...####...', '..#llmm#..', '.#lwlmmd#.', '#llmmdmmd#', '#mlm##mdd#', '#mmmmmddd#', '#dmmdmmdd#', '.########.', '..........'],
    'au-kit': ['...####...', '..#wwww###', '..#wbbw#r#', '..#wwww#r#', '##########', '#nnnnnnnt#', '#nnrnrnnT#', '#nnrrrntT#', '#nnnrnttT#', '##########'],
    'gm-home': ['..........', '..........', '...####...', '.##ssss##.', '#sswwwwsb#', '#swwwwwbb#', '#rsywgvbB#', '#bbbbbbBB#', '.########.', '..........'],
    'gm-hand': ['..........', '.########.', '#dddddddd#', '#mdBssBdm#', '#ddsbbsdr#', '#mdsbbsdy#', '#ddBssBdg#', '#dd####dd#', '.##....##.', '..........'],
    'gm-view': ['##########', '#NNNNNNNN#', '#NbbbvvvN#', '#NbbvvppN#', '#NbvvppyN#', '#NNNNNNNN#', '##########', '....dd....', '...#mm#...', '..######..'],
    'gm-key': ['..........', '..........', '##########', '#ryyeessv#', '#dddddddd#', '#pryyessb#', '#dddddddd#', '#vpwwwwbs#', '##########', '..........'],
    'gm-mouse': ['....#.....', '....#.....', '..######..', '.#ww#wll#.', '.#ww#wll#.', '.#wwewwl#.', '.#wwwwll#.', '.#wwwwll#.', '..#wlll#..', '...####...'],
    'gm-first': ['..........', '..........', '##########', '#aTaTaTrR#', '#TTTTTTTT#', '#TaTaTaTa#', '#TTTTTTTT#', '#aTaaaaTa#', '#tttttttt#', '##########'],
    'gm-set': ['..........', '#######...', '#wwwwwl#..', '#llllll#..', '#wwwwwl###', '#lllll#ww#', '#wwwww#wl#', '#######wl#', '......#ll#', '.......##.'],
    'gm-hush': ['..........', '..........', '..........', '##########', '#lllllllm#', '#mmmmmmmm#', '#llWWWWlm#', '#dddddddd#', '##########', '..........'],
    'gm-wrist': ['..........', '....###...', '...#mmm#..', '..#mdmmd#.', '..#dbmmd#.', '.#mdmmmd#.', '.#mmmmdd#.', '#mmmmmddd#', '##########', '..........'],
    'gm-head': ['..######..', '.#mddddm#.', '#d######d#', '#d#....#d#', '#dd#..#dd#', '#DT#..#TD#', '#DT#..#TD#', '#dd#..#dd#', '.##..##...', '..###w....'],
    'gm-rest': ['..........', '..........', '..........', '..######..', '##nnnnnn##', '#nntnnnnt#', '#ntnnntnT#', '#tTTTTTTT#', '##########', '..........'],
    'gm-oil': ['..#.......', '.#c#......', '.#c#...##.', '.#T#..#yy#', '.#T#...##.', '.#T#..#aa#', '.#T#.#yyyY', '.#T#.#ywwY', '.#D#.#yyYY', '..#...####'],
    'st-pro': ['..........', '...####...', '.##dmmd##.', '#rd####dm#', '#dd#ss#dd#', '#d#sBBs#d#', '#d#sBbs#d#', '#dd#ss#dd#', '##########', '..........'],
    'st-drone': ['###....###', '#ll#..#ll#', '.##d##d##.', '...#mm#...', '..#mllm#..', '..#mllm#..', '...#rb#...', '.##d##d##.', '#ll#..#ll#', '###....###'],
    'st-hobby': ['..........', '..###.....', '.#lll####.', '#llllllyl#', '#dd####dd#', '#d#sbb#dd#', '#d#bBB#dd#', '#dd####dd#', '#llllllll#', '##########'],
    'st-first': ['..........', '.##.####..', '#gg#dddd#.', '#dddddddd#', '#dm####dd#', '#dm#sb#dd#', '#dm#bB#dd#', '#dm####dd#', '##########', '..........'],
    'st-pocket': ['..........', '..........', '.####.##..', '#nnnn#yn#.', '#wwwwwwwl#', '#ww###wwl#', '#ww#s#wwl#', '#TT###TTD#', '##########', '..........'],
    'st-action': ['..........', '.########.', '.#ddddrd#.', '.#d###dd#.', '.#d#s#dm#.', '.#d###dm#.', '.#ddddbb#.', '.########.', '...#yy#...', '...####...'],
    'st-mini': ['..........', '.##....##.', '#oo#..#oo#', '#oo####oo#', '.##yyyY##.', '..#y##Y#..', '.##yyyY##.', '#oo####oo#', '#oo#..#oo#', '.##....##.'],
    'st-mic': ['..####....', '.#mdmd#...', '.#dmdm#...', '.#mdmd#...', '.#rrrr#...', '.#dddd#...', '..#dd#.#..', '...##..#..', '....###...', '..#####...'],
    'st-cam': ['..........', '..........', '##########', '#dd#ss#dg#', '#dd#bB#dd#', '##########', '...#mm#...', '..#mmmm#..', '..######..', '..........'],
    'st-light': ['..######..', '.#wwcccw#.', '#wc####cw#', '#w#....#w#', '#w#....#w#', '#wc####cw#', '.#wwccww#.', '..######..', '....##....', '..######..'],
    'st-stand': ['...####...', '...#dm#...', '...####...', '...#nt#...', '..#ntnt#..', '..#n##t#..', '.#n#nt#t#.', '.#n#nt#t#.', '#n#.nt.#t#', '##..##..##'],
    'st-clean': ['...##.....', '...#r#....', '..#rrr#...', '.#rorrR#..', '.#rrrrR#..', '.#rrrRR#..', '..#RRR####', '...###ssb#', '...#ssssb#', '...#######'],
    'dy-tab': ['.########.', '.#wwwwww#.', '.#wBBBww#.', '.#wwwwww#y', '.#wBBww#yY', '.#wwww#yY.', '.#wBw#yY..', '.#www#Y...', '.########.', '..........'],
    'dy-phone': ['..######..', '..#NNNN#..', '..#N##N#..', '..#N##N#..', '..#NNNB#..', '..#NNBB#..', '..#NBBB#..', '..#BBBB#..', '..######..', '..........'],
    'dy-watch': ['...####...', '...#dd#...', '..######..', '.#NNNNNN#.', '.#NwNooN#o', '.#NNwwoN#o', '.#NNNNNN#.', '..######..', '...#dd#...', '...####...'],
    'dy-senior': ['..######..', '..#llll#..', '..#l##l#..', '..#ssss#..', '..#s##s#..', '..#llll#..', '..#wrwr#..', '..#wwww#..', '..#wwww#..', '..######..'],
    'dy-speaker': ['..........', '....##....', '..##..##..', '.########.', '#vVvVvVvV#', '#VvVvVvVv#', '#vVvVwVvV#', '#VvVvVvVv#', '.########.', '..........'],
    'dy-charge': ['..........', '.########.', '#wwwwwwwl#', '#w##w##wl#', '#wwwwwwwl#', '#w##w##wl#', '#wwwwwwll#', '.########.', '..#d..#d..', '..........'],
    'dy-band': ['...####...', '...#dd#...', '...#dd#...', '..######..', '..#Ngww#..', '..#NggN#..', '..######..', '...#dd#...', '...#dd#...', '...####...'],
    'dy-bank': ['..........', '..######..', '.#mmmmmd#.', '.#mlllmd#.', '.#mmmmmd#.', '.#mmmmmd#.', '.#mmmmmd#.', '.#ggggdd#.', '.########.', '..........'],
    'dy-case': ['.##....##.', '#YY####YY#', '#Yyyyyy#Y#', '.#y##yyy#.', '.#y##yyy#.', '.#yyyyyy#.', '.#yyyyyY#.', '#YyyyyyYY#', '#YY####YY#', '.##....##.'],
    'dy-radio': ['.......#..', '......#...', '##########', '#nTTTnnnt#', '#TDTDTcct#', '#nTTTn##t#', '#TDTDT##t#', '#nTTTnnnt#', '##########', '.##....##.'],
    'dy-clock': ['.##....##.', '#mm####mm#', '.#lwwwwl#.', '#lww#wwwl#', '#lww#wwwl#', '#lww###wl#', '#lwwwwwwl#', '.#lwwwwl#.', '.########.', '.##....##.'],
    'dy-kit': ['.##...###.', '#rR#..#g#.', '#rR#..###.', '#rR#.#ggG#', '.##..#gwG#', '.#l#.#www#', '.#l#.#gwG#', '.#l#.#ggG#', '.#l#.#GGG#', '..#..#####'],
    'ck-1': ['..........', '......##..', '....##tt#.', '...#ntttT#', '..#nntttT#', '..#ntttT#.', '..#tttT#..', '.##TT##...', '#ww##.....', '.##.......'],
    'ck-2': ['..........', '......##..', '....##rr#.', '...#orrrR#', '..#oorgrR#', '..#orrrR#.', '..#rgrR#..', '.##RR##...', '#ww##.....', '.##.......'],
    'ck-3': ['..........', '..##......', '.#yy##....', '#cyyyy##..', '#yyyyyyY#.', '.#YyyyYYY#', '..##YYYY#.', '....####..', '..........', '..........'],
    'ck-4': ['..........', '......##..', '....##TT#.', '...#tTTTD#', '..#ttTaTD#', '..#tTTTD#.', '..#TaTD#..', '.##DD##...', '#ww##.....', '.##.......'],
    'cf-1': ['.....##...', '....#r#...', '.#######..', '#wwwwwll#.', '.#TTTTD#..', '.#yyyyY#..', '.#yyyyY#..', '.#TTTTD#..', '.#TTTD#...', '..####....'],
    'cf-2': ['..........', '..####....', '.#wwww#...', '#wwwwwl#..', '#######...', '#naant###.', '#naant#.#.', '#nnntt###.', '.#ttt#....', '..###.....'],
    'cf-3': ['...##.....', '..#DD#....', '..#ll#....', '..#TT#....', '.#TTTD#...', '.#aaan#...', '.#aaan#...', '.#TTTD#...', '.#TTDD#...', '..####....'],
    'cf-4': ['..........', '.#######..', '.#aaaan#..', '..#nnt#...', '...#t#....', '..#sss#...', '.#sTTTs##.', '.#TTTTD#.#', '.#TTTDD##.', '..#####...'],
    'sm-1': ['..........', '..........', '.########.', '#eeeeeegg#', '#G#G#G#Gg#', '#eggggggG#', '#eggggggG#', '#ggggggGG#', '.########.', '..........'],
    'sm-2': ['..........', '..#####...', '.#ssbbB#..', '#sb###bB#.', '#s#...#B#.', '#b#...#B#.', '#bb###BB##', '.#bbBBBww#', '..#######.', '..........'],
    'sm-3': ['...####...', '..#dddd#..', '.########.', '.#ppppPP#.', '.#ppppPP#.', '..#wwwl#..', '..#pppP#..', '..#pppP#..', '..#pPPP#..', '...####...'],
    'sm-4': ['..#...#...', '.#w#.#w#..', '.#w#.#w#..', '.#e#.#o#..', '.#n#.#n#..', '.#n#.#n#..', '##########', '#rrrrrrRR#', '#ryyrrrRR#', '.########.'],
}

ICONS = {
    'coin': ['...####...', '..#yyyy#..', '.#ycyyyY#.', '#ycy##yyY#', '#yyy#yyyY#', '#yyyy#yyY#', '#yyy##yYY#', '.#yyyyYY#.', '..#YYYY#..', '...####...'],
    'sun': ['....#.....', '.#..#..#..', '..####....', '..#yyy#...', '###ycyy###', '..#yyyy#..', '..#yyy#...', '..####.#..', '.#..#.....', '....#.....'],
    'rain': ['..........', '...###....', '..#www##..', '.#wwwwll#.', '#wwwwwlll#', '.########.', '..b..b..b.', '.b..b..b..', '..b..b..b.', '..........'],
    'star': ['....##....', '....##....', '...#yy#...', '####yy####', '#cyyyyyyY#', '.#yyyyyY#.', '..#yyyY#..', '..#yyyY#..', '.#yY##YY#.', '.###..###.'],
    'heart': ['..........', '.###..###.', '#ppr##rrR#', '#prrrrrrR#', '#rrrrrrRR#', '.#rrrrRR#.', '..#rrRR#..', '...#RR#...', '....##....', '..........'],
    'antenna': ['#..#..#..#', '#.#.##.#.#', '#.#.##.#.#', '#..#bb#..#', '....##....', '...#ss#...', '...#bb#...', '..#sbbB#..', '..#bbBB#..', '.########.'],
    'hammer': ['..........', '..######..', '.#llllmm#.', '#wlllmmmd#', '.###tt###.', '...#nt#...', '...#nt#...', '...#nT#...', '...#tT#...', '...####...'],
    'pc': ['.########.', '#wwwwwwll#', '#wsbbbbBl#', '#wbsbbbBl#', '#wbbsbbBl#', '#wBBBBBBl#', '#llllllmm#', '.########.', '..#mmdd#..', '.########.'],
    'door': ['.#######..', '.#nnnnT#..', '.#nssnT#..', '.#nssnT#..', '.#nnnnT#..', '.#nnyyT#..', '.#nnyyT#..', '.#nnnnT#..', '.#nnnnT#..', '##########'],
    'home': ['....##....', '...#rr#...', '..#rrrr#..', '.#orrrrR#.', '#########.', '.#aaaaan#.', '.#aa##bn#.', '.#aaTTbn#.', '.#aaTTan#.', '.########.'],
    'sound': ['....#.....', '...##..#..', '####w#..#.', '#lww#.#.#.', '#lwww#.#.#', '#lwww#.#.#', '#lww#.#.#.', '####w#..#.', '...##..#..', '....#.....'],
    'mute': ['....#.....', '...##.....', '####w#r..r', '#lwww#rr.r', '#lwww#.rr.', '#lwww#.rr.', '#lwww#rr.r', '####w#r..r', '...##.....', '....#.....'],
    'speed': ['..........', '#....#....', '##...##...', '#y#..#y#..', '#yy#.#yy#.', '#yY#.#yY#.', '#Y#..#Y#..', '##...##...', '#....#....', '..........'],
    'broom': ['.......##.', '......#n#.', '.....#n#..', '....#n#...', '..##r#....', '.#yyr#....', '#yyyy#....', '#yYyY#....', '#Y#Y#.....', '.#.#......'],
}

EMOTES = {  # drawn inside a speech bubble
    'ready': ['...##...', '..#yy#..', '..#yy#..', '..#yy#..', '..#yy#..', '...##...', '..#yy#..', '...##...'],
    'cup': ['..........', '#######...', '#wwwww###.', '#wwwww#.#.', '#wllww#.#.', '#wwwww###.', '.#wwl#....', '..###.....'],
    'ear': ['...####...', '..#....#..', '.#......#.', '.#......#.', '##......##', '#v#....#v#', '#v#....#v#', '##......##'],
    'watch': ['..####..', '.#wwww#.', '#ww#www#', '#ww#www#', '#ww###w#', '#wwwwww#', '.#wwww#.', '..####..'],
    'bean': ['...####..', '.##ttD##.', '.#ttDtT#.', '#ttDttT#.', '#tDttTT#.', '#tDtTT#..', '.#TTT##..', '..###....'],
    'cake': ['....rr....', '....##....', '..##cc##..', '##cccccc##', '#wwwwwwww#', '#pppppppp#', '#cccccccc#', '##########'],
    'raise': ['...##.....', '..#kk#....', '..#kk#....', '..#kk###..', '.##kkkkk#.', '#k#kkkkk#.', '#kkkkkkk#.', '.#kkkkk#..', '..#####...'],
    'heart': ['.rr.rr.', 'rrrrrrr', 'rrrrrrr', '.rrrrr.', '..rrr..', '...r...'],
    'dots': ['.......', '.......', '#.#.#..', '#.#.#..', '.......', '.......'],
    'sad': ['.#...#.', '.#...#.', '.b.....', '.b###..', '.#...#.', '.......'],
    'ask': ['..BBB..', '.B...B.', '....BB.', '...B...', '.......', '...B...'],
    'turn': ['..BBB..', '.B...B.', '.B...BB', 'BB...B.', '.B...B.', '..BBB..'],
    'wood': ['...r...', '..ryr..', '..ryr..', '.TTTTT.', 'TnTTTnT', '.TTTTT.'],
    'hot': ['...r...', '..rr...', '..ror..', '.rroor.', 'rroyorr', 'royyyor', '.royor.', '..rrr..'],
    'stir': ['.....##', '....#n#', '...#n#.', '..#n#..', '.#w#...', '#wwl#..', '#wll#..', '.###...'],
    'snack': ['.#...#.', '.r#r#..', '#######', '#wwwww#', '#wrrrw#', '.#www#.', '.#www#.', '..###..'],
    'note': ['...###.', '...#.#.', '...#.#.', '.###.##', '.##.###', '.......'],
}

# --- characters --------------------------------------------------------------
# What the chicken shop cooks with (10x10) and serves (14x10): one drawing, coloured by batter and sauce
INGREDIENTS = {
    'chicken': ['..........', '....##....', '...#kk##..', '..#kkkkk#.', '.#kkKkkKk#', '.#kkkKKkk#', '##kkkkkkK#', '#w#kkkKK#.', '##.#####..', '..........'],
    'kit': ['..........', '.######...', '#llllll###', '.#wwww#yy#', '.#wlww##y#', '.#wwlw#yY#', '.#wwww#yY#', '..####.#Y#', '........#.', '..........'],
    'coat_thin': ['..........', '..######..', '..#rrrr#..', '.#aaaaaa#.', '.#aDDDDa#.', '.#aaaaaa#.', '.#aannaa#.', '.#aaaaan#.', '.########.', '..........'],
    'coat_crispy': ['..........', '..######..', '..#yyyy#..', '.#nnnnnn#.', '.#nDDDDn#.', '.#nnnnnn#.', '.#nTnTnT#.', '.#nnTnTn#.', '.########.', '..........'],
    'sauce_spicy': ['...###....', '...#g#....', '..#####...', '.#rrrrR#..', '.#rwwrR#..', '.#rwrrR#..', '.#rwwrR#..', '.#rrrRR#..', '..#####...', '..........'],
    'sauce_soy_garlic': ['...###....', '...#r#....', '..#####...', '.#TTTTD#..', '.#TwwTD#..', '.#TwTTD#..', '.#TwwTD#..', '.#TTTDD#..', '..#####...', '..........'],
    'sauce_honey_butter': ['...###....', '...#y#....', '..#####...', '.#yyyyY#..', '.#ywwyY#..', '.#ywyyY#..', '.#ywwyY#..', '.#yyyYY#..', '..#####...', '..........'],
    'sauce_cheongyang_mayo': ['...###....', '...#g#....', '..#####...', '.#aaaan#..', '.#aggan#..', '.#agaan#..', '.#aggan#..', '.#aaann#..', '..#####...', '..........'],
    'cola': ['...###....', '...#r#....', '...#D#....', '..#DDT#...', '..#rrr#...', '..#wrw#...', '..#rrr#...', '..#DDT#...', '..####....', '..........'],
    'sikhye': ['..........', '..#####...', '.#lllll#..', '.#aaaan#..', '.#awaan#..', '.#aaawn#..', '.#awaan#..', '.#aaann#..', '..#####...', '..........'],
}
INGREDIENTS.update({  # new batters, sauces and toppings, and what is ordered with the chicken
    'coat_rice': ['..........', '..######..', '..#wwww#..', '.#WWWWWW#.', '.#WDDDDW#.', '.#WWWWWW#.', '.#WWaaWW#.', '.#WWWWWl#.', '.########.', '..........'],
    'coat_hot': ['..........', '..######..', '..#RRRR#..', '.#oooooo#.', '.#oDDDDo#.', '.#oooooo#.', '.#ooRRoo#.', '.#oooooR#.', '.########.', '..........'],
    'sauce_curry': ['...###....', '...#w#....', '..#####...', '.#YYYYT#..', '.#YwwYT#..', '.#YwYYT#..', '.#YwwYT#..', '.#YYYTT#..', '..#####...', '..........'],
    'sauce_yuja': ['...###....', '...#w#....', '..#####...', '.#ccccy#..', '.#cwwcy#..', '.#cwccy#..', '.#cwwcy#..', '.#cccyy#..', '..#####...', '..........'],
    'top_scallion': ['..........', '.g..e..g..', '.#g.e.g#..', '..#geg#...', '..#gGg#...', '..#rrr#...', '..#wWw#...', '..#wWw#...', '...###....', '..........'],
    'top_ricecake': ['..........', '...####...', '..#wwwl#..', '.######l#.', '#wwwwl###.', '.#######..', '..#wwwwl#.', '..######..', '..........', '..........'],
    'top_garlic_chip': ['..........', '..##......', '.#ay#.##..', '.#yn##ay#.', '..##.#yn#.', '.##...##..', '#ay#.##...', '#yn##ay#..', '.##.#yn#..', '.....##...'],
    'top_cheese': ['..........', '...####...', '..#dddd#..', '..######..', '..#yccy#..', '..#cyyy#..', '..#yycy#..', '..#yyyY#..', '..######..', '..........'],
    'top_peanut': ['..........', '...##.....', '..#nt#....', '..#tn#....', '..#nt###..', '...#n#nt#.', '....##tn#.', '....#tnt#.', '.....###..', '..........'],
    'top_pepper': ['..........', '......#G#.', '.....#gG#.', '....#gg#..', '...#eg#...', '..#eg#....', '.#eg#.....', '.#g#......', '..#.......', '..........'],
    'cider': ['...###....', '...#g#....', '...#s#....', '..#ggG#...', '..#www#...', '..#wgw#...', '..#www#...', '..#ggG#...', '..####....', '..........'],
    'lemonade': ['......#...', '.....#r#..', '.######r..', '.#wycyr#..', '.#yyyyY#..', '.#ycwyY#..', '.#yyyyY#..', '..#yyY#...', '..#####...', '..........'],
    'fries': ['..#.#.#...', '.#y#y#y#..', '.#y#y#y#..', '.#yyyyY#..', '.#rrrrR#..', '.#rwwrR#..', '.#rwwrR#..', '..#rrR#...', '..####....', '..........'],
    'cheese_ball': ['..........', '...####...', '..#ycyY#..', '.###yyY##.', '#ycy##ycY#', '#yyyY#yyY#', '.#YY##YY#.', '##########', '.#wwwwll#.', '..######..'],
    'salad': ['..........', '..........', '..#yy#g#..', '.#ygyeyg#.', '.#cyrycy#.', '##########', '#wwwwwwll#', '.#wwwwll#.', '..######..', '..........'],
    'egg': ['..........', '...####...', '..#cyyc#..', '.#cygycy#.', '.#yycyyY#.', '##########', '#TTTTTTDD#', '.#TTTTDD#.', '..######..', '..........'],
    'draft_beer': ['..........', '..#####...', '.#wwwww#..', '.#wwwww##.', '.#yywyY#y#', '.#ycyyY#.#', '.#ycyyY##.', '.#yyyyY#..', '..#####...', '..........'],
    'highball': ['.....#....', '.#####Y#..', '.#wswsY#..', '.#cwcsw#..', '.#ccwcy#..', '.#cwccy#..', '.#cccyy#..', '.#ccyyy#..', '..#####...', '..........'],
})
# What the café works with. Cups are coloured by what is in them, see PixelArt.get_cup_texture
INGREDIENTS.update({
    'beans': ['..........', '..######..', '.#tttttT#.', '.#tnnnnT#.', '.#tnDDnT#.', '.#tnDDnT#.', '.#tnnnnT#.', '.#tttttT#.', '.########.', '..........'],
    'beans_dark': ['..........', '..######..', '.#dddddN#.', '.#dwwwwN#.', '.#dwDDwN#.', '.#dwDDwN#.', '.#dwwwwN#.', '.#dddddN#.', '.########.', '..........'],
    'beans_cold': ['...####...', '...#mm#...', '..######..', '..#TDDD#..', '..#TDDD#..', '..#sssb#..', '..#sssb#..', '..#TDDD#..', '..#DDDD#..', '..######..'],
    'tea_black': ['..........', '..######..', '.#rrrrrR#.', '.#######..', '.#aaaaan#.', '.#aggaan#.', '.#aagGan#.', '.#aaaaan#.', '.########.', '..........'],
    'milk': ['...####...', '..#wwll#..', '.#wwwlll#.', '.#bbbbBB#.', '.#wwwwll#.', '.#wbbwll#.', '.#wbbwll#.', '.#wwwwll#.', '.########.', '..........'],
    'oat': ['...####...', '..#aann#..', '.#aaannn#.', '.#yyyyYY#.', '.#aaaann#.', '.#aeeann#.', '.#aeeann#.', '.#aaaann#.', '.########.', '..........'],
    'syrup_vanilla': ['....##....', '....#w##..', '...####...', '..#ccyy#..', '..#cwwy#..', '..#cwwy#..', '..#ccyy#..', '..#ccyy#..', '..######..', '..........'],
    'syrup_caramel': ['....##....', '....#w##..', '...####...', '..#YYTT#..', '..#YwwT#..', '..#YwwT#..', '..#YYTT#..', '..#YYTT#..', '..######..', '..........'],
    'regular_secret': ['....##....', '....#w##..', '...####...', '..#vvVV#..', '..#vppV#..', '..#vppV#..', '..#vvVV#..', '..#vvVV#..', '..######..', '..........'],
    'citrus': ['..........', '..######..', '..#gggG#..', '.########.', '.#yyyyYY#.', '.#ycyyyY#.', '.#yyycyY#.', '.#yyyyYY#.', '..######..', '..........'],
    'berry': ['..........', '..######..', '..#wwwl#..', '.########.', '.#rrrrRR#.', '.#rprrrR#.', '.#rrrprR#.', '.#rrrrRR#.', '..######..', '..........'],
    'cup': ['..........', '.########.', '.#wwwwwl#.', '..#wwwl#..', '..#rrrR#..', '..#rrrR#..', '..#wwwl#..', '..#wwwl#..', '..######..', '..........'],
    'croissant': ['..........', '..........', '...####...', '.##nYnY##.', '#nYnYnYnT#', '#YnYTTYnT#', '#YT####TT#', '.##....##.', '..........', '..........'],
    'cheesecake': ['..........', '......###.', '....##cc#.', '..##cccc#.', '##cccccy#.', '#########.', '#cccccyy#.', '#YYYYYYT#.', '#########.', '..........'],
    'cookie': ['..........', '...####...', '..#nnnn#..', '.#nDnntD#.', '.#nnnDnt#.', '.#nDnnnt#.', '.#nnnDtt#.', '..#tttt#..', '...####...', '..........'],
    'scone': ['..........', '....##....', '...#aa#...', '..#annn#..', '.#annYnn#.', '.#nYnnnY#.', '#nnnnYnnt#', '#tttttttt#', '.########.', '..........'],
})
# What the pizza shop works with
INGREDIENTS.update({
    'dough_thin': ['..........', '..........', '...####...', '.##aaaa##.', '#aaaaaaaa#', '#aWaaaaan#', '.##nnnn##.', '...####...', '..........', '..........'],
    'dough_thick': ['..........', '...####...', '.##aaaa##.', '#aaWaaaaa#', '#aaaaaaan#', '#naaaaann#', '#nnnnnnnn#', '.##tttt##.', '...####...', '..........'],
    'dough_rice': ['..........', '..........', '...####...', '.##VVVV##.', '#VvVVVVVN#', '#VVVvVVNN#', '.##NNNN##.', '...####...', '..........', '..........'],
    'dough_sweetedge': ['..........', '...####...', '.##YyyY##.', '#YyaaaayY#', '#yaaaaaay#', '#YyaaaayY#', '#YYYYYYYY#', '.##TTTT##.', '...####...', '..........'],
    'sauce_tomato': ['..........', '.########.', '.#llllll#.', '.#rrrrrR#.', '.#rwwwrR#.', '.#rwRwrR#.', '.#rwwwrR#.', '.#rrrrRR#.', '.########.', '..........'],
    'sauce_cream': ['..........', '.########.', '.#llllll#.', '.#ccccca#.', '.#cwwwca#.', '.#cwbwca#.', '.#cwwwca#.', '.#cccaaa#.', '.########.', '..........'],
    'sauce_fire': ['..........', '.########.', '.#llllll#.', '.#RRRRRD#.', '.#RyyyRD#.', '.#RyoyRD#.', '.#RyyyRD#.', '.#RRRDDD#.', '.########.', '..........'],
    'sauce_garlicoil': ['...###....', '...#T#....', '..#####...', '.#yyyyY#..', '.#yaayY#..', '.#yawyY#..', '.#yaayY#..', '.#yyyYY#..', '..#####...', '..........'],
    'sauce_soy': ['...###....', '...#n#....', '..#####...', '.#DTTTD#..', '.#TaaTD#..', '.#TanTD#..', '.#TaaTD#..', '.#TTDDD#..', '..#####...', '..........'],
    'top_salami': ['..........', '...####...', '..#rrrr#..', '.#rowrrR#.', '.#rrrorR#.', '.#rorrwR#.', '.#rrwrrR#.', '..#RRRR#..', '...####...', '..........'],
    'top_corn': ['..........', '....###...', '...#yyy#..', '..#ycyyY#.', '..#yyycY#.', '.##ycyyY#.', '#g#yyyY##.', '#gg#YY#G#.', '.#ggggG#..', '..#####...'],
    'top_mushroom': ['..........', '...####...', '.##nnnn##.', '#nnannnnt#', '#nnnnnntt#', '.##aaaa##.', '...#aa#...', '...#an#...', '....##....', '..........'],
    'top_potato': ['..........', '...####...', '.##nnnn##.', '#naannnnt#', '#nannnntt#', '.#nnnttt#.', '#rwrwrwrw#', '#wrwrwrwr#', '.########.', '..........'],
    'top_pine': ['...g.g....', '..eggge...', '...ggg....', '..#YyY#...', '.#yYyYy#..', '.#YyYyY#..', '.#yYyYy#..', '.#YyYyY#..', '..#YyY#...', '...###....'],
    'top_shrimp': ['..........', '..######..', '.#oookok#.', '#ok####oo#', '#oo#..#ko#', '.##...#oo#', '...###ok#.', '..#rrrr#..', '..#####...', '..........'],
    'top_rocket': ['..........', '....##....', '...#ge#...', '.##ggg##..', '#geggegg#.', '.##ggg##..', '..#gegg#..', '...#gG#...', '....#G#...', '.....#....'],
    'garlic_bread': ['..........', '......###.', '....##yyn#', '..##ygynt#', '##yygynt#.', '#ygynntt#.', '#nyntt##..', '#tttt#....', '.####.....', '..........'],
    'corn_salad': ['..........', '..........', '...ycyc...', '..yygyyr..', '.ycyycyyc.', '##########', '#ssssssbb#', '.#ssssbb#.', '..######..', '..........'],
    'cheese_stick': ['..........', '..##.##...', '.#nt#nt##.', '.#nt#nt#n#', '.#nt#nt#t#', '.#ntcnt#t#', '.########.', '#wwwwwwll#', '.########.', '..........'],
    'pickle': ['..........', '..######..', '..#llll#..', '.########.', '.#sgesgs#.', '.#gegsge#.', '.#sgesgs#.', '.#gesgeg#.', '.########.', '..........'],
})
CUP = ['.....##...', '.....#r...', '.########.', '.#wwwwwl#.', '.#111111#.', '.#1w1111#.', '.#222222#.', '.#2w2222#.', '..#2222#..', '..#3333#..', '..#3333#..', '..######..']
EMPTY = ['..............', '.......####...', '.####.#llll#..', '#llll##wTTw##.', '#wTTw##wwww#w#', '#wwww#.#ww###.', '.####...##....']
FOOD = ['....####......', '..##1112####..', '.#1112#112233#', '.#1122#122233#', '#1#12##12233##', '#ww#########w#', '#wwwwwwwwwwwl#', '.#lllllllllm#.', '..##########..']
COAT_LIGHT = {'thin': 'a', 'crispy': 'c', 'rice': 'w', 'hot': 'o'}
SAUCE_LOOK = {'none': None, 'spicy': 'rR', 'soy_garlic': 'tT', 'honey_butter': 'yY', 'cheongyang_mayo': 'gn', 'curry': 'YT', 'yuja': 'cy'}
PLAIN_LOOK = {'thin': 'ayt', 'crispy': 'cyY', 'rice': 'wan', 'hot': 'orR'}
FOOD_LOOK = {'%s_%s' % (c, s): PLAIN_LOOK[c] if v is None else COAT_LIGHT[c] + v for c in COAT_LIGHT for s, v in SAUCE_LOOK.items()}  # light, middle, dark
FOOD_TOP = {  # laid over the plate
    'scallion': ['....g.e.......', '...e.g.e.g....', '..g.e..g.e.g..', '...g..e.g..e..'],
    'ricecake': ['..............', '......ww......', '..ww..wl..ww..', '..wl......wl..'],
    'garlic_chip': ['..............', '.....a...a....', '...a...a...a..', '..a..a...a....'],
    'cheese': ['.....ww.......', '...w.w.w.w....', '..w.ww.w.ww...', '...w..w.w..w..'],
    'peanut': ['..............', '....n..T.n....', '...T.n..n..T..', '..n..T.n..n...'],
    'pepper': ['..............', '.....G..G.....', '...G..eG..G...', '..eG....eG....'],
}
BIRD = ['..####....', '.#1112##..', '#111222##.', '#1122223##', '.#22233#w#', '..####..#.']
BIRD_LOOK = {'raw': 'WaK', 'good': 'cyY', 'brown': 'ytT', 'burnt': 'TDN'}


# bread: one shape per dough, coloured by how long it was in the oven, with what is in it on top
BREAD = {
    'plain': ['..###..###..###', '.#111##111##11#', '#11112#1112#112#', '#1112211122112#'.ljust(16, '.'), '#2222222222222#', '#2222222222222#', '#2232222322232#', '#3333333333333#', '.#############.'],
    'butter': ['.....#####.....', '...##11311##...', '..#1131131122#.', '.#113113112231#', '#1131131122322#', '#3113112232233#', '.#33223223333#.', '..###########..'],
    'chewy': ['....#######....', '..##1111122##..', '.#111111122223#', '#11111111222233', '#11111112222233', '#21111222222333', '.#3322222333#..'.replace('#..', '3#.'), '..###########..'],
    'rye': ['...#########...', '.##113113113##.', '#11311311311223', '#13113113112233', '#22222222222333', '#33222222233333', '.#33333333333#.', '..###########..'],
}
BREAD_LOOK = {'raw': 'waW', 'good': 'ynt', 'brown': 'tTT', 'burnt': 'DDN'}
BREAD_TOP = {
    'redbean': ['', '', '......RR', '.....RDDR', '......RR'],
    'salt': ['', '.....w...w', '...w...w', '......w...w', '....w...w'],
    'cream': ['', '....wwwww', '...wwwwwww', '....wWWWw'],
    'choco': ['', '...DD.DD.DD', '..DDDDDDDDDD', '...D.DDD.D', '......D'],
    'cheese': ['', '....ccccc', '...cyyyyyc', '....cy.yc', '.....c.c'],
    'chestnut': ['', '....TT..TT', '...TnnTTnnT', '....TT..TT'],
    'regular_secret': ['', '....g..e', '...e.g..g.e', '....g.e.g'],
}
INGREDIENTS.update({
    'dough_plain': ['..........', '..######..', '..#wwww#..', '.#wwwwww#.', '.#wbbbbw#.', '.#wwwwww#.', '.#wwaaww#.', '.#wwwwwl#.', '.########.', '..........'],
    'dough_butter': ['..........', '..........', '..######..', '.#cccccy#.', '#cccccyy#.', '#yyyyyyY#.', '#yyyyyyY#.', '#yyyyyY#..', '.######...', '..........'],
    'dough_chewy': ['..........', '..######..', '..#pppp#..', '.#wwwwww#.', '.#wppppw#.', '.#wwwwww#.', '.#wwkkww#.', '.#wwwwwl#.', '.########.', '..........'],
    'dough_rye': ['..........', '..######..', '..#TTTT#..', '.#nnnnnn#.', '.#nDDDDn#.', '.#nnnnnn#.', '.#nTnnTn#.', '.#nnTnnt#.', '.########.', '..........'],
    'redbean': ['..........', '..........', '...####...', '..#RDRR#..', '.#DRRDRR#.', '.########.', '.#wwwwwl#.', '..#wwwl#..', '...####...', '..........'],
    'salt': ['...####...', '..#llll#..', '..#mlml#..', '..#llll#..', '.#wwwwww#.', '.#wbbbbw#.', '.#wwwwww#.', '.#wwwwwl#.', '.########.', '..........'],
    'cream': ['...####...', '..#pppp#..', '.#wwwwww#.', '.#wppppw#.', '.#wwwwww#.', '.#wpwwpw#.', '.#wwwwwl#.', '.#wwwwll#.', '.########.', '..........'],
    'choco': ['..........', '.########.', '.#TT#TTT#.', '.#TD#TDD#.', '.########.', '.#TT#TTT#.', '.#TD#TDD#.', '.########.', '..........', '..........'],
    'cheese': ['..........', '......##..', '....##yy#.', '..##yyyy#.', '.#ccccccc#', '.#yYyyyyy#', '.#yyyyYyy#', '.#yyyyyyY#', '..#######.', '..........'],
    'chestnut': ['..........', '....##....', '...#TT#...', '..#TnTT#..', '.#TnTTTT#.', '.#TTTTTD#.', '.#aaaaaa#.', '..#annn#..', '...####...', '..........'],
    'bag': ['..........', '..#.##.#..', '..##nn##..', '..#nnnt#..', '..#nnnt#..', '..#nrnt#..', '..#nnnt#..', '..#nntt#..', '..######..', '..........'],
})


def bread():
    for k, art in BREAD.items():
        for state, (a, b, c) in BREAD_LOOK.items():
            grid([r[:15].replace('1', a).replace('2', b).replace('3', c) for r in art]).save(os.path.join(OUT, 'bread_%s_%s.png' % (k, state)))
    for k, r in BREAD_TOP.items():
        grid(r + ['.' * 15]).save(os.path.join(OUT, 'bread_top_%s.png' % k))
    grid(['.################.', '#nnnnnnnnnnnnnnnn#', '#tttttttttttttttt#', '.################.']).save(os.path.join(OUT, 'tray.png'))
    grid(['...####...', '...#..#...', '.########.', '#bbBbbBbb#', '#bbBbbBbb#', '#bbBwwBbb#', '#bbBwwBbb#', '#bbBbbBbb#', '#bbBbbBbb#', '#BBBBBBBB#', '.########.', '..#....#..']).save(os.path.join(OUT, 'suitcase.png'))


# pizzas from above: a crust, a sauce and a topping laid over each other, in three sizes. The game cuts them into cells.
CRUST = {'thin': ('#c07f45', '#e3ae6b', '#f7d9a0', .10), 'thick': ('#c98a4a', '#efbf7a', '#ffe6bd', .17), 'rice': ('#4a3440', '#6e5560', '#94798a', .11), 'sweetedge': ('#c96f22', '#f0a03c', '#fbd36a', .18)}
SPREAD = {'tomato': ('#c93f2d', '#f2b84a', '#fbdc7c'), 'cream': ('#f3e2bb', '#fff3d6', '#ffffff'), 'fire': ('#9c2430', '#e2743a', '#f5ae4d'), 'garlicoil': ('#e2b452', '#f6dd8c', '#fff2bd'), 'soy': ('#7d4a2c', '#d69a4c', '#efc678')}
PIECE = {
    'cheese': ['..wwww...', '.wccccw..', 'wccwcccw.', 'wcccccca.', '.accccaa.', '..aaaa...'],
    'salami': ['..RRRR..', '.RrrrrR.', 'RrorrwrR', 'RrrrrrrR', 'RrwrrorR', 'RrrrrrrR', '.RrrorR.', '..RRRR..'],
    'corn': ['.yy..yy.', 'ycyyycyY', '.YY.yYY.', '..ycy...', '.yyyYyy.', '.YY.ycyY', '.....YY.'],
    'mushroom': ['..tttt..', '.tnaant.', 'tnaaaant', 'tntaatnt', '.t.aa.t.', '...an...', '...tt...'],
    'potato': ['.YYYY....', 'YyccyYrw.', 'YcccyYRrw', 'YyyyY.wRr', '.YYYrw.wR', '...RrwRr.', '....wRr..'],
    'pepper': ['..GGG...', '.Ge.eG..', '.G...G..', '.Ge.eGG.', '..GGGe.G', '....G..G', '....GeeG', '.....GG.'],
    'pine': ['.YYYYYYY', '.YyyycyY', '..YycyY.', '..YyyyY.', '...YyY..', '...YYY..', '....Y...'],
    'shrimp': ['..oooo..', '.okkkko.', 'okoRRoko', 'oko..oko', '.o...okR', '....okR.', '..rrRo..', '.rr.....'],
    'rocket': ['...G....', '.G.gG.G.', 'GggggggG', '.GgeggG.', 'GggeggG.', '.G.ggG..', '...gG...', '...G....'],
}
SPECK = {'cheese': 'cw', 'salami': 'Rr', 'corn': 'yY', 'mushroom': 'tn', 'potato': 'cR', 'pepper': 'Ge', 'pine': 'yY', 'shrimp': 'ok', 'rocket': 'Gg'}


def pies():
    import math
    import random
    for size, w, h in (('s', 14, 10), ('m', 22, 16), ('l', 104, 104)):
        def at(x, y):  # how far out this pixel is, 1 = the edge
            return math.hypot((x + .5 - w / 2) / (w / 2), (y + .5 - h / 2) / (h / 2))
        for k, (dark, mid, light, rim) in CRUST.items():
            im = Image.new('RGBA', (w, h)); rng = random.Random(k)
            edge = 2.2 / w if size == 'l' else 2.0 / w
            for y in range(h):
                for x in range(w):
                    f = at(x, y)
                    if f <= 1:
                        im.putpixel((x, y), rgba('ink') if f > 1 - edge * (1 if size == 'l' else 1.1) else hx(dark if (x - w / 2) + (y - h / 2) > w * .42 else (light if (x - w / 2) + (y - h / 2) < -w * .3 else mid)))
            if size == 'l':  # blisters from the oven
                for n in range(26):
                    a = rng.random() * math.tau; r = 1 - rim * (.35 + .4 * rng.random()) - .02
                    x, y = int(w / 2 + math.cos(a) * r * w / 2), int(h / 2 + math.sin(a) * r * h / 2)
                    for dx, dy in ((0, 0), (1, 0), (0, 1)):
                        im.putpixel((x + dx, y + dy), hx(dark))
            im.save(os.path.join(OUT, 'pie_%s_crust_%s.png' % (size, k)))
            if size == 'l':
                im.resize((w, h)).save(os.path.join(OUT, 'pie_l_crust_%s.png' % k))
        for k, (dark, mid, light) in SPREAD.items():
            im = Image.new('RGBA', (w, h)); rng = random.Random(k)
            blobs = [(rng.random() * math.tau, rng.random() ** .5 * .78, .07 + .11 * rng.random()) for _ in range(34)]
            for y in range(h):
                for x in range(w):
                    f = at(x, y)
                    if f > (.82 if size == 'l' else .74):
                        continue
                    u, v = (x + .5 - w / 2) / (w / 2), (y + .5 - h / 2) / (h / 2)
                    if size != 'l':
                        c = mid if f < .52 else dark
                    else:
                        near = min(math.hypot(u - math.cos(a) * r, v - math.sin(a) * r) / b for a, r, b in blobs)
                        c = light if near < .45 else (mid if near < 1 else dark)
                    im.putpixel((x, y), hx(c))
            im.save(os.path.join(OUT, 'pie_%s_sauce_%s.png' % (size, k)))
        for k, art in PIECE.items():
            im = Image.new('RGBA', (w, h)); rng = random.Random(k)
            spots = [(r, a + .39 + rng.uniform(-.1, .1)) for r, n in ((.2, 4), (.47, 8), (.71, 8)) for a in [math.tau * i / n for i in range(n)]]
            if size == 'l':
                g = grid(art)
                for i, (r, a) in enumerate(spots):
                    one = g.rotate(90 * (i % 4)) if k not in ('mushroom',) else (g if i % 2 else g.transpose(Image.FLIP_LEFT_RIGHT))
                    im.alpha_composite(one, (int(w / 2 + math.cos(a) * r * w / 2 - one.width / 2), int(h / 2 + math.sin(a) * r * h / 2 - one.height / 2)))
            else:
                for i, (r, a) in enumerate(spots if size == 'm' else spots[4:]):
                    x, y = int(w / 2 + math.cos(a) * r * w / 2), int(h / 2 + math.sin(a) * r * h / 2)
                    im.putpixel((x, y), rgba(KEY[SPECK[k][0]]))
                    if size == 'm':
                        im.putpixel((x + 1, y), rgba(KEY[SPECK[k][1]]))
            im.save(os.path.join(OUT, 'pie_%s_top_%s.png' % (size, k)))
    grid(['......####........', '..####wwwl####....', '.#lwwwwwwwwwwl##..', '#lwwn.wwtwwwwnwl#.'.replace('.', 'w', 1), '#lwwwwwwwwwtnwwl#.', '.#mlwwtwwwwwwlm#..', '..####mllllm###...', '......####........']).save(os.path.join(OUT, 'pie_plate.png'))
    for n in range(1, 7):  # stretched doughs on the table
        rows = ['..##########..', '.#aaaWWaaaan#.'] + ['#aaaaaaaaaann#', '#nnnnnnnnnnnt#'] * n + ['.############.']
        grid(rows).save(os.path.join(OUT, 'dough_pile_%d.png' % n))
    FLAMES = {1: ['....y.....', '...yYy....', '..rYcYr...', '.TrryyrrT.'], 2: ['...y...y..', '..yYy.yY..', '.rYcYryYr.', '.rYccYYcr.', 'TrrYyyYrrT'],
              3: ['..y....y..', '.yYy..yYy.', '.YcYyyYcY.', 'rYccYYccYr', 'rYccccccYr', 'TrrYyyYrrT']}
    for n, r in FLAMES.items():
        grid(r).save(os.path.join(OUT, 'fire_%d_0.png' % n)); grid([x[::-1] for x in r[:1]] + [('.' + x)[:len(x)] if i == 0 else x[::-1] for i, x in enumerate(r[1:])]).save(os.path.join(OUT, 'fire_%d_1.png' % n))


# --- the burger shop -----------------------------------------------------------
def _bun(top, light, dots):
    return ['..........', '..######..', '.#%s#.' % (light * 2 + dots[0] + top * 2 + dots[1]), '#%s#' % (light + top + dots[1] + top * 2 + dots[0] + top * 2), '#%s#' % (top * 7 + 'T'), '##########', '.#aaaaaa#.', '.#%s#.' % (top * 5 + 'T'), '..######..', '..........']


def _patty(a, b, c):
    return ['..........', '..........', '..######..', '.#%s#.' % (c + a * 2 + c + a * 2), '#%s#' % (a + c + a * 3 + b + a * 2), '#%s#' % (a * 3 + b + a * 2 + b * 2), '#%s#' % (b * 8), '.#%s#.' % (b * 6), '..######..', '..........']


def _bottle(a, b, mark):
    return ['....##....', '....%s....' % (a * 2), '...####...', '..#%s#..' % (a * 3 + b), '..#%s#..' % (a * 3 + b), '..#%s#..' % ('w' * 3 + 'l'), '..#%s#..' % ('w' + mark * 2 + 'l'), '..#%s#..' % ('w' * 3 + 'l'), '..#%s#..' % (a * 3 + b), '..######..']


INGREDIENTS.update({
    'bun_sesame': _bun('n', 'a', 'cw'), 'bun_butter': _bun('y', 'c', 'cy'), 'bun_grain': _bun('t', 'n', 'Da'), 'bun_potato': _bun('a', 'w', 'aa'),
    'patty_beef': _patty('T', 'D', 't'), 'patty_chicken': _patty('n', 't', 'a'), 'patty_shrimp': _patty('o', 'K', 'k'), 'patty_bean': _patty('G', 'D', 'e'),
    'sauce_house': _bottle('o', 'r', 'Y'), 'sauce_bulgogi': _bottle('T', 'D', 'T'), 'sauce_chili': _bottle('r', 'R', 'r'), 'sauce_garlic': _bottle('c', 'y', 'n'), 'sauce_peanut': _bottle('t', 'T', 't'),
    'slice_cheese': ['..........', '....##....', '..##yy##..', '##yYyyyy##', '#yyyyyYyy#', '#oyyyyyyo#', '.##oyyo##.', '...#oo#...', '....##....', '..........'],
    'top_fresh': ['..........', '..##..##..', '.#ee##ge#.', '#egeegge#.', '#gegg####.', '.#gg#rrr#.', '.###roorr#', '...#rorrr#', '...#rrrr#.', '....####..'],
    'top_pickle': ['..........', '..####....', '.#gggg#...', '#gesseg#..', '#gsegsg###', '#gsgesgegg', '#gesse#seg', '.#gggg#esg', '..####ggg#', '.....####.'],
    'top_onion': ['..........', '..######..', '.#tnnnnt#.', '#tn####nt#', '#n#ntn##n#', '#n##nt#nt#', '#tn####nt#', '.#tnnntT#.', '..######..', '..........'],
    'top_jalapeno': ['..........', '..####....', '.#GGGG#...', '#GeeeeG#..', '#GeceeG##.', '#GeeceG#G#', '#GeeeeG#e#', '.#GGGG#eG#', '..#####GG#', '.....####.'],
    'top_bacon': ['..........', '.##....##.', '#Rr#..#kR#', '#rkr##krR#', '.#Rkrrk#..', '.##rkRr##.', '#Rr#..#kR#', '#rkr##krR#', '.#Rkrrk#..', '..#####...'],
    'top_egg': ['..........', '...####...', '..#wwww##.', '.#wwyywww#', '#wwyccyww#', '#wwycyyww#', '#lwwyywwl#', '.#lwwwwl#.', '..######..', '..........'],
    'top_hash': ['..........', '..#######.', '.#yYyyYyy#', '#yyaYyyay#', '#YyyyaYyY#', '#yaYyyyay#', '#YyyYayYY#', '.#YYyYYY#.', '..######..', '..........'],
    'onion': ['..........', '...####...', '..#wvvw#..', '.#vw##wv#.', '#wv#ww#vw#', '#vw#wl#wv#', '#wv####vw#', '.#wvvvvw#.', '..######..', '..........'],
    'onion_ring': ['..........', '..####....', '.#nyyn#...', '#ny##yn##.', '#y#..#yyn#', '#ny##yn#y#', '.#nyyn#.y#', '..#####yn#', '...#nyyn#.', '....####..'],
    'cheese_fries': ['..#.#.#...', '.#y#y#y#..', '.#yooyo#..', '.#ooyoo#..', '.#rorrR#..', '.#rwwrR#..', '.#rwwrR#..', '..#rrR#...', '..####....', '..........'],
    'milkshake': ['.....#r...', '...##r#...', '..#wwr##..', '.#wwwwww#.', '.########.', '..#pppP#..', '..#pwpP#..', '..#pppP#..', '..#pppP#..', '...####...'],
    'tray': ['..........', '..........', '..........', '..........', '.########.', '#rrrrrrrr#', '#rRRRRRRr#', '.########.', '..........', '..........'],
})
# dark, middle, light, how it hangs over the edge
LAYERS = {
    'patty_beef': ('#4a2417', '#74402a', '#96593a', 'meat'), 'patty_chicken': ('#a8652a', '#dc9a4b', '#f3c67c', 'meat'), 'patty_shrimp': ('#b85f3f', '#ef9a76', '#fcc4a6', 'meat'), 'patty_bean': ('#3f4a26', '#6d7a3c', '#97a35a', 'meat'),
    'top_cheese': ('#d98b2b', '#f7c53b', '#fff0a0', 'drip'), 'top_fresh': ('#2f7a45', '#5cae4b', '#a4d65e', 'leaf'), 'top_pickle': ('#3f7a3a', '#86b84e', '#cfe59a', 'coins'), 'top_onion': ('#8f5230', '#c98f52', '#ecc58b', 'coins'),
    'top_jalapeno': ('#1f5a35', '#3d9a4a', '#b7e07a', 'coins'), 'top_bacon': ('#7a2438', '#b8473f', '#f3a18b', 'leaf'), 'top_egg': ('#c5cbd8', '#ffffff', '#f7c53b', 'egg'), 'top_pine': ('#c98a20', '#f3cf4c', '#fff0a0', 'coins'), 'top_hash': ('#a8652a', '#e2a94a', '#f9dc93', 'meat'),
    'sauce_house': ('#c9573a', '#f08a5c', '#ffb98f', 'sauce'), 'sauce_bulgogi': ('#3a1c12', '#5f2f1b', '#8a4c2c', 'sauce'), 'sauce_chili': ('#8f1f2b', '#cf3a35', '#f2705c', 'sauce'), 'sauce_garlic': ('#d9c07a', '#fbeeb8', '#fffbe0', 'sauce'), 'sauce_peanut': ('#8f5a2a', '#c48a48', '#e6b877', 'sauce'),
    'onion': ('#a47bd0', '#f3ecf7', '#ffffff', 'coins'),
}
BUNS = {'sesame': ('#a8622c', '#dc9a4b', '#f6c987'), 'butter': ('#b9742a', '#efb347', '#ffe09a'), 'grain': ('#6b3f22', '#9c6234', '#c4915a'), 'potato': ('#c79a55', '#f3d596', '#fff0c9')}


def _cake(a, b, c):
    return ['..........', '....####..', '..##%s##' % (c + a), '.#%s#' % (c + a * 5), '#%s##' % (a * 6 + b)[:7], '#%s#..' % (a * 5 + b), '#%s##...' % (b * 3 + a), '.####%s#..' % (a), '..#%s#..' % (a * 3 + b)[:5], '...####...']


def _tub(a, b, c):
    return ['..........', '..######..', '.#%s#.' % (c * 2 + a * 4), '#%s#' % (a * 2 + c + a * 3 + b * 2), '#%s#' % (a * 5 + b * 3), '##########', '#wwwwwwll#', '.#w%sl#.' % (a * 4), '.#wwwwll#.', '..######..']


INGREDIENTS.update({
    'rice_wheat': ['..........', '..######..', '.#wwwWWW#.', '#wwWWWWnn#', '.########.', '#wwwWWWn#.', '#WWWWnnn#.', '.########.', '..#wWWn#..', '..######..'],
    'rice_rice': ['..........', '.######...', '#wwwwwl#..', '#wwwwll#..', '.########.', '..#wwwwwl#', '..#wwwwll#', '.########.', '#wwwwwll#.', '.#######..'],
    'rice_cheese': ['..........', '.######...', '#wwwwyy#..', '#wwwwyY#..', '.########.', '..#wwwwyy#', '..#wwwwyY#', '.########.', '#wwwwwyy#.', '.#######..'],
    'rice_sweetp': ['..........', '.######...', '#nnnnvv#..', '#aaaavV#..', '.########.', '..#nnnnvv#', '..#aaaavV#', '.########.', '#nnnnnvv#.', '.#######..'],
    'tsauce_market': _tub('r', 'R', 'o'), 'tsauce_fire': _tub('R', 'D', 'r'), 'tsauce_soy': _tub('T', 'D', 't'), 'tsauce_rose': _tub('p', 'P', 'k'), 'tsauce_garlic': _tub('o', 'r', 'c'), 'tsauce_jajang': _tub('D', '#', 'T'),
    'ttop_fishcake': ['..........', '.#######..', '#naaannt#.', '#aannnnT#.', '#nnnntTT##', '.########n#'[:10], '..#naannt#', '..#nnnntT#', '...######.', '..........'],
    'ttop_egg': ['..........', '..####....', '.#wwww#...', '#wwwwwl###', '#wwwwl#ww#', '#wwwl#wyyw', '#wwwl#wyyl', '.#wl#.#wl#', '..##...##.', '..........'],
    'ttop_scallion': ['......#.#.', '.....#g#e#', '....#gg#g#', '...#gGgg#.', '..#egg##..', '.#eeg#....', '#wee#.....', '#wwe#.....', 'n#w#......', '.n#.......'],
    'ttop_ramyeon': ['..........', '.########.', '#ynynynyY#', '#nynyyynY#', '#ynyynynY#', '#nyynynyY#', '#ynynyynY#', '#YYYYYYYY#', '.########.', '..........'],
    'ttop_cheese': ['..........', '..######..', '.#cyyyyy#.', '#cyyyyyyy#', '#yywyyywy#', '#yyyyyyyY#', '#y#yy#yyY#', '.#.#Y#.#Y#', '....#...#.', '..........'],
    'ttop_glass': ['..........', '.##....##.', '#dm####md#', '#msddddsm#', '.#dsmmsd#.', '#msddddsm#', '#dm####md#', '#ms#..#sm#', '.##....##.', '..........'],
    'ttop_sausage': ['..........', '....####..', '..##orrr#.', '.#orrrrR#.', '#orrrrR#..', '#rrrRR####', '.####orrR#', '..#orrrR#.', '..#rRRR#..', '...####...'],
    'ttop_squid': ['....##....', '...#pp#...', '..#pppP#..', '..#pppP#..', '..#w#w#P..', '..#pppP#..', '.#p#pp#P#.', '#p#p##p#P#', '#p#p##p#P#', '.#.#..#.#.'],
    'ttop_cabbage': ['..........', '...####...', '..#eege#..', '.#eweegg#.', '#eewegeeg#', '#egwewgeG#', '#eeewweGG#', '.#geweeG#.', '..#GGGG#..', '...####...'],
    'skewer': ['.......##.', '.....##n#.', '...##nat#.', '..#naTt#..', '..#aTnt##.', '.#nt#nat#.', '.##naTt#..', '#n#aTt#...', '#T###.....', '.#........'],
    'mixed_fry': ['....#.....', '...#g##...', '..#yG#y##.', '.#ynyynyy#', '#yynyYyYn#', '#nyYynyyY#', '.########.', '.#wrwrwr#.', '..#wwww#..', '...####...'],
    'sundae': ['..........', '..####....', '.#DTTD#...', '#DwDTwD##.', '#DTwwTD#D#', '#DwTDwD#T#', '.#DTTD#wD#', '..####DTD#', '....#####.', '..........'],
    'mini_gimbap': ['..........', '..####....', '.#NNNN#...', '#NwwwwN##.', '#NwyrwN#N#', '#NwgywN#w#', '.#NwwN#wN#', '..####NwN#', '....#####.', '..........'],
    'yogurt': ['..........', '...####...', '...#rr#...', '..######..', '..#kkkK#..', '...#kK#...', '..#kkkK#..', '..#rrrR#..', '..#kkkK#..', '...####...'],
})
STEW = {'market': ('#a8321f', '#d9482b', '#f27a4e'), 'fire': ('#7a1420', '#b81f26', '#e2483a'), 'soy': ('#4a2a18', '#7d4a28', '#b57a42'), 'rose': ('#d0694f', '#f09a7c', '#ffc9ab'), 'garlic': ('#b5562a', '#dd8140', '#f7b568'), 'jajang': ('#1f1418', '#3a2623', '#6b4638')}
ON_TOP = {'fishcake': 'naatT', 'egg': 'wwyyw', 'scallion': 'gegGe', 'ramyeon': 'ynyyY', 'cheese': 'ycyyw', 'glass': 'msmds', 'sausage': 'orrRo', 'squid': 'pwpPw', 'cabbage': 'ewegG'}


def tteok():
    """What boils in the pans, the plates, the paper cup, and the skewers to be counted."""
    import random
    CW, CH = 28, 11
    sheet = Image.new('RGBA', (CW * 6, CH * 24))
    for si, (dark, mid, light) in enumerate(STEW.values()):
        for st in range(4):  # still raw, good, thick, swollen
            for lv in range(3):
                for f in range(2):
                    im = Image.new('RGBA', (CW, CH))
                    rng = random.Random(si * 7 + 3)
                    top = 3 - lv  # the fuller, the higher the soup stands
                    body = {0: light, 1: mid, 2: dark, 3: dark}[st]
                    for y in range(top, CH):
                        for x in range(CW):
                            if not (y in (top, CH - 1) and x in (0, CW - 1)):
                                im.putpixel((x, y), hx(body))
                    if st == 0 and lv >= 0:
                        for x in range(2, CW - 2, 5):
                            im.putpixel((x + f, top + 1), hx('#ffe6c7'))
                    n = (7, 12, 18)[lv]
                    long = (4, 4, 4, 6)[st]
                    for k in range(n):
                        x, y = rng.randrange(1, CW - 6), rng.randrange(top + 1, CH - 2)
                        slant = rng.choice((0, 0, 1))
                        cake, under = {0: ('#fffdf6', '#e8d9bd'), 1: ('#fbe3cd', light), 2: ('#efbd9c', mid), 3: ('#dca78c', '#9c5a44')}[st]
                        for i in range(long):
                            yy = y + (1 if slant and i >= long // 2 else 0)
                            im.putpixel((x + i, yy), hx(cake))
                            if yy + 1 < CH:
                                im.putpixel((x + i, yy + 1), hx(under))
                    if st < 3:  # bubbles, and bits of green on top
                        for k in range(3 + lv):
                            x, y = rng.randrange(2, CW - 3), rng.randrange(top + 1, CH - 1)
                            if (k + f) % 2 == 0:
                                im.putpixel((x, y), hx(light)); im.putpixel((x + 1, y), hx('#fff0d8'))
                            im.putpixel(((x * 3 + 5) % (CW - 4) + 2, min(CH - 2, y)), rgba('g2'))
                    sheet.paste(im, ((lv * 2 + f) * CW, (si * 4 + st) * CH))
    sheet.save(os.path.join(OUT, 'tteok_pan.png'))
    # plates: green with specks, as in every old snack bar
    PW, PH = 16, 12
    sheet = Image.new('RGBA', (PW * len(ON_TOP), PH * len(STEW)))
    for si, (dark, mid, light) in enumerate(STEW.values()):
        for ti, (top, cols) in enumerate(ON_TOP.items()):
            im = Image.new('RGBA', (PW, PH))
            d = ImageDraw.Draw(im)
            d.ellipse([0, 4, 15, 11], fill=rgba('ink')); d.ellipse([1, 4, 14, 10], fill=hx('#7fc08a')); d.ellipse([1, 4, 14, 8], fill=hx('#a9dcae'))
            for x, y in ((3, 9), (7, 10), (11, 9), (13, 7), (2, 7)):
                im.putpixel((x, y), hx('#e9fbe6'))
            d.ellipse([2, 2, 13, 8], fill=hx(dark)); d.ellipse([3, 1, 12, 7], fill=hx(mid))
            for x, y in ((3, 4), (8, 5), (5, 6), (10, 3), (4, 2), (9, 6)):
                for i in range(3):
                    im.putpixel((x + i, y), hx('#fbe3cd'))
                im.putpixel((x, y), hx(light))
            rng = random.Random(ti)
            spots = {'egg': [(5, 1), (9, 2)], 'cheese': [(x, y) for x in range(4, 12) for y in range(1, 5) if (x + y) % 5], 'squid': [(4, 1), (7, 2), (10, 1), (6, 4)]}.get(top, [(4, 1), (7, 0), (10, 2), (6, 3), (9, 4)])
            if top == 'cheese':
                for i, (x, y) in enumerate(spots):
                    im.putpixel((x, y), rgba(KEY[cols[i % 5]]))
            elif top == 'egg':
                for x, y in spots:
                    d.rectangle([x, y, x + 3, y + 2], fill=rgba('s4')); d.rectangle([x + 1, y + 1, x + 2, y + 1], fill=rgba('y2')); im.putpixel((x + 3, y + 2), rgba('s2'))
            else:
                for i, (x, y) in enumerate(spots):
                    for j in range(3):
                        im.putpixel((x + j, y + (j + i) % 2), rgba(KEY[cols[(i + j) % 5]]))
            sheet.paste(im, (ti * PW, si * PH))
    sheet.save(os.path.join(OUT, 'tteok_plate.png'))
    grid(['..n...n...', '..n.r.n...', '.#rornro#.', '#rkrrrkrr#', '##########', '#wwwwwwll#', '#wrwrwrwl#', '.#wwwwll#.', '.#wrwrwl#.', '.#wwwwll#.', '..######..']).save(os.path.join(OUT, 'tteok_cup.png'))
    grid(['...l..l...', '..l..l....', '.########.', '#naannaan#', '#wwggwwwl#', '.#wwwwwl#.', '.#wwwwll#.', '..#wwll#..', '...####...']).save(os.path.join(OUT, 'tteok_broth.png'))
    grid(['..........', '..........', '.########.', '#eggggggG#', '#gRgggRgG#', '.#GGGGGG#.', '..######..']).save(os.path.join(OUT, 'tteok_empty.png'))
    im = Image.new('RGBA', (5, 46))  # a skewer somebody has eaten from
    d = ImageDraw.Draw(im)
    d.rectangle([0, 1, 4, 44], fill=rgba('w0')); d.rectangle([1, 1, 3, 44], fill=rgba('w3')); d.rectangle([1, 1, 1, 44], fill=rgba('w4')); d.rectangle([1, 0, 3, 0], fill=rgba('w0')); d.rectangle([1, 45, 3, 45], fill=rgba('w0')); d.rectangle([1, 2, 3, 7], fill=rgba('r2'))
    im.save(os.path.join(OUT, 'tteok_stick.png'))
    im = Image.new('RGBA', (64, 40))  # the tin they are put into
    d = ImageDraw.Draw(im)
    d.rectangle([1, 1, 62, 38], fill=rgba('ink')); d.rectangle([2, 2, 61, 37], fill=rgba('s2')); d.rectangle([2, 2, 61, 4], fill=rgba('s4')); d.rectangle([2, 5, 8, 37], fill=rgba('s3')); d.rectangle([52, 5, 61, 37], fill=rgba('s1'))
    d.rectangle([14, 11, 49, 30], fill=rgba('r1')); d.rectangle([15, 12, 48, 29], fill=rgba('s4')); d.rectangle([20, 17, 43, 18], fill=rgba('r2')); d.rectangle([24, 22, 39, 23], fill=rgba('r2'))
    im.save(os.path.join(OUT, 'tteok_tin.png'))


def burgers():
    """The layers of a burger from the side, stacked in the game: l for the window, s for tables and hands."""
    import math
    import random
    ink = rgba('ink')
    W = 84

    def strip(h, inside, colour):
        im = Image.new('RGBA', (W, h))
        for y in range(h):
            for x in range(W):
                if inside(x, y):
                    edge = not all(0 <= x + dx < W and 0 <= y + dy < h and inside(x + dx, y + dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
                    im.putpixel((x, y), ink if edge else hx(colour(x, y)))
        return im
    for k, (dark, mid, light, how) in LAYERS.items():
        rng = random.Random(k)
        if how == 'meat':
            bumps = [rng.choice((0, 0, 1)) for _ in range(W // 4 + 1)]
            specks = {(rng.randrange(6, W - 6), rng.randrange(2, 9)) for _ in range(46)}
            im = strip(12, lambda x, y: (4 if y in (0, 11) else (2 if y in (1, 10) else 1)) + bumps[x // 4] <= x <= W - 1 - (4 if y in (0, 11) else (2 if y in (1, 10) else 1)) - bumps[x // 4],
                       lambda x, y: light if y <= 2 else (dark if y >= 9 or (x, y) in specks else (light if (x + 1, y) in specks and y < 6 else mid)))
        elif how == 'drip':
            drop = [max(0, round(5 * math.cos((x - 14 - 26 * round((x - 14) / 26)) / 13 * math.pi / 2) ** 3)) for x in range(W)]
            im = strip(11, lambda x, y: 2 <= x <= W - 3 and y <= 4 + drop[x], lambda x, y: light if y <= 1 else (dark if y >= 3 + drop[x] else mid))
        elif how == 'leaf':
            wave = [round(2 + 2 * math.sin(x / 3.2 + 1)) for x in range(W)]
            im = strip(11, lambda x, y: wave[x] - 1 <= y <= wave[x] + 6, lambda x, y: light if y <= wave[x] + (2 if k == 'top_bacon' else 1) else (dark if y >= wave[x] + 5 else mid))
        elif how == 'coins':
            def in_coin(x, y, n=5):
                i = min(n - 1, max(0, (x - 4) // 15))
                return 0 <= x - 4 - 15 * i < 16 and (y in range(1, 6) if 1 <= x - 4 - 15 * i <= 14 else y in range(2, 5))
            im = strip(7, in_coin, lambda x, y: light if y <= 2 else mid if (x - 4) % 15 not in (0, 1) else dark)
        elif how == 'egg':
            im = strip(12, lambda x, y: (x - W / 2) ** 2 / 1500 + (y - 8) ** 2 / 14 <= 1 or ((x - W / 2) ** 2 / 170 + (y - 7) ** 2 / 46 <= 1), lambda x, y: ('#fff0a0' if y <= 3 else light) if (x - W / 2) ** 2 / 120 + (y - 7) ** 2 / 34 <= 1 and y <= 7 else (dark if y >= 10 else mid))
        else:
            drop = [max(0, round(4 * math.cos((x - 20 - 21 * round((x - 20) / 21)) / 8 * math.pi / 2)) if abs(x - 20 - 21 * round((x - 20) / 21)) < 8 else 0) for x in range(W)]
            im = strip(9, lambda x, y: 6 <= x <= W - 7 and y <= 3 + drop[x], lambda x, y: light if y <= 1 else (dark if y >= 2 + drop[x] else mid))
        im.save(os.path.join(OUT, 'burger_l_%s.png' % k))
        # small: one or two rows
        rows = {'meat': 2, 'egg': 2}.get(how, 1)
        sm = Image.new('RGBA', (16, rows))
        for y in range(rows):
            for x in range(16):
                a = x in (0, 15)
                col = dark if a or (rows == 2 and y == 1) else (mid if how not in ('coins', 'leaf') or (x // 2) % 2 else light)
                if how == 'egg' and 5 <= x <= 10: col = light
                if how == 'sauce' and x in (0, 15): continue
                sm.putpixel((x, y), hx(col))
        sm.save(os.path.join(OUT, 'burger_s_%s.png' % k))
    for k, (dark, mid, light) in BUNS.items():
        rng = random.Random(k)
        seeds = [(rng.randrange(16, W - 16), rng.randrange(5, 17)) for _ in range({'sesame': 20, 'grain': 26}.get(k, 0))]
        seeds = [q for i, q in enumerate(seeds) if all(abs(q[0] - o[0]) > 4 or abs(q[1] - o[1]) > 3 for o in seeds[:i])]
        dome = lambda x, y: ((x - W / 2 + .5) / 38) ** 4 + ((y - 25) / 25) ** 2 <= 1 and y <= 26
        def on_top(x, y):
            for sx, sy in seeds:
                if (x, y) in ((sx, sy), (sx + 1, sy), (sx + 2, sy)) or (x, y) == (sx + 1, sy - 1):
                    return '#fff3cf' if k == 'sesame' else ('#f0d9a8' if (sx + sy) % 2 else '#4a2a18')
            return light if (y < 7 and x < W * .62) or (y < 11 and x < W * .3) else (dark if y >= 23 or x > W - 12 else mid)
        strip(28, dome, on_top).save(os.path.join(OUT, 'burger_l_lid_%s.png' % k))
        strip(14, lambda x, y: 4 + (0 if y < 9 else (y - 8) ** 2 // 4) <= x <= W - 5 - (0 if y < 9 else (y - 8) ** 2 // 4), lambda x, y: '#fff0cf' if y <= 3 else (dark if y >= 11 else mid)).save(os.path.join(OUT, 'burger_l_bun_%s.png' % k))
        lid = Image.new('RGBA', (16, 5))
        for y, (x0, x1) in enumerate(((4, 11), (2, 13), (1, 14), (1, 14), (1, 14))):
            for x in range(x0, x1 + 1):
                lid.putpixel((x, y), ink if x in (x0, x1) or y == 0 else hx(light if y == 1 and x < 9 else (dark if y == 4 else mid)))
        for x, y in ((5, 2), (8, 1), (10, 2)) if k in ('sesame', 'grain') else ():
            lid.putpixel((x, y), hx('#fff3cf' if k == 'sesame' else '#4a2a18'))
        lid.save(os.path.join(OUT, 'burger_s_lid_%s.png' % k))
        low = Image.new('RGBA', (16, 3))
        for y, (x0, x1) in enumerate(((1, 14), (1, 14), (2, 13))):
            for x in range(x0, x1 + 1):
                low.putpixel((x, y), ink if x in (x0, x1) or y == 2 else hx(mid if y else light))
        low.save(os.path.join(OUT, 'burger_s_bun_%s.png' % k))
    # on the griddle, from above
    for k in ('patty_beef', 'patty_chicken', 'patty_shrimp', 'patty_bean'):
        dark, mid, light, _ = LAYERS[k]
        raw = {'patty_beef': ('#b8473f', '#e27a6a'), 'patty_chicken': ('#e8c08a', '#fbe3b8'), 'patty_shrimp': ('#eaa9a0', '#fcd3c8'), 'patty_bean': ('#8fa05a', '#bccb86')}[k]
        for state, (a, b) in {'raw': raw, 'done': (mid, light), 'burnt': ('#2a1a18', '#4a3430')}.items():
            im = Image.new('RGBA', (12, 7))
            for y, (x0, x1) in enumerate(((3, 8), (1, 10), (0, 11), (0, 11), (0, 11), (1, 10), (3, 8))):
                for x in range(x0, x1 + 1):
                    im.putpixel((x, y), ink if x in (x0, x1) or y in (0, 6) else hx(b if y <= 2 and x < 7 else a))
            im.save(os.path.join(OUT, 'grill_%s_%s.png' % (k, state)))
    grid(['.....#####.....', '....#wwwww#....', '....#wwwwl#....', '....#wwwwl#....', '....#wwwll#....', '.....#####.....', '......#m#......', '......#m#......', '......#m#......', '....#######....', '....#rrrrR#....', '....#######....']).save(os.path.join(OUT, 'flag_stand.png'))
    grid(['..####################..', '.#rrrrrrrrrrrrrrrrrrrr#.', '#rrwwlwwlwwlwwlwwlwwlrr#', '#rrwlwwlwwlwwlwwlwwlwrr#', '#rRwwlwwlwwlwwlwwlwwlRr#', '#RRRRRRRRRRRRRRRRRRRRRR#', '.######################.']).save(os.path.join(OUT, 'burger_tray.png'))
    grid(['....................', '..##################', '.#rrrrrrrrrrrrrrrrr#', '#rrwwl.##..wwlww.rr#'.replace('.', 'w'), '#rRwwwl#t#wwww#n#Rr#'.replace('..', 'ww'), '#RRRRRRRRRRRRRRRRRR#', '.##################.']).save(os.path.join(OUT, 'burger_tray_empty.png'))
    grid(['...####...', '..#rrrr#..', '..#roor#..', '.#wwwwww#.', '.#wwwwwl#.', '.#wwwwwl#.', '..#wwwl#..', '...####...']).save(os.path.join(OUT, 'burger_sauce_cup.png'))


def van(one, two):
    """The delivery van, driving to the left, in the colours of whoever sent it."""
    m = [['.'] * 44 for _ in range(24)]

    def box(x, y, w, h, fill, edge='#'):
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                m[yy][xx] = edge if edge and (yy in (y, y + h - 1) or xx in (x, x + w - 1)) else fill
    box(14, 0, 30, 20, 'w'); box(1, 6, 14, 14, 'w')
    box(15, 5, 28, 7, one, None); box(15, 12, 28, 1, two, None)          # stripe along the side
    box(15, 17, 28, 2, 'l', None)
    box(2, 13, 12, 4, one, None); box(2, 17, 12, 2, two, None)
    box(3, 8, 6, 5, 's'); m[9][4] = m[10][5] = 'w'                       # windscreen and side window
    box(9, 8, 5, 5, 's'); m[9][11] = 'w'
    m[14][1] = m[15][1] = 'y'
    m[6][1] = '.'; m[0][14] = m[0][43] = '.'
    box(25, 3, 8, 9, 'a'); m[5][28] = m[5][29] = m[6][28] = m[6][29] = 'r'   # a box painted on it
    for x in range(26, 32): m[7][x] = 'n'
    for cx in (8, 35):
        for yy in range(16, 24):
            for xx in range(cx - 4, cx + 4):
                far = (xx - cx + 0.5) ** 2 + (yy - 19.5) ** 2
                if far < 17: m[yy][xx] = '#' if far > 5 else ('l' if far < 1.5 else 'd')
    return grid([''.join(r) for r in m])


def dishes():
    for k, r in INGREDIENTS.items():
        grid(r).save(os.path.join(OUT, 'ing_%s.png' % k))
    for art, looks, name in ((FOOD, FOOD_LOOK, 'food'), (BIRD, BIRD_LOOK, 'bird')):
        for k, (a, b, c) in looks.items():
            grid([r.replace('1', a).replace('2', b).replace('3', c) for r in art]).save(os.path.join(OUT, '%s_%s.png' % (name, k)))
    for name, one, two in (('market', 'g', 'G'), ('chain', 'r', 'R')):
        van(one, two).save(os.path.join(OUT, 'van_%s.png' % name))
    for k, r in FOOD_TOP.items():
        grid(r + ['.' * 14] * 5).save(os.path.join(OUT, 'food_top_%s.png' % k))
    for n, c in (('1', 'r'), ('2', 'g'), ('3', 'b')): # the three layers, tinted in the game
        grid([''.join('w' if x == n else '.' for x in r) for r in CUP]).save(os.path.join(OUT, 'cup_layer%s.png' % n))
    grid([r.replace('1', '.').replace('2', '.').replace('3', '.') for r in CUP]).save(os.path.join(OUT, 'cup_glass.png'))
    grid(EMPTY).save(os.path.join(OUT, 'cups_empty.png'))
    grid(['..##########..', '..#NbbbbbbN#..', '..#NbsbbbbN#..', '..#NbbsbbbN#..', '..#NNNNNNNN#..', '.############.', '#llllllllllmm#', '.############.']).save(os.path.join(OUT, 'laptop.png'))
    grid(['......####....', '.##..#ww#w##..', '#wD##wDDw#ww#.', '#wwDwwwDwwwl#.', '.#lllllllll#..', '..#########...']).save(os.path.join(OUT, 'food_bones.png'))


SKIN = [('k1', 'k2', 'k3'), ('w2', 'k1', 'k2')]
HAIR = {'black': ('ink', 's0'), 'brown': ('w0', 'w1'), 'chest': ('w1', 'w2'), 'blond': ('y1', 'y2'),
        'red': ('r0', 'r1'), 'grey': ('s1', 's2'), 'navy': ('b0', 'b1'), 'violet': ('v1', 'v2')}
TOP = {'red': ('r1', 'r2', 'r3'), 'blue': ('b1', 'b2', 'b3'), 'green': ('g1', 'g2', 'g3'), 'yellow': ('y1', 'y2', 'y3'),
       'white': ('s2', 's3', 's4'), 'violet': ('v1', 'v2', 'p2'), 'pink': ('p1', 'p2', 'k3'), 'navy': ('ink', 'b0', 'b1'),
       'wood': ('w1', 'w2', 'w3'), 'grey': ('s0', 's1', 's2')}
FW, FH = 24, 30


def character(d, f, look):
    """d: down/up/left/right, f: 0 stand, 1/2 step. Two-and-a-half heads tall, feet on row 28."""
    im = Image.new('RGBA', (FW, FH))
    dr = ImageDraw.Draw(im)
    side = d in ('left', 'right')
    sk = SKIN[look.get('skin', 0)]
    hd, hm = HAIR[look['hair']]
    td, tm, tl = TOP[look['top']]
    pd, pm = look.get('pants', ('b0', 'b1'))
    bob = 1 if f else 0
    R = lambda x0, y0, x1, y1, c: dr.rectangle([x0, y0, x1, y1], fill=rgba(c)) if x1 >= x0 and y1 >= y0 else None

    # legs: the lifted foot is shorter
    l_up, r_up = (2 if f == 1 else 0), (2 if f == 2 else 0)
    if side:
        a, b = {0: (0, 0), 1: (-2, 2), 2: (2, -2)}[f]
        R(11 + b, 24, 13 + b, 27, pd); R(11 + b, 27, 14 + b, 27, 'ink')
        R(10 + a, 24, 12 + a, 27, pm); R(10 + a, 27, 13 + a, 27, 'w0')
    else:
        R(8, 24, 10, 27 - l_up, pm); R(8, 27 - l_up, 10, 27 - l_up, 'w0')
        R(13, 24, 15, 27 - r_up, pd); R(13, 27 - r_up, 15, 27 - r_up, 'w0')

    # torso
    y = 16 + bob
    if side:
        R(8, y, 14, y + 8, tm); R(8, y, 10, y + 6, td); R(12, y, 14, y + 1, tl)
        if look.get('skirt'):
            R(7, y + 6, 15, y + 9, pm)
        if look.get('apron'):
            R(12, y + 1, 14, y + 8, 's3'); R(9, y + 4, 11, y + 4, 's2')
        ax = {0: 0, 1: 2, 2: -2}[f]
        R(10 + ax, y + 2, 12 + ax, y + 5, td); R(10 + ax, y + 6, 12 + ax, y + 7, sk[1])
    else:
        R(7, y, 16, y + 8, tm); R(7, y, 9, y + 2, tl); R(14, y + 3, 16, y + 8, td)
        if look.get('skirt'):
            R(6, y + 6, 17, y + 9, pm); R(14, y + 6, 17, y + 9, pd)
        if look.get('apron') and d == 'down':
            R(9, y + 1, 14, y + 8, 's3'); R(13, y + 2, 14, y + 8, 's2'); R(9, y, 9, y + 1, 's3'); R(14, y, 14, y + 1, 's2')
            R(10, y + 5, 12, y + 6, 'r2')
        elif look.get('apron'):
            R(7, y + 4, 16, y + 4, 's3'); R(11, y + 4, 12, y + 7, 's2')
        elif look.get('stripe'):
            R(7, y + 3, 16, y + 3, look['stripe']); R(7, y + 6, 16, y + 6, look['stripe'])
        elif look.get('open') and d == 'down':
            R(11, y, 12, y + 8, look['open'])
        la, ra = (1 if f == 1 else 0), (1 if f == 2 else 0)
        R(5, y + 1 - la, 6, y + 5 - la, tm); R(5, y + 6 - la, 6, y + 7 - la, sk[1])
        R(17, y + 1 - ra, 18, y + 5 - ra, td); R(17, y + 6 - ra, 18, y + 7 - ra, sk[0])

    # head: 14 wide, rounded corners
    y = 3 + bob
    x0, x1 = (5, 18)
    R(x0 + 1, y, x1 - 1, y + 12, sk[1]); R(x0, y + 2, x1, y + 10, sk[1])
    R(x0 + 1, y + 11, x1 - 1, y + 12, sk[0]); R(x1, y + 6, x1, y + 10, sk[0])
    style = look['style']
    if d == 'up':
        R(x0 + 1, y, x1 - 1, y + 10, hm); R(x0, y + 2, x1, y + 9, hm)
        R(x0 + 3, y + 1, x0 + 7, y + 2, hm if hm != 's0' else 's0'); R(x0 + 2, y + 9, x1 - 2, y + 10, hd); R(x1 - 1, y + 4, x1, y + 9, hd)
    elif d == 'down':
        R(x0 + 1, y, x1 - 1, y + 3, hm); R(x0, y + 2, x1, y + 4, hm)
        R(x0, y + 5, x0, y + 7, hm); R(x1, y + 4, x1, y + 7, hd)
        if style in ('short', 'spiky'):
            for i in range(x0 + 1, x1, 3):
                R(i, y + 4, i + 1, y + 5, hm)
        elif style == 'part':
            R(x0 + 1, y + 4, x0 + 3, y + 6, hm); R(x0 + 4, y + 4, x0 + 6, y + 5, hm); R(x1 - 2, y + 4, x1 - 1, y + 5, hd)
        else:
            R(x0 + 1, y + 4, x1 - 1, y + 5, hm); R(x0 + 1, y + 5, x1 - 1, y + 5, hd)
        # face
        for ex in (x0 + 3, x1 - 4):
            R(ex, y + 7, ex + 1, y + 9, 'ink'); R(ex, y + 7, ex, y + 7, 's4')
        R(x0 + 1, y + 10, x0 + 2, y + 10, 'p2'); R(x1 - 2, y + 10, x1 - 1, y + 10, 'p2')
        R(11, y + 11, 12, y + 11, 'r1')
        if look.get('glasses'):
            for ex in (x0 + 2, x1 - 5):
                dr.rectangle([ex, y + 6, ex + 3, y + 10], outline=rgba('s0'))
            R(x0 + 6, y + 7, x1 - 6, y + 7, 's0')
        if look.get('beard'):
            R(x0 + 2, y + 11, x1 - 2, y + 12, hm); R(11, y + 11, 12, y + 11, 'r1')
    else:  # drawn facing right
        R(x0 + 1, y, x1 - 1, y + 3, hm); R(x0, y + 2, x1 - 1, y + 4, hm); R(x0, y + 4, x0 + 6, y + 8, hm)
        R(x0 + 1, y + 9, x0 + 4, y + 9, hd); R(x0, y + 6, x0 + 1, y + 8, hd)
        R(x1 - 4, y + 4, x1 - 1, y + 4 + (1 if style != 'part' else 0), hm)
        R(x0 + 7, y + 8, x0 + 7, y + 9, sk[0])
        R(x1 - 3, y + 7, x1 - 2, y + 9, 'ink'); R(x1 - 3, y + 7, x1 - 3, y + 7, 's4')
        R(x1 - 4, y + 10, x1 - 3, y + 10, 'p2')
        if look.get('glasses'):
            dr.rectangle([x1 - 4, y + 6, x1 - 1, y + 10], outline=rgba('s0')); R(x0 + 7, y + 7, x1 - 5, y + 7, 's0')
        if look.get('beard'):
            R(x0 + 7, y + 11, x1 - 1, y + 12, hm)
    # hair extras
    if style == 'spiky':
        for i in (6, 9, 12, 15):
            R(i, y - 1, i + 1, y - 1, hm)
        R(10, y - 2, 11, y - 2, hm)
    if style == 'bob' or style == 'long':
        n = 11 if style == 'bob' else 16
        if side:
            R(x0, y + 5, x0 + 4, y + n, hm); R(x0, y + n - 2, x0 + 4, y + n, hd)
        elif d == 'down':
            R(x0 - 1, y + 4, x0, y + n, hm); R(x1, y + 4, x1 + 1, y + n, hd)
        else:
            R(x0 - 1, y + 4, x1 + 1, y + n, hm); R(x0 + 1, y + n - 1, x1 + 1, y + n, hd)
    if style == 'bun':
        R(9, y - 2, 14, y - 1, hm); R(13, y - 1, 14, y - 1, hd)
    if style == 'tail':
        if side:
            R(x0 - 3, y + 4, x0 - 1, y + 11, hm); R(x0 - 3, y + 9, x0 - 2, y + 12, hd)
        elif d == 'up':
            R(10, y + 4, 13, y + 14, hd); R(10, y + 4, 11, y + 12, hm)
        else:
            R(x1 + 1, y + 4, x1 + 2, y + 10, hd)
    if style == 'cap':
        cd, cm, cl = TOP[look.get('cap', 'red')]
        R(x0 + 1, y - 1, x1 - 1, y + 3, cm); R(x0, y + 1, x1, y + 3, cm); R(x0 + 2, y, x0 + 5, y + 1, cl); R(x0, y + 3, x1, y + 3, cd)
        if side:
            R(x1, y + 3, x1 + 3, y + 4, cd)
        elif d == 'down':
            R(x0 + 1, y + 4, x1 - 1, y + 5, cd)
    if look.get('bag'):
        bd, bm, bl = TOP[look['bag']]
        y = 16 + bob
        if side:
            R(4, y, 7, y + 7, bm); R(4, y + 5, 7, y + 7, bd); R(5, y, 7, y, bl)
        elif d == 'up':
            R(8, y, 15, y + 8, bm); R(8, y + 6, 15, y + 8, bd); R(9, y + 1, 14, y + 1, bl); R(10, y + 4, 13, y + 4, bd)
        else:
            R(8, y, 8, y + 6, bd); R(15, y, 15, y + 6, bd)
    if look.get('phone') and d != 'up':
        px, py = (15, 22) if side else (17, 21)
        R(px, py + bob, px + 2, py + 4 + bob, 'b0'); R(px, py + 1 + bob, px + 1, py + 3 + bob, 'b3')
    if look.get('touch'):  # hair of any length, see salon.py
        look['touch'](im, d, 3 + bob)
    im = outline(im)
    if d == 'left':
        im = im.transpose(Image.FLIP_LEFT_RIGHT)
    base = Image.new('RGBA', (FW, FH))
    ImageDraw.Draw(base).ellipse([5, 26, 18, 29], fill=(58, 36, 48, 70))
    base.alpha_composite(im)
    return base


LOOKS = {
    'player': dict(hair='brown', style='spiky', top='red', apron=True),
    'cit-0': dict(hair='black', style='short', top='blue', phone=True, stripe='s4'),
    'cit-1': dict(hair='grey', style='part', top='navy', glasses=True, open='s3', pants=('ink', 's0')),
    'cit-2': dict(hair='chest', style='tail', top='yellow', skirt=True, pants=('g0', 'g1')),
    'cit-3': dict(hair='violet', style='bob', top='pink', phone=True, skirt=True, pants=('v1', 'v2')),
    'cit-4': dict(hair='brown', style='cap', cap='green', top='wood', beard=True, pants=('w0', 'w1')),
    'cit-5': dict(hair='red', style='bun', top='green', skirt=True, pants=('w1', 'w2')),
    'cit-6': dict(hair='blond', style='long', top='violet', phone=True, pants=('s0', 's1')),
    'cit-7': dict(hair='navy', style='part', top='white', glasses=True, open='r2', pants=('s0', 's1')),
    'cit-8': dict(hair='black', style='bob', top='red', skirt=True, pants=('ink', 's0')),
    'cit-9': dict(hair='chest', style='cap', cap='blue', top='yellow', phone=True, stripe='y1'),
    'cit-10': dict(hair='grey', style='bun', top='violet', skirt=True, pants=('v1', 'v1'), glasses=True),
    'cit-11': dict(hair='blond', style='spiky', top='green', open='s4', skin=1, pants=('w0', 'w1')),
    'cit-next-door': dict(hair='chest', style='bun', top='wood', apron=True, skirt=True, pants=('g0', 'g1')),  # keeps the shop next door
    'cit-across': dict(hair='black', style='long', top='pink', apron=True, pants=('b0', 'b1')),  # the flower shop
    # They come once the shop has grown
    'cit-12': dict(hair='navy', style='bob', top='blue', phone=True, skirt=True, pants=('b0', 'b1')),
    'cit-13': dict(hair='grey', style='short', top='wood', glasses=True, open='s4', pants=('s0', 's1')),
    'cit-14': dict(hair='violet', style='long', top='navy', open='p2', pants=('ink', 's0')),
    'cit-15': dict(hair='black', style='cap', cap='red', top='yellow', stripe='r1', skin=1, pants=('b0', 'b1')),
    'cit-16': dict(hair='brown', style='bun', top='pink', skirt=True, pants=('p1', 'p1')),
    'cit-17': dict(hair='red', style='spiky', top='white', stripe='g1', phone=True, pants=('g0', 'g1')),
    # They come for the gaming corner
    'cit-18': dict(hair='black', style='spiky', top='violet', stripe='g3', pants=('ink', 's0')),
    'cit-19': dict(hair='red', style='tail', top='navy', phone=True, pants=('s0', 's1')),
    'cit-20': dict(hair='brown', style='part', top='grey', glasses=True, stripe='r2', pants=('b0', 'b1')),
    'cit-21': dict(hair='blond', style='bob', top='red', open='s4', skirt=True, pants=('b0', 'b1')),
    'cit-22': dict(hair='grey', style='cap', cap='wood', top='green', beard=True, pants=('w0', 'w1')),
    'cit-23': dict(hair='navy', style='short', top='yellow', open='b2', skin=1, pants=('g0', 'g1')),
    # ... for the camera corner
    'cit-24': dict(hair='chest', style='long', top='white', open='g2', pants=('w0', 'w1')),
    'cit-25': dict(hair='black', style='part', top='wood', open='s4', pants=('b0', 'b1')),
    'cit-26': dict(hair='blond', style='tail', top='blue', stripe='s4', phone=True, pants=('s0', 's1')),
    'cit-27': dict(hair='brown', style='short', top='navy', beard=True, skin=1, pants=('ink', 's0')),
    'cit-28': dict(hair='red', style='long', top='yellow', skirt=True, pants=('r0', 'r1')),
    # ... and for the everyday corner
    'cit-29': dict(hair='grey', style='bob', top='pink', glasses=True, skirt=True, pants=('v1', 'v2')),
    'cit-30': dict(hair='grey', style='cap', cap='navy', top='white', beard=True, pants=('w0', 'w1')),
    'cit-31': dict(hair='black', style='tail', top='green', stripe='y2', phone=True, pants=('b0', 'b1')),
    'cit-32': dict(hair='brown', style='spiky', top='blue', open='r2', pants=('s0', 's1')),
    'cit-33': dict(hair='violet', style='bun', top='grey', skirt=True, pants=('g0', 'g1')),
    # pupils of the school round the corner
    'pupil-0': dict(hair='black', style='short', top='white', bag='red', pants=('b0', 'b1')),
    'pupil-1': dict(hair='brown', style='tail', top='white', bag='yellow', skirt=True, pants=('b0', 'b1')),
    'pupil-2': dict(hair='black', style='bob', top='white', bag='blue', skirt=True, pants=('b0', 'b1')),
    'pupil-3': dict(hair='chest', style='spiky', top='white', bag='green', pants=('b0', 'b1')),
    'pupil-4': dict(hair='navy', style='part', top='white', bag='violet', glasses=True, pants=('b0', 'b1')),
    'pupil-5': dict(hair='brown', style='cap', cap='yellow', top='white', bag='navy', pants=('b0', 'b1')),
    'pupil-6': dict(hair='chest', style='long', top='white', bag='pink', skirt=True, pants=('b0', 'b1')),
    'pupil-7': dict(hair='black', style='bun', top='white', bag='green', skirt=True, pants=('b0', 'b1')),
    'staff-hall': dict(hair='red', style='bob', top='navy', apron=True, pants=('ink', 's0')),
    'staff-cashier': dict(hair='brown', style='tail', top='blue', apron=True),
    'staff-cook': dict(hair='black', style='cap', cap='white', top='white', apron=True, pants=('ink', 's0')),
    'staff-barista': dict(hair='chest', style='bun', top='green', apron=True, pants=('w0', 'w1')),
    'staff-bagger': dict(hair='blond', style='tail', top='yellow', apron=True, pants=('w0', 'w1')),
    'staff-trainer': dict(hair='black', style='short', top='red', stripe='s4', pants=('s0', 's1')),
    'staff-designer': dict(hair='violet', style='bob', top='grey', apron=True, pants=('w0', 'w1')),
    'staff-stocker': dict(hair='black', style='cap', cap='yellow', top='grey', apron=True),
}


def characters():
    for name, look in LOOKS.items():
        sheet = Image.new('RGBA', (FW * 3, FH * 4))
        for row, d in enumerate(('down', 'up', 'left', 'right')):
            for f in range(3):
                sheet.paste(character(d, f, look), (f * FW, row * FH))
        sheet.save(os.path.join(OUT, 'char_%s.png' % name))


# --- props through the pixel-dot-art skill -------------------------------------
def rect(m, x, y, w, h, **k):
    return dict(type='rect', material=m, ramp=RAMP[m[0]] if m != 'ink' else RAMP['w'], x=x, y=y, w=w, h=h, **{'texture': 'none', 'dither': False, 'group': k.pop('g', m), **k})


def ell(m, cx, cy, rx, ry, **k):
    return dict(type='ellipse', material=m, ramp=RAMP[m[0]], cx=cx, cy=cy, rx=rx, ry=ry, **{'texture': 'none', 'dither': False, 'group': k.pop('g', m), **k})


def poly(m, pts, **k):
    return dict(type='polygon', material=m, ramp=RAMP[m[0]], points=pts, **{'texture': 'none', 'dither': False, 'group': k.pop('g', m), **k})


def px(x, y, rows):
    used = {c for r in rows for c in r if c not in '. '}
    return dict(type='pixels', x=x, y=y, rows=rows, legend={c: KEY[c] for c in used})


TOPF = dict(form='flat', tilt=[0, -0.8])
FRONT = dict(form='flat')

def side(n, face='w3', top='w4', inner='w1'):
    """A shelf n tiles long seen end-on, products in a column."""
    h = n * 16 + 10
    return ((18, h), [rect(face, 1, h - 16, 16, 15, g='face', tone=0), rect(top, 1, 1, 16, h - 15, g='top', tone=0), rect(inner, 3, 3, 12, h - 19, g='in', tone=-1)])


CHECK = [''.join('r' if (x // 3 + y // 3) % 2 == 0 else 'w' for x in range(26)) for y in range(20)]
PROPS = {
    # 60x34, two tiers with room for five 10px products each
    'shelf_unit': ((60, 34), [
        rect('w3', 1, 1, 58, 32, g='body', tone=-1), rect('w4', 1, 1, 58, 4, g='top', tone=0),
        rect('w1', 4, 6, 52, 11, g='in1', tone=-1), rect('w1', 4, 19, 52, 11, g='in2', tone=-1),
        rect('w4', 3, 16, 54, 2, g='l1', tone=0), rect('w4', 3, 30, 54, 2, g='l2', tone=0)]),
    'shelf_unit_side': side(4),
    'shelf_wall': ((46, 46), [
        rect('w2', 1, 1, 44, 44, g='body', tone=-1), rect('w3', 1, 1, 44, 4, g='top', tone=0),
        *[rect('w1', 3, 6 + 13 * i, 40, 11, g='in%d' % i, tone=-1) for i in range(3)], *[rect('w3', 2, 16 + 13 * i, 42, 2, g='l%d' % i, tone=0) for i in range(3)]]),
    'shelf_wall_side': side(3, 'w2', 'w3'),
    'shelf_low': ((30, 22), [
        rect('w2', 3, 14, 4, 7, g='a', tone=0), rect('w2', 23, 14, 4, 7, g='b', tone=0), rect('g2', 2, 12, 26, 5, g='cloth', tone=0), rect('w4', 1, 9, 28, 4, g='top', tone=0)]),
    'shelf_low_side': side(2, 'g2', 'w4', 'w3'),
    'shelf_double': ((46, 52), [
        rect('w2', 1, 1, 44, 50, g='body', tone=0), rect('w4', 1, 1, 44, 25, g='deck', tone=0), rect('w3', 3, 3, 40, 21, g='back', tone=-1),
        rect('w1', 3, 27, 40, 10, g='in1', tone=-1), rect('w1', 3, 39, 40, 10, g='in2', tone=-1),
        rect('w4', 2, 37, 42, 2, g='l1', tone=0), rect('w4', 2, 48, 42, 2, g='l2', tone=0)]),
    'shelf_double_side': ((30, 60), [
        rect('w2', 1, 44, 28, 15, g='face', tone=0), rect('w4', 1, 1, 28, 45, g='top', tone=0), rect('w1', 2, 3, 12, 41, g='in1', tone=-1), rect('w1', 16, 3, 12, 41, g='in2', tone=-1)]),
    'shelf_round': ((32, 36), [
        rect('r1', 3, 14, 26, 20, g='skirt', form='cylinder'), ell('w3', 16, 13, 15, 12, g='rim'), ell('w4', 16, 12, 13, 10, g='top', form='flat')]),
    'shelf_glass': ((30, 28), [
        rect('w1', 1, 16, 28, 11, g='base', tone=0), rect('s3', 1, 1, 28, 16, g='frame', tone=0), rect('b3', 3, 3, 24, 13, g='glass', tone=0), px(5, 21, ['yyyyyyyyyyyyyyyyyyyy'])]),
    'shelf_glass_side': side(2, 'w1', 's3', 'b3'),
    'shelf_window': ((30, 26), [
        rect('r2', 1, 9, 15, 16, g='s1', tone=0), rect('r3', 1, 9, 15, 3, g='t1', tone=0), rect('r2', 14, 9, 15, 16, g='s2', tone=0), rect('r3', 14, 9, 15, 3, g='t2', tone=0), px(3, 20, ['y..y..y..y..y..y..y..y..y'])]),
    'shelf_window_side': side(2, 'r2', 'r3', 'r1'),
    'shelf_hook': ((16, 32), [
        rect('w3', 1, 1, 14, 27, g='board', tone=0), rect('w1', 2, 3, 12, 23, g='in', tone=-1), rect('s1', 4, 27, 8, 4, g='foot', tone=0)]),
    'listening_stand': ((30, 34), [
        rect('w2', 3, 20, 24, 13, g='base', tone=0), rect('w4', 1, 16, 28, 5, g='top', tone=0),
        rect('s0', 10, 1, 10, 12, g='mon', tone=0), rect('b2', 12, 3, 6, 7, g='scr', tone=0), rect('s0', 14, 12, 2, 5, g='neck', tone=0),
        px(2, 7, ['.####.', '#....#', '#....#', 'rr..rr', 'rr..rr', 'rr..rr', '..##..', '..##..', '..##..']), px(22, 7, ['.####.', '#....#', '#....#', 'yy..yy', 'yy..yy', 'yy..yy', '..##..', '..##..', '..##..'])]),
    'photo_booth': ((30, 44), [
        rect('b2', 2, 1, 26, 30, g='sheet', tone=0), rect('s1', 1, 0, 28, 3, g='bar', tone=0), poly('b3', [[2, 30], [28, 30], [29, 43], [1, 43]], g='floor', form='flat', tone=0),
        px(6, 7, ['...ww.........', '.wwwww....ww..', '.........wwww.']),
        rect('s0', 17, 19, 10, 7, g='cam', tone=0), px(20, 21, ['ssb', 'sbB', 'bBB']), rect('w2', 21, 26, 2, 13, g='leg', tone=0), rect('w2', 18, 38, 8, 2, g='foot', tone=0),
        rect('r2', 6, 30, 7, 8, g='stool', tone=0)]),
    'repair_bench': ((30, 32), [
        rect('w2', 3, 17, 24, 14, g='base', tone=0), rect('w4', 1, 13, 28, 5, g='top', tone=0),
        rect('g2', 4, 9, 13, 5, g='mat', tone=0), rect('b0', 7, 8, 6, 5, g='phone', tone=0),
        rect('s0', 24, 3, 2, 11, g='arm', tone=0), rect('y2', 17, 2, 9, 4, g='lamp', tone=0), px(18, 6, ['cccccc']),
        px(6, 21, ['rr.bb.yy.gg.ss', 'dd.dd.dd.dd.dd', 'dd.dd.dd.dd.dd'])]),
    'typing_stand': ((30, 30), [
        rect('w2', 3, 15, 24, 14, g='base', tone=0), rect('w4', 1, 10, 28, 6, g='top', tone=0),
        rect('s0', 3, 3, 15, 9, g='kb', tone=0), px(5, 5, ['r.y.g.b.v.w', '...........', '.y.g.b.v.r.', '...........', 'w.wwwwww.y.']),
        rect('s3', 20, 5, 7, 7, g='mouse', r=1, tone=0), px(23, 6, ['r', 'r']), px(6, 20, ['cc.cc.cc.cc.cc.cc'])]),
    'counter': ((60, 40), [
        rect('r2', 2, 15, 56, 23, g='front', tone=0), rect('r1', 2, 33, 56, 5, g='kick', tone=-1),
        rect('w4', 1, 10, 58, 7, g='top', tone=0),
        px(8, 21, ['c.....c.....c.....c.....c.....c.....c.....c']), px(8, 27, ['...c.....c.....c.....c.....c.....c.....c']),
        rect('s3', 7, 1, 19, 11, g='pos', tone=0), px(9, 3, ['NNNNNNNNNNNNNNN', 'NssssssNNNggggN', 'NNNNNNNNNNNNNNN', 'NsssNNNNNNggggN', 'NNNNNNNNNNNNNNN', 'NNNNNNNNNNNNNNN']),
        rect('s1', 36, 8, 13, 5, g='scan', tone=0), px(38, 10, ['rrrrrrrrr'])]),
    'pc_desk': ((60, 42), [
        rect('w2', 3, 20, 54, 20, g='front', tone=0), rect('w1', 7, 25, 15, 15, g='hole', tone=-1),
        rect('w3', 1, 15, 58, 7, g='top', tone=1), rect('w3', 38, 26, 16, 5, g='d1', tone=0), rect('w3', 38, 33, 16, 5, g='d2', tone=0),
        px(44, 28, ['DDDD']), px(44, 35, ['DDDD']),
        rect('s3', 18, 0, 25, 16, g='mon', tone=0), rect('b1', 20, 2, 21, 11, g='scr', tone=0),
        px(22, 4, ['sssssss....yyyy', '...............', 'sssss.....yyyyy', '...............', 'sssssss..yyyyyy']),
        rect('s2', 18, 17, 20, 3, g='kb', tone=1), ell('r2', 50, 14, 3, 3.5, g='mug')]),
    'box': ((18, 18), [
        poly('w3', [[1, 5], [4, 1], [14, 1], [17, 5]], g='lid', form='flat', tone=1),
        rect('w3', 1, 5, 16, 12, g='box', tone=0), px(7, 2, ['cccc', 'cccc', 'cccc', 'aaaa', 'aaaa', 'aaaa', 'aaaa']), px(3, 12, ['D.D.', 'DDD.'])]),
    'monstera_plant': ((30, 40), [
        poly('r2', [[7, 25], [23, 25], [21, 38], [9, 38]], g='pot', form='cylinder'), rect('r3', 6, 23, 18, 4, g='rim', tone=0),
        ell('g1', 15, 17, 7, 7, g='l0'), ell('g2', 7, 16, 6, 5, g='l1', rot=-25), ell('g2', 23, 16, 6, 5, g='l2', rot=25),
        ell('g2', 9, 8, 6, 5, g='l3', rot=20), ell('g2', 21, 8, 6, 5, g='l4', rot=-20), ell('g3', 15, 12, 5, 7, g='l5')]),
    'chalk_aboard': ((28, 34), [
        poly('w2', [[4, 1], [24, 1], [27, 33], [1, 33]], g='f', form='flat', tone=0), poly('g0', [[7, 4], [21, 4], [23, 27], [5, 27]], g='b', form='flat', tone=0),
        px(9, 8, ['cccccccccc', '..........', '..wwwwww..', '..........', '..pp..pp..', '..pppppp..', '...pppp...', '....pp....', '..........', '.wwwwwwww.'])]),
    'ai_holo_stand': ((28, 40), [
        rect('s1', 5, 32, 18, 7, g='base', r=1), rect('s3', 8, 29, 12, 4, g='b2', tone=0),
        rect('b1', 3, 2, 22, 25, g='scr', r=2, tone=0), rect('b0', 5, 4, 18, 21, g='scr2', tone=0),
        px(8, 7, ['....ss....', '...ssss...', '..ss..ss..', '..........', '....ss....', '....ss....', '..........', '.ssssssss.', '..........', '.sssss....', '..........', '.sssssss..'])]),
    'neon_lamp': ((24, 42), [
        ell('s0', 12, 39, 7, 2, g='base'), rect('s1', 11, 16, 3, 23, g='pole', tone=-1),
        poly('y2', [[7, 2], [17, 2], [22, 17], [2, 17]], g='shade', form='cylinder'), px(5, 14, ['cccccccccccc'])]),
    'warm_rug': ((60, 34), [
        rect('r2', 1, 1, 58, 32, g='a', tone=-1, r=2), rect('w4', 4, 4, 52, 26, g='b', tone=0, r=1, line=False), rect('r2', 7, 7, 46, 20, g='c', tone=0, line=False),
        px(13, 11, ['....a........a........a........a....', '...aaa......aaa......aaa......aaa...', '..aaaaa....aaaaa....aaaaa....aaaaa..', '...aaa......aaa......aaa......aaa...', '....a........a........a........a....', '.....................................', '....a........a........a........a....', '...aaa......aaa......aaa......aaa...', '..aaaaa....aaaaa....aaaaa....aaaaa..', '...aaa......aaa......aaa......aaa...', '....a........a........a........a....'])]),
    # the chicken shop
    'table_set': ((48, 34), [
        rect('w1', 1, 8, 4, 15, g='bl', tone=0), rect('r2', 1, 21, 13, 5, g='sl', tone=0), rect('w1', 2, 26, 11, 6, g='ll', tone=-1),
        rect('w1', 43, 8, 4, 15, g='br', tone=0), rect('r2', 34, 21, 13, 5, g='sr', tone=0), rect('w1', 35, 26, 11, 6, g='lr', tone=-1),
        rect('w1', 21, 24, 6, 8, g='leg', tone=-1), rect('w2', 11, 19, 26, 6, g='edge', tone=0), rect('w4', 11, 8, 26, 13, g='top', tone=0),
        px(33, 10, ['rr', 'rr', 'RR'])]),
    'kit_fridge': ((18, 38), [
        rect('s2', 1, 1, 16, 35, g='f', tone=0), rect('s3', 2, 2, 14, 13, g='d1', tone=0), rect('s3', 2, 17, 14, 17, g='d2', tone=0),
        px(13, 6, ['d', 'd', 'd', 'd']), px(13, 20, ['d', 'd', 'd', 'd', 'd']), px(4, 5, ['.yy...', 'yyyy.r', 'YyyYrr', '.YY...']), px(4, 23, ['bb.gg', 'bb.gg'])]),
    'kit_prep': ((34, 30), [
        rect('s1', 1, 14, 32, 14, g='front', tone=0), rect('s3', 1, 7, 32, 9, g='top', tone=0),
        rect('w3', 3, 8, 13, 6, g='board', tone=0), ell('s2', 25, 9, 6, 4, g='bowl'), px(21, 7, ['.aaaaaaa', 'aaaaaaaa', '.aaaaaa.']),
        px(5, 9, ['..kk...', '.kkkkk.', 'kKkkkKw']), px(5, 19, ['dddddddddd..dddddddddd', '......................', '......................', 'dddddddddd..dddddddddd'])]),
    'kit_fryer': ((18, 34), [
        rect('s1', 1, 14, 16, 18, g='front', tone=0), rect('s2', 1, 5, 16, 11, g='top', tone=0), rect('y1', 3, 7, 12, 7, g='oil', tone=0),
        rect('s2', 1, 1, 16, 5, g='hood', tone=0), px(4, 2, ['r.g.....yy']), px(4, 19, ['NNNNNNNNNN', 'NrrNNNNggN', 'NNNNNNNNNN']), px(4, 26, ['dddddddddd'])]),
    'kit_pass': ((34, 30), [
        rect('w1', 1, 14, 32, 14, g='front', tone=0), rect('s2', 1, 7, 32, 9, g='top', tone=0), rect('s3', 3, 9, 28, 4, g='tray', tone=0, line=False),
        px(3, 15, ['rrwwrrwwrrwwrrwwrrwwrrwwrrww', 'rrwwrrwwrrwwrrwwrrwwrrwwrrww', 'wwrrwwrrwwrrwwrrwwrrwwrrwwrr', 'wwrrwwrrwwrrwwrrwwrrwwrrwwrr'])]),
    'till_chicken': ((66, 44), [
        rect('w1', 1, 28, 64, 14, g='front', tone=0), rect('w4', 1, 21, 64, 9, g='top', tone=0),
        rect('s0', 8, 6, 20, 14, g='pos', tone=0), rect('b2', 10, 8, 16, 9, g='scr', tone=0, line=False), rect('s1', 15, 20, 6, 4, g='foot', tone=0),
        px(12, 10, ['ssssss..yyyy', '............', 'ssss....yyyy', '............', 'sssss..yyyyy']),
        rect('s2', 36, 20, 11, 6, g='card', tone=0), px(38, 22, ['ggg.ddd', 'ggg.ddd']),
        ell('r2', 57, 21, 4, 4, g='jar'), px(55, 17, ['yyyy', 'yyyy'])]),
    'hood': ((150, 40), [
        rect('s1', 60, 1, 22, 16, g='duct', tone=0), rect('s2', 58, 6, 26, 3, g='ring', tone=0),
        poly('s2', [[12, 14], [138, 14], [148, 30], [2, 30]], g='cone', form='flat', tone=0), rect('s3', 1, 29, 148, 7, g='lip', tone=0), rect('s0', 6, 36, 138, 2, g='under', tone=0, line=False),
        px(14, 31, ['dd..dd..dd..dd..dd..dd..dd..dd..dd..dd..dd..dd..dd..dd..dd..dd..dd..dd..dd..dd..dd..dd..dd..dd..dd..dd..dd..dd..dd..dd..'])]),
    'sink': ((34, 38), [
        rect('s1', 1, 20, 32, 16, g='front', tone=0), rect('s3', 1, 11, 32, 11, g='top', tone=0), rect('b2', 4, 13, 14, 7, g='basin', tone=-1),
        px(9, 5, ['.llll', 'll..l', 'l....', 'l....', 'l....', 'l....', 'l....']), px(21, 9, ['.wwwwwwwww', 'w.sssssss.', '.wwwwwwwww', 'w.sssssss.', '.wwwwwwwww']), px(6, 26, ['dddddddddd..dddddddddd'])]),
    'order_pc': ((34, 48), [
        rect('w1', 3, 28, 28, 18, g='front', tone=0), rect('w3', 1, 23, 32, 7, g='top', tone=0), rect('w2', 6, 34, 22, 8, g='d', tone=0), px(14, 37, ['DDDDDD']),
        rect('s0', 6, 5, 22, 16, g='mon', tone=0), rect('b1', 8, 7, 18, 11, g='scr', tone=0, line=False), rect('s0', 14, 20, 6, 4, g='foot', tone=0),
        px(10, 9, ['ssssss..yyyy', '............', 'ssss....yyyy', '............', 'sssss..yyyyy']), px(26, 24, ['wwww', 'wwww', 'wwww'])]),
    'wall_racks': ((56, 22), [
        rect('s2', 1, 15, 54, 4, g='b', tone=0),
        rect('r2', 4, 5, 6, 10, g='j1', tone=0), rect('w1', 12, 5, 6, 10, g='j2', tone=0), rect('y2', 20, 5, 6, 10, g='j3', tone=0), rect('s3', 29, 7, 10, 8, g='j4', tone=0), rect('g2', 42, 5, 6, 10, g='j5', tone=0),
        px(5, 7, ['cccc', 'cccc']), px(13, 7, ['cccc', 'cccc']), px(21, 7, ['wwww', 'wwww']), px(43, 7, ['cccc', 'cccc'])]),
    'cola_case': ((28, 52), [
        rect('r1', 1, 1, 26, 50, g='f', tone=0), rect('s3', 3, 3, 22, 6, g='sign', tone=0, line=False), rect('b0', 4, 11, 20, 34, g='glass', tone=0),
        px(6, 4, ['.rr.rr.rr.rr.rr.', 'rrrrrrrrrrrrrrrr', '.rr.rr.rr.rr.rr.']),
        px(6, 13, ['.D..D..g..g..D..', 'DDDDDDgggGggDDD.', 'DrDDrDgcgGcgDrD.', 'DrDDrDgcgGcgDrD.', 'DDDDDDgggGggDDD.', 'llllllllllllllll', '................', '.y..y..D..D..g..',
                    'yyYyyYDDDDDDggg.', 'ywYywYDrDDrDgcg.', 'ywYywYDrDDrDgcg.', 'yyYyyYDDDDDDggg.', 'llllllllllllllll', '................', '.rr.rr.bb.bb.rr.', '.rr.rr.bb.bb.rr.', '.ww.ww.ww.ww.ww.', '.rr.rr.bb.bb.rr.', 'llllllllllllllll'])]),
    'bottle_crates': ((30, 42), [
        rect('y2', 2, 21, 26, 19, g='c1', tone=0), rect('r2', 3, 8, 24, 14, g='c2', tone=0),
        px(5, 2, ['.D...g...D...g..', '.D...g...D...g..', 'DDD.ggg.DDD.ggg.', 'DDD.ggg.DDD.ggg.', 'DDD.ggg.DDD.ggg.', 'DDD.ggg.DDD.ggg.']),
        px(7, 12, ['RRRRRRRRRRRRRRRR', '................', 'RRRRRRRRRRRRRRRR']), px(6, 26, ['YYYYYYYYYYYYYYYYYY', '..................', '..................', 'YYYYYYYYYYYYYYYYYY', '..................', '..................', 'YYYYYYYYYYYYYYYYYY'])]),
    'flour_sacks': ((30, 34), [
        rect('w4', 2, 16, 26, 16, g='a', r=2, tone=0), rect('w4', 5, 3, 21, 15, g='b', r=2, tone=0),
        px(11, 8, ['..rrrr..', '.rrrrrr.', '..rrrr..']), px(10, 22, ['.TTTTTTT.', '.........', '.TTTTTTT.'])]),
    'menu_strips': ((68, 24), [
        *[rect('w4', 1 + 11 * i, 2, 9, 20, g='m%d' % i, tone=0) for i in range(6)],
        *[px(3 + 11 * i, 5, ['rrrrr', '..r..', 'rrrrr', '.....', 'DDDDD', 'D...D', 'DDDDD', '.....', '.DDD.', '..D..', 'DDDDD', '.....', 'r.r.r']) for i in range(6)]]),
    'tv': ((38, 24), [
        rect('s0', 1, 1, 36, 20, g='f', tone=0), rect('g2', 4, 4, 30, 14, g='scr', tone=0, line=False),
        px(4, 4, ['eeeee.....eeeee.....eeeee.....', '..............w...............', '..............w...............', '......b.......w......r........', '......b.....wwwww....r........', '............w.w.w......r......', '..b.........wwwww......r......', '..b...........w...............', '..............w...w...........', '..............w...............'])]),
    'chicken_frame': ((26, 24), [
        rect('w1', 1, 1, 24, 22, g='f', tone=0), rect('w4', 4, 4, 18, 16, g='p', tone=0, line=False),
        px(6, 6, ['....tttt......', '..ttnnnntt....', '.tnnnnnnnnt...', '.tnnntnnnnntww', '.tnnnnnnnnnwww', '.tttnnnnntt.ww', '...ttttttt....', '..............', '.rrrrrrrrrrrr.'])]),
    'chicken_sign': ((32, 46), [
        rect('s0', 7, 41, 18, 3, g='base', tone=0), ell('y2', 16, 28, 13, 13, g='body'), ell('y3', 16, 15, 9, 9, g='head'),
        px(12, 1, ['.rr.rr..', 'rrrrrrr.', '.rrrrrr.', '..rrrr..']), px(11, 12, ['##......##', '##......##', '..........', '...YYYY...', '....YY....', '....rr....']),
        rect('s3', 7, 26, 18, 10, g='board', tone=0), px(9, 28, ['rr.rrr.rr.rrr.', '..............', 'DDDDDDDDDDDDDD', '..............', 'DDDDDDDDDD....'])]),
    # the café
    'kit_machine': ((34, 42), [  # the grinder on the left, then the machine with its two groups, on the counter along the wall
        rect('g0', 1, 25, 32, 16, g='front', tone=0), rect('s3', 1, 18, 32, 8, g='top', tone=0),
        poly('b3', [[2, 3], [9, 3], [8, 10], [3, 10]], g='hopper', form='flat', tone=0), px(3, 6, ['DTDTDD', 'TDDTDT', 'DDTDDT']), rect('s0', 2, 10, 8, 12, g='grinder', tone=0), px(4, 13, ['llll']), px(5, 17, ['ll', 'll']),
        rect('s3', 11, 5, 22, 9, g='body', tone=0), rect('s0', 12, 14, 20, 9, g='bay', tone=-1), rect('s2', 11, 21, 22, 3, g='tray', tone=0),
        px(13, 1, ['.ww..ww..ww..ww.', 'wwllwwllwwllwwll', 'wwllwwllwwllwwll', '.ww..ww..ww..ww.']), px(13, 8, ['rr..yy....gg..dddd', 'rr..yy....gg..dddd']), px(14, 14, ['mmmm......mmmm', '.ll........ll.']),
        px(4, 31, ['yyyyyyyyyy...yyyyyyyyyyy'])]),
    'kit_make': ((34, 38), [
        rect('g0', 1, 21, 32, 16, g='front', tone=0), rect('s3', 1, 14, 32, 8, g='top', tone=0),
        px(3, 3, ['.##..##..##.', '.##..##..##.', '#cc##pp##TT#', '#cy##pP##TD#', '#cw##pw##Tw#', '#cw##pw##Tw#', '#cy##pP##TD#', '#cy##pP##TD#', '#cy##pP##TD#', '############']),
        rect('s2', 18, 8, 7, 9, g='jug', tone=0), px(25, 10, ['dd', '.d', '.d', 'dd']), rect('w4', 28, 5, 4, 12, g='cups', tone=0), px(29, 8, ['TT', '..', 'TT', '..', 'TT']),
        px(4, 27, ['yyyyyyyyyy...yyyyyyyyyyy'])]),
    'kit_pickup': ((34, 30), [
        rect('g0', 1, 14, 32, 14, g='front', tone=0), rect('w3', 1, 7, 32, 9, g='top', tone=0), rect('w0', 3, 9, 28, 4, g='mat', tone=0, line=False),
        rect('w4', 3, 17, 28, 9, g='sign', tone=0),
        px(4, 19, ['DD.DDD.DD.D.D.D.D.DD..', 'D.D.D.D...DD..D.D.D.D.', 'DD..D.D...DD..D.D.DD..', 'D...D.D...D.D.D.D.D...', 'D..DDD.DD.D.D..D..D...'])]),
    'kit_case': ((34, 38), [
        rect('g0', 1, 24, 32, 13, g='base', tone=0), rect('w3', 1, 21, 32, 5, g='top', tone=0), rect('s3', 1, 1, 32, 21, g='frame', tone=0), rect('b3', 3, 3, 28, 17, g='glass', tone=0), rect('s4', 3, 11, 28, 1, g='shelf', tone=0, line=False),
        px(4, 4, ['w', 'w', 'w', 'w']), px(29, 14, ['w', 'w', 'w', 'w']), px(6, 29, ['yyyyyyyyyyyyyyyyyyyyyy'])]),
    'till_cafe': ((66, 44), [
        rect('g0', 1, 28, 64, 14, g='front', tone=0), rect('w3', 1, 21, 64, 9, g='top', tone=0),
        rect('s0', 8, 6, 20, 14, g='pos', tone=0), rect('b2', 10, 8, 16, 9, g='scr', tone=0, line=False), rect('s1', 15, 20, 6, 4, g='foot', tone=0),
        px(12, 10, ['ssssss..yyyy', '............', 'ssss....yyyy', '............', 'sssss..yyyyy']),
        rect('b3', 38, 13, 9, 11, g='jar', tone=0), px(40, 16, ['TDT..', 'DTDTD', 'TDTDT', 'DTDTD', 'TDTDT']), rect('s3', 53, 16, 8, 8, g='pot', tone=0), ell('g2', 57, 12, 5, 5, g='leaf'),
        *[px(4 + 8 * i, 32, ['g'] * 7) for i in range(8)]]),
    'table_cafe': ((48, 34), [
        rect('w0', 1, 8, 4, 15, g='bl', tone=0), rect('g1', 1, 21, 13, 5, g='sl', tone=0), rect('w0', 2, 26, 11, 6, g='ll', tone=-1),
        rect('w0', 43, 8, 4, 15, g='br', tone=0), rect('g1', 34, 21, 13, 5, g='sr', tone=0), rect('w0', 35, 26, 11, 6, g='lr', tone=-1),
        rect('s0', 22, 22, 4, 8, g='leg', tone=0), rect('s0', 17, 29, 14, 3, g='foot', tone=0), ell('w1', 24, 16, 13, 8, g='edge'), ell('w3', 24, 14, 13, 7, g='top', form='flat'),
        ]),
    'menu_board': ((114, 30), [
        *[rect('w1', 1 + 38 * i, 1, 36, 28, g='f%d' % i, tone=0) for i in range(3)], *[rect('ink', 3 + 38 * i, 3, 32, 24, g='b%d' % i, tone=0, line=False) for i in range(3)],
        px(7, 6, ['ccccccccccc', '...........', 'wwwwwww.....yyyy', '................', 'wwwww.......yyyy', '................', 'wwwwwwww....yyyy', '................', 'wwwwww......yyyy', '................', 'wwwwwww.....yyyy']),
        px(48, 6, ['...w..w..w...', '..w..w..w....', '...w..w..w...', '.............', 'wwwwwwwwwww..', 'wTTTTTTTTTwww', 'wTTTTTTTTTw.w', 'wwwwwwwwwww.w', 'wwwwwwwwwwwww', '.wwwwwwwww...', '..wwwwwww....', '.............', 'wwwwwwwwwwwww']),
        px(83, 6, ['ccccccccccc', '...........', 'wwwwww......yyyy', '................', 'wwwwwwww....yyyy', '................', 'pppp...ttttt....', '.pppp.ttttttt...', '..pp...ttttt....', '................', 'wwwwwww.....yyyy'])]),
    'cup_shelf': ((44, 34), [
        rect('w2', 1, 12, 42, 3, g='b1', tone=0), rect('w2', 1, 24, 42, 3, g='b2', tone=0),
        px(4, 4, ['wwwww..wwwww..wwwww', 'wwlllw.wwlllw.wwlllw', 'wwlllw.wwlllw.wwlllw', 'wwlll..wwlll..wwlll.', '.lll....lll....lll..']),
        rect('w3', 27, 2, 6, 10, g='bag', tone=0), rect('r2', 35, 2, 6, 10, g='bag2', tone=0), px(29, 6, ['TT', 'TT']), px(37, 6, ['cc', 'cc']),
        rect('b3', 4, 16, 6, 8, g='j1', tone=0), rect('b3', 12, 16, 6, 8, g='j2', tone=0), px(5, 19, ['DTDT', 'TDTD', 'DTDT', 'TDTD']), px(13, 19, ['tntn', 'ntnt', 'tntn', 'ntnt']), ell('g2', 34, 21, 5, 4, g='leaf'), px(23, 18, ['ggg.', 'ggg.', 'ggg.', 'ggg.', 'ggg.']),
        px(5, 27, ['.d.....d.....d.....d.....d......', 'rrr...yyy...bbb...ggg...www.....', 'rrrr..yyyy..bbbb..gggg..wwww....', 'rrr...yyy...bbb...ggg...www.....'])]),
    'cafe_frame': ((26, 24), [
        rect('w1', 1, 1, 24, 22, g='f', tone=0), rect('s3', 4, 4, 18, 16, g='p', tone=0, line=False),
        px(7, 5, ['....t..t....', '...t..t.....', '....t..t....', '............', '.TTTTTTTT...', '.TTTTTTTTTT.', '.TTTTTTTT.T.', '.TTTTTTTTTT.', '..TTTTTT....', '............', 'gggggggggggg'])]),
    'pendant': ((18, 26), [
        rect('ink', 8, 0, 2, 9, g='cord', tone=0, line=False), poly('g0', [[6, 8], [12, 8], [16, 18], [2, 18]], g='shade', form='cylinder'), ell('y3', 9, 19, 4, 3, g='bulb')]),
    'plant_shelf': ((44, 26), [
        rect('w2', 1, 12, 42, 3, g='b', tone=0), rect('s3', 4, 5, 9, 8, g='p1', tone=0), ell('g2', 8, 4, 5, 3, g='l1'), rect('r3', 31, 5, 9, 8, g='p2', tone=0), ell('g1', 35, 4, 5, 3, g='l2'),
        px(17, 4, ['rr.bb.yy.', 'rr.bb.yyw', 'rr.bb.yyw', 'rr.bb.yyw', 'rr.bb.yyw', 'rr.bb.yyw', 'rr.bb.yyw', 'rr.bb.yyw']),
        px(3, 14, ['.g...g.', 'ge..g..', '.g...eg', 'g...g..', '.g..g..', '....e..', '...g...']), px(33, 14, ['g...g..', '.g..ge.', 'g....g.', '.e..g..', '.g.....'])]),
    'bean_sacks': ((32, 36), [
        rect('w2', 2, 17, 28, 18, g='a', r=2, tone=0), rect('w3', 5, 4, 22, 15, g='b', r=2, tone=0),
        px(12, 8, ['..DDDD..', '.DDDaDD.', 'DDDaDDDD', '.DaDDDD.', '..DDDD..']), px(11, 23, ['TTTTTTTTTT', '..........', '.TTTTTTTT.', '..........', 'TTTTTTTTTT'])]),
    'fig_tree': ((32, 54), [
        rect('w1', 15, 24, 3, 18, g='stem', tone=0), poly('s3', [[7, 39], [25, 39], [23, 52], [9, 52]], g='pot', form='cylinder'), rect('s4', 6, 37, 20, 4, g='rim', tone=0),
        ell('g1', 16, 18, 8, 8, g='l0'), ell('g1', 7, 23, 6, 5, g='l1', rot=30), ell('g2', 25, 22, 6, 5, g='l2', rot=-30), ell('g2', 8, 12, 6, 6, g='l3', rot=20), ell('g1', 24, 11, 6, 6, g='l4', rot=-20), ell('g2', 16, 7, 6, 6, g='l5'), ell('g3', 16, 16, 4, 6, g='l6')]),
    'self_bar': ((32, 44), [  # water, straws and napkins: help yourself
        rect('w2', 1, 22, 30, 21, g='front', tone=0), rect('w4', 1, 17, 30, 7, g='top', tone=0), rect('w1', 4, 27, 11, 13, g='d1', tone=0), rect('w1', 17, 27, 11, 13, g='d2', tone=0),
        rect('b3', 3, 4, 10, 15, g='water', tone=0), px(5, 9, ['ee.yy.', 'e..yy.', '......', '.yy.ee', '.yy..e']), px(7, 19, ['dd']), rect('s3', 16, 11, 6, 9, g='cup', tone=0), px(17, 5, ['r.b.', 'r.bg', 'r.bg', 'r.bg', 'r.bg', 'r.bg']), rect('s4', 24, 14, 6, 6, g='napkin', tone=0)]),
    'book_rack': ((30, 50), [
        rect('w1', 1, 1, 28, 48, g='f', tone=0), *[rect('w0', 3, 4 + 15 * i, 24, 12, g='i%d' % i, tone=-1) for i in range(3)],
        px(4, 7, ['rr.bbb.yy.gg.ppp.vvv..', 'rr.bbb.yy.gg.ppp.vvv..', 'rr.bbb.yy.gg.ppp.vvv..', 'rr.bbb.yy.gg.ppp.vvv..', 'rr.bbb.yy.gg.ppp.vvv..', 'rr.bbb.yy.gg.ppp.vvv..', 'rr.bbb.yy.gg.ppp.vvv..', 'rr.bbb.yy.gg.ppp.vvv..']),
        px(4, 23, ['ccccccc..wwwwwwww.....', 'crrrrrc..wbbbbbbw..g..', 'crrrrrc..wbbbbbbw.ggg.', 'ccccccc..wwwwwwww.geg.', 'cTTTTTc..wddddddw.ggg.', 'ccccccc..wwwwwwww..T..', 'cTTTTTc..wddddddw.rrr.', 'ccccccc..wwwwwwww.rrr.']),
        px(4, 37, ['.....yy.gg.rr.bb.ww.cc', '.....yy.gg.rr.bb.ww.cc', 'www..yy.gg.rr.bb.ww.cc', 'wlww.yy.gg.rr.bb.ww.cc', 'wlwwwyy.gg.rr.bb.ww.cc', 'wlwwwyy.gg.rr.bb.ww.cc', 'wwwwwyy.gg.rr.bb.ww.cc', 'wwwwwyy.gg.rr.bb.ww.cc'])]),
    'seat_outlet': ((34, 24), [
        rect('w1', 3, 8, 4, 15, g='l1', tone=-1), rect('w1', 27, 8, 4, 15, g='l2', tone=-1), rect('w2', 1, 6, 32, 5, g='edge', tone=0), rect('w4', 1, 1, 32, 7, g='top', tone=0),
        rect('s3', 13, 12, 8, 8, g='plug', tone=0), px(15, 15, ['d..d', 'd..d'])]),
    # the bakery
    'kit_dough': ((34, 32), [
        rect('w2', 1, 16, 32, 14, g='front', tone=0), rect('s3', 1, 9, 32, 9, g='top', tone=0), px(4, 21, ['DDDDDDDDDD..DDDDDDDDDD', '......................', '......................', 'DDDDDDDDDD..DDDDDDDDDD']),
        px(22, 4, ['.....nn', '....nn.', '...nn..', '..nn...', '.nn....'])]),
    'kit_oven': ((34, 42), [
        rect('s1', 1, 1, 32, 40, g='body', tone=0), rect('s3', 1, 1, 32, 5, g='top', tone=0), rect('s0', 4, 12, 26, 16, g='bay', tone=-1), rect('s2', 4, 31, 26, 3, g='bar', tone=0),
        px(5, 7, ['rr.yy.gg....bbbbbbbbbbbb', 'rr.yy.gg....bbbbbbbbbbbb']), px(5, 37, ['dddddddddddddddddddddddd'])]),
    'kit_rack': ((18, 40), [
        rect('s1', 1, 1, 3, 38, g='a', tone=0), rect('s1', 14, 1, 3, 38, g='b', tone=0), *[rect('s3', 1, 10 + 11 * i, 16, 3, g='l%d' % i, tone=0) for i in range(3)]]),
    # Two parchment-lined wicker baskets, gingham trim and a loaf on the plinth.
    'bread_shelf': ((34, 36), [
        rect('w2', 2, 4, 30, 31, g='base', tone=0),
        px(2, 1, ['rrrwww' * 5, 'rrrwww' * 5, 'RRRlll' * 5]),
        *[px(0, y, [
            '.D' + 'n' * 30 + 'D.',
            'Dn' + 'T' * 30 + 'nD',
            'DnT' + 'a' * 28 + 'TnD',
            *(['DnT' + 'W' * 28 + 'TtD'] * 5),
            'DtT' + 'a' * 28 + 'TtD',
            'Da' + 'nnntn' * 6 + 'nD',
            'Dt' + 'tnttt' * 6 + 'TD',
            '.D' + 'T' * 30 + 'D.']) for y in (4, 16)],
        px(3, 28, ['rrww' * 7, 'wwrr' * 7]),
        px(10, 28, ['..DDDDDDDDDD..', '.DaaTaTaTaaaD.', 'DanTaTaTannnnD',
                    'DnnnnnnnnnnntD', '.DttttttttttD.', '..DDDDDDDDDD..'])]),
    'tray_stand': ((18, 32), [
        rect('w2', 1, 14, 16, 17, g='body', tone=0), rect('w4', 1, 11, 16, 5, g='top', tone=0), *[rect('w3', 2, 8 - 3 * i, 14, 3, g='t%d' % i, tone=0) for i in range(3)],
        px(4, 21, ['l.l..l.l', 'l.l..l.l', '.l....l.', '.l....l.'])]),
    'door_bell': ((18, 34), [
        rect('w2', 7, 14, 4, 17, g='pole', tone=0), rect('w1', 3, 30, 12, 3, g='foot', tone=0), ell('y2', 9, 9, 6, 6, g='bell'), rect('y2', 2, 12, 14, 3, g='rim', tone=0), px(8, 1, ['##', '##']), px(8, 15, ['DD', 'DD'])]),
    'till_bakery': ((66, 44), [
        rect('w4', 1, 28, 64, 14, g='front', tone=0), rect('w2', 1, 40, 64, 2, g='kick', tone=0, line=False), rect('w4', 1, 21, 64, 9, g='top', tone=0),
        rect('s0', 8, 6, 20, 14, g='pos', tone=0), rect('b2', 10, 8, 16, 9, g='scr', tone=0, line=False), rect('s1', 15, 20, 6, 4, g='foot', tone=0),
        px(12, 10, ['ssssss..yyyy', '............', 'ssss....yyyy', '............', 'sssss..yyyyy']),
        rect('w3', 40, 9, 9, 14, g='bag1', tone=0), rect('w3', 51, 12, 8, 11, g='bag2', tone=0), px(43, 14, ['rrr', 'rrr'])]),
    'wheat_frame': ((26, 24), [
        rect('w2', 1, 1, 24, 22, g='f', tone=0), rect('w4', 4, 4, 18, 16, g='p', tone=0, line=False),
        px(8, 5, ['....Y.....', '..Y.y.Y...', '..y.Y.y...', '...yyy.Y..', '.Y..Y..y..', '..yyYyy...', '....Y.....', '....t.....', '....t.....', '...rtr....', '....t.....'])]),
    'bread_racks': ((44, 24), [
        rect('w2', 1, 9, 42, 3, g='b1', tone=0), rect('w2', 1, 20, 42, 3, g='b2', tone=0),
        px(4, 4, ['.tttt...ttttt..TTTT..', 'tnynnt.tnynnt.TttttT.', 'tnnnnt.tnnnnt.TttttT.', 'tttttt.tttttt.TTTTTT.']), px(28, 3, ['.nn..nn..nn.', '.nn..nn..nn.', '.tt..tt..tt.', '.nn..nn..nn.', '.nn..nn..nn.']),
        px(5, 15, ['.TTTTTTTT..tttt..tttt.', 'TtTttTttTT.nynt..nynt.', 'TttTttTttT.nnnt..nnnt.', '.TTTTTTTT..tttt..tttt.'])]),
    'lavender': ((26, 40), [
        poly('w3', [[5, 25], [21, 25], [19, 38], [7, 38]], g='pot', form='cylinder'), rect('w4', 4, 23, 18, 4, g='rim', tone=0), ell('g1', 13, 19, 9, 6, g='l'),
        px(3, 4, ['...v....v....v.....', '..vVv..vVv..vVv..v.', 'v.vVv..vVv..vVv.vVv', 'vVvVv.vvVv..vVv.vVv', 'vVvVvvVvVv.vvVvvvVv', 'vVv.gvVvg.vVvg..vVv', '.g..gvVvg.vVvg...g.', '.g..g.g.g..g.g..g..', '..g.g.g.g..g.g..g..', '..g.g.g.g.g..g.g...', '...gg.g.g.g.gg.g...'])]),
    'baguettes': ((28, 44), [
        px(4, 2, ['..tt....tt...tt.....', '.tnnt..tnnt.tnnt....', '.tnat..tnat.tnat.tt.', '.tnnt..tnnt.tnnttnnt', '.tant..tant.tanttnat', '.tnnt..tnnt.tnnttnnt', '.tnat..tnat.tnattant', '.tnnt..tnnt.tnnttnnt', '.tant..tant.tanttnat', '.tnnt..tnnt.tnnttnnt', '.tnat..tnat.tnattant', '.tnnt..tnnt.tnnttnnt', '.tnnt..tnnt.tnnttnnt', '.tnnt..tnnt.tnnttnnt', '.tnnt..tnnt.tnnttnnt', '.tnnt..tnnt.tnnttnnt']),
        poly('w2', [[2, 18], [26, 18], [23, 42], [5, 42]], g='basket', form='cylinder'), rect('w3', 1, 16, 26, 4, g='rim', tone=0), px(6, 23, ['T.T.T.T.T.T.T.T.', '.T.T.T.T.T.T.T..', '................', 'T.T.T.T.T.T.T.T.', '.T.T.T.T.T.T.T..', '................', '.T.T.T.T.T.T.T..', 'T.T.T.T.T.T.T...'])]),
    'bake_tools': ((56, 24), [
        rect('w2', 1, 2, 54, 3, g='bar', tone=0), px(5, 5, ['.d.....d.....d.....d.....d......d.......d...', '.d.....d.....d.....d.....d......d.......d...', 'nnn...lll....d....TTT....d....lllll...rrrrr.', 'nnn..l.l.l..lll...TTT...lll..lwwwwwl..rrrrr.', 'nnn..l.l.l..lll...nnn...lll..lwwwwwl..rrwrr.', 'nnn..l.l.l..lll...nnn...lll..lwwwwwl..rwwwr.', 'nnn..l.l.l..lll...nnn...lll..lwwwwwl..rrwrr.', 'nnn...lll....l....nnn...lll...lllll...rrrrr.', '.n.....l..........nnn.................rrrrr.', '.n................nnn.................rrrrr.'])]),
    # the pizza shop
    'table_pizza': ((48, 42), [
        rect('w1', 1, 6, 4, 24, g='bl', tone=0), rect('w3', 1, 28, 13, 5, g='sl', tone=0), rect('w1', 2, 33, 11, 7, g='ll', tone=-1),
        rect('w1', 43, 6, 4, 24, g='br', tone=0), rect('w3', 34, 28, 13, 5, g='sr', tone=0), rect('w1', 35, 33, 11, 7, g='lr', tone=-1),
        rect('w1', 14, 31, 4, 9, g='leg', tone=-1), rect('w1', 30, 31, 4, 9, g='leg2', tone=-1), rect('s4', 10, 7, 28, 25, g='cloth', tone=0),
        px(11, 8, CHECK), px(11, 28, ['RlRlRlRlRlRlRlRlRlRlRlRlRl', 'RlRlRlRlRlRlRlRlRlRlRlRlRl', '.l.l.l.l.l.l.l.l.l.l.l.l.l'])]),
    'kit_stretch': ((34, 32), [
        rect('w2', 1, 16, 32, 14, g='front', tone=0), rect('s4', 1, 8, 32, 10, g='top', tone=0),
        px(5, 20, ['TTTTTTTTTT..TTTTTTTTTT', '......................', '....DD..........DD....', '......................', 'TTTTTTTTTT..TTTTTTTTTT']),
        px(3, 5, ['tt.........', '.nnnnnnnnn.', '.tttttttttt']), px(4, 11, ['.WW.l...W.', 'l..WW.l..W'])]),
    'kit_topping': ((34, 32), [
        rect('s1', 1, 17, 32, 13, g='front', tone=0), rect('s3', 1, 8, 32, 11, g='top', tone=0),
        px(3, 9, ['dddddddddddddddddddddddddddd', 'drrrddccccddYYYYddggggddnnnd', 'drRrddcwccddYyYYddgeggddnand', 'drrrddccccddYYYYddggggddnnnd', 'dddddddddddddddddddddddddddd']),
        px(5, 21, ['dddddddddd..dddddddddd', '......................', '......................', 'dddddddddd..dddddddddd'])]),
    'kit_cutpass': ((34, 32), [
        rect('r1', 1, 16, 32, 14, g='front', tone=0), rect('w3', 1, 8, 32, 10, g='top', tone=0), rect('w4', 3, 10, 28, 5, g='board', tone=0, line=False),
        px(3, 18, ['wrwrwrwrwrwrwrwrwrwrwrwrwrwr', 'rwrwrwrwrwrwrwrwrwrwrwrwrwrw', 'wrwrwrwrwrwrwrwrwrwrwrwrwrwr']), px(27, 3, ['.lll.', 'lsmsl', 'lmdml', 'lsmsl', '.lll.', '..T..', '..T..'])]),
    'kit_woodoven': ((54, 82), [
        rect('s1', 20, 1, 14, 30, g='pipe', tone=0), rect('s2', 18, 9, 18, 3, g='ring', tone=0), rect('s2', 18, 20, 18, 3, g='ring2', tone=0),
        ell('w4', 27, 47, 25, 24, g='dome'), rect('r1', 1, 45, 52, 36, g='base', tone=0), rect('r2', 1, 43, 52, 5, g='edge', tone=0),
        *[px(3, 50 + 5 * i, ['DDDDD....' + ' ' * 0 + '.' * 30 + '....DDDDD']) for i in range(3)], *[px(3, 65 + 5 * i, ['DDDDDD' + '.' * 36 + 'DDDDDD']) for i in range(3)],
        ell('w0', 27, 47, 18, 16, g='arch'), ell('s0', 27, 48, 15, 13, g='mouth', form='flat'), rect('s0', 12, 47, 30, 9, g='mouth2', tone=0, line=False),
        rect('s2', 7, 56, 40, 4, g='sill', tone=0), rect('s0', 11, 64, 32, 14, g='store', tone=0),
        px(13, 66, ['.nnn..nnn..nnn..nnn..nnn..', 'ntttnntttnntttnntttnntttn.', 'ntTtnntTtnntTtnntTtnntTtn.', '.nnn..nnn..nnn..nnn..nnn..', '..nnn..nnn..nnn..nnn..nnn.', '.ntttnntttnntttnntttnntttn', '.ntTtnntTtnntTtnntTtnntTtn', '..nnn..nnn..nnn..nnn..nnn.', '.nnn..nnn..nnn..nnn..nnn..', 'ntTtnntTtnntTtnntTtnntTtn.'])]),
    'till_pizza': ((66, 44), [
        rect('r1', 1, 28, 64, 14, g='front', tone=0), rect('w3', 1, 21, 64, 9, g='top', tone=0),
        px(3, 32, ['DDDDDDDD.DDDDDDDD.DDDDDDDD.DDDDDDDD.DDDDDDDD.DDDDDDDD.DDDDD', '...........................................................', '...........................................................', '....DDDDDDDD.DDDDDDDD.DDDDDDDD.DDDDDDDD.DDDDDDDD.DDDDDDDD.D']),
        rect('s0', 8, 6, 20, 14, g='pos', tone=0), rect('b2', 10, 8, 16, 9, g='scr', tone=0, line=False), rect('s1', 15, 20, 6, 4, g='foot', tone=0),
        px(12, 10, ['ssssss..yyyy', '............', 'ssss....yyyy', '............', 'sssss..yyyyy']),
        rect('w4', 40, 18, 20, 5, g='x1', tone=0), rect('w4', 41, 13, 20, 5, g='x2', tone=0), rect('w4', 40, 8, 20, 5, g='x3', tone=0), px(46, 9, ['.rrrrr.', 'rrwrwrr'])]),
    'flour_rack': ((56, 26), [
        rect('w2', 1, 12, 54, 3, g='b1', tone=0), rect('w2', 1, 23, 54, 3, g='b2', tone=0),
        rect('s4', 4, 3, 9, 9, g='f1', tone=0), rect('s4', 15, 3, 9, 9, g='f2', tone=0), px(6, 6, ['yy.yy', '.yyy.', '..y..']), px(17, 6, ['yy.yy', '.yyy.', '..y..']),
        *[rect('r2', 29 + 8 * i, 4, 6, 8, g='c%d' % i, tone=0) for i in range(3)], *[px(30 + 8 * i, 6, ['wwww', 'wggw', 'wwww']) for i in range(3)],
        *[rect('g1' if i % 2 else 'y2', 5 + 8 * i, 16, 6, 7, g='d%d' % i, tone=0) for i in range(6)]]),
    'peel_rack': ((60, 34), [
        rect('w1', 1, 2, 58, 3, g='bar', tone=0),
        px(4, 5, ['....t..........t........T.......T.......', '....t..........t........T.......T.......', '....t..........t........T......lll......', '....t..........t........T.....l...l.....', '....t.........lll.......T.....l...l.....', '....t........lllll.....www.....lll......', '..nnnnn.....lllllll....www..............', '.nnnnnnn...lllllllll...www..............', '.nnnnnnnn..lslllllll...www..............',
                  'nnnannnnn..lslllllll....................', 'nnnannnnn..lllllllll....................', 'nnnnnnnnn..lllllllll....................', 'nnnnnnnnn..mmmmmmmmm....................', '.nnnnnnn................................', '.ttttttt................................'])]),
    'wood_pile': ((36, 40), [
        rect('s0', 1, 2, 3, 36, g='a', tone=0), rect('s0', 32, 2, 3, 36, g='b', tone=0), rect('s0', 1, 36, 34, 3, g='c', tone=0),
        *[ell('w2', 9 + 9 * (i % 3) + (4 if (i // 3) % 2 else 0) - (0 if (i // 3) % 2 else 0), 32 - 7 * (i // 3), 4, 4, g='l%d' % i) for i in range(12) if not ((i // 3) % 2 and i % 3 == 2)],
        *[px(8 + 9 * (i % 3) + (4 if (i // 3) % 2 else 0), 31 - 7 * (i // 3), ['aa', 'at']) for i in range(12) if not ((i // 3) % 2 and i % 3 == 2)]]),
    'garlic_braid': ((40, 28), [
        rect('w1', 1, 1, 38, 3, g='bar', tone=0),
        px(4, 4, ['...t.......G.......t....g....', '..waw.....RrR.....waw..ggg...', '.wwaaw...RrRrR...wwaaw.gGg...', '.waaaw..RrR.RrR..waaaw.ggg...', '..www....R...R....www..gGg...', '.wwaaw..RrR.RrR..wwaaw.ggg...', '.waaaw...R.R.R...waaaw..g....', '..www...RrR.RrR...www..ggg...', '.wwaaw...R...R...wwaaw.gGg...', '.waaaw..RrR.RrR..waaaw.ggg...', '..www....R...R....www...g....', '.wwaaw....R.R....wwaaw.......', '.waaaw...........waaaw.......', '..www.............www........'])]),
    'basil_pot': ((26, 36), [
        poly('r2', [[5, 22], [21, 22], [19, 35], [7, 35]], g='pot', form='cylinder'), rect('r3', 4, 20, 18, 4, g='rim', tone=0),
        ell('g1', 13, 14, 11, 8, g='l1'), ell('g2', 8, 11, 6, 5, g='l2'), ell('g2', 18, 10, 6, 5, g='l3'), ell('g3', 13, 7, 5, 5, g='l4'), px(8, 9, ['e....e...e', '..e....e..', '....e.....', '.e.....e..'])]),
    'soda_fridge': ((30, 54), [
        rect('g1', 1, 1, 28, 52, g='f', tone=0), rect('y3', 3, 3, 24, 7, g='sign', tone=0, line=False), rect('b0', 4, 12, 22, 34, g='glass', tone=0),
        px(7, 4, ['.gg...rr...gg...', 'gggg.rrrr.gggg..', 'gggg.rrrr.gggg..', '.gg...rr...gg...']),
        px(6, 14, ['.D..D..D..g..g..g.', '.D..D..D..g..g..g.', 'DDDDDDDDDgggggggggg'[:18], 'DrDDrDDrDgwggwggwg', 'DrDDrDDrDgwggwggwg', 'DDDDDDDDDggggggggg', 'llllllllllllllllll', '..................', '.y..y..y..T..T..T.', 'yyyyyyyyyTTTTTTTTT', 'ywyywyywyTaTTaTTaT', 'ywyywyywyTaTTaTTaT', 'yyyyyyyyyTTTTTTTTT', 'llllllllllllllllll', '..................', '.ss.ss.ss.oo.oo.oo'[:18], '.ww.ww.ww.ww.ww.ww'[:18], '.ss.ss.ss.oo.oo.oo'[:18], 'llllllllllllllllll'])]),
    'box_stack': ((30, 44), [
        *[rect('w4' if i % 2 else 'w3', 2 + (i * 5 % 3), 37 - 6 * i, 25, 6, g='b%d' % i, tone=0) for i in range(6)], px(8, 40, ['rrrr.rrrrrr']), px(9, 28, ['rrrr.rrrrrr']), px(9, 16, ['rrrr.rrrrrr'])]),
    'pizza_board': ((62, 30), [
        rect('w1', 1, 1, 60, 28, g='f', tone=0), rect('s0', 3, 3, 56, 24, g='b', tone=0, line=False),
        px(6, 5, ['...aaaaaa.......ccccccccccc......yyyy.....', '.aayyyyyyaa...............................', '.aYyrryyyyYa....wwwwwwww.........yyyy.....', 'aYyyrryyrryYa.............................', 'ayyyyyyyrryya...wwwwwwwwwwwwww...yyyy.....', 'ayrryyyyyyyya.............................', 'ayrryyrryyyya...wwwwwwwwww.......yyyy.....', 'aYyyyyrryyyYa.............................', '.aYyyyyyyrYa....pppppppp.........yyyy.....', '.aayyyyyyaa...............................', '...aaaaaa.......wwwwwwwwwwww.....yyyy.....'])]),
    'tomato_cans': ((44, 24), [
        rect('w2', 1, 20, 42, 3, g='b', tone=0), *[rect('r2', 3 + 10 * i, 9, 8, 11, g='c%d' % i, tone=0) for i in range(4)], *[px(4 + 10 * i, 12, ['wwwwww', 'wgrrgw', 'wrrrrw', 'wwwwww']) for i in range(4)],
        *[rect('r2', 8 + 10 * i, 1, 8, 8, g='e%d' % i, tone=0) for i in range(3)], *[px(9 + 10 * i, 3, ['wwwwww', 'wrrrrw', 'wwwwww']) for i in range(3)]]),
    # the burger shop
    'till_burger': ((66, 44), [
        rect('r2', 1, 28, 64, 14, g='front', tone=0), rect('s3', 1, 21, 64, 9, g='top', tone=0), rect('s2', 1, 33, 64, 3, g='line', tone=0, line=False),
        rect('s0', 6, 6, 20, 14, g='pos', tone=0), rect('b2', 8, 8, 16, 9, g='scr', tone=0, line=False), rect('s1', 13, 20, 6, 4, g='foot', tone=0),
        px(10, 10, ['ssssss..yyyy', '............', 'ssss....yyyy', '............', 'sssss..yyyyy']),
        rect('s1', 33, 19, 28, 6, g='rack', tone=0), *[rect('s4', 34 + 9 * i, 7, 8, 9, g='flag%d' % i, tone=0) for i in range(3)], *[px(37 + 9 * i, 16, ['d', 'd', 'd', 'd']) for i in range(3)],
        px(36, 9, ['.rr......rrr......rr..', '..r........r........r.', '..r......rrr.......rr.', '..r......r..........r.', '..r......rrr......rr..'])]),
    'table_booth': ((52, 36), [
        rect('r1', 1, 13, 6, 18, g='bl', tone=0), rect('r3', 1, 11, 6, 4, g='tl', tone=0), rect('r2', 1, 23, 15, 6, g='sl', tone=0), rect('s1', 3, 29, 9, 5, g='ll', tone=-1),
        rect('r1', 45, 13, 6, 18, g='br', tone=0), rect('r3', 45, 11, 6, 4, g='tr', tone=0), rect('r2', 36, 23, 15, 6, g='sr', tone=0), rect('s1', 40, 29, 9, 5, g='lr', tone=-1),
        rect('s1', 23, 22, 6, 12, g='leg', tone=-1), rect('s2', 13, 19, 26, 5, g='edge', tone=0), rect('s4', 13, 4, 26, 16, g='top', tone=0),
        px(15, 6, ['.rr', '.rr', 'rrr', 'rwr', 'rrr']), px(19, 7, ['yy.', 'yy.', 'yYy', 'yyy'])]),
    'kit_griddle': ((50, 36), [
        rect('s1', 1, 17, 48, 17, g='front', tone=0), rect('s3', 1, 5, 48, 3, g='back', tone=0), rect('s0', 1, 7, 48, 12, g='plate', tone=0), rect('s2', 1, 18, 48, 3, g='lip', tone=0),
        px(4, 24, ['dd....dd....dd....dd....dd....dd....dd....', 'dr....dr....dr....dr....dr....dr....dr....']), px(4, 29, ['#' * 42, 'mmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmm'])]),
    'kit_drawer': ((18, 36), [
        rect('s1', 1, 9, 16, 25, g='f', tone=0), rect('s3', 1, 5, 16, 6, g='t', tone=0), rect('s2', 3, 12, 12, 9, g='d1', tone=0), rect('s2', 3, 23, 12, 9, g='d2', tone=0),
        px(5, 15, ['oooooooo', 'rrrrrrrr']), px(6, 26, ['dddddd']), px(5, 6, ['r.y.g'])]),
    'kit_fries': ((18, 36), [
        rect('s1', 1, 16, 16, 18, g='front', tone=0), rect('s2', 1, 6, 16, 12, g='top', tone=0), rect('y1', 3, 9, 12, 7, g='oil', tone=0), rect('s3', 1, 2, 16, 6, g='hood', tone=0),
        px(4, 4, ['g.r.....yy']), px(4, 21, ['rrrrrrrrrr', 'ryryryryry', 'ryryryryry', 'rrrrrrrrrr']), px(4, 29, ['dddddddddd'])]),
    'kit_stack': ((34, 32), [
        rect('r2', 1, 16, 32, 14, g='front', tone=0), rect('s2', 1, 21, 32, 3, g='line', tone=0, line=False), rect('s3', 1, 7, 32, 11, g='top', tone=0),
        px(3, 8, ['dddddddddddddddddddddddddddd', 'dggeedrrrrdyyyydnnnndoooodvd', 'degggdrorrdyyyydgeggdoroodwd', 'dddddddddddddddddddddddddddd'])]),
    'kit_tray': ((34, 30), [
        rect('r2', 1, 14, 32, 14, g='front', tone=0), rect('s2', 1, 19, 32, 3, g='line', tone=0, line=False), rect('s4', 1, 6, 32, 10, g='top', tone=0),
        px(27, 1, ['.www', 'wwwl', 'wrwl', 'wwwl', 'wrwl', 'wwwl'])]),
    'tray_return': ((18, 44), [
        rect('r1', 1, 1, 16, 41, g='f', tone=0), rect('s4', 3, 3, 12, 6, g='sign', tone=0, line=False), rect('s0', 3, 11, 12, 19, g='hole', tone=0), rect('r2', 3, 32, 12, 9, g='door', tone=0),
        px(5, 4, ['.g.....g', 'ggg...gg', '.g.ggg.g', '...g....'][:4]), px(6, 35, ['wwwwww', '.wwww.'])]),
    'bun_rack': ((60, 28), [
        rect('s1', 1, 12, 58, 3, g='b1', tone=0), rect('s1', 1, 25, 58, 2, g='b2', tone=0),
        *[ell('y1', 8 + 13 * i, 9, 5, 4, g='u%d' % i) for i in range(4)], *[ell('y1', 12 + 13 * i, 22, 5, 4, g='v%d' % i) for i in range(4)],
        *[px(6 + 13 * i, 7, ['c..c', '..c.']) for i in range(4)]]),
    'order_rail': ((124, 40), [
        rect('s2', 1, 2, 122, 8, g='hood', tone=0), rect('s3', 1, 9, 122, 4, g='lip', tone=0), rect('s1', 6, 17, 112, 3, g='rail', tone=0),
        *[rect('s4', 10 + 15 * i, 19, 9, 13 + (i * 7 % 3) * 2, g='s%d' % i, tone=0) for i in range(7)],
        *[px(12 + 15 * i, 22, [('dddd.', 'rrr..', 'ddddd', 'gg...', 'ddd..')[(i + j) % 5] if j % 2 == 0 else '.....' for j in range(9)]) for i in range(7)]]),
    'globe_lamp': ((16, 26), [
        px(7, 0, ['d'] * 13), rect('s1', 5, 11, 6, 3, g='cap', tone=0), ell('y3', 8, 18, 6, 6, g='g')]),
    'burger_sign': ((46, 30), [
        rect('r1', 1, 1, 44, 28, g='f', tone=0), rect('b0', 3, 3, 40, 24, g='b', tone=0, line=False),
        px(13, 5, ['....yyyyyyyyyy....', '..yy..........yy..', '.y...c...c...c..y.', '.y..............y.', '.yyyyyyyyyyyyyyyy.', '..................', 'gggggggggggggggggg', 'g..g..g..g..g..g..', '..................', '.rrrrrrrrrrrrrrrr.', '.r..............r.', '.rrrrrrrrrrrrrrrr.', '..................', '.yyyyyyyyyyyyyyyy.', '.y..............y.', '..yyyyyyyyyyyyyy..'])]),
    'jukebox': ((32, 52), [
        ell('w1', 16, 15, 15, 14, g='body'), rect('w1', 1, 15, 30, 35, g='body', tone=0), ell('y2', 16, 15, 11, 10, g='arch'), rect('b0', 6, 14, 20, 11, g='win', tone=0),
        px(9, 16, ['.ddd...ddd...d', 'dddd..dddd..dd', 'ddrdd.ddydd.dd', 'dddd..dddd..dd', '.ddd...ddd...d']), rect('s2', 5, 27, 22, 5, g='keys', tone=0), px(7, 29, ['r.r.y.y.g.g.b.b.b.']),
        px(6, 35, ['rr..yyyyyyyy..rr', 'rr..y.y..y.y..rr', 'rr..y..yy..y..rr', 'rr..y..yy..y..rr', 'rr..y.y..y.y..rr', 'rr..yyyyyyyy..rr', 'rr............rr', 'rr............rr'])]),
    'drink_fountain': ((34, 54), [
        rect('s1', 1, 30, 32, 22, g='base', tone=0), rect('s3', 1, 26, 32, 6, g='top', tone=0), rect('r2', 3, 3, 28, 24, g='body', tone=0), rect('s4', 5, 5, 24, 6, g='sign', tone=0, line=False), rect('s0', 5, 14, 24, 12, g='bay', tone=0),
        px(7, 6, ['.dd...yy...oo...gg..', 'dddd.yyyy.oooo.gggg.', 'dddd.yyyy.oooo.gggg.', '.dd...yy...oo...gg..']), px(8, 15, ['m....m....m....m', 'm....m....m....m', '................', '.....ww.........', '....wwww........', '....wDDw........', '....wDDw........', '.....ww.........']),
        px(4, 36, ['ww.ww.ww.ww.ww.ww.ww.ww.ww', 'll.ll.ll.ll.ll.ll.ll.ll.ll'])]),
    'cactus': ((20, 40), [
        rect('r2', 4, 27, 12, 11, g='pot', tone=0), rect('r3', 3, 25, 14, 4, g='rim', tone=0), rect('g2', 7, 5, 6, 21, g='c', tone=0), rect('g2', 2, 11, 5, 4, g='a1', tone=0), rect('g2', 1, 7, 4, 7, g='a1', tone=0), rect('g2', 13, 14, 5, 4, g='a2', tone=0), rect('g2', 15, 9, 4, 8, g='a2', tone=0), px(8, 3, ['.pp.', 'pppp'])]),
    # the tteokbokki shop
    'till_tteok': ((66, 40), [
        rect('g2', 1, 24, 64, 14, g='front', tone=0), rect('s3', 1, 17, 64, 9, g='top', tone=0), rect('g1', 1, 30, 64, 2, g='line', tone=0, line=False),
        rect('s0', 6, 3, 18, 13, g='pos', tone=0), rect('b2', 8, 5, 14, 8, g='scr', tone=0, line=False), px(10, 7, ['ssssss.yyy', '..........', 'ssss...yyy', '..........']), rect('s1', 12, 16, 6, 4, g='foot', tone=0),
        rect('s2', 33, 9, 9, 12, g='tin', tone=0), px(34, 2, ['n..n..n', 'n.nn..n', 'nn.n.nn', '.n.nnn.', '.nnnn..', 'n.n.nn.', 'nnnnnnn']),
        rect('s4', 48, 7, 6, 14, g='c1', tone=0), rect('s4', 56, 11, 6, 10, g='c2', tone=0), px(49, 9, ['rrrr', '....', '....', 'rrrr', '....', '....', 'rrrr']), px(57, 13, ['rrrr', '....', '....', 'rrrr'])]),
    'table_steel': ((52, 36), [
        ell('r2', 7, 24, 6, 4, g='sl'), rect('r1', 4, 27, 6, 7, g='ll', tone=-1), ell('r2', 45, 24, 6, 4, g='sr'), rect('r1', 42, 27, 6, 7, g='lr', tone=-1),
        rect('s1', 23, 22, 6, 12, g='leg', tone=-1), rect('s1', 13, 19, 26, 5, g='edge', tone=0), rect('s3', 13, 4, 26, 16, g='top', tone=0),
        px(15, 6, ['ww.........', '...www.....']), px(33, 5, ['.nn', 'nNn', 'RRR', 'RRR']), px(15, 14, ['llllll', 'llllll'])]),
    'kit_tteokpan': ((34, 34), [
        rect('g2', 1, 18, 32, 14, g='front', tone=0), rect('g1', 1, 24, 32, 2, g='line', tone=0, line=False), rect('s2', 1, 5, 32, 14, g='rim', tone=0), rect('s0', 3, 7, 28, 10, g='pan', tone=0), px(5, 28, ['.r..r..r..r..r..r..r..r.', 'ryrryrryrryrryrryrryrryr'])]),
    'kit_oden': ((34, 42), [
        rect('g2', 1, 26, 32, 14, g='front', tone=0), rect('g1', 1, 32, 32, 2, g='line', tone=0, line=False), rect('s2', 1, 13, 32, 14, g='rim', tone=0), rect('w3', 3, 15, 28, 9, g='soup', tone=0),
        px(4, 3, ['n.....n......n.....n.....', 'n.....n......n.....n.....', 'n.....n......n.....n.....', 'n..n..n...n..n..n..n...n.', 'n..n..n...n..n..n..n...n.', 'n..n..n...n..n..n..n...n.', 'n..n..n...n..n..n..n...n.', 'nn.n..nn..n..nn.n..nn..n.', 'aa.n..aa..n..aa.n..aa..n.', 'nn.nn.nn..nn.nn.nn.nn..nn', 'aa.aa.aa..aa.aa.aa.aa..aa', 'tt.nn.tt..nn.tt.nn.tt..nn', 'nn.aa.nn..aa.nn.aa.nn..aa', 'aa.tt.aa..tt.aa.tt.aa..tt', '...nn.....nn....nn.....nn', '...aa.....aa....aa.....aa']),
        px(6, 20, ['.gg......gg.......gg'])]),
    'kit_steamer': ((18, 38), [
        rect('s1', 1, 18, 16, 18, g='front', tone=0), rect('s2', 1, 12, 16, 8, g='top', tone=0), rect('s3', 3, 6, 12, 9, g='pot', tone=0), rect('s2', 2, 4, 14, 3, g='lid', tone=0), rect('r2', 7, 1, 4, 3, g='knob', tone=0), px(4, 24, ['mmmmmmmmmm', '..........', 'dddddddddd']), px(7, 31, ['r..y'])]),
    'kit_frypot': ((18, 36), [
        rect('s1', 1, 16, 16, 18, g='front', tone=0), rect('s2', 1, 6, 16, 12, g='top', tone=0), rect('y1', 3, 9, 12, 7, g='oil', tone=0), rect('s3', 1, 2, 16, 6, g='hood', tone=0),
        px(4, 4, ['g.r.....yy']), px(4, 22, ['dddddddddd', '..........', 'mmmmmmmmmm', '..........', 'mmmmmmmmmm'])]),
    'stand_shelf': ((66, 32), [
        rect('w1', 4, 14, 4, 16, g='l1', tone=-1), rect('w1', 58, 14, 4, 16, g='l2', tone=-1), rect('w1', 31, 14, 4, 16, g='l3', tone=-1), rect('w2', 1, 12, 64, 6, g='edge', tone=0), rect('w4', 1, 5, 64, 9, g='top', tone=0),
        rect('s4', 55, 1, 6, 9, g='cups', tone=0), px(56, 3, ['rrrr', '....', 'rrrr']), px(4, 3, ['.n.n.', '.nnn.', 'RRRRR', 'RrRRR', 'RRRRR', 'RRRRR'])]),
    'ladle_rack': ((56, 26), [
        rect('s1', 1, 3, 54, 3, g='bar', tone=0), *[px(6 + 9 * i, 6, ['.m.', '.m.', '.m.', '.m.', '.m.', 'mmm' if i % 2 else 'lll', 'lll', 'lll' if i % 2 else 'mlm', '.l.' if i % 3 else 'lll']) for i in range(6)], px(4, 1, ['m....m....m....m....m....m....m....m....m....m'])]),
    'sauce_shelf': ((124, 34), [
        rect('s2', 1, 12, 122, 3, g='b1', tone=0), rect('s2', 1, 29, 122, 3, g='b2', tone=0),
        *[rect('r2' if i % 3 else 'r1', 4 + 15 * i, 2, 11, 10, g='t%d' % i, tone=0) for i in range(8)], *[px(6 + 15 * i, 5, ['wwwwwww', 'wrrrrrw', 'wwwwwww']) for i in range(8)],
        *[rect('s3' if i % 2 else 'y2', 5 + 13 * i, 20, 8, 9, g='j%d' % i, tone=0) for i in range(9)], *[px(6 + 13 * i, 18, ['dddddd']) for i in range(9)]]),
    'note_wall': ((58, 34), [
        *[rect(c, x, y, w, h, g='n%d' % i, tone=0) for i, (c, x, y, w, h) in enumerate([('y3', 2, 2, 11, 10), ('s4', 16, 5, 12, 9), ('r3', 31, 1, 10, 11), ('b3', 44, 4, 12, 10), ('s4', 4, 16, 12, 11), ('g3', 19, 18, 11, 10), ('y3', 33, 15, 12, 11), ('s4', 47, 18, 9, 12)])],
        px(4, 5, ['dddddd', '......', 'dddd..', '......']), px(18, 8, ['dddddddd', '........', 'ddddd...']), px(33, 4, ['.R.R..', 'RRRRR.', '.RRR..', '..R...']), px(46, 7, ['dddddddd', '........', 'dddddd..']), px(6, 19, ['dddddddd', '........', 'dddd....', '........', 'dddddd..']), px(21, 21, ['d..d...', '.......', 'd...d..', '.ddd...']), px(35, 18, ['dddddd..', '........', 'dddddddd']), px(49, 21, ['ddddd', '.....', 'ddd..', '.....', 'dddd.'])]),
    'hand_menu': ((46, 32), [
        rect('w2', 1, 1, 44, 30, g='f', tone=0), rect('y3', 3, 3, 40, 26, g='b', tone=0, line=False),
        px(6, 6, ['RRRRRRRRRR.....dddddddddd.....dddd', '..................................', '..................................', 'RRRRRRR........dddddddd.......dddd', '..................................', '..................................', 'RRRRRRRRR......ddddddddddd....dddd', '..................................', '..................................', 'RRRRRR.........ddddddd........dddd', '..................................', '..................................', '...R.R............................', '..RRRRR.......ddddddddddddddd.....', '...RRR............................', '....R.........ddddddddddd.........'])]),
    'wall_fan': ((26, 34), [
        ell('s2', 13, 12, 11, 11, g='cage'), ell('b3', 13, 12, 9, 9, g='in'), px(6, 5, ['.....ww..www..', '.....www.www..', '......ww.ww...', 'www....wwl....', 'wwwwww.rr.....', '..wwww.rrwwww.', '......lww.wwww', '.....lww...www', '....www.......', '....www.......', '....ww........']), rect('s1', 11, 22, 4, 10, g='arm', tone=0), rect('s2', 8, 30, 10, 3, g='foot', tone=0)]),
    'scallion_can': ((18, 34), [
        rect('s2', 3, 20, 12, 13, g='can', tone=0), rect('r2', 3, 23, 12, 6, g='lab', tone=0, line=False), px(3, 1, ['.g....g...e.', '.gg...g..ee.', '.eg..eg..e..', '..g..eg.gg..', '..gg.eg.g...', '...g.gg.g.g.', '.g.gegggg.g.', '.gg.gege.gg.', '..geggegeg..', '...gegegg...', '...wewewe...', '...wwewew...', '...wwwwww...', '...wwwwww...', '...wwwwww...', '...nwnwnw...', '...nnnnnn...', '..TTTTTTTT..', '..TDTTDTTT..'])]),
    'barley_tank': ((24, 48), [
        rect('w2', 3, 28, 18, 18, g='st', tone=0), rect('w3', 1, 26, 22, 4, g='tp', tone=0), rect('s3', 5, 6, 14, 21, g='tank', tone=0), rect('s1', 7, 2, 10, 5, g='lid', tone=0), rect('w2', 7, 13, 6, 9, g='tea', tone=0, line=False), px(15, 21, ['rrr', '.dd']), px(6, 33, ['ssss..ssss', 'swws..swws', 'swws..swws', '.ss....ss.'])]),
    'ice_box': ((38, 40), [
        rect('r2', 1, 12, 36, 26, g='f', tone=0), rect('s3', 1, 6, 36, 9, g='t', tone=0), rect('s1', 4, 3, 14, 5, g='d1', tone=0), rect('s1', 20, 3, 14, 5, g='d2', tone=0),
        px(8, 18, ['..wwww....www......www..', '.wpppww..wyyyw....wgggw.', '.wpppww..wyyyw....wgggw.', '.wppppw..wyyyw....wgggw.', '.wppppw..wyyyw....wgggw.', '.wppppw..wyyyw....wgggw.', '.wwwwww..wwwww....wwwww.', '...tt......t........t...', '...tt......t........t...', '...tt......t........t...'])]),
    # the electronics shop
    'till_tech': ((60, 40), [
        rect('s3', 2, 15, 56, 23, g='front', tone=0), rect('b0', 2, 33, 56, 5, g='kick', tone=-1), rect('b2', 2, 30, 56, 2, g='glow', tone=0, line=False), rect('s4', 1, 10, 58, 7, g='top', tone=0),
        rect('s0', 7, 1, 19, 11, g='pos', tone=0), px(9, 3, ['NNNNNNNNNNNNNNN', 'NssssssNNNggggN', 'NNNNNNNNNNNNNNN', 'NsssNNNNNNggggN', 'NNNNNNNNNNNNNNN', 'NNNNNNNNNNNNNNN']),
        rect('s0', 36, 8, 13, 5, g='scan', tone=0), px(38, 10, ['rrrrrrrrr']), px(6, 21, ['..bbbb......bbbbbb......bb..bb......bbbbb.....', '.b....b.....b....b.....b..bb..b.....b...bbb...', '.b....b.....b....b.....b......b.....b...b.b...', '.bb..bb.....b....b......b....b......b...bbb...', '.bb..bb.....bbbbbb.......bbbb.......bbbbb.....'])]),
    'stock_rack': ((72, 44), [
        rect('s1', 1, 1, 3, 42, g='a', tone=0), rect('s1', 34, 1, 3, 42, g='m', tone=0), rect('s1', 68, 1, 3, 42, g='b', tone=0), *[rect('s2', 1, 13 + 14 * i, 70, 3, g='l%d' % i, tone=0) for i in range(3)],
        rect('w3', 6, 4, 11, 9, g='b0', tone=0), rect('w2', 18, 6, 9, 7, g='b1', tone=0), rect('w3', 40, 3, 13, 10, g='b2', tone=0), rect('b1', 55, 6, 11, 7, g='b3', tone=0),
        rect('s3', 6, 19, 8, 8, g='b4', tone=0), rect('s3', 15, 19, 8, 8, g='b5', tone=0), rect('w3', 24, 18, 9, 9, g='b6', tone=0), rect('w2', 40, 18, 12, 9, g='b7', tone=0), rect('w3', 54, 19, 12, 8, g='b8', tone=0),
        rect('w2', 6, 31, 14, 10, g='b9', tone=0), rect('g1', 22, 33, 11, 8, g='b10', tone=0), rect('w3', 40, 32, 11, 9, g='b11', tone=0), rect('w3', 53, 31, 13, 10, g='b12', tone=0),
        px(9, 6, ['DDD', '...', 'DDD']), px(45, 6, ['aaa', 'aaa', 'aaa']), px(11, 34, ['aaa', 'aaa', 'aaa']), px(57, 34, ['DDDD', '....', 'DDDD'])]),
    'office_desk': ((60, 42), [
        rect('s1', 3, 20, 54, 20, g='front', tone=0), rect('s0', 7, 25, 15, 15, g='hole', tone=-1), rect('s3', 1, 15, 58, 7, g='top', tone=0), rect('s2', 38, 26, 16, 5, g='d1', tone=0), rect('s2', 38, 33, 16, 5, g='d2', tone=0), px(44, 28, ['dddd']), px(44, 35, ['dddd']),
        rect('s0', 18, 0, 25, 16, g='mon', tone=0), rect('b1', 20, 2, 21, 11, g='scr', tone=0), px(22, 4, ['sssssss....yyyy', '...............', 'sssss.....yyyyy', '...............', 'sssssss..yyyyyy']),
        rect('s2', 18, 17, 20, 3, g='kb', tone=1), rect('w3', 47, 9, 8, 8, g='parcel', tone=0), px(50, 10, ['aa', 'aa', 'aa'])]),
    'peg_board': ((68, 24), [
        rect('s2', 1, 1, 66, 22, g='b', tone=0), px(4, 3, ['m...m...m...m...m...m...m...m...m...m...m...m...m...m...m...']),
        px(5, 5, ['...NNNN.....RRRR......#......#......#.....www.....', '..N....N...R....R....###....###....###...w...w....', '..N....N...R....R...#...#..b...b..r...r..w...w....', '..N....N...R....R...#...#..b...b..r...r..w...w....', '.NNN..NNN.RRR..RRR..#...#..b...b..r...r...www.....', '.NNN..NNN.RRR..RRR..#...#..b...b..r...r....w......', '.NNN..NNN.RRR..RRR..#...#..b...b..r...r....w......', '.NN....NN.RR....RR..#...#..b...b..r...r....w......', '.....................###....bbb....rrr.....w......', '.....................###....bbb....rrr....www.....'])]),
    'demo_screen': ((52, 26), [
        rect('ink', 1, 1, 50, 24, g='f', tone=0), rect('b1', 3, 3, 46, 19, g='scr', tone=0, line=False),
        px(6, 6, ['ssssssss................', '..............yyyy......', 'ssssss......yyyyyyyy....', '...........yyy....yyy...', 'ssss.......yy......yy...', '..........oyyo....oyyo..', 'sssssss...oooo....oooo..', '..........oooo....oooo..', '..........ooo......ooo..'])]),
    'charge_locker': ((28, 50), [
        rect('b0', 1, 1, 26, 48, g='f', tone=0), rect('y2', 3, 3, 22, 7, g='sign', tone=0), px(8, 4, ['...##.......', '..##..######', '.####.#....#', '..##..######', '.##.........']),
        *[rect('s2', 3 + 11 * (i % 2), 12 + 9 * (i // 2), 10, 8, g='d%d' % i, tone=0) for i in range(8)], *[px(5 + 11 * (i % 2), 15 + 9 * (i // 2), ['g....d' if i in (0, 3, 6) else 'r....d']) for i in range(8)]]),
    'case_spinner': ((26, 50), [
        rect('s0', 11, 3, 4, 42, g='pole', tone=0), rect('s0', 4, 44, 18, 4, g='foot', tone=0), rect('s2', 2, 2, 22, 3, g='cap', tone=0),
        *[rect(c, 3 + 7 * (i % 3), 7 + 12 * (i // 3), 6, 10, g='c%d' % i, tone=0) for i, c in enumerate(['r2', 'b2', 'y2', 'g2', 's3', 'v2', 'b1', 'r3', 's0'])]]),
    'battery_box': ((28, 34), [
        rect('g1', 2, 8, 24, 25, g='b', tone=0), rect('g2', 1, 4, 26, 6, g='lid', tone=0), rect('ink', 8, 6, 12, 2, g='slot', tone=0, line=False),
        rect('s3', 6, 14, 16, 14, g='label', tone=0), px(9, 16, ['...##.....', '.########.', '.#..ee..#.', '.#.eeee.#.', '.#..ee..#.', '.#..ee..#.', '.########.'])]),
    'snake_plant': ((24, 46), [
        px(3, 2, ['.......e..........', '......eGe.....e...', '......eGe....eGe..', '..e...eGe....eGe..', '.eGe..eGge...eGe..', '.eGe..eGge..eGge..', '.eGge.eGge..eGge..', '..eGe.egGe..egGe..', '..eGe.eGge.eGge...', '..egGeeGge.eGge...', '..eGgeeGge.egGe...', '...eGeegGeeGge....', '...eGgeGgeeGge....', '...egGeGgeegGe....', '...eGgegGeGge.....', '....eGeGgeGge.....', '....egGGgegGe.....', '....eGgGgeGg......', '.....eGgGeGg......', '.....eGgGGg.......', '.....egGgGg.......', '......GgGGg.......']),
        poly('s1', [[4, 25], [20, 25], [18, 44], [6, 44]], g='pot', form='cylinder'), rect('s2', 3, 23, 18, 4, g='rim', tone=0)]),
    # fixed scenery
    'fridge': ((26, 50), [
        rect('s3', 1, 1, 24, 48, g='f', tone=0), rect('b2', 4, 9, 18, 34, g='glass', tone=0), rect('r2', 3, 3, 20, 4, g='sign', tone=0),
        px(5, 11, ['rr.yy.gg.rr.yy', 'rr.yy.gg.rr.yy', 'rr.yy.gg.rr.yy', 'rr.yy.gg.rr.yy', 'wwwwwwwwwwwwwwww', '..............', 'gg.pp.rr.gg.pp', 'gg.pp.rr.gg.pp', 'gg.pp.rr.gg.pp', 'gg.pp.rr.gg.pp', 'wwwwwwwwwwwwwwww', '..............', 'yy.rr.pp.yy.rr', 'yy.rr.pp.yy.rr', 'yy.rr.pp.yy.rr', 'yy.rr.pp.yy.rr', 'wwwwwwwwwwwwwwww'])]),
    'crates': ((28, 40), [
        rect('w2', 3, 4, 20, 16, g='c1', tone=0), px(5, 8, ['DDDDDDDDDDDDDDDD', '................', '................', '................', 'DDDDDDDDDDDDDDDD']),
        rect('w3', 1, 20, 26, 19, g='c2', tone=0), px(4, 25, ['TTTTTTTTTTTTTTTTTTTT', '....................', '....................', '....................', '....................', 'TTTTTTTTTTTTTTTTTTTT'])]),
    'window': ((44, 22), [
        rect('w2', 1, 1, 42, 20, g='f', tone=0), rect('b3', 4, 4, 17, 13, g='g1', tone=0), rect('b3', 23, 4, 17, 13, g='g2', tone=0),
        px(6, 6, ['....ww', '...ww.', '..ww..', '.ww...']), px(25, 6, ['....ww', '...ww.', '..ww..', '.ww...'])]),
    'wall_shelf': ((44, 20), [
        rect('w3', 1, 14, 42, 4, g='b', tone=0),
        ell('g2', 7, 6, 5, 5, g='p1'), rect('r2', 4, 9, 7, 5, g='p2', tone=0), rect('b2', 14, 4, 5, 10, g='k1', tone=0), rect('y2', 19, 6, 4, 8, g='k2', tone=0), rect('r2', 23, 3, 5, 11, g='k3', tone=0),
        rect('s3', 31, 6, 9, 8, g='m', tone=0), px(33, 8, ['p..p', 'pppp', '.pp.'])]),
    'clock': ((16, 16), [ell('w2', 8, 8, 7, 7, g='r'), ell('s3', 8, 8, 5, 5, g='f', form='flat', line=False), px(8, 5, ['#..', '#..', '#..', '###'])]),
    'poster': ((18, 22), [rect('s3', 1, 1, 16, 20, g='p', tone=1), px(3, 3, ['rrrrrrrrrrrr', 'rrrrrrrrrrrr', '............', '...yyyyyy...', '..yy#yy#yy..', '..yyyyyyyy..', '..yy####yy..', '...yyyyyy...', '............', '.BBBBBBBBBB.', '............', '.BBBBBB.....'])]),
    'tree': ((38, 50), [
        rect('w1', 16, 34, 6, 14, g='t', form='cylinder'), ell('g1', 19, 24, 15, 11, g='c', contrast=.8), ell('g2', 12, 17, 9, 9, g='c', contrast=.8), ell('g2', 26, 17, 9, 9, g='c', contrast=.8), ell('g2', 19, 11, 10, 9, g='c', contrast=.8),
        px(10, 12, ['ee...', '.ee..']), px(22, 8, ['ee.', '.e.']), px(25, 21, ['ee.', '.e.'])]),
    'street_lamp': ((14, 48), [rect('s0', 6, 12, 3, 34, g='p', tone=0), rect('s0', 3, 44, 9, 3, g='b', tone=0), rect('y3', 3, 3, 9, 9, g='l', tone=0), rect('s0', 2, 1, 11, 3, g='h', tone=0)]),
}


def props():
    with tempfile.TemporaryDirectory() as tmp:
        pal = os.path.join(tmp, 'recsoc.json')
        json.dump(dict(id='recsoc', name='recsoc', colors=[dict(name=k, hex=v) for k, v in PAL.items()], ramps={}), open(pal, 'w'))
        for name, (size, shapes) in PROPS.items():
            sc = os.path.join(tmp, name + '.json')
            json.dump(dict(name=name, size=list(size), palette=pal, shapes=shapes), open(sc, 'w'))
            r = subprocess.run([sys.executable, DOT, 'render', sc, '--out', tmp], capture_output=True, text=True, encoding='utf-8', errors='replace', env={**os.environ, 'PYTHONIOENCODING': 'utf-8', 'PYTHONDONTWRITEBYTECODE': '1'})
            if r.returncode:
                sys.exit('%s: %s' % (name, r.stderr or r.stdout))
            Image.open(os.path.join(tmp, name + '.png')).convert('RGBA').save(os.path.join(OUT, 'prop_%s.png' % name))


# --- buildings and tiles ---------------------------------------------------------
def building(name, w, wall, roof, awning, floors=1):
    h = 62
    im = Image.new('RGBA', (w, h))
    d = ImageDraw.Draw(im)
    R = lambda x0, y0, x1, y1, c: d.rectangle([x0, y0, x1, y1], fill=rgba(c))
    R(0, 6, w - 1, h - 1, 'ink'); R(1, 7, w - 2, h - 2, wall[1]); R(1, 7, 3, h - 2, wall[2]); R(w - 4, 7, w - 2, h - 2, wall[0])
    for yy in range(14, h - 24, 6):
        for xx in range(5 + (yy // 6 % 2) * 7, w - 8, 14):
            R(xx, yy, xx + 4, yy, wall[0])
    R(0, 2, w - 1, 9, 'ink'); R(1, 3, w - 2, 5, roof[2]); R(1, 6, w - 2, 8, roof[1])
    for xx in range(8, w - 14, 22):  # upstairs windows
        R(xx, 14, xx + 12, 25, 'ink'); R(xx + 1, 15, xx + 11, 24, 'b2'); R(xx + 1, 15, xx + 5, 18, 'b3'); R(xx + 6, 15, xx + 6, 24, 's3'); R(xx - 1, 26, xx + 13, 27, 's3')
    # striped awning
    for i, xx in enumerate(range(3, w - 3, 6)):
        c = awning if i % 2 == 0 else ('s2', 's3', 's4')
        x1 = min(xx + 5, w - 4)
        R(xx, 32, x1, 37, c[1]); R(xx, 32, x1, 33, c[2]); R(xx, 38, x1, 39, c[0])
    d.line([2, 31, w - 3, 31], fill=rgba('ink')); d.line([3, 40, w - 4, 40], fill=rgba('ink'))
    # shop window + door
    R(6, 42, w - 26, h - 5, 'ink'); R(7, 43, w - 27, h - 6, 'b2'); R(7, 43, w // 2 - 8, 47, 'b3')
    for i, xx in enumerate(range(10, w - 34, 9)):
        c = ('r2', 'y2', 'g2', 'p2')[i % 4]
        R(xx, h - 12, xx + 5, h - 6, c); R(xx, h - 12, xx + 5, h - 11, 's4')
    R(w - 21, 42, w - 8, h - 2, 'ink'); R(w - 20, 43, w - 9, h - 2, 'w1'); R(w - 18, 45, w - 11, 52, 'b3'); R(w - 11, 54, w - 11, 55, 'y2')
    im.save(os.path.join(OUT, 'bld_%s.png' % name))


def tile(name, base, fn, size=32):
    im = Image.new('RGBA', (size, size), rgba(base) if isinstance(base, str) else base)
    fn(ImageDraw.Draw(im))
    im.save(os.path.join(OUT, 'tile_%s.png' % name))


def hx(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) + (255,)


def tiles():
    def checker(a, b, hi, lo):
        def f(d):
            for i in range(2):
                for j in range(2):
                    x, y = i * 16, j * 16
                    d.rectangle([x, y, x + 15, y + 15], fill=hx(a if (i + j) % 2 == 0 else b))
                    d.line([x, y, x + 14, y], fill=hx(hi)); d.line([x, y, x, y + 14], fill=hx(hi))
                    d.line([x, y + 15, x + 15, y + 15], fill=hx(lo)); d.line([x + 15, y, x + 15, y + 15], fill=hx(lo))
        return f

    def planks(d):
        cols = ['#d99d60', '#dca166', '#d69a5c', '#daa064']
        for r in range(4):
            y = r * 8
            d.rectangle([0, y, 31, y + 7], fill=hx(cols[r])); d.line([0, y, 31, y], fill=hx('#e4ad6f')); d.line([0, y + 7, 31, y + 7], fill=hx('#c4864a'))
            sx = (r * 13 + 5) % 32
            d.line([sx, y + 1, sx, y + 6], fill=hx('#c4864a')); d.line([(sx + 9) % 32, y + 3, (sx + 9) % 32 + 5, y + 3], fill=hx('#d29152')); d.line([(sx + 19) % 32, y + 5, (sx + 19) % 32 + 4, y + 5], fill=hx('#d29152'))

    tile('warm_oak', 'w3', planks)
    tile('terrazzo_cream', 'w4', checker('#f6e6c8', '#efd9b4', '#fff4dd', '#dcc094'))
    tile('cyber_cyan', 'b3', checker('#bfe6f2', '#a3d6ea', '#e2f7fb', '#7fbbd6'))
    tile('vintage_checker', 'w4', checker('#f7ead0', '#d9705a', '#fbf3e2', '#b8553f'))

    def paving(d):
        for r in range(2):
            for c in range(3):
                x, y = c * 12 - r * 6, r * 9
                d.rectangle([x, y, x + 10, y + 7], fill=hx('#d9c7ae')); d.line([x, y, x + 10, y], fill=hx('#ecdfca'))
    tile('sidewalk', hx('#b8a48c'), paving, 36)
    im = Image.open(os.path.join(OUT, 'tile_sidewalk.png')).crop((0, 0, 24, 18)); im.save(os.path.join(OUT, 'tile_sidewalk.png'))

    def road(d):
        d.rectangle([0, 0, 31, 1], fill=hx('#5b5b70')); d.rectangle([6, 9, 21, 10], fill=hx('#f3ecd2'))
        for x, y in ((3, 5), (17, 15), (27, 6), (11, 17), (24, 13)):
            d.point((x, y), fill=hx('#6c6c82'))
    tile('road', hx('#7b7b90'), road)

    def wall(d):
        d.rectangle([0, 0, 31, 31], fill=hx('#f3dfae'))
        for x in range(0, 32, 8):
            d.rectangle([x, 0, x + 3, 31], fill=hx('#f9eac4'))
        d.rectangle([0, 0, 31, 1], fill=hx('#c99f63'))
        d.rectangle([0, 20, 31, 27], fill=rgba('w2')); d.rectangle([0, 20, 31, 21], fill=rgba('w4')); d.rectangle([0, 27, 31, 27], fill=rgba('w0'))
        for x in range(0, 32, 16):
            d.line([x, 22, x, 26], fill=rgba('w1'))
    tile('wall', 'w4', wall)

    # the chicken shop: cream wall over dark boards, white tiles behind the stove, slate floor, reddish boards in front
    def pub_wall(d):
        d.rectangle([0, 0, 31, 31], fill=hx('#f4e2b8')); d.rectangle([0, 0, 31, 1], fill=hx('#c99f63'))
        d.rectangle([0, 13, 31, 27], fill=rgba('w1')); d.rectangle([0, 12, 31, 13], fill=rgba('w3')); d.rectangle([0, 27, 31, 27], fill=rgba('w0'))
        for x in range(0, 32, 8):
            d.line([x, 14, x, 26], fill=rgba('w0')); d.line([x + 1, 14, x + 1, 26], fill=hx('#a5653c'))
    tile('wall_chicken', 'w4', pub_wall)

    def glazed(d):
        for y in range(0, 32, 8):
            for x in range(0, 32, 8):
                d.rectangle([x, y, x + 6, y + 6], fill=hx('#eef0ea')); d.line([x, y, x + 6, y], fill=rgba('s4'))
    tile('kitchen_wall', hx('#c5cbd8'), glazed)

    # the bakery: pale yellow wall over light boards, beige flagstones
    def oven_wall(d):
        d.rectangle([0, 0, 31, 31], fill=hx('#fbeeb8')); d.rectangle([0, 0, 31, 1], fill=hx('#d9b56a'))
        d.rectangle([0, 17, 31, 27], fill=rgba('w4')); d.rectangle([0, 16, 31, 17], fill=rgba('w3')); d.rectangle([0, 27, 31, 27], fill=rgba('w2'))
        for x in range(0, 32, 8):
            d.line([x, 18, x, 26], fill=rgba('w3'))
    tile('wall_bakery', 'w4', oven_wall)

    def flags(d):
        for x, y, w, h, c in ((0, 0, 20, 10, '#e9d9be'), (21, 0, 10, 10, '#e4d2b4'), (0, 11, 10, 10, '#e2d0b2'), (11, 11, 20, 10, '#ebdcc3'), (0, 22, 15, 9, '#e6d5b9'), (16, 22, 15, 9, '#e9dabf')):
            d.rectangle([x, y, x + w - 1, y + h - 1], fill=hx(c)); d.line([x, y, x + w - 1, y], fill=hx('#f3e7d0'))
    tile('bakery_stone', hx('#cdb893'), flags)
    tile('kitchen_slate', 's1', checker('#a9b3c4', '#9ca7ba', '#b9c2d0', '#8590a6'))

    def red_planks(d):
        cols = ['#b9704a', '#bd754e', '#b56c46', '#bb734c']
        for r in range(4):
            y = r * 8
            d.rectangle([0, y, 31, y + 7], fill=hx(cols[r])); d.line([0, y, 31, y], fill=hx('#c98259')); d.line([0, y + 7, 31, y + 7], fill=hx('#9c5838'))
            sx = (r * 13 + 5) % 32
            d.line([sx, y + 1, sx, y + 6], fill=hx('#9c5838')); d.line([(sx + 9) % 32, y + 3, (sx + 9) % 32 + 5, y + 3], fill=hx('#ab6440'))
    tile('red_oak', 'w2', red_planks)

    # the electronics shop: cool grey wall with a blue line, big pale tiles; a rubber floor where the boxes come in
    def tech_wall(d):
        d.rectangle([0, 0, 31, 31], fill=hx('#e6ebf0')); d.rectangle([0, 0, 31, 1], fill=hx('#aab4c4')); d.rectangle([0, 18, 31, 27], fill=hx('#46587a')); d.rectangle([0, 17, 31, 18], fill=rgba('b2')); d.rectangle([0, 27, 31, 27], fill=rgba('b0'))
        d.line([0, 2, 0, 16], fill=hx('#d2dae3')); d.line([16, 2, 16, 16], fill=hx('#d2dae3'))
    tile('wall_tech', 's3', tech_wall)
    tile('tech_tile', 's2', checker('#dde2e6', '#d6dce1', '#e9edf0', '#c3cbd3'))

    def rubber(d):
        for y in range(2, 32, 8):
            for x in range(2 + (y // 8 % 2) * 4, 32, 8):
                d.rectangle([x, y, x + 1, y + 1], fill=hx('#87909f'))
    tile('stock_floor', hx('#747d8d'), rubber)

    im = Image.new('RGBA', (16, 24))  # the bakery's bar: white boards under a pale top
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, 15, 23], fill=rgba('ink')); d.rectangle([0, 1, 15, 8], fill=rgba('w4')); d.rectangle([0, 7, 15, 8], fill=rgba('w3')); d.rectangle([0, 10, 15, 22], fill=hx('#f4ead2')); d.rectangle([0, 10, 15, 11], fill=hx('#d9c39a'))
    d.line([0, 12, 0, 21], fill=hx('#d9c39a')); d.line([8, 12, 8, 21], fill=hx('#d9c39a')); d.rectangle([0, 21, 15, 22], fill=rgba('w2'))
    im.save(os.path.join(OUT, 'tile_bar_bakery.png'))

    # the pizza shop: white plaster over a band of bricks, brick-red floor tiles, a brick counter
    def plaster(d):
        d.rectangle([0, 0, 31, 31], fill=hx('#f7efe2')); d.rectangle([0, 0, 31, 1], fill=hx('#b98a63')); d.rectangle([0, 15, 31, 27], fill=hx('#8d3f30')); d.rectangle([0, 14, 31, 15], fill=rgba('w3')); d.rectangle([0, 27, 31, 27], fill=rgba('w0'))
        for r in range(3):
            for x in range(-8 + (r % 2) * 5, 32, 10):
                d.rectangle([x, 16 + r * 4, x + 8, 18 + r * 4], fill=hx('#bd5f45')); d.line([x, 16 + r * 4, x + 8, 16 + r * 4], fill=hx('#d17a5b'))
        for x, y in ((5, 6), (6, 6), (20, 10), (21, 10), (14, 4), (27, 8)):
            d.point((x, y), fill=hx('#e6d8c2'))
    tile('wall_pizza', 's4', plaster)
    tile('brick_red', 'r1', checker('#c4694c', '#b95f45', '#d47f60', '#9c4c37'))

    im = Image.new('RGBA', (16, 24))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, 15, 23], fill=rgba('ink')); d.rectangle([0, 1, 15, 8], fill=rgba('w3')); d.rectangle([0, 1, 15, 1], fill=rgba('w4')); d.rectangle([0, 7, 15, 8], fill=rgba('w2')); d.rectangle([0, 10, 15, 22], fill=hx('#8d3f30'))
    for r in range(3):
        for x in range(-4 + (r % 2) * 4, 16, 8):
            d.rectangle([max(x, 0), 11 + r * 4, min(x + 6, 15), 13 + r * 4], fill=hx('#bd5f45')); d.line([max(x, 0), 11 + r * 4, min(x + 6, 15), 11 + r * 4], fill=hx('#d17a5b'))
    im.save(os.path.join(OUT, 'tile_bar_pizza.png'))

    # the burger shop: cream over teal boards with a steel band, a black and white floor, a red counter with a steel edge
    def diner_wall(d):
        d.rectangle([0, 0, 31, 31], fill=hx('#fbf1da')); d.rectangle([0, 0, 31, 1], fill=hx('#cdb98c'))
        d.rectangle([0, 15, 31, 27], fill=hx('#3f9c98')); d.rectangle([0, 13, 31, 14], fill=rgba('s2')); d.rectangle([0, 13, 31, 13], fill=rgba('s4')); d.rectangle([0, 15, 31, 15], fill=hx('#2b706e'))
        for x in range(0, 32, 4):
            d.line([x, 16, x, 26], fill=hx('#348682')); d.line([x + 1, 16, x + 1, 26], fill=hx('#5bb3ae'))
        d.rectangle([0, 27, 31, 27], fill=hx('#24504e'))
    tile('wall_burger', 'w4', diner_wall)
    tile('diner_check', 's3', checker('#f4eee0', '#b3adbd', '#fbf7ee', '#a49eb0'))
    im = Image.new('RGBA', (16, 24))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, 15, 23], fill=rgba('ink')); d.rectangle([0, 1, 15, 8], fill=rgba('s3')); d.rectangle([0, 1, 15, 1], fill=rgba('s4')); d.rectangle([0, 7, 15, 8], fill=rgba('s2')); d.rectangle([0, 10, 15, 22], fill=rgba('r2'))
    d.rectangle([0, 14, 15, 16], fill=rgba('s2')); d.rectangle([0, 14, 15, 14], fill=rgba('s4')); d.rectangle([0, 21, 15, 22], fill=rgba('r1'))
    im.save(os.path.join(OUT, 'tile_bar_burger.png'))

    # the tteokbokki shop: yellowed paper over a painted green band, worn green tiles, a green counter with a steel top
    def snack_wall(d):
        d.rectangle([0, 0, 31, 31], fill=hx('#f3e3b8')); d.rectangle([0, 0, 31, 1], fill=hx('#c9b27a'))
        for x, y in ((5, 6), (21, 9), (12, 12), (28, 4)):
            d.point((x, y), fill=hx('#dcc88f')); d.point((x + 1, y), fill=hx('#dcc88f')); d.point((x, y + 1), fill=hx('#fbf0d0'))
        d.rectangle([0, 17, 31, 27], fill=hx('#7fb58a')); d.rectangle([0, 16, 31, 16], fill=hx('#4f8a63')); d.rectangle([0, 17, 31, 17], fill=hx('#a4d1a8')); d.rectangle([0, 27, 31, 27], fill=hx('#3f6b50'))
    tile('wall_tteok', 'w4', snack_wall)
    tile('school_green', 's3', checker('#c5d8bd', '#b3cbb0', '#d6e5cd', '#a0ba9f'))
    im = Image.new('RGBA', (16, 24))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, 15, 23], fill=rgba('ink')); d.rectangle([0, 1, 15, 8], fill=rgba('s2')); d.rectangle([0, 1, 15, 1], fill=rgba('s4')); d.rectangle([0, 7, 15, 8], fill=rgba('s1')); d.rectangle([0, 10, 15, 22], fill=rgba('g2'))
    d.rectangle([0, 15, 15, 16], fill=rgba('g1')); d.rectangle([0, 10, 15, 10], fill=rgba('g3')); d.rectangle([0, 21, 15, 22], fill=rgba('g1'))
    im.save(os.path.join(OUT, 'tile_bar_tteok.png'))

    # the café: white wall over deep green boards, pale boards on the floor, brick-laid tiles and a green counter behind the bar
    def cafe_wall(d):
        d.rectangle([0, 0, 31, 31], fill=hx('#f6efe0')); d.rectangle([0, 0, 31, 1], fill=hx('#cbb994'))
        d.rectangle([0, 17, 31, 27], fill=hx('#2f6152')); d.rectangle([0, 16, 31, 17], fill=rgba('w2')); d.rectangle([0, 27, 31, 27], fill=rgba('g0'))
        for x in range(0, 32, 8):
            d.line([x, 18, x, 26], fill=rgba('g0')); d.line([x + 1, 18, x + 1, 26], fill=hx('#417a68'))
    tile('wall_cafe', 'w4', cafe_wall)

    def pale_planks(d):
        cols = ['#e2c9a2', '#e6cfab', '#dfc59c', '#e4cca6']
        for r in range(4):
            y = r * 8
            d.rectangle([0, y, 31, y + 7], fill=hx(cols[r])); d.line([0, y, 31, y], fill=hx('#eedbbb')); d.line([0, y + 7, 31, y + 7], fill=hx('#cdb086'))
            sx = (r * 13 + 5) % 32
            d.line([sx, y + 1, sx, y + 6], fill=hx('#cdb086')); d.line([(sx + 9) % 32, y + 3, (sx + 9) % 32 + 5, y + 3], fill=hx('#d7bd93'))
    tile('cafe_oak', 'w4', pale_planks)

    def subway(d):
        for r in range(4):
            for c in range(-1, 3):
                x, y = c * 16 + r % 2 * 8, r * 8
                d.rectangle([x, y, x + 14, y + 6], fill=hx('#f7f2e6')); d.line([x, y, x + 14, y], fill=rgba('s4'))
    tile('cafe_subway', hx('#d3cbb8'), subway)
    tile('cafe_kitchen', 's2', checker('#8c9a94', '#7d8c87', '#9caaa3', '#6d7c77'))

    im = Image.new('RGBA', (16, 26))  # the counter along the wall behind the bar
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, 15, 25], fill=rgba('ink')); d.rectangle([0, 1, 15, 8], fill=rgba('s3')); d.rectangle([0, 7, 15, 8], fill=rgba('s2')); d.rectangle([0, 10, 15, 24], fill=rgba('g0'))
    d.line([0, 10, 15, 10], fill=hx('#2f6152')); d.line([0, 10, 0, 24], fill=hx('#17382f')); d.line([4, 15, 11, 15], fill=rgba('y2'))
    im.save(os.path.join(OUT, 'tile_back_bar.png'))
    im = Image.new('RGBA', (16, 24))  # the front bar
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, 15, 23], fill=rgba('ink')); d.rectangle([0, 1, 15, 8], fill=rgba('w3')); d.line([0, 1, 15, 1], fill=rgba('w4')); d.rectangle([0, 7, 15, 8], fill=rgba('w2')); d.rectangle([0, 10, 15, 22], fill=rgba('g0'))
    for x in range(0, 16, 4):
        d.line([x, 10, x, 20], fill=hx('#17382f')); d.line([x + 1, 11, x + 1, 20], fill=hx('#2f6152'))
    d.line([0, 10, 15, 10], fill=hx('#17382f')); d.line([0, 21, 15, 21], fill=hx('#17382f'))
    im.save(os.path.join(OUT, 'tile_bar_cafe.png'))

    im = Image.new('RGBA', (16, 24))  # one tile of the bar between kitchen and guests
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, 15, 23], fill=rgba('ink')); d.rectangle([0, 1, 15, 8], fill=rgba('w4')); d.rectangle([0, 7, 15, 8], fill=rgba('w3')); d.rectangle([0, 10, 15, 22], fill=rgba('w1'))
    d.line([0, 10, 15, 10], fill=rgba('w0')); d.line([0, 12, 0, 21], fill=rgba('w0')); d.line([1, 12, 1, 21], fill=hx('#a5653c')); d.line([8, 12, 8, 21], fill=rgba('w0')); d.line([9, 12, 9, 21], fill=hx('#a5653c')); d.line([0, 22, 15, 22], fill=rgba('w0'))
    im.save(os.path.join(OUT, 'tile_bar.png'))

    im = Image.new('RGBA', (24, 14))  # own shop awning
    d = ImageDraw.Draw(im)
    for i, c in enumerate((('r1', 'r2', 'r3'), ('s2', 's3', 's4'))):
        x = i * 12
        d.rectangle([x, 0, x + 11, 9], fill=rgba(c[1])); d.rectangle([x, 0, x + 11, 2], fill=rgba(c[2]))
        d.rectangle([x + 1, 10, x + 10, 11], fill=rgba(c[1])); d.rectangle([x + 3, 12, x + 8, 12], fill=rgba(c[0])); d.rectangle([x + 1, 9, x + 10, 9], fill=rgba(c[0]))
    im.save(os.path.join(OUT, 'tile_awning.png'))


def bubble():
    im = Image.new('RGBA', (18, 19))
    d = ImageDraw.Draw(im)
    d.rectangle([1, 0, 16, 14], fill=rgba('ink')); d.rectangle([0, 1, 17, 13], fill=rgba('ink')); d.rectangle([1, 1, 16, 13], fill=rgba('s4'))
    d.polygon([(6, 14), (11, 14), (8, 17)], fill=rgba('ink')); d.rectangle([7, 13, 10, 14], fill=rgba('s4')); d.point((8, 15), fill=rgba('s4')); d.point((9, 15), fill=rgba('s4'))
    im.save(os.path.join(OUT, 'bubble.png'))


def main():
    os.makedirs(OUT, exist_ok=True)
    for k, r in PRODUCTS.items():
        grid(r).save(os.path.join(OUT, 'item_%s.png' % k))
    for k, r in ICONS.items():
        grid(r).save(os.path.join(OUT, 'icon_%s.png' % k))
    for k, r in EMOTES.items():
        grid(r).save(os.path.join(OUT, 'emote_%s.png' % k))
    characters(); tiles(); bubble(); dishes(); bread(); pies(); burgers(); tteok(); props()
    import salon
    salon.build()
    import gym
    gym.build()
    building('workshop', 118, ('w2', 'w3', 'w4'), ('r0', 'r1', 'r2'), ('g1', 'g2', 'g3'))
    building('chain', 118, ('s1', 's2', 's3'), ('b0', 'b1', 'b2'), ('b1', 'b2', 'b3'))
    building('bakery', 76, ('k1', 'k2', 'k3'), ('w0', 'w1', 'w2'), ('p1', 'p2', 'k3'))
    building('books', 76, ('g1', 'g2', 'g3'), ('w0', 'w1', 'w2'), ('y1', 'y2', 'y3'))


if __name__ == '__main__':
    main()
