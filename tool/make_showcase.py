"""Builds docs/showcase.png: three app screenshots in phone frames over a
Cofre-branded background with a headline.

Usage (from app/):
    python tool/make_showcase.py shot_left.png shot_center.png shot_right.png

Screenshots come from the demo build on an emulator:
    flutter run --release --dart-define=COFRE_DEMO=true
    adb exec-out screencap -p > shot.png

Only local files are used (Pillow + system fonts if present).
"""

import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

W, H = 2400, 1350
BG = (11, 11, 15)
SURFACE = (22, 22, 29)
LIME = (242, 226, 122)
INDIGO = (75, 72, 201)
LAVENDER = (157, 146, 255)
MINT = (168, 230, 207)
PEACH = (255, 201, 168)
TEXT = (245, 245, 247)
MUTED = (154, 154, 168)

HEADLINE = "Your money, in a vault\nonly you can open."
SUBLINE = (
    "Encrypted on-device expense notebook. Biometric unlock,\n"
    "on-device receipt OCR and one-tap NFC tags. No cloud."
)
CHIPS = ["Flutter", "SQLite3MultipleCiphers", "Keystore", "ML Kit OCR", "NFC"]


def font(size: int, bold: bool = False) -> ImageFont.FreeTypeFont:
    candidates = (
        ["Sora-Bold.ttf", "segoeuib.ttf", "arialbd.ttf", "DejaVuSans-Bold.ttf"]
        if bold
        else ["Sora-Regular.ttf", "segoeui.ttf", "arial.ttf", "DejaVuSans.ttf"]
    )
    dirs = [Path("assets/fonts"), Path("C:/Windows/Fonts"), Path("/usr/share/fonts")]
    for d in dirs:
        for name in candidates:
            p = d / name
            if p.exists():
                return ImageFont.truetype(str(p), size)
    return ImageFont.load_default(size)


def background() -> Image.Image:
    img = Image.new("RGB", (W, H), BG)
    glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    g = ImageDraw.Draw(glow)
    g.ellipse((1250, -350, 2550, 950), fill=INDIGO + (150,))
    g.ellipse((1650, 600, 2650, 1600), fill=LAVENDER + (90,))
    g.ellipse((-300, 900, 500, 1700), fill=MINT + (40,))
    glow = glow.filter(ImageFilter.GaussianBlur(160))
    img.paste(glow, (0, 0), glow)
    # Concentric arcs echoing the balance card texture.
    lines = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(lines)
    for r in range(120, 1300, 46):
        d.ellipse((2250 - r, -200 - r, 2250 + r, -200 + r), outline=(255, 255, 255, 14), width=2)
    img.paste(lines, (0, 0), lines)
    return img


def rounded_mask(size, radius):
    m = Image.new("L", size, 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, size[0] - 1, size[1] - 1), radius, fill=255)
    return m


def phone(shot: Image.Image, height: int) -> Image.Image:
    """Screenshot inside a dark bezel with rounded corners."""
    ratio = shot.width / shot.height
    screen_h = height - 36
    screen_w = int(screen_h * ratio)
    bezel = 18
    w, h = screen_w + 2 * bezel, screen_h + 2 * bezel
    frame = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(frame).rounded_rectangle(
        (0, 0, w - 1, h - 1), 64, fill=(28, 28, 36, 255), outline=(60, 60, 74, 255), width=3
    )
    screen = shot.convert("RGB").resize((screen_w, screen_h), Image.LANCZOS)
    frame.paste(screen, (bezel, bezel), rounded_mask((screen_w, screen_h), 48))
    return frame


def shadowed(canvas: Image.Image, item: Image.Image, pos):
    shadow = Image.new("RGBA", (item.width + 160, item.height + 160), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle(
        (80, 100, item.width + 80, item.height + 80), 64, fill=(0, 0, 0, 170)
    )
    shadow = shadow.filter(ImageFilter.GaussianBlur(40))
    canvas.paste(shadow, (pos[0] - 80, pos[1] - 80), shadow)
    canvas.paste(item, pos, item)


def main(paths):
    shots = [Image.open(p) for p in paths]
    canvas = background().convert("RGBA")
    d = ImageDraw.Draw(canvas)

    # Brand + headline (left column).
    x = 130
    d.rounded_rectangle((x, 150, x + 64, 214), 20, fill=LIME)
    d.text((x + 32, 182), "C", font=font(40, True), fill=(21, 21, 15), anchor="mm")
    d.text((x + 86, 182), "Cofre", font=font(44, True), fill=TEXT, anchor="lm")
    d.multiline_text((x, 300), HEADLINE, font=font(72, True), fill=TEXT, spacing=16)
    d.multiline_text((x, 530), SUBLINE, font=font(27), fill=MUTED, spacing=12)
    cx, cy = x, 680
    for chip in CHIPS:
        f = font(26)
        tw = d.textlength(chip, font=f)
        d.rounded_rectangle((cx, cy, cx + tw + 44, cy + 56), 28, fill=SURFACE, outline=(42, 42, 54))
        d.text((cx + 22, cy + 28), chip, font=f, fill=TEXT, anchor="lm")
        cx += tw + 60
        if cx > 880:
            cx, cy = x, cy + 72
    d.ellipse((x, 1150, x + 18, 1168), fill=LIME)
    d.text((x + 34, 1159), "Portfolio demo · fictional data", font=font(26), fill=MUTED, anchor="lm")

    # Phones (right): side phones smaller, center raised.
    side_h, center_h = 820, 980
    left = phone(shots[0], side_h)
    center = phone(shots[1], center_h)
    right = phone(shots[2], side_h)
    gap = 26
    total = left.width + center.width + right.width + 2 * gap
    base_x = W - 70 - total
    top_side = (H - side_h) // 2 + 40
    top_center = (H - center_h) // 2
    shadowed(canvas, left, (base_x, top_side))
    shadowed(canvas, right, (base_x + left.width + center.width + 2 * gap, top_side))
    shadowed(canvas, center, (base_x + left.width + gap, top_center))

    out = Path("docs/showcase.png")
    out.parent.mkdir(parents=True, exist_ok=True)
    canvas.convert("RGB").save(out, optimize=True)
    print(out.resolve())


if __name__ == "__main__":
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    main(sys.argv[1:])
