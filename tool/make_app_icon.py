"""Draws Cofre's app icon (a padlock on the lime brand colour) and writes
every launcher size for Android (legacy, adaptive and themed) and iOS.

Usage (from app/): python tool/make_app_icon.py
Only Pillow is needed; the art is drawn in code, no third-party images.
"""

from pathlib import Path

from PIL import Image, ImageDraw

LIME = (242, 226, 122)
INK = (21, 21, 15)
SS = 4  # supersampling factor


def padlock(size, ink, scale=1.0):
    """Transparent square with a padlock centred; scale 1.0 fills ~60 %."""
    s = size * SS
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    u = s * 0.6 * scale  # glyph box
    cx, cy = s / 2, s / 2 + u * 0.06
    bw, bh = u * 0.78, u * 0.56
    body = (cx - bw / 2, cy - bh / 2 + u * 0.14, cx + bw / 2, cy + bh / 2 + u * 0.14)
    sw = u * 0.13  # shackle stroke
    sr = bw * 0.30  # shackle radius
    top = body[1] - sr * 1.55
    d.rounded_rectangle((cx - sr, top, cx + sr, body[1] + sr), radius=sr, outline=ink, width=int(sw))
    d.rounded_rectangle(body, radius=u * 0.12, fill=ink)
    kr = u * 0.075
    ky = (body[1] + body[3]) / 2 - u * 0.03
    hole = (0, 0, 0, 0)
    d.ellipse((cx - kr, ky - kr, cx + kr, ky + kr), fill=hole)
    d.rounded_rectangle((cx - kr * 0.45, ky, cx + kr * 0.45, ky + u * 0.16), radius=kr * 0.4, fill=hole)
    return img.resize((size, size), Image.LANCZOS)


def legacy(size):
    s = size * SS
    base = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    ImageDraw.Draw(base).rounded_rectangle((0, 0, s - 1, s - 1), radius=s * 0.22, fill=LIME + (255,))
    base = base.resize((size, size), Image.LANCZOS)
    base.alpha_composite(padlock(size, INK + (255,)))
    return base


def square(size):
    img = Image.new("RGBA", (size, size), LIME + (255,))
    img.alpha_composite(padlock(size, INK + (255,)))
    return img.convert("RGB")


def main():
    res = Path("android/app/src/main/res")
    dens = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}
    for name, f in dens.items():
        folder = res / f"mipmap-{name}"
        folder.mkdir(parents=True, exist_ok=True)
        legacy(round(48 * f)).save(folder / "ic_launcher.png", optimize=True)
        # Adaptive layers are 108 dp; the glyph stays inside the 66 dp safe zone.
        fg = padlock(round(108 * f), INK + (255,), scale=0.78)
        fg.save(folder / "ic_launcher_foreground.png", optimize=True)
        padlock(round(108 * f), (0, 0, 0, 255), scale=0.78).save(
            folder / "ic_launcher_monochrome.png", optimize=True)
    anydpi = res / "mipmap-anydpi-v26"
    anydpi.mkdir(exist_ok=True)
    (anydpi / "ic_launcher.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@color/ic_launcher_background" />\n'
        '    <foreground android:drawable="@mipmap/ic_launcher_foreground" />\n'
        '    <monochrome android:drawable="@mipmap/ic_launcher_monochrome" />\n'
        '</adaptive-icon>\n', encoding="utf-8")
    (res / "values" / "ic_launcher_colors.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
        '    <color name="ic_launcher_background">#F2E27A</color>\n</resources>\n', encoding="utf-8")

    ios = Path("ios/Runner/Assets.xcassets/AppIcon.appiconset")
    for p in ios.glob("Icon-App-*.png"):
        dims = p.stem.split("-")[-1]  # e.g. 83.5x83.5@2x
        pts, scale = dims.split("@")
        px = round(float(pts.split("x")[0]) * int(scale.rstrip("x")))
        square(px).save(p, optimize=True)  # iOS icons must be opaque
    legacy(512).save(Path("docs/media/icon.png"), optimize=True)
    print("icons written")


if __name__ == "__main__":
    main()
