"""The Play Store feature graphic (1024x500): the TalkBie mark, the name and what the app does.

From apps/mobile:  python3 store/play/make_feature_graphic.py store/play/feature_graphic_1024x500.png
"""
import os
import sys
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
APP = os.path.abspath(os.path.join(HERE, '..', '..'))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, 'feature_graphic_1024x500.png')
W, H, S = 1024, 500, 2
GREEN, INK, WASH, GROUND = (0x1F, 0x7A, 0x3D), (0x1E, 0x26, 0x1C), (0xE3, 0xEE, 0xD5), (0xF7, 0xF3, 0xEC)


def font(name, size):
    return ImageFont.truetype(os.path.join(APP, 'assets', 'google_fonts', name), size * S)


# the app's own background: a pale green wash fading into the cream ground
bg = Image.new('RGB', (W * S, H * S))
px = bg.load()
for y in range(H * S):
    for x in range(W * S):
        t = min(1.0, (x / (W * S)) * 0.35 + (y / (H * S)) * 0.65)
        px[x, y] = tuple(int(WASH[i] + (GROUND[i] - WASH[i]) * t) for i in range(3))
d = ImageDraw.Draw(bg, 'RGBA')
# soft rings behind the mark
cx, cy = 262 * S, 250 * S
for r, a in ((330, 22), (250, 30), (178, 42)):
    d.ellipse((cx - r * S, cy - r * S, cx + r * S, cy + r * S), fill=(0x1F, 0x7A, 0x3D, a))
# the mark
# the asset is the mark in white; the app tints it, so here the shape is filled with the brand green
shape = Image.open(os.path.join(APP, 'assets', 'brand', 'talkbie_mark.png')).convert('RGBA')
mark = Image.new('RGBA', shape.size, GREEN + (255,))
mark.putalpha(shape.getchannel('A'))
w = 300 * S
mark = mark.resize((w, int(mark.height * w / mark.width)), Image.LANCZOS)
bg.paste(mark, (cx - mark.width // 2, cy - mark.height // 2), mark)
d = ImageDraw.Draw(bg, 'RGBA')
x0 = 500 * S
# the name: "Talk" in ink, "Bie" in the brand green
f = font('SofiaSansExtraCondensed-ExtraBold.ttf', 50)
d.text((x0, 92 * S), 'Talk', font=f, fill=INK + (255,), anchor='lm')
d.text((x0 + d.textlength('Talk', font=f), 92 * S), 'Bie', font=f, fill=GREEN + (255,), anchor='lm')
big = font('IBMPlexSans-Bold.ttf', 60)
d.text((x0, 168 * S), 'Every chat,', font=big, fill=INK + (255,), anchor='lm')
d.text((x0, 238 * S), 'in one place.', font=big, fill=GREEN + (255,), anchor='lm')
small = font('SofiaSans-Regular.ttf', 27)
d.text((x0, 316 * S), 'Private chats, groups and live', font=small, fill=(0x4B, 0x57, 0x48, 255), anchor='lm')
d.text((x0, 350 * S), 'football scores in one app.', font=small, fill=(0x4B, 0x57, 0x48, 255), anchor='lm')
# chips
chip = font('SofiaSans-SemiBold.ttf', 21)
x = x0
for label in ('Encrypted', 'Groups', 'Live scores'):
    wd = d.textlength(label, font=chip)
    pw = int(wd) + 38 * S
    d.rounded_rectangle((x, 400 * S, x + pw, 444 * S), radius=22 * S, fill=(255, 255, 255, 235), outline=(0x1F, 0x7A, 0x3D, 90), width=S)
    d.text((x + 19 * S, 422 * S), label, font=chip, fill=INK + (255,), anchor='lm')
    x += pw + 12 * S
out = bg.resize((W, H), Image.LANCZOS)
out.save(OUT, optimize=True)
print(OUT, out.size)
