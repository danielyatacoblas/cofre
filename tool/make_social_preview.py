"""Builds docs/social-preview.png (1280x640) for GitHub's social preview by
scaling docs/showcase.png and trimming the top and bottom margins.

Usage (from app/): python tool/make_social_preview.py
Upload it by hand: repo Settings > General > Social preview.
"""

from pathlib import Path

from PIL import Image

src = Image.open("docs/showcase.png")
w = 1280
h = round(src.height * w / src.width)
scaled = src.resize((w, h), Image.LANCZOS)
top = (h - 640) // 2
out = Path("docs/social-preview.png")
scaled.crop((0, top, w, top + 640)).save(out, optimize=True)
print(out.resolve())
