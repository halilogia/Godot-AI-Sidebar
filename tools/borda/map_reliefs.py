"""Joins the strips of map_reliefs.gd: python map_reliefs.py <strip0> <strip1> <out.png>. Six maps per row, bomb maps follow the normal ones."""
import sys
from PIL import Image
W, H = 144, 96
cells = []
for path in sys.argv[1:3]:
    strip = Image.open(path)
    cells += [strip.crop((x, 0, x + W, H)) for x in range(0, strip.width, W)]
sheet = Image.new("RGBA", (W * 6, H * 3))
for i, cell in enumerate(cells):
    sheet.paste(cell, (i % 6 * W, i // 6 * H))
sheet.save(sys.argv[3])
