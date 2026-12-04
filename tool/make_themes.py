"""Builds docs/screens/themes.png: the same screens in the light and dark
themes side by side, from screenshots taken by tool/capture_demo.py.

Usage (from app/):
    python tool/make_themes.py docs/screens
Reads home_light.png, analytics_light.png, home_dark.png and
analytics_dark.png from that folder.
"""

import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

W, H = 2400, 1300
LIGHT_BG, DARK_BG = (236, 236, 242), (11, 11, 15)


def font(size):
    for p in (Path("assets/fonts/Sora-SemiBold.ttf"), Path("C:/Windows/Fonts/segoeuib.ttf")):
        if p.exists():
            return ImageFont.truetype(str(p), size)
    return ImageFont.load_default(size)


def phone(shot, height, dark):
    ratio = shot.width / shot.height
    sh = height - 28
    sw = int(sh * ratio)
    frame = Image.new("RGBA", (sw + 28, sh + 28), (0, 0, 0, 0))
    ImageDraw.Draw(frame).rounded_rectangle(
        (0, 0, sw + 27, sh + 27), 56,
        fill=(28, 28, 36, 255) if dark else (255, 255, 255, 255),
        outline=(60, 60, 74, 255) if dark else (210, 210, 220, 255), width=3)
    mask = Image.new("L", (sw, sh), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, sw - 1, sh - 1), 44, fill=255)
    frame.paste(shot.convert("RGB").resize((sw, sh), Image.LANCZOS), (14, 14), mask)
    return frame


def main(folder):
    d = Path(folder)
    canvas = Image.new("RGB", (W, H), LIGHT_BG)
    canvas.paste(DARK_BG, (W // 2, 0, W, H))
    draw = ImageDraw.Draw(canvas)
    for i, (mode, dark) in enumerate((("light", False), ("dark", True))):
        x0 = i * W // 2
        label = "Light" if not dark else "Dark"
        draw.text((x0 + 80, 70), label, font=font(56), fill=(18, 18, 24) if not dark else (245, 245, 247))
        for j, name in enumerate(("home", "analytics")):
            p = phone(Image.open(d / f"{name}_{mode}.png"), 1080, dark)
            canvas.paste(p, (x0 + 120 + j * (p.width + 70), 170), p)
    out = d / "themes.png"
    canvas.save(out, optimize=True)
    print(out.resolve())


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
