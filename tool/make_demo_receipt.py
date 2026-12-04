"""Draws assets/demo/receipt.jpg: a synthetic, fictional receipt photo used
by the demo build so on-device OCR can run on an emulator. No real data."""

from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

LINES = [
    ("BODEGA EL SOL", True),
    ("R.U.C. 20000000007", False),
    ("JR. LAS FLORES 456 - LINCE", False),
    ("BOLETA DE VENTA ELECTRONICA", False),
    ("B002-004518", False),
    ("FECHA: 03/12/2026  HORA: 19:12", False),
    ("--------------------------------", False),
    ("2 LECHE EVAPORADA      9.80", False),
    ("1 PAN INTEGRAL         6.50", False),
    ("1 CAFE MOLIDO 250G    18.90", False),
    ("1 MANZANAS 1KG         7.70", False),
    ("--------------------------------", False),
    ("OP. GRAVADA           36.27", False),
    ("IGV 18%                6.53", False),
    ("TOTAL S/              42.90", True),
    ("EFECTIVO              50.00", False),
    ("VUELTO                 7.10", False),
    ("GRACIAS POR SU COMPRA", False),
]


def mono(size):
    for name in ["consola.ttf", "cour.ttf", "DejaVuSansMono.ttf"]:
        p = Path("C:/Windows/Fonts") / name
        if p.exists():
            return ImageFont.truetype(str(p), size)
    return ImageFont.load_default(size)


def main():
    paper_w, line_h = 760, 54
    paper = Image.new("RGB", (paper_w, 120 + line_h * len(LINES) + 80), (250, 248, 242))
    d = ImageDraw.Draw(paper)
    f, fb = mono(34), mono(38)
    y = 80
    for text, bold in LINES:
        font = fb if bold else f
        w = d.textlength(text, font=font)
        d.text(((paper_w - w) / 2, y), text, font=font, fill=(30, 30, 34))
        y += line_h
    paper = paper.convert("RGBA").rotate(-3, expand=True, fillcolor=(0, 0, 0, 0))

    bg = Image.new("RGB", (1080, 1600), (52, 46, 44))
    shadow = Image.new("RGBA", bg.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rectangle((180, 160, 180 + paper.width, 160 + paper.height), fill=(0, 0, 0, 140))
    bg.paste(shadow.filter(ImageFilter.GaussianBlur(30)), (0, 0), shadow.filter(ImageFilter.GaussianBlur(30)))
    bg.paste(paper, (150, 130), paper)
    out = Path("assets/demo/receipt.jpg")
    bg.save(out, quality=85)
    print(out.resolve(), out.stat().st_size)


if __name__ == "__main__":
    main()
