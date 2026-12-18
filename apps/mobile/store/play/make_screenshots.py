"""Frames real app screens into Play Store phone screenshots (1080x1920).

The screens come from the app itself (real screens, real fonts, made-up people):
    OUT=<folder> flutter test test/tool/render_store_test.dart
Then, from apps/mobile:
    python3 store/play/make_screenshots.py <folder with the renders> store/play/screenshots
"""
import os
import sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter

SRC, DST = sys.argv[1], sys.argv[2]
FONTS = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'google_fonts') + '/'
W, H, S = 1080, 1920, 2          # S: drawn twice as large, then reduced (smooth edges)
TOP, BOT = (0x1F, 0x7A, 0x3D), (0x0E, 0x45, 0x22)   # the brand green, deeper at the bottom
ACCENT = (0xD6, 0xED, 0xBF, 255)                      # the app's pale green
CROP_TOP = 90                                         # px of the render's empty top margin (the phone's status bar area)
SHOTS = [
    ('welcome', 'phone_1_welcome', ['Every chat,', 'in one place']),
    ('chats', 'phone_2_chats', ['All your people,', 'one fast inbox']),
    ('conversation', 'phone_3_chat', ['Messages that', 'feel instant']),
    ('matches', 'phone_4_matches', ['Live football scores,', 'beside your chats']),
]


def font(name, size):
    return ImageFont.truetype(FONTS + name, size * S)


def gradient():
    bg = Image.new('RGB', (W * S, H * S))
    px = bg.load()
    for y in range(H * S):
        t = y / (H * S)
        row = tuple(int(TOP[i] + (BOT[i] - TOP[i]) * t) for i in range(3))
        for x in range(W * S):
            px[x, y] = row
    return bg


BASE = gradient()
os.makedirs(DST, exist_ok=True)
for src, name, lines in SHOTS:
    bg = BASE.copy()
    d = ImageDraw.Draw(bg, 'RGBA')
    f = font('IBMPlexSans-Bold.ttf', 66)
    for i, line in enumerate(lines):
        d.text((W * S // 2, (150 + i * 84) * S), line, font=f, anchor='mm', fill=(255, 255, 255, 255) if i == 0 else ACCENT)
    # the phone screen: full width minus a margin, rounded top, bleeding off the bottom
    shot = Image.open(f'{SRC}/{src}.png').convert('RGB')
    shot = shot.crop((0, CROP_TOP, shot.width, shot.height))
    pw = 900 * S
    ph = int(shot.height * pw / shot.width)
    shot = shot.resize((pw, ph), Image.LANCZOS)
    x, y = (W * S - pw) // 2, 330 * S
    mask = Image.new('L', (pw, ph), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, pw, ph + 120 * S), radius=64 * S, fill=255)
    shadow = Image.new('RGBA', bg.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((x, y + 16 * S, x + pw, y + ph + 140 * S), radius=64 * S, fill=(0, 0, 0, 110))
    shadow = shadow.filter(ImageFilter.GaussianBlur(28 * S))
    bg = Image.alpha_composite(bg.convert('RGBA'), shadow).convert('RGB')
    bg.paste(shot, (x, y), mask)
    bg.resize((W, H), Image.LANCZOS).save(f'{DST}/{name}.png', optimize=True)
    print(name)
