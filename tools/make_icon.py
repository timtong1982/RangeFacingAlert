#!/usr/bin/env python3
"""Render the RangeFacingAlert icon (PNG + WoW .tga) from the vector design
in ../icon.svg. Pure Pillow, supersampled 4x for clean edges.

Design: a bear paw (Tim's Bear Form tank) inside an amber warning triangle,
over a red double-headed distance arrow, with a cyan turn arc for facing.
Dark background + gold border so it reads at 64px in the addon list.
"""
from pathlib import Path
from PIL import Image, ImageDraw

S = 4            # supersample factor
W = 512 * S      # canvas

def c(hex_color, a=255):
    h = hex_color.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (a,)

def pt(x, y):
    return (x * S, y * S)

img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
d = ImageDraw.Draw(img, "RGBA")

# Background: dark rounded square with a subtle vertical gradient
for y in range(512):
    t = y / 511
    top, bot = (38, 27, 18), (16, 12, 9)
    col = tuple(int(top[i] + (bot[i] - top[i]) * t) for i in range(3)) + (255,)
    d.line([(0, y * S), (W, y * S)], fill=col, width=S)
# Full-bleed background: the addon compartment masks the icon into a
# circle, so no rounded corners / square border -- a gold ring instead,
# aligned with that circular mask.
d = ImageDraw.Draw(img, "RGBA")
d.ellipse([8 * S, 8 * S, 504 * S, 504 * S], outline=c("#c9973f"), width=12 * S)

# Range rings behind the triangle
for r, alpha in ((168, 70), (122, 95), (78, 120)):
    d.ellipse([pt(256 - r, 222 - r), pt(256 + r, 222 + r)],
              outline=c("#e2483d", alpha), width=7 * S)

# Facing: cyan turn arc with arrowhead, top right
d.arc([pt(256 - 196, 222 - 196), pt(256 + 196, 222 + 196)],
      start=-58, end=38, fill=c("#57c8e8"), width=17 * S)
# arrowhead at the end of the arc (angle 38 deg, pointing along tangent)
import math
ang = math.radians(38)
ax, ay = 256 + 196 * math.cos(ang), 222 + 196 * math.sin(ang)
# tangent direction (clockwise in screen coords)
tx, ty = -math.sin(ang), math.cos(ang)
nx, ny = math.cos(ang), math.sin(ang)
tip = (ax + 34 * tx, ay + 34 * ty)
left = (ax - 16 * tx + 24 * nx, ay - 16 * ty + 24 * ny)
right = (ax - 16 * tx - 24 * nx, ay - 16 * ty - 24 * ny)
d.polygon([pt(*tip), pt(*left), pt(*right)], fill=c("#57c8e8"))

# Warning triangle
tri = [pt(256, 84), pt(402, 336), pt(110, 336)]
d.polygon(tri, fill=c("#f2a81d"))
d.line(tri + [tri[0]], fill=c("#5a3205"), width=16 * S, joint="curve")
inner = [pt(256, 122), pt(374, 322), pt(138, 322)]
d.line(inner + [inner[0]], fill=c("#ffd35c"), width=6 * S, joint="curve")

# Bear paw inside the triangle (dark brown)
paw = c("#4a2a0e")
d.ellipse([pt(256 - 56, 262 - 42), pt(256 + 56, 262 + 42)], fill=paw)   # pad
for cx, cy, rx, ry in ((196, 206, 21, 30), (237, 186, 22, 32),
                       (279, 186, 22, 32), (318, 208, 21, 30)):
    d.ellipse([pt(cx - rx, cy - ry), pt(cx + rx, cy + ry)], fill=paw)   # toes

# Distance: red double-headed arrow under the triangle
y = 404
d.line([pt(128, y), pt(384, y)], fill=c("#e2483d"), width=20 * S)
d.polygon([pt(96, y), pt(150, y - 34), pt(150, y + 34)], fill=c("#e2483d"))
d.polygon([pt(416, y), pt(362, y - 34), pt(362, y + 34)], fill=c("#e2483d"))
for x in (196, 256, 316):  # tick marks
    d.line([pt(x, y - 22), pt(x, y + 22)], fill=c("#ffb3ab"), width=8 * S)

out = img.resize((512, 512), Image.LANCZOS)
root = Path(__file__).resolve().parent.parent
out.save(root / "icon.png")
out.resize((256, 256), Image.LANCZOS).save(
    root / "RangeFacingAlert" / "icon.tga", compression="tga_rle")
print("wrote", root / "icon.png", "and", root / "RangeFacingAlert" / "icon.tga")
