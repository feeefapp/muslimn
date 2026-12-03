#!/usr/bin/env python3
"""Draws the app icon: the letter meem with its tanwin, مٌ, the mark of the name مسلمٌ.

    python3 design/app-icon/make_app_icon.py

Writes icon.png (full-bleed, for iOS and macOS), background.png, foreground.png and monochrome.png
(Android adaptive layers; the glyph stays inside the 66 dp safe zone of the 108 dp canvas), and the
Android notification glyph (`ic_stat_muslimn`, white on transparent, five densities) and the macOS
menu bar glyph (`MenuBarIcon`, a black template image the system tints) straight into the app. `flutter_launcher_icons` turns the layers into every platform size
(`cd app && dart run flutter_launcher_icons`).

The glyph is Deen Sans Medium (design/fonts/dist), shaped by Pillow with Raqm so the tanwin lands
where the font puts it.
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = Path(__file__).resolve().parent
FONT = HERE.parent / "fonts" / "dist" / "DeenSans-Medium.ttf"
SIZE = 1024
MARK = "مٌ"

BLUE_TOP = (76, 141, 255)
BLUE_BOTTOM = (28, 78, 205)
WHITE = (255, 255, 255)


def glyph_mask(height_share, weight=0):
    """The mark as an L mask on a SIZE canvas, centred, `height_share` of the canvas tall."""
    probe = ImageFont.truetype(str(FONT), 400, layout_engine=ImageFont.Layout.RAQM)
    d = ImageDraw.Draw(Image.new("L", (1, 1)))
    box = d.textbbox((0, 0), MARK, font=probe, language="ar", direction="rtl", stroke_width=0)
    scale = SIZE * height_share / (box[3] - box[1])
    font = ImageFont.truetype(str(FONT), int(400 * scale), layout_engine=ImageFont.Layout.RAQM)
    box = d.textbbox((0, 0), MARK, font=font, language="ar", direction="rtl", stroke_width=weight)
    w, h = box[2] - box[0], box[3] - box[1]
    mask = Image.new("L", (SIZE, SIZE), 0)
    ImageDraw.Draw(mask).text(
        ((SIZE - w) / 2 - box[0], (SIZE - h) / 2 - box[1]),
        MARK,
        font=font,
        fill=255,
        language="ar",
        direction="rtl",
        stroke_width=weight,
        stroke_fill=255,
    )
    return mask


def gradient():
    top = Image.new("RGB", (SIZE, SIZE), BLUE_TOP)
    bottom = Image.new("RGB", (SIZE, SIZE), BLUE_BOTTOM)
    ramp = Image.linear_gradient("L").resize((SIZE, SIZE))
    img = Image.composite(bottom, top, ramp)
    # A soft light from the upper left, like glass catching a window.
    glow = Image.new("L", (SIZE, SIZE), 0)
    ImageDraw.Draw(glow).ellipse((-SIZE * 0.2, -SIZE * 0.35, SIZE * 0.85, SIZE * 0.7), fill=70)
    glow = glow.filter(ImageFilter.GaussianBlur(SIZE * 0.1))
    return Image.composite(Image.new("RGB", (SIZE, SIZE), (150, 195, 255)), img, glow)


def layer(mask, shadow=True):
    out = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    if shadow:
        sh = mask.filter(ImageFilter.GaussianBlur(SIZE * 0.012))
        sh = sh.point(lambda v: int(v * 0.35))
        shadow_img = Image.new("RGBA", (SIZE, SIZE), (10, 30, 100, 0))
        shadow_img.putalpha(sh)
        out.alpha_composite(shadow_img, (0, int(SIZE * 0.014)))
    white = Image.new("RGBA", (SIZE, SIZE), (*WHITE, 0))
    white.putalpha(mask)
    out.alpha_composite(white)
    return out


def rings(radii, alpha):
    """Faint hairline rings round the mark: the compass the app grew from."""
    n = SIZE * 3
    img = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for r, a in zip(radii, alpha):
        r *= n
        d.ellipse((n / 2 - r, n / 2 - r, n / 2 + r, n / 2 + r), outline=(255, 255, 255, a), width=7)
    return img.resize((SIZE, SIZE), Image.LANCZOS)


def write_status_icons():
    res = HERE.parent.parent / "app" / "android" / "app" / "src" / "main" / "res"
    base = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    white = Image.new("RGBA", (SIZE, SIZE), (*WHITE, 0))
    white.putalpha(glyph_mask(0.92, weight=10))
    base.alpha_composite(white)
    for folder, px in (("mdpi", 24), ("hdpi", 36), ("xhdpi", 48), ("xxhdpi", 72), ("xxxhdpi", 96)):
        out = res / f"drawable-{folder}"
        out.mkdir(parents=True, exist_ok=True)
        base.resize((px, px), Image.LANCZOS).save(out / "ic_stat_muslimn.png", optimize=True)


def write_menu_bar_icon():
    """The glyph for the macOS menu bar: black on transparent, drawn as a template so the system
    tints it for light and dark bars. 18 pt, at 1x and 2x."""
    out = HERE.parent.parent / "app" / "macos" / "Runner" / "Assets.xcassets" / "MenuBarIcon.imageset"
    out.mkdir(parents=True, exist_ok=True)
    black = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    black.putalpha(glyph_mask(0.92, weight=14))
    for name, px in (("menubar.png", 18), ("menubar@2x.png", 36)):
        black.resize((px, px), Image.LANCZOS).save(out / name, optimize=True)
    (out / "Contents.json").write_text(
        '{\n  "images" : [\n'
        '    { "filename" : "menubar.png", "idiom" : "universal", "scale" : "1x" },\n'
        '    { "filename" : "menubar@2x.png", "idiom" : "universal", "scale" : "2x" }\n'
        '  ],\n  "info" : { "author" : "xcode", "version" : 1 },\n'
        '  "properties" : { "template-rendering-intent" : "template" }\n}\n'
    )


def main():
    write_status_icons()
    write_menu_bar_icon()
    bg = gradient()

    # iOS and macOS: full-bleed square; the system rounds the corners.
    icon = bg.convert("RGBA")
    icon.alpha_composite(rings((0.43, 0.36), (70, 40)))
    icon.alpha_composite(layer(glyph_mask(0.60)))
    icon.convert("RGB").save(HERE / "icon.png", optimize=True)

    # Android adaptive: a background and a glyph inside the safe zone (61% of the canvas).
    bg.save(HERE / "background.png", optimize=True)
    fg = rings((0.31,), (60,))
    fg.alpha_composite(layer(glyph_mask(0.50)))
    fg.save(HERE / "foreground.png", optimize=True)
    mono = Image.new("RGBA", (SIZE, SIZE), (*WHITE, 0))
    mono.putalpha(glyph_mask(0.50))
    mono.save(HERE / "monochrome.png", optimize=True)


main()
