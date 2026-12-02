#!/usr/bin/env python3
"""Store-style marketing images (App Store / Play): headline over a blue gradient, the app in a phone frame.

Reads docs/screenshots, writes docs/store/<lang>/NN-name.png (1290x2796, the 6.7" iPhone size; Play accepts it
too) and docs/store/<lang>/macos-menubar.png (2560x1600, the Mac App Store size).
Run: python3 docs/store/make_store_images.py
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
SHOTS = ROOT / "docs/screenshots"
OUT = ROOT / "docs/store"
FONTS = ROOT / "design/fonts/dist"
TOP, BOTTOM = (34, 85, 211), (10, 36, 112)  # the app icon's blue, deepened

SLIDES = {
    "en": [
        ("09-today-en-light", "Every prayer, on the minute", "The next prayer and the time left, over a sky that follows the day."),
        ("06-reader-verses-en-light", "The Quran, offline", "114 surahs in the Uthmani script, verbatim. No network needed."),
        ("10-qibla-turning-en-dark", "A live qibla compass", "Magnetic declination from WMM2025 and the distance to the Kaaba."),
        ("17-reminders-on-en-dark", "Reminders when you need them", "They fire on the minute, even when the app is closed."),
        ("12-settings-en-dark", "Light, dark, three languages", "Arabic, French and English. No account needed."),
    ],
    "ar": [
        ("09-today-ar-light", "كل صلاة في وقتها", "الصلاة القادمة والوقت المتبقي فوق سماء تتبع ساعات اليوم."),
        ("06-reader-flow-ar-light", "القرآن الكريم بلا إنترنت", "١١٤ سورة بالرسم العثماني كما هي، دون حاجة إلى شبكة."),
        ("08-search-results-ar-light", "ابحث في الآيات في لحظات", "بحث نصي كامل بالعربية يجيب في أقل من ٥٠ ملّي ثانية."),
        ("10-qibla-aligned-ar-light", "بوصلة القبلة", "اتجاه حي مع الانحراف المغناطيسي والمسافة إلى الكعبة."),
        ("17-reminders-lead-ar-light", "تنبيهات في وقتها", "تعمل في الدقيقة المحددة حتى والتطبيق مغلق."),
    ],
    "fr": [
        ("09-today-fr-dark", "Chaque prière, à la minute", "La prochaine prière et le temps restant, sur un ciel qui suit la journée."),
        ("06-reader-flow-fatiha-fr-dark", "Le Coran, hors ligne", "114 sourates en écriture ottomane, telles quelles. Aucun réseau requis."),
        ("08-search-results-fr-dark", "Un verset en un instant", "Recherche plein texte en arabe, en moins de 50 ms."),
        ("11-prayer-settings-fr-dark", "Douze méthodes de calcul", "Dont celle du ministère algérien des Affaires religieuses."),
    ],
}
MAC = {
    "en": ("22-real-macos-menubar-en-light", "Your prayers, in the menu bar", "The next prayer and the time left beside the icon; a click opens the day."),
    "ar": ("22-real-macos-menubar-ar-dark", "صلواتك في شريط القوائم", "الصلاة القادمة والوقت المتبقي بجانب الأيقونة، ونقرة تفتح اليوم."),
}


def font(weight: str, size: int):
    return ImageFont.truetype(str(FONTS / f"DeenSans-{weight}.ttf"), size)


def gradient(w: int, h: int) -> Image.Image:
    base = Image.new("RGB", (w, h))
    px = base.load()
    for y in range(h):
        t = y / (h - 1)
        c = tuple(round(TOP[i] + (BOTTOM[i] - TOP[i]) * t) for i in range(3))
        for x in range(w):
            px[x, y] = c
    glow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse((-w * 0.2, -h * 0.15, w * 1.2, h * 0.35), fill=(120, 170, 255, 70))
    glow = glow.filter(ImageFilter.GaussianBlur(w // 6))
    return Image.alpha_composite(base.convert("RGBA"), glow)


def wrap(draw, text, fnt, width, rtl):
    kw = {"direction": "rtl", "language": "ar"} if rtl else {}
    words, lines, cur = text.split(), [], ""
    for word in words:
        trial = f"{cur} {word}".strip()
        if draw.textlength(trial, font=fnt, **kw) <= width or not cur:
            cur = trial
        else:
            lines.append(cur)
            cur = word
    lines.append(cur)
    return lines, kw


def text_block(img, x0, x1, y, title, sub, rtl, tsize, ssize, align="center"):
    d = ImageDraw.Draw(img)
    tf, sf = font("Medium" if rtl else "Light", tsize), font("Light", ssize)
    width = x1 - x0
    for text, fnt, fill, gap in ((title, tf, (255, 255, 255, 255), 0.22), (sub, sf, (255, 255, 255, 215), 0.0)):
        lines, kw = wrap(d, text, fnt, width, rtl)
        for line in lines:
            w = d.textlength(line, font=fnt, **kw)
            x = x0 + (width - w) / 2 if align == "center" else (x1 - w if rtl else x0)
            d.text((x, y), line, font=fnt, fill=fill, **kw)
            y += int(fnt.size * (1.45 if rtl else 1.2))
        y += int(fnt.size * (gap + 0.5))
    return y


def rounded(im: Image.Image, radius: int) -> Image.Image:
    mask = Image.new("L", im.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, *im.size), radius, fill=255)
    out = im.convert("RGBA")
    out.putalpha(mask)
    return out


def phone_slide(shot: str, title: str, sub: str, rtl: bool) -> Image.Image:
    w, h = 1290, 2796
    img = gradient(w, h)
    text_block(img, 90, w - 90, 150, title, sub, rtl, 112 if not rtl else 104, 54)
    src = Image.open(SHOTS / f"{shot}.png").convert("RGB")
    pw = 1010
    ph = round(src.height * pw / src.width)
    scr = src.resize((pw, ph), Image.LANCZOS)
    bezel, radius = 22, 120
    frame_w, frame_h = pw + bezel * 2, ph + bezel * 2
    x, y = (w - frame_w) // 2, 760
    shadow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((x, y + 30, x + frame_w, y + frame_h + 30), radius + bezel, fill=(0, 0, 0, 130))
    img = Image.alpha_composite(img, shadow.filter(ImageFilter.GaussianBlur(40)))
    frame = Image.new("RGBA", (frame_w, frame_h), (0, 0, 0, 0))
    ImageDraw.Draw(frame).rounded_rectangle((0, 0, frame_w - 1, frame_h - 1), radius + bezel, fill=(14, 16, 22, 255), outline=(70, 76, 92, 255), width=3)
    frame.alpha_composite(rounded(scr, radius), (bezel, bezel))
    img.alpha_composite(frame, (x, y))
    return img.convert("RGB")


def mac_slide(shot: str, title: str, sub: str, rtl: bool) -> Image.Image:
    w, h = 2560, 1600
    img = gradient(w, h)
    src = Image.open(SHOTS / f"{shot}.png").convert("RGBA")
    ph = 1360
    pw = round(src.width * ph / src.height)
    panel = src.resize((pw, ph), Image.LANCZOS)
    px = 330 if rtl else w - pw - 330
    py = 120
    shadow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((px, py + 24, px + pw, py + ph + 24), 40, fill=(0, 0, 0, 120))
    img = Image.alpha_composite(img, shadow.filter(ImageFilter.GaussianBlur(36)))
    img.alpha_composite(panel, (px, py))
    tx0, tx1 = (px + pw + 120, w - 150) if rtl else (150, px - 120)
    text_block(img, tx0, tx1, 520, title, sub, rtl, 130 if not rtl else 118, 58, align="start")
    return img.convert("RGB")


def main():
    for lang, slides in SLIDES.items():
        out = OUT / lang
        out.mkdir(parents=True, exist_ok=True)
        for old in out.glob("*.png"):
            old.unlink()
        for i, (shot, title, sub) in enumerate(slides, 1):
            phone_slide(shot, title, sub, lang == "ar").save(out / f"{i:02d}-{shot.split('-', 1)[1]}.png", optimize=True)
        if lang in MAC:
            shot, title, sub = MAC[lang]
            mac_slide(shot, title, sub, lang == "ar").save(out / "macos-menubar.png", optimize=True)
        print(lang, len(list(out.glob("*.png"))), "images")


if __name__ == "__main__":
    main()
