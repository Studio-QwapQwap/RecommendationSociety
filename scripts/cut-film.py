"""Cuts the filmed day (godot/tests/film.gd) into the short film: scenes, captions, a title at the end.
python scripts/cut-film.py <raw.avi> <log.txt> <out folder> [--look] [--intro=<opening.avi>]   --look only saves pictures of the scenes
--intro puts the studio's opening first: the first seconds of the game filmed with --write-movie.
Leaves film.avi (no sound) and film.wav; scripts/join-film.ps1 puts them together with what Windows has built in."""
import re
import struct
import sys
import wave
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFont

FONTS = Path(__file__).parent.parent / "godot/assets/fonts"
FPS, W, H = 60, 1280, 720
OPENING = 8.5  # seconds: the opening of the studio, and the title screen behind it
ZOOM = 2  # whole numbers only, so that every pixel stays square

# the mark a scene starts at, frames after it, seconds, caption, left and top of the part shown twice as large (none: all of it)
SCENES = [
    ("t-1-0 come", 40, 6.0, "손님은 이제 AI에게 먼저 묻는다", None),
    ("ask", -70, 8.0, "AI가 추천한 맛이 우리 메뉴판에 없을 때", None),
    ("job 시장통 닭강정 튀김옷", 130, 2.5, "가게는 직접 돌린다", (60, 230)),
    ("job 튀김기에 넣기", 60, 2.0, "가게는 직접 돌린다", (60, 230)),
    ("job 닭 건지기", -40, 8.5, "가게는 직접 돌린다", (120, 230)),
    ("t-1-0 pay", 230, 3.0, "가게는 직접 돌린다", (60, 230)),
    ("lab", 50, 8.3, "AI에 없는 맛을 만들 수도 있다", None),
    ("sources", 5, 5.8, "순위는 GenRank.com API로 받은 실제 주간 답이다", None),
]


def read_avi(path):
    """Where every picture and every bit of sound sits in the file."""
    f = open(path, "rb")
    f.seek(0, 2)
    size = f.tell()
    f.seek(12)
    pics, sound, rate, chans, bits = [], [], 48000, 2, 16
    kind = ""
    while f.tell() < size - 8:
        tag, n = struct.unpack("<4sI", f.read(8))
        at = f.tell()
        if tag == b"LIST":
            f.seek(4, 1)
            continue
        if tag == b"strh":
            kind = f.read(4)
        elif tag == b"strf" and kind == b"auds":
            _, chans, rate, _, _, bits = struct.unpack("<HHIIHH", f.read(16))
        elif tag in (b"00db", b"00dc"):
            pics.append((at, n))
        elif tag == b"01wb":
            sound.append((at, n))
        f.seek(at + n + n % 2)
    return f, pics, sound, rate, chans, bits


def picture(f, spot):
    f.seek(spot[0])
    return cv2.imdecode(np.frombuffer(f.read(spot[1]), np.uint8), cv2.IMREAD_COLOR)


def caption(words):
    """A strip along the top, drawn at the size of the game's own pixels."""
    font = ImageFont.truetype(str(FONTS / "Galmuri11-Bold.ttf"), 24)
    strip = Image.new("RGB", (W, 42), "#2a1a14")
    d = ImageDraw.Draw(strip)
    d.fontmode = "1"
    d.rectangle((0, 39, W, 41), fill="#e8ae62")
    d.text((W // 2, 20), words, font=font, fill="#fff6e0", anchor="mm")
    return cv2.cvtColor(np.array(strip), cv2.COLOR_RGB2BGR)


def save(path, pic):
    path.write_bytes(cv2.imencode(".png", pic)[1].tobytes())  # imwrite cannot find folders with a Korean name


def title():
    card = Image.new("RGB", (W, H), "#2a1a14")
    splash = Image.open(FONTS.parent.parent / "splash.png").convert("RGBA")
    splash.thumbnail((W, 430), Image.NEAREST)
    card.paste(splash, ((W - splash.width) // 2, 70), splash)
    d = ImageDraw.Draw(card)
    d.fontmode = "1"
    d.text((W // 2, 560), "AI가 추천한 가게로 손님이 몰리는 거리에서, 내 가게를 꾸리는 게임", font=ImageFont.truetype(str(FONTS / "Galmuri11-Bold.ttf"), 24), fill="#fff6e0", anchor="mm")
    d.text((W // 2, 610), "AI 추천 순위 출처: GenRank.com", font=ImageFont.truetype(str(FONTS / "Galmuri11.ttf"), 24), fill="#e8ae62", anchor="mm")
    return cv2.cvtColor(np.array(card), cv2.COLOR_RGB2BGR)


def main():
    raw, log, out = sys.argv[1], sys.argv[2], Path(sys.argv[3])
    marks = [(int(n), w) for n, w in re.findall(r"MARK (\d+) (.+)", open(log, encoding="utf-8").read())]
    f, pics, sound, rate, chans, bits = read_avi(raw)
    print(len(pics), "pictures,", len(sound), "bits of sound,", rate, chans, bits)
    look = "--look" in sys.argv
    film = None if look else cv2.VideoWriter(str(out / "film.avi"), cv2.CAP_FFMPEG, cv2.VideoWriter_fourcc(*"MJPG"), FPS, (W * ZOOM, H * ZOOM))
    if film is not None and not film.isOpened():
        sys.exit("cannot write the pictures")
    wav = wave.open(str(out / "film.wav"), "wb")
    wav.setnchannels(chans)
    wav.setsampwidth(bits // 8)
    wav.setframerate(rate)
    beat = rate // FPS * chans * bits // 8
    intro = next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--intro=")), "")
    if intro:
        g, ipics, isound, *how = read_avi(intro)
        if how != [rate, chans, bits]:
            sys.exit("the opening has another kind of sound")
        for k in ([60, 200, 360, 509] if look else range(int(OPENING * FPS))):
            pic = picture(g, ipics[k])
            if look:
                save(out / f"look_intro_{k}.png", pic)
                continue
            film.write(cv2.resize(pic, None, fx=ZOOM, fy=ZOOM, interpolation=cv2.INTER_NEAREST))
            g.seek(isound[k][0])
            wav.writeframes(g.read(isound[k][1]))
    for i, (mark, after, seconds, words, near) in enumerate(SCENES):
        first = next(n for n, w in marks if w.startswith(mark)) + after
        n = int(seconds * FPS)
        strip = caption(words)
        for k in ([n // 6, n // 2, n - 1] if look else range(n)):
            pic = picture(f, pics[first + k])
            if near:
                x, y = near
                pic = cv2.resize(pic[y:y + H // 2, x:x + W // 2], (W, H), interpolation=cv2.INTER_NEAREST)
            pic[:len(strip)] = strip
            if look:
                save(out / f"look{i}_{k}.png", pic)
                continue
            film.write(cv2.resize(pic, None, fx=ZOOM, fy=ZOOM, interpolation=cv2.INTER_NEAREST))
            f.seek(sound[first + k][0])
            wav.writeframes(f.read(sound[first + k][1]))
    card = title()
    if look:
        save(out / "look9_title.png", card)
        return
    for k in range(4 * FPS):
        film.write(cv2.resize(card, None, fx=ZOOM, fy=ZOOM, interpolation=cv2.INTER_NEAREST))
        wav.writeframes(b"\0" * beat)
    film.release()
    wav.close()


main()
