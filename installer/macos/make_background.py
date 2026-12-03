"""Draws the DMG window background: installer/macos/background.png (660x400) and background@2x.png, merged
into background.tiff (retina-aware). Run: python3 installer/macos/make_background.py (needs Pillow; macOS tiffutil).
Icon positions (dmg_settings.py): app at (165, 205), Applications at (495, 205)."""
import subprocess
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageFilter

HERE = Path(__file__).parent
FONT = HERE.parents[1] / "design/fonts/dist/DeenSans-Light.ttf"
MEDIUM = HERE.parents[1] / "design/fonts/dist/DeenSans-Medium.ttf"
W, H = 660, 400
TOP, BOT = (247, 250, 255), (206, 224, 255)  # light, so Finder's black icon labels stay readable
INK, BLUE = (10, 36, 112), (34, 85, 211)  # --deep, --blue


def draw(scale):
    w, h, s = W * scale, H * scale, scale
    im = Image.new("RGB", (w, h))
    d = ImageDraw.Draw(im)
    for y in range(h):
        t = y / (h - 1)
        d.line([(0, y), (w, y)], fill=tuple(int(TOP[i] + (BOT[i] - TOP[i]) * t) for i in range(3)))
    # soft light behind each icon
    glow = Image.new("RGBA", (w, h), (255, 255, 255, 0))
    g = ImageDraw.Draw(glow)
    for cx in (165, 495):
        g.ellipse([(cx - 78) * s, (205 - 78) * s, (cx + 78) * s, (205 + 78) * s], fill=(255, 255, 255, 200))
    glow = glow.filter(ImageFilter.GaussianBlur(14 * s))
    im.paste(glow, (0, 0), glow)
    d = ImageDraw.Draw(im)
    # arrow between the two icons
    ax0, ax1, ay = 262, 398, 205
    white = BLUE
    d.line([(ax0 * s, ay * s), ((ax1 - 10) * s, ay * s)], fill=white, width=4 * s)
    d.polygon([((ax1 + 6) * s, ay * s), ((ax1 - 14) * s, (ay - 14) * s), ((ax1 - 14) * s, (ay + 14) * s)], fill=white)
    # text
    title = ImageFont.truetype(str(MEDIUM), 26 * s)
    sub = ImageFont.truetype(str(FONT), 15 * s)
    for text, font, y, a in (("Muslimn", title, 38, 255), ("Drag to Applications to install", sub, 76, 200)):
        tw = d.textlength(text, font=font)
        d.text(((w - tw) / 2, y * s), text, font=font, fill=INK if font is title else BLUE)
    foot = ImageFont.truetype(str(FONT), 12 * s)
    text = "Offline Quran, hadith and prayer times"
    tw = d.textlength(text, font=foot)
    d.text(((w - tw) / 2, (H - 36) * s), text, font=foot, fill=(96, 123, 190))
    return im


draw(1).save(HERE / "background.png")
draw(2).save(HERE / "background@2x.png")
subprocess.run(["tiffutil", "-cathidpicheck", str(HERE / "background.png"), str(HERE / "background@2x.png"),
                "-out", str(HERE / "background.tiff")], check=True)
print("wrote", HERE / "background.tiff")
