"""Pictures for the public pages: python scripts/build-site-images.py [<name>=<screenshot.png> ...]
Screenshots are 1280x720 shots from godot/tests/play_diner.tscn; they are kept at the game's own 640x360 pixels.
Share pictures are drawn for every question. Needs Pillow."""
import glob, json, os, sys
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
S = os.path.join(ROOT, 'godot', 'assets', 'sprites')
IMG, OG = os.path.join(ROOT, 'site', 'img'), os.path.join(ROOT, 'site', 'og')
FONT = lambda px: ImageFont.truetype(os.path.join(ROOT, 'godot', 'assets', 'fonts', 'Galmuri11-Bold.ttf'), px)
sprite = lambda n: Image.open(os.path.join(S, n + '.png')).convert('RGBA')
SHOP = {'chicken': 'chicken', 'pizza': 'pizza', 'burger': 'burger', 'tteokbokki': 'tteok', 'cafe': 'coffee', 'bakery': 'bakery', 'hair': 'hair', 'gym': 'gym'}
GUEST = {'chicken': 3, 'pizza': 6, 'coffee': 9, 'bakery': 12, 'electronics': 15, 'burger': 8, 'tteok': 2, 'hair': 11, 'gym': 5}

for a in sys.argv[1:]:
    name, src = a.split('=', 1)
    Image.open(src).convert('RGB').quantize(255, dither=Image.Dither.NONE).save(os.path.join(IMG, name + '.png'), optimize=True)

aw = sprite('tile_awning')
aw.resize((aw.width * 2, aw.height * 2), 0).save(os.path.join(IMG, 'awning.png'))
sprite('tile_brick_red').save(os.path.join(IMG, 'floor.png'))
for shop, n in GUEST.items():
    sheet = sprite('char_cit-%d' % n)
    one = sheet.crop((sheet.width // 3, 0, sheet.width // 3 * 2, sheet.height // 4))
    one.resize((one.width * 4, one.height * 4), 0).save(os.path.join(IMG, 'guest-%s.png' % shop))
row = Image.new('RGBA', (24 * 17, 30))  # the guests of the front page's bakery, one beside the other
for n in range(17):
    sheet = sprite('char_cit-%d' % n)
    one = sheet.crop((sheet.width // 3, 0, sheet.width // 3 * 2, sheet.height // 4))
    row.paste(one, (24 * n, 0))
row.save(os.path.join(IMG, 'guests.png'))
for name, dough, top in [('loaf', 'plain', ''), ('redbean_bun', 'plain', 'redbean'), ('salt_bread', 'butter', 'salt')]:
    im = sprite('bread_%s_good' % dough)
    if top:
        im.alpha_composite(sprite('bread_top_' + top))
    im.resize((im.width * 3, im.height * 3), 0).save(os.path.join(IMG, 'bread-%s.png' % name))
Image.open(os.path.join(ROOT, 'godot', 'icon.png')).convert('RGBA').resize((64, 64), 0).save(os.path.join(IMG, 'icon.png'))


def card(shop, title, small, out):
    im = Image.open(os.path.join(IMG, 'shop-%s.png' % shop)).convert('RGB').resize((1280, 720), 0).crop((40, 60, 1240, 690))
    d = ImageDraw.Draw(im)
    lines, line = [], ''
    for w in title.split(' '):
        if d.textlength((line + ' ' + w).strip(), font=FONT(60)) > 960:
            lines.append(line); line = w
        else:
            line = (line + ' ' + w).strip()
    lines.append(line)
    h = 76 * len(lines) + 118
    y = 630 - h - 40
    d.rectangle([60, y, 1140, y + h], fill='#fff3d6', outline='#3a2430', width=8)
    for i, t in enumerate(lines):
        d.text((100, y + 28 + 76 * i), t, font=FONT(60), fill='#3a2430')
    d.text((100, y + h - 66), small, font=FONT(36), fill='#b8522d')
    im.quantize(128, dither=Image.Dither.NONE).save(os.path.join(OG, out + '.png'), optimize=True)


card('pizza', 'AI가 추천한 가게로 손님이 몰리는 거리', '추천사회: 내 가게를 꾸리는 게임', 'index')
card('electronics', 'AI의 1위는 다음 주에도 1위일까?', '실제 답을 주마다 견준 결과 · 추천사회', 'facts')
card('chicken', '오늘은 어느 가게를 열까요?', '추천사회 바로 플레이', 'play')
for shop, name in {'chicken': '치킨집', 'pizza': '화덕 피자집', 'burger': '수제 버거집', 'tteok': '골목 떡볶이집', 'coffee': '카페', 'bakery': '빵집', 'hair': '동네 미용실', 'gym': '동네 헬스장', 'electronics': '전자기기 매장'}.items():
    card(shop, name + ', 이번 주 AI의 1위는?', '추천사회: 내 가게를 꾸리는 게임', 'shop-' + shop)
for p in glob.glob(os.path.join(ROOT, 'data', 'genrank', '*', '*_weekly.json')):
    corner = os.path.basename(os.path.dirname(p))
    for q in json.load(open(p, encoding='utf-8'))['questions']:
        card(SHOP.get(corner, 'electronics'), q['text'], 'AI들은 뭐라고 답했을까? · 추천사회', q['slug'])
