"""The game's icon and the picture shown while it loads: python art_src/build_icon.py (run in godot/). Needs Pillow."""
from PIL import Image, ImageDraw, ImageFont

S = 'assets/sprites/'
sheet = Image.open(S + 'char_player.png').convert('RGBA')
w, h = sheet.width // 3, sheet.height // 4
keeper = sheet.crop((w, 0, w * 2, h))
awning = Image.open(S + 'tile_awning.png').convert('RGBA')

icon = Image.new('RGBA', (32, 32), '#3a2430')
ImageDraw.Draw(icon).rectangle([2, 2, 29, 29], fill='#f6e2b8')
icon.paste(keeper, (4, 9), keeper)
for x in (2, 26):
    piece = awning.crop((0, 0, min(24, 30 - x), 10))
    icon.paste(piece, (x, 2), piece)
ImageDraw.Draw(icon).rectangle([0, 0, 31, 31], outline='#3a2430', width=2)
icon.resize((256, 256), 0).save('icon.png')

splash = Image.new('RGB', (320, 90), '#2a1d17')
d = ImageDraw.Draw(splash)
d.fontmode = '1'
for x in range(40, 280, 24):
    splash.paste(awning, (x, 8), awning)
d.rectangle([40, 24, 279, 72], fill='#633f22', outline='#d4aa78', width=2)
big = ImageFont.truetype('assets/fonts/Galmuri11-Bold.ttf', 36)
d.text((160, 48), '추천사회', font=big, fill='#fff3d6', anchor='mm')
splash.resize((960, 270), 0).save('splash.png')
