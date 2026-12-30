"""Frames real app screens into the stores' pictures.

The screens come from the app itself (real screens, real fonts, made-up people). From apps/mobile:
    OUT=<folder> flutter test test/tool/render_store_test.dart
    python3 store/make_screenshots.py <folder> play      # store/play/screenshots   1080 x 1920
    python3 store/make_screenshots.py <folder> iphone    # store/apple/iphone       1320 x 2868 (6.9")
    python3 store/make_screenshots.py <folder> ipad      # store/apple/ipad         2064 x 2752 (13")
"""
import os
import sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
FONTS = os.path.join(HERE, '..', 'assets', 'google_fonts')
TOP, BOTTOM = (0x1F, 0x7A, 0x3D), (0x0E, 0x45, 0x22)   # the brand green, deeper at the bottom
PALE = (0xD6, 0xED, 0xBF)                              # the app's pale green
SHOTS = [
    ('welcome', '1_welcome', ['Every chat,', 'in one place']),
    ('chats', '2_chats', ['All your people,', 'one fast inbox']),
    ('conversation', '3_chat', ['Messages that', 'feel instant']),
    ('group', '4_group', ['Groups, polls', 'and plans together']),
    ('call', '5_call', ['Call one person', 'or the whole group']),
    ('stories', '6_stories', ['Share your day', 'in stories']),
    ('themes', '7_themes', ['Make your chats', 'look like you']),
]
# size of the picture, the renders' names, where they go, empty top of the render to leave out, height of the words, corners
KINDS = {
    'play': ((1080, 1920), '', 'play/screenshots/phone_', 90, 66, 52),
    'iphone': ((1320, 2868), '', 'apple/iphone/', 90, 104, 84),
    'ipad': ((2064, 2752), 'ipad-', 'apple/ipad/', 20, 112, 56),
}

src, kind = sys.argv[1], sys.argv[2]
(W, H), mark, dst, cut, words, corner = KINDS[kind]
font = ImageFont.truetype(os.path.join(FONTS, 'IBMPlexSans-Bold.ttf'), words)
column = Image.new('RGB', (1, H))
column.putdata([tuple(round(a + (b - a) * y / H) for a, b in zip(TOP, BOTTOM)) for y in range(H)])
ground = column.resize((W, H))
line = round(words * 1.27)
head = round(words * 1.35)                 # over the words
under = head + 2 * line + round(words * .7)   # where the screen starts
foot = round(words * .9)
os.makedirs(os.path.dirname(os.path.join(HERE, dst)), exist_ok=True)

for name, out, text in SHOTS:
    pic = ground.copy()
    d = ImageDraw.Draw(pic)
    for i, t in enumerate(text):
        assert d.textlength(t, font=font) < W * .92, t
        d.text((W // 2, head + line * i + line // 2), t, font=font, anchor='mm', fill=(255, 255, 255) if i == 0 else PALE)
    # the whole screen, as large as it fits
    shot = Image.open(f'{src}/{mark}{name}.png').convert('RGB')
    shot = shot.crop((0, cut, shot.width, shot.height))
    k = min((H - under - foot) / shot.height, W * .88 / shot.width)
    shot = shot.resize((round(shot.width * k), round(shot.height * k)), Image.LANCZOS)
    x, y = (W - shot.width) // 2, under
    # (drawn 4 times as large, then reduced: smooth corners)
    mask = Image.new('L', (shot.width * 4, shot.height * 4), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, mask.width - 1, mask.height - 1), radius=corner * 4, fill=255)
    mask = mask.resize(shot.size, Image.LANCZOS)
    shade = Image.new('L', (W, H), 0)
    ImageDraw.Draw(shade).rounded_rectangle((x, y + words // 4, x + shot.width, y + shot.height + words // 4), radius=corner, fill=110)
    pic.paste((0, 0, 0), (0, 0), shade.filter(ImageFilter.GaussianBlur(words * .42)))
    pic.paste(shot, (x, y), mask)
    path = os.path.join(HERE, f'{dst}{out}.png')
    pic.save(path)
    print(os.path.relpath(path, HERE), pic.size, f'screen {shot.width} wide')
